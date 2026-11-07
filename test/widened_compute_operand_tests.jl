# Tests of the widened tiled `gemm!`, `symm!` and `hemm!` with arrays of the
# compute type beside arrays of one storage type, as the pullbacks pass their
# intermediates: the bits of the widened reference on the blocks of `kc`
# steps, of widened `gemm!` on the dense matrix for the structured products,
# and the rejection of two storage types.

@testitem "gemm!: widened tiled products take operands of the compute type" tags = [:products] setup = [
    TestUtils, WidenedGemm,
] begin
    using BFloat16s
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4801)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32),
                   (Float32, Float64), (ComplexF32, Float64))
        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        small = typeof(d.packed)(16, 24, 12)
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for (m, n, k) in ((1, 1, 1), (5, 3, 7), (17, 13, 40), (33, 20, 300)), fa in flags,
            fb in flags, wide in (:A, :B, :C)

            A = test_randn(rng, wide === :A ? S : T, fa == 'N' ? m : k, fa == 'N' ? k : m)
            B = test_randn(rng, wide === :B ? S : T, fb == 'N' ? k : n, fb == 'N' ? n : k)
            C0 = test_randn(rng, wide === :C ? S : T, m, n)
            α, β = T(0.5), T(-0.25)
            for inner in (d, small, d.unpacked)
                alg = IB.Widened{F}(inner)
                kc = inner isa IB.BySize ? inner.packed.kc :
                     inner isa IB.Packed ? inner.kc : k
                expected = blocks_reference(fa, fb, α, A, B, β, C0, kc, F)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                @test bits_equal(IB.gemm!(fa, fb, α, A, B, β, copy(C0), ws, alg), expected)
                inner isa IB.Packed ||
                    @test bits_equal(IB.gemm!(fa, fb, α, A, B, β, copy(C0), alg), expected)
            end
        end
        # Two storage types remain unsupported.
        T === Float32 && @test_throws ArgumentError IB.gemm!('N', 'N', 1, ones(Float16, 2, 2),
                                                             ones(Float32, 2, 2), 0,
                                                             ones(Float64, 2, 2),
                                                             IB.Widened{F}(d))
    end
end

@testitem "symm!, hemm!: widened tiled products take operands of the compute type" tags = [:structured] setup = [
    TestUtils,
] begin
    using BFloat16s
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4802)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32),
                   (Float32, Float64), (ComplexF32, Float64)), (m, n) in ((1, 1), (5, 7), (40, 33)),
        side in ('L', 'R'), uplo in ('U', 'L'), f in (IB.symm!, IB.hemm!), wide in (:A, :B, :C)

        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        k = side == 'L' ? m : n
        A = test_randn(rng, wide === :A ? S : T, k, k)
        B = test_randn(rng, wide === :B ? S : T, m, n)
        C0 = test_randn(rng, wide === :C ? S : T, m, n)
        herm = f === IB.hemm! && eltype(A) <: Complex
        D = [(uplo == 'U' ? i <= j : i >= j) ? A[i, j] : (herm ? conj(A[j, i]) : A[j, i])
             for i in 1:k, j in 1:k]
        herm && for i in 1:k
            D[i, i] = real(D[i, i])
        end
        for inner in (d, d.packed, typeof(d.packed)(16, 24, 12), d.unpacked)
            alg = IB.Widened{F}(inner)
            ws = zeros(UInt8, max(IB.symm_workspace_size(T, side, m, n, alg),
                                  IB.gemm_workspace_size(T, m, n, k, alg)))
            expected = side == 'L' ?
                       IB.gemm!('N', 'N', T(0.5), D, B, T(2), copy(C0), ws, alg) :
                       IB.gemm!('N', 'N', T(0.5), B, D, T(2), copy(C0), ws, alg)
            @test bits_equal(f(side, uplo, T(0.5), A, B, T(2), copy(C0), ws, alg), expected)
        end
    end
end

@testitem "rank-k products: widened tiled products take operands of the compute type" tags = [:other] setup = [
    TestUtils,
] begin
    using BFloat16s
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4803)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32),
                   (Float32, Float64), (ComplexF32, Float64)), (n, k) in ((1, 1), (5, 7), (33, 300)),
        uplo in ('U', 'L'), wide in (:A, :C)

        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        for inner in (d, d.packed, typeof(d.packed)(16, 24, 12))
            alg = IB.Widened{F}(inner)
            ws = zeros(UInt8, max(IB.gemmt_workspace_size(T, n, k, alg),
                                  IB.gemm_workspace_size(T, n, n, k, alg)))
            C0 = test_randn(rng, wide === :C ? S : T, n, n)
            TA = wide === :A ? S : T
            for trans in ('N', 'T')
                A = trans == 'N' ? test_randn(rng, TA, n, k) : test_randn(rng, TA, k, n)
                B = trans == 'N' ? test_randn(rng, TA, n, k) : test_randn(rng, TA, k, n)
                ta, tb = trans, trans == 'N' ? 'T' : 'N'
                expected = IB.gemm!(ta, tb, T(0.5), A, A, T(-0.25), copy(C0), ws, alg)
                @test bits_equal(triangle(IB.syrk!(uplo, trans, T(0.5), A, T(-0.25), copy(C0),
                                                   ws, alg), uplo), triangle(expected, uplo))
                expected = IB.gemm!(ta, tb, T(0.5), A, B, T(-0.25), copy(C0), ws, alg)
                @test bits_equal(triangle(IB.gemmt!(uplo, ta, tb, T(0.5), A, B, T(-0.25),
                                                    copy(C0), ws, alg), uplo),
                                 triangle(expected, uplo))
            end
            if T <: Complex
                A = test_randn(rng, TA, n, k)
                expected = IB.gemm!('N', 'C', 0.5, A, A, -0.25, copy(C0), ws, alg)
                for i in 1:n
                    expected[i, i] = complex(real(expected[i, i]), 0)
                end
                got = IB.herk!(uplo, 'N', 0.5, A, -0.25, copy(C0), ws, alg)
                @test bits_equal(triangle(got, uplo), triangle(expected, uplo))
            end
        end
    end
end
