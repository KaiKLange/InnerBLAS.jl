# Tests of `trsm!` with one right-hand side: a `B` of one column on the left,
# and of one row on the right, which the unpacked driver solves with the
# kernel of `trsv!` for a column and for a real row of unit stride, gives the
# bits of the reference kernel for every triangle, flag, diagonal, scalar and
# order, with and without a workspace; a strided row and a complex row take
# the tiles with the same bits; allocation.

@testitem "trsm!: one right-hand side has the bits of the reference" setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3901)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.trsm!, T)
        scalars = T <: Complex ? (one(T), T(0.5), T(0.25 - 0.5im)) : (one(T), T(0.5))
        for k in [0:20; 33; 64; 131; 300], side in ('L', 'R'), uplo in ('U', 'L'),
            ta in ('N', 'T', 'C'), diag in ('N', 'U')

            A = test_randn(rng, T, k, k) ./ max(k, 1) + 2I
            # One column on the left; on the right one row, contiguous and
            # at a stride of 2.
            Bs = side == 'L' ? (test_randn(rng, T, k, 1),) :
                 (test_randn(rng, T, 1, k), view(test_randn(rng, T, 2, 2k), 1:1, 1:2:(2k)))
            for B in Bs, α in scalars
                expected = IB.trsm!(side, uplo, ta, diag, α, A, copy(B), IB.Reference())
                ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)...))
                @test bits_equal(collect(IB.trsm!(side, uplo, ta, diag, α, A, copy(B))), expected)
                @test bits_equal(collect(IB.trsm!(side, uplo, ta, diag, α, A, copy(B), ws)),
                                 expected)
                alg = side == 'L' ? d.left.unpacked : d.right.unpacked
                @test bits_equal(collect(IB.trsm!(side, uplo, ta, diag, α, A, copy(B), alg)),
                                 expected)
            end
        end
    end
end

@testitem "trsm!: one right-hand side does not allocate" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, real(T), M, M, Vector{UInt8}))
    end
end
