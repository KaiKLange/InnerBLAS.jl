# Tests of the rank-k products with `Widened{F}` over `Packed` and `BySize`:
# each element of the triangle has the bits of the widened `gemm!` with the
# same algorithm, which the tests of `gemm!` compare with the widened
# reference on the blocks; `herk!` makes the diagonal real; `BySize` gives
# the same bits with and without a workspace; the errors and allocation.

@testitem "syrk!, herk!, gemmt!: widened packed products have the bits of widened gemm!" tags = [:products] setup = [
    TestUtils,
] begin
    using BFloat16s
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4301)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64)), (n, k) in ((1, 1), (5, 7), (17, 40), (33, 300)),
        uplo in ('U', 'L')

        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        for p in (d.packed, typeof(d.packed)(16, 24, 12)), (α, β) in ((T(0.5), T(-0.25)),
                                                                     (one(T), zero(T)))
            alg = IB.Widened{F}(p)
            ws = zeros(UInt8, max(IB.gemmt_workspace_size(T, n, k, alg),
                                  IB.gemm_workspace_size(T, n, n, k, alg)))
            C0 = iszero(β) ? fill(T(NaN), n, n) : test_randn(rng, T, n, n)
            for trans in ('N', 'T')
                A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                B = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                ta, tb = trans, trans == 'N' ? 'T' : 'N'
                expected = IB.gemm!(ta, tb, α, A, A, β, copy(C0), ws, alg)
                @test bits_equal(triangle(IB.syrk!(uplo, trans, α, A, β, copy(C0), ws, alg), uplo),
                                 triangle(expected, uplo))
                # syr2k!: the two products, the second with β = 1 on the
                # stored first.
                expected = IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg)
                expected = IB.gemm!(ta, tb, α, B, A, one(real(T)), expected, ws, alg)
                @test bits_equal(triangle(IB.syr2k!(uplo, trans, α, A, B, β, copy(C0), ws, alg),
                                          uplo), triangle(expected, uplo))
            end
            for ta in ('N', 'T'), tb in ('N', 'T')
                A = ta == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
                expected = IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg)
                @test bits_equal(triangle(IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), ws, alg),
                                          uplo), triangle(expected, uplo))
            end
            if T <: Complex
                for trans in ('N', 'C')
                    A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                    expected = IB.gemm!(trans, trans == 'N' ? 'C' : 'N', real(α), A, A, real(β),
                                        copy(C0), ws, alg)
                    for i in 1:n
                        expected[i, i] = complex(real(expected[i, i]), 0)
                    end
                    got = IB.herk!(uplo, trans, real(α), A, real(β), copy(C0), ws, alg)
                    @test bits_equal(triangle(got, uplo), triangle(expected, uplo))
                end
            end
        end
        # The unpacked tiles of one block: the widened reference itself.
        for trans in ('N', 'T')
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            W = IB.Widened{F}(d.unpacked)
            R = IB.Widened{F}(IB.Reference())
            @test bits_equal(triangle(IB.syrk!(uplo, trans, T(0.5), A, T(2), copy(C0), W), uplo),
                             triangle(IB.syrk!(uplo, trans, T(0.5), A, T(2), copy(C0), R), uplo))
            B = trans == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            tb = trans == 'N' ? 'N' : 'T'
            @test bits_equal(triangle(IB.gemmt!(uplo, trans, tb, T(0.5), A, B, T(2), copy(C0),
                                                W), uplo),
                             triangle(IB.gemmt!(uplo, trans, tb, T(0.5), A, B, T(2), copy(C0),
                                                R), uplo))
        end
        # BySize: the same bits with and without a workspace.
        A = test_randn(rng, T, n, k)
        C0 = test_randn(rng, T, n, n)
        alg = IB.Widened{F}(d)
        ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
        @test bits_equal(triangle(IB.syrk!(uplo, 'N', T(0.5), A, T(2), copy(C0), ws, alg), uplo),
                         triangle(IB.syrk!(uplo, 'N', T(0.5), A, T(2), copy(C0), alg), uplo))
    end
end

@testitem "syrk!, herk!, gemmt!: widened packed products check and do not allocate" tags = [:products, :allocation] setup = [
    TestUtils,
] begin
    using BFloat16s
    const IB = InnerBLAS
    d = IB.default_algorithm(IB.gemm!, Float32)
    WP, WB = IB.Widened{Float32}(d.packed), IB.Widened{Float32}(d)
    A, C = Float16.(ones(4, 5)), Float16.(ones(4, 4))
    Cc = copy(C)
    @test_throws ArgumentError IB.syrk!('U', 'N', 1, A, 0, Cc, WP)
    # Two storage types; an operand of the compute type is accepted.
    @test_throws ArgumentError IB.gemmt!('U', 'N', 'T', 1, A, BFloat16.(A), 0, Cc, WB)
    @test Cc == C
    for T in (Float16, BFloat16, ComplexF16)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, M, V, typeof(WP)))
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, T, M, M, T, M, typeof(WB)))
    end
    @test isempty(allocations(IB.herk!, Char, Char, Float16, Matrix{ComplexF16}, Float16,
                              Matrix{ComplexF16}, Vector{UInt8}, typeof(WB)))
end
