# Cycles per column of the 'N' form on matrices of 1 to 32 rows, at 3.7 GHz:
# `taskset -c 6 julia --project=bench narrow.jl innerblas`.
backend = ARGS[1]; backend == "mkl" && (using MKL)
using InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS; BLAS.set_num_threads(1)
T = Float64
print(rpad(backend, 10))
for (m, n) in ((1, 256), (4, 256), (8, 256), (9, 256), (16, 256), (8, 1024), (8, 4096), (9, 4096), (32, 4096))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m)
    b = backend == "innerblas" ? (@be IB.gemv!('N', 0.7, $A, $x, -1.3, $y) seconds=0.2) : (@be BLAS.gemv!('N', 0.7, $A, $x, -1.3, $y) seconds=0.2)
    t = minimum(b).time
    @printf(" %dx%d %5.2f", m, n, t * 3.7e9 / n)   # cycles per column at 3.7 GHz
end
println("  (cycles per column)")
