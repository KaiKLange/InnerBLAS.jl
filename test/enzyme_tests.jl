# Tests of the Enzyme rules of the EnzymeCore extension: the forward and
# reverse rules of gemm! and trsm! against finite differences
# (EnzymeTestUtils), with active scalars, the saved inputs of the reverse
# pass and the algorithm of the call.

@testitem "gemm!, trsm!: Enzyme rules agree with finite differences" setup = [TestUtils] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5201)
    @test Base.get_extension(InnerBLAS, :InnerBLASEnzymeCoreExt) !== nothing
    for T in (Float64, ComplexF64), (ta, tb) in (('N', 'N'), ('T', 'C'))
        m, n, k = 3, 2, 4
        A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
        B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
        C = test_randn(rng, T, m, n)
        α, β = T <: Complex ? T(0.7 - 0.2im) : T(0.7), T(-0.4)
        for alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T)),
            (Tα, TA, TB, Tβ) in ((Active, Duplicated, Duplicated, Active),
                                 (Const, Duplicated, Const, Const))

            test_reverse(IB.gemm!, Duplicated, (ta, Const), (tb, Const), (α, Tα), (A, TA),
                         (B, TB), (β, Tβ), (C, Duplicated), (alg, Const); rng)
        end
        for (Tα, TA, TB, Tβ) in ((Duplicated, Duplicated, Duplicated, Duplicated),
                                 (Const, Const, Duplicated, Const))
            test_forward(IB.gemm!, Duplicated, (ta, Const), (tb, Const), (α, Tα), (A, TA),
                         (B, TB), (β, Tβ), (C, Duplicated); rng)
        end
        # A real α with complex arrays has a real cotangent.
        T <: Complex && test_reverse(IB.gemm!, Duplicated, (ta, Const), (tb, Const),
                                     (0.5, Active), (A, Duplicated), (B, Const), (β, Const),
                                     (C, Duplicated); rng)
    end
    for T in (Float64, ComplexF64), side in ('L', 'R'), (uplo, ta, diag) in (('U', 'N', 'N'),
                                                                          ('L', 'T', 'U'),
                                                                          ('U', 'C', 'N'))
        m, n = 3, 2
        q = side == 'L' ? m : n
        A = test_randn(rng, T, q, q) + T(3)I
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.8 + 0.3im) : T(0.8)
        for (Tα, TA) in ((Active, Duplicated), (Const, Const))
            test_reverse(IB.trsm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                         (diag, Const), (α, Tα), (A, TA), (B, Duplicated); rng)
        end
        test_forward(IB.trsm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                     (diag, Const), (α, Duplicated), (A, Duplicated), (B, Duplicated); rng)
    end
end

@testitem "symm!, hemm!, syrk!, herk!, trmm!: Enzyme rules agree with finite differences" setup = [
    TestUtils,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5202)
    for T in (Float64, ComplexF64)
        α, β = T <: Complex ? (T(0.7 - 0.2im), T(0.3 + 0.1im)) : (T(0.7), T(0.3))
        for f in (IB.symm!, IB.hemm!), (side, uplo) in (('L', 'U'), ('R', 'L'))
            m, n = 3, 2
            q = side == 'L' ? m : n
            A, B, C = test_randn(rng, T, q, q), test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            test_reverse(f, Duplicated, (side, Const), (uplo, Const), (α, Active),
                         (A, Duplicated), (B, Duplicated), (β, Active), (C, Duplicated); rng)
            test_forward(f, Duplicated, (side, Const), (uplo, Const), (α, Duplicated),
                         (A, Duplicated), (B, Duplicated), (β, Duplicated), (C, Duplicated); rng)
        end
        for f in (IB.syrk!, IB.herk!), uplo in ('U', 'L')
            herm = f === IB.herk! && T <: Complex
            trans = uplo == 'U' ? 'N' : (T <: Real ? 'T' : herm ? 'C' : 'T')
            A = trans == 'N' ? test_randn(rng, T, 3, 2) : test_randn(rng, T, 2, 3)
            C = test_randn(rng, T, 3, 3)
            a, b = herm || T <: Real ? (0.7, -0.4) : (α, β)
            test_reverse(f, Duplicated, (uplo, Const), (trans, Const), (a, Active),
                         (A, Duplicated), (b, Active), (C, Duplicated); rng)
            test_forward(f, Duplicated, (uplo, Const), (trans, Const), (a, Duplicated),
                         (A, Duplicated), (b, Duplicated), (C, Duplicated); rng)
        end
        for (side, uplo, ta, diag) in (('L', 'U', 'N', 'N'), ('R', 'L', 'T', 'U'),
                                       ('L', 'L', 'C', 'N'))
            m, n = 3, 2
            q = side == 'L' ? m : n
            A, B = test_randn(rng, T, q, q), test_randn(rng, T, m, n)
            for (Tα, TA) in ((Active, Duplicated), (Const, Const))
                test_reverse(IB.trmm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                             (diag, Const), (α, Tα), (A, TA), (B, Duplicated); rng)
            end
            test_forward(IB.trmm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                         (diag, Const), (α, Duplicated), (A, Duplicated), (B, Duplicated); rng)
        end
    end
end
