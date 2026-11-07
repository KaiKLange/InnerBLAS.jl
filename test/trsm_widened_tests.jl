# Tests of `trsm!` with `Widened{F}` over `Unpacked`, `Packed`, `BySize` and
# `Sided`: the
# bits of the widened reference, whose unknowns are rounded to the storage
# type of `B` before the later terms read them, for both sides, every
# triangle, flag and diagonal, scalars and orders across the blocks, real and
# complex storage; the workspace, the errors and allocation.

@testitem "trsm!: widened solves have the bits of the widened reference" tags = [:structured] setup = [
    TestUtils,
] begin
    using BFloat16s
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4501)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64)), side in ('L', 'R'), uplo in ('U', 'L'),
        ta in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T')), diag in ('N', 'U'),
        (k, other) in ((1, 3), (13, 9), (70, 33), (300, 20))

        S = promote_type(F, T)
        d = IB.default_algorithm(IB.trsm!, S)
        dp = side == 'L' ? d.left.packed : d.right.packed
        du = side == 'L' ? d.left.unpacked : d.right.unpacked
        A = test_randn(rng, T, k, k) ./ k + 2I
        # The other triangle, and a unit diagonal, are not read.
        for j in 1:k, i in 1:k
            (uplo == 'U' ? i > j : i < j) && (A[i, j] = T(NaN))
            i == j && diag == 'U' && (A[i, j] = T(NaN))
        end
        B = side == 'L' ? test_randn(rng, T, k, other) : test_randn(rng, T, other, k)
        for p in (dp, typeof(dp)(16, 6, 10), du, IB.Unpacked{8,1,2,1}()), α in (one(T), T(0.5))
            expected = IB.trsm!(side, uplo, ta, diag, α, A, copy(B),
                                IB.Widened{F}(IB.Reference()))
            alg = IB.Widened{F}(p)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)..., alg))
            @test !any(isnan, expected)
            @test bits_equal(IB.trsm!(side, uplo, ta, diag, α, A, copy(B), ws, alg), expected)
            # A strided B is copied in the compute type as well.
            Bs = copyto!(view(zeros(T, 2size(B, 1), size(B, 2)), 1:2:(2size(B, 1)), :), B)
            @test bits_equal(collect(IB.trsm!(side, uplo, ta, diag, α, A, Bs, ws, alg)), expected)
        end
        # The widened default: Sided of BySize, with and without a workspace.
        W = IB.Widened{F}(d)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)..., W))
        expected = IB.trsm!(side, uplo, ta, diag, T(2), A, copy(B), IB.Widened{F}(IB.Reference()))
        @test bits_equal(IB.trsm!(side, uplo, ta, diag, T(2), A, copy(B), ws, W), expected)
        @test bits_equal(IB.trsm!(side, uplo, ta, diag, T(2), A, copy(B), W), expected)
    end
end

@testitem "trsm!: widened solves check and do not allocate" tags = [:structured, :allocation] setup = [TestUtils] begin
    using BFloat16s
    using LinearAlgebra
    const IB = InnerBLAS
    d = IB.default_algorithm(IB.trsm!, Float32)
    WP, WS = IB.Widened{Float32}(d.left.packed), IB.Widened{Float32}(d)
    WU = IB.Widened{Float32}(d.left.unpacked)
    A, B = Float16.(Matrix(2.0I, 4, 4)), Float16.(ones(4, 3))
    Bc = copy(B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, A, Bc, WP)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, A, Bc, WU)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, A, Bc,
                                        zeros(UInt8, IB.trsm_workspace_size(Float16, 'L', 4, 3, WP) - 1),
                                        WP)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, A, Float32.(Bc), WS)
    @test Bc == B
    # The workspace holds the packed buffers and the copies of A and B.
    @test IB.trsm_workspace_size(Float16, 'L', 4, 3, WP) >=
          IB.trsm_workspace_size(Float32, 'L', 4, 3, d.left.packed) + 4 * 4 * 4 + 4 * 3 * 4
    @test IB.trsm_workspace_size(Float16, 'L', 4, 3, WU) == 63 + 64 + 4 * 3 * 4
    @test IB.storage_roundings(IB.trsm!, WP, 'L', 600, 3) == 1
    for T in (Float16, BFloat16, ComplexF16)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M, V, typeof(WP)))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M, V, typeof(WS)))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M, V, typeof(WU)))
    end
end
