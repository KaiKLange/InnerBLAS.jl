# Usage: julia -t 16 --project=bench gemv_callers.jl <innerblas|openblas|mkl>
using LinearAlgebra, Printf
backend = ARGS[1]
backend == "mkl" && (using MKL)
using InnerBLAS
const IB = InnerBLAS
BLAS.set_num_threads(1)
println("backend=", backend, " libs=", [basename(l.libname) for l in BLAS.get_config().loaded_libs],
        " blas threads=", BLAS.get_num_threads(), " julia threads=", Threads.nthreads())
T = Float64
function call!(backend, A, x, β, y, ws)
    if backend == "innerblas"
        IB.gemv!('N', 0.7, A, x, β, y, ws)
    else
        BLAS.gemv!('N', 0.7, A, x, β, y)
    end
end
function run(backend, n, callers, β; rounds=5, reps=3)
    ops = [(rand(T, n, n), rand(T, n), rand(T, n),
            Vector{UInt8}(undef, IB.gemv_workspace_size(T, n, n, IB.Vectorized{8,4}()))) for _ in 1:callers]
    # warm up: compile
    for o in ops; call!(backend, o[1], o[2], β, o[3], o[4]); end
    best = Inf
    for r in 1:rounds
        gate = Threads.Atomic{Int}(0)
        times = zeros(callers)
        Threads.@threads :static for c in 1:callers
            A, x, y, ws = ops[c]
            Threads.atomic_add!(gate, 1)
            while gate[] < callers; end           # barrier
            t = time_ns()
            for _ in 1:reps
                call!(backend, A, x, β, y, ws)
            end
            times[c] = (time_ns() - t) / reps
        end
        best = min(best, maximum(times))
    end
    return best
end
for n in (1024, 2048), β in (0.0, -1.3)
    bytes = (n * n + 3n) * 8
    t1 = run(backend, n, 1, β)
    t8 = run(backend, n, 8, β)
    t16 = run(backend, n, 16, β)
    @printf("%-9s n=%4d β=%4.1f  1 caller %8.0f µs %5.1f GB/s | 8 callers %8.0f µs/caller %5.1f GB/s total | 16 callers %8.0f µs/caller %5.1f GB/s total\n",
        backend, n, β, t1 / 1e3, bytes / t1, t8 / 1e3, 8bytes / t8, t16 / 1e3, 16bytes / t16)
end
