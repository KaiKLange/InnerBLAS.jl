using InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
for T in (Float64, ComplexF64), n in (8, 16, 32, 64, 128, 256, 512)
    A = rand(T, n, n); x = rand(T, n); y = rand(T, n)
    ws = Vector{UInt8}(undef, IB.gemv_workspace_size(T, n, n, IB.default_algorithm(IB.gemv!, A, x, y)))
    b0 = @be IB.gemv!('N', 0.7, $A, $x, 0.0, $y) seconds=0.2
    b1 = @be IB.gemv!('N', 0.7, $A, $x, -1.3, $y, $ws) seconds=0.2
    b2 = @be IB.gemv!('N', 0.7, $A, $x, -1.3, $y) seconds=0.2
    @printf("%-10s n=%4d  β=0 %8.1f ns | β≠0 ws %8.1f ns | β≠0 no ws %8.1f ns\n", T, n, minimum(b0).time*1e9, minimum(b1).time*1e9, minimum(b2).time*1e9)
end
