# ComplexF64 dotc with Vectorized{W,U}: nanoseconds per call for operands that
# start at a multiple of 64 bytes ("aligned") and 16 bytes after one
# ("offset"). The minimum over 5 rounds; within a round the configurations
# run one after another, each for a fixed time budget. Prints CSV.
#
# Usage, from the repository root:
#   julia --project=bench <dir>/sweep.jl innerblas [narrow]
#   julia --project=bench <dir>/sweep.jl blas
#   julia --project=bench <dir>/sweep.jl mkl
# `innerblas` sweeps W in (8, 4, 2) and U in (1, 2, 4, 6), and U = 8 for W < 8.
# `narrow` restricts it to W in (8, 4), U in (1, 2, 4) and the sizes in L1 and
# L2, for a run with `-C haswell`. `blas` times BLAS.dotc of the library that
# Julia loads (OpenBLAS); `mkl` loads MKL.jl first.
const MODE = ARGS[1]
const NARROW = "narrow" in ARGS
MODE == "mkl" && using MKL
using InnerBLAS, LinearAlgebra, Printf, Random
BLAS.set_num_threads(1)
const IB = InnerBLAS
const T = ComplexF64

const CONFIGS = MODE in ("blas", "mkl") ? [(0, 0)] :
                NARROW ? [(W, U) for W in (8, 4) for U in (1, 2, 4)] :
                [(W, U) for W in (8, 4, 2)
                 for U in (W == 8 ? (1, 2, 4, 6) : (1, 2, 4, 6, 8))]
const SIZES = NARROW ? (32, 100, 512, 1000, 8192, 20000) :
              (8, 32, 100, 512, 1000, 8192, 20000, 131072, 2^21)

kernel(::Val{0}, ::Val{0}) = (x, y) -> BLAS.dotc(x, y)
kernel(::Val{W}, ::Val{U}) where {W,U} = (x, y) -> IB.dotc(x, y, IB.Vectorized{W,U}())

function loop(f::F, x, y, N) where {F}
    s = zero(T)
    for _ in 1:N
        s += f(x, y)
    end
    return s
end

# The minimum time per call of batches of N calls, N about 20000 elements'
# worth, for `budget` seconds.
function timeit(f, x, y, budget)
    N = max(1, 20_000 ÷ length(x))
    loop(f, x, y, 1)
    best = Inf
    t0 = time()
    while time() - t0 < budget
        t1 = time_ns()
        s = loop(f, x, y, N)
        best = min(best, (time_ns() - t1) / N)
        isfinite(real(s)) || error("bad sum")
    end
    return best
end

# An operand of n elements that starts `shift` bytes after a multiple of 64.
function operand(rng, n, shift)
    buf = rand(rng, T, n + 8)
    k = findfirst(j -> UInt(pointer(buf, j)) % 64 == shift, 1:8)
    return view(buf, k:(k + n - 1))
end

rng = Xoshiro(7)
fs = [kernel(Val(W), Val(U)) for (W, U) in CONFIGS]
println("mode,n,alignment,W,U,ns")
for n in SIZES, (label, shift) in (("aligned", 0), ("offset", 16))
    x = operand(rng, n, shift)
    y = operand(rng, n, shift)
    ref = dot(Vector(x), Vector(y))
    for f in fs
        abs(f(x, y) - ref) <= 1e-12 * n * sum(abs, x) || error("wrong result")
    end
    best = fill(Inf, length(fs))
    budget = n >= 131072 ? 0.15 : 0.04
    for _ in 1:5, (k, f) in enumerate(fs)
        best[k] = min(best[k], timeit(f, x, y, budget))
    end
    for ((W, U), t) in zip(CONFIGS, best)
        @printf("%s,%d,%s,%d,%d,%.6g\n", MODE, n, label, W, U, t)
    end
end
