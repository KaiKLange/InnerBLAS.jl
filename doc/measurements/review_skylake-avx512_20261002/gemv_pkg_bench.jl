using InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
for T in (Float64, ComplexF64), (m, n) in ((16,16), (64,64), (256,256), (1024,1024), (4096,4096), (16384, 8), (8, 16384))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); xt = rand(T, m); z = rand(T, n)
    α = T(0.7); β = T(-1.3)
    r(b) = minimum(b).time * 1e9
    b1 = @be IB.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3
    b2 = @be BLAS.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3
    b3 = @be IB.gemv!('N', $α, $A, $x, $(zero(T)), $y) seconds=0.3
    b4 = @be BLAS.gemv!('N', $α, $A, $x, $(zero(T)), $y) seconds=0.3
    b5 = @be IB.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3
    b6 = @be BLAS.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3
    @printf("%-10s %5d x %5d  N: ib %10.1f ob %10.1f | N β=0: ib %10.1f ob %10.1f | T: ib %10.1f ob %10.1f ns\n", T, m, n, r(b1), r(b2), r(b3), r(b4), r(b5), r(b6))
end
