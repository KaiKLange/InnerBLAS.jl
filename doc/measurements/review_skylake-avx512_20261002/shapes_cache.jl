# Single shapes of the mixed loop in cache, one call at a time, on one
# pinned core: `taskset -c 6 julia --project=bench shapes_cache.jl innerblas`.
backend = ARGS[1]; backend == "mkl" && (using MKL)
using InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS; BLAS.set_num_threads(1)
T = Float64
ws = Vector{UInt8}(undef, IB.gemv_workspace_size(T, 256, 256, IB.Vectorized{8,4}()))
print(rpad(backend, 10))
for (m, n) in ((200, 1), (200, 3), (200, 8), (37, 37), (128, 64), (256, 256), (9, 256), (256, 16))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m)
    b = backend == "innerblas" ? (@be IB.gemv!('N', 0.7, $A, $x, -1.3, $y, $ws) seconds=0.2) : (@be BLAS.gemv!('N', 0.7, $A, $x, -1.3, $y) seconds=0.2)
    @printf(" %dx%d %6.0f", m, n, minimum(b).time * 1e9)
end
println(" ns")
