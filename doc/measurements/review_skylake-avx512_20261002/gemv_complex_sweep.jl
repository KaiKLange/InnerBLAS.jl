using InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
T = ComplexF64
for (m, n) in ((64,64), (256,256), (1024,1024), (16384, 8))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); xt = rand(T, m); z = rand(T, n)
    α = T(0.7); β = T(-1.3)
    r(b) = minimum(b).time * 1e6
    print(@sprintf("%5d x %5d  openblas N %8.2f T %8.2f |", m, n, r(@be BLAS.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3), r(@be BLAS.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3)))
    for (W, U) in ((8,1), (8,2), (16,1), (16,2))
        alg = IB.Vectorized{W,U}()
        b1 = @be IB.gemv!('N', $α, $A, $x, $β, $y, $alg) seconds=0.3
        b2 = @be IB.gemv!('T', $α, $A, $xt, $β, $z, $alg) seconds=0.3
        print(@sprintf(" {%d,%d} N %8.2f T %8.2f", W, U, r(b1), r(b2)))
    end
    println(" µs")
end
