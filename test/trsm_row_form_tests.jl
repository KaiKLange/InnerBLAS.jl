# A stored right solve with op(A) transposed and few rows of B runs the left
# tiles on the rows of B from the orders of TRSM_ROW_ORDERS. Both forms give
# the bits of the reference.

@testitem "trsm!: right solves of few rows with op(A) transposed give the reference bits" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(11)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        orders = getfield(IB.TRSM_ROW_ORDERS, Symbol(T))
        for m in 2:(length(orders) + 2), n in orders[min(m - 1, end)] .+ (-1, 0, 1),
            uplo in ('L', 'U'), trans in ('T', 'C'), diag in ('N', 'U')
            A = randn(rng, T, n, n) ./ T(2n) + I
            B = randn(rng, T, m, n)
            ref = IB.trsm!('R', uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!('R', uplo, trans, diag, T(0.5), A, copy(B)), ref)
        end
    end
end
