# A stored solve without a workspace runs by blocks in place from the orders
# and counts of TRSM_BLOCK_ORDERS. The blocks give the bits of the reference
# at the thresholds, at the edges of a block of TRSM_BLOCK_KC unknowns and
# for every flag.

@testitem "trsm!: solves by blocks in place give the reference bits" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(12)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        entry = getfield(IB.TRSM_BLOCK_ORDERS, Symbol(T))
        for (side, trans, bounds) in (('L', 'N', entry.left), ('R', 'N', entry.right),
                                      ('R', 'T', entry.right_t), ('R', 'C', entry.right_t))
            bounds === nothing && continue
            order, count = bounds
            for (k, r) in ((order, count), (order - 1, count), (order, count - 1),
                           (order + IB.TRSM_BLOCK_KC + 1, count + 3)),
                uplo in ('L', 'U'), diag in ('N', 'U')
                A = randn(rng, T, k, k) ./ T(2k) + I
                B = side == 'L' ? randn(rng, T, k, r) : randn(rng, T, r, k)
                ref = IB.trsm!(side, uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, T(0.5), A, copy(B),
                                          IB.default_algorithm(IB.trsm!, T)), ref)
            end
        end
    end
end
