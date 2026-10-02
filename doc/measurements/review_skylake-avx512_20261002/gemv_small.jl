include(joinpath(@__DIR__, "gemv_proto.jl"))
using .GemvProto, .GemvProto2, InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
T = Float64
# Reference bits of the column-group variant with β = 0.
for (m, n) in ((5, 7), (64, 64), (100, 37), (257, 129))
    A = rand(T, m, n); x = rand(T, n); y1 = rand(T, m); y2 = copy(y1)
    IB.gemv!('N', T(0.7), A, x, T(0), y1, IB.Reference())
    GemvProto2.gemvN_cols_beta0!(Val(8), Val(4), T(0.7), A, x, y2)
    y1 == y2 || println("cols mismatch m=$m n=$n")
end
println("checked")
for (m, n) in ((16,16), (16,64), (64,16), (8,16), (32,32), (16, 1), (64, 1), (1, 64), (4, 4), (2, 2))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); α = T(0.7); β = T(-1.3)
    b1 = @be GemvProto.gemvN!($(Val(8)), $(Val(8)), $α, $A, $x, $β, $y) seconds=0.2
    b2 = @be BLAS.gemv!('N', $α, $A, $x, $β, $y) seconds=0.2
    b3 = @be IB.gemv!('N', $α, $A, $x, $β, $y) seconds=0.2
    xt = rand(T, m); z = rand(T, n)
    b4 = @be GemvProto.gemvT!($(Val(8)), $(Val(2)), $(Val(4)), $α, $A, $xt, $β, $z) seconds=0.2
    b5 = @be BLAS.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.2
    b6 = @be IB.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.2
    @printf("%4d x %4d  N: proto %6.1f ns (allocs %d) openblas %6.1f ref %6.1f | T: proto %6.1f openblas %6.1f ref %6.1f\n", m, n,
        minimum(b1).time*1e9, minimum(b1).allocs, minimum(b2).time*1e9, minimum(b3).time*1e9, minimum(b4).time*1e9, minimum(b5).time*1e9, minimum(b6).time*1e9)
end
for (m, n) in ((1024, 1024), (4096, 4096), (8192, 8192))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); α = T(0.7)
    bytes = (m*n + n + 2m) * sizeof(T)
    b1 = @be GemvProto.gemvN!($(Val(8)), $(Val(8)), $α, $A, $x, $(T(0)), $y) seconds=0.5
    b2 = @be GemvProto2.gemvN_cols_beta0!($(Val(8)), $(Val(4)), $α, $A, $x, $y) seconds=0.5
    b3 = @be GemvProto2.gemvN_cols_beta0!($(Val(8)), $(Val(8)), $α, $A, $x, $y) seconds=0.5
    b4 = @be BLAS.gemv!('N', $α, $A, $x, $(T(0)), $y) seconds=0.5
    @printf("%5d x %5d β=0: panel R8 %.2f GB/s | cols C4 %.2f GB/s | cols C8 %.2f GB/s | openblas %.2f GB/s\n", m, n,
        bytes/minimum(b1).time/1e9, bytes/minimum(b2).time/1e9, bytes/minimum(b3).time/1e9, bytes/minimum(b4).time/1e9)
end
