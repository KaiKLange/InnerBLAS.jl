# Indexed views and two Fast dispatch choices on Apple M1

These are warm, single-caller diagnostics from Julia 1.13.0 on an Apple M1
with forced bounds checks. The index check is the monotone scan in `b27442f`. The triangular and dot-product routes are those of `653cc826`.
The table gives median time per call across eight alternating pairs of
batches. Each timed closure allocated zero bytes after compilation.

| Float64 AXPY length | Descending index vector | Descending range |
|---:|---:|---:|
| 1,000 | 1.56 µs | 0.65 µs |
| 10,000 | 15.89 µs | 6.92 µs |
| 30,000 | 46.88 µs | 19.14 µs |

The vector check visits each adjacent pair once. An unordered index vector
can require pairwise comparison to establish uniqueness without scratch.
The range encodes uniqueness directly.

| Transposed operation | Order | Stride-two input with supplied workspace | Copy in, run on contiguous vector, copy back |
|---|---:|---:|---:|
| TRSV | 64 | 0.75 µs | 0.99 µs |
| TRSV | 256 | 7.19 µs | 6.66 µs |
| TRSV | 512 | 25.29 µs | 21.14 µs |
| TRMV | 64 | 0.44 µs | 0.52 µs |
| TRMV | 256 | 5.79 µs | 5.27 µs |
| TRMV | 512 | 22.25 µs | 19.66 µs |

These triangular calls used an upper Float64 identity matrix and a
preallocated temporary vector. The copy cost is included. An identity
keeps the input values stable across repetitions. Directing a kernel to
use an aligned region inside a byte workspace requires its own timing,
numerical checks and allocation checks across types and strides.

| Float64 dot length | Widened{Float64}(Fast()) | Fast() |
|---:|---:|---:|
| 31 | 9 ns | 12 ns |
| 257 | 31 ns | 35 ns |
| 4,097 | 470 ns | 473 ns |

The dot-product samples provide no timing case for switching these calls
to ordinary Fast on this host. The probes have no drift calibration or
cross-host repetitions. They do not establish portable dispatch thresholds.

A second process running the reproduction below at `b27442f` measured
1.56, 15.85 and 46.89 µs for descending index vectors, again with zero
allocations. Both triangular operations favored copying at 256 and 512
and direct execution at 64 in this repeat.

## Reproduction

Run the following in `julia --startup-file=no --check-bounds=yes --project=. -t2`
from the repository root.


```julia
using InnerBLAS, LinearAlgebra, Statistics, Random
const IB = InnerBLAS
function ns_per_call(f, repetitions)
    start = time_ns()
    for _ in 1:repetitions
        f()
    end
    return (time_ns() - start) / repetitions
end

function compare(label, first_call, second_call, repetitions)
    first_call()
    second_call()
    first_times, second_times = Float64[], Float64[]
    for i in 1:8
        if isodd(i)
            push!(first_times, ns_per_call(first_call, repetitions))
            push!(second_times, ns_per_call(second_call, repetitions))
        else
            push!(second_times, ns_per_call(second_call, repetitions))
            push!(first_times, ns_per_call(first_call, repetitions))
        end
    end
    times = round.(Int, (median(first_times), median(second_times)))
    bytes = (@allocated(first_call()), @allocated(second_call()))
    println(label, " median ns ", times, " bytes ", bytes)
end

function run()
    for n in (1000, 10000, 30000)
        x, y = ones(n), zeros(n)
        indexed = view(y, collect(n:-1:1))
        compare("reverse-index AXPY $n / range",
                () -> IB.axpy!(1, x, indexed, IB.Reference()),
                () -> IB.axpy!(1, x, view(y, n:-1:1), IB.Reference()), 100)
    end
    for n in (64, 256, 512), f in (IB.trsv!, IB.trmv!)
        A = Matrix{Float64}(I, n, n)
        x, tmp = view(ones(2n), 1:2:2n), ones(n)
        ws = zeros(UInt8, IB.trsv_workspace_size(Float64, n, IB.Fast()))
        current = () -> f('U', 'T', 'N', A, x, ws, IB.Fast())
        copied = () -> begin
            copyto!(tmp, x)
            f('U', 'T', 'N', A, tmp, ws, IB.Fast())
            copyto!(x, tmp)
        end
        compare("strided $f $n / contiguous copy", current, copied, 20)
    end
    rng = MersenneTwister(12)
    for n in (31, 257, 4097)
        x, y = rand(rng, Float64, n), rand(rng, Float64, n)
        compare("dot $n widened / Fast",
                () -> IB.dot(x, y, IB.Widened{Float64}(IB.Fast())),
                () -> IB.dot(x, y, IB.Fast()), 1000)
    end
end
run()
```
