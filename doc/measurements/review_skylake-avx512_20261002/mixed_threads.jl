# A loop of 200 gemv! calls per thread on matrices of 1 to 2500 rows and 1 to
# 2500 columns, both β, one workspace per thread allocated outside the loop,
# at 1 to 16 threads: `julia -t 16 --project=bench mixed_threads.jl innerblas`
# (or openblas, mkl, with OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL),
# from the repository root. Slowest thread, best of 5, every thread released
# by a barrier.
backend = ARGS[1]
backend == "mkl" && (using MKL)
using InnerBLAS, LinearAlgebra, Random, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
T = Float64; mmax = 2500
function make_ops(seed)
    rng = Xoshiro(seed); rng2 = Xoshiro(seed + 1000)
    [(let m = rand(rng, 1:mmax), n = rand(rng, (1, 3, 8, 37, 64, 300, 1000, 2500)), β = rand(rng, (0.0, -1.3))
          (rand(rng2, T, m, n), rand(rng2, T, n), zeros(T, m), rand(rng2, T, m), β)
      end) for _ in 1:200]
end
function run_loop!(ops, ws, lib::Bool)
    s = 0.0
    for (A, x, y, y0, β) in ops
        copyto!(y, y0)
        lib ? BLAS.gemv!('N', 0.7, A, x, β, y) : IB.gemv!('N', 0.7, A, x, β, y, ws)
        s += y[1]
    end
    return s
end
lib = backend != "innerblas"
nmax = Threads.nthreads()
ops = [make_ops(t) for t in 1:nmax]
alg = IB.default_algorithm(IB.gemv!, zeros(T, 1, 1), zeros(T, 1), zeros(T, 1))
ws = [Vector{UInt8}(undef, IB.gemv_workspace_size(T, mmax, mmax, alg)) for _ in 1:nmax]
foreach(t -> run_loop!(ops[t], ws[t], lib), 1:nmax)
print(rpad(backend, 10))
for nt in (1, 2, 4, 8, 16)
    nt > nmax && continue
    best = Inf
    for round in 1:5
        gate = Threads.Atomic{Int}(0); times = zeros(nt)
        Threads.@threads :static for t in 1:nt
            Threads.atomic_add!(gate, 1); while gate[] < nt; end
            t0 = time_ns(); run_loop!(ops[t], ws[t], lib); times[t] = (time_ns() - t0) / 1e6
        end
        best = min(best, maximum(times))
    end
    @printf("  %2d thr %6.1f ms", nt, best)
end
println()
