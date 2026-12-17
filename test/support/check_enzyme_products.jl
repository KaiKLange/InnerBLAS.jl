using Enzyme, EnzymeTestUtils
using LinearAlgebra, Random, StableRNGs
const IB = InnerBLAS
function check_enzyme_products(; sweep=false)
    rng = StableRNG(5201)
    @test Base.get_extension(InnerBLAS, :InnerBLASEnzymeCoreExt) !== nothing
    # Keep both transpose pairs for each signature. Inactive operands add
    # specializations, so exercise them with the additional sweep algorithms.
    for T in (Float64, ComplexF64), (ta, tb) in (('N', 'N'), ('T', 'C'))
        m, n, k = 3, 2, 4
        A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
        B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
        C = test_randn(rng, T, m, n)
        α, β = T <: Complex ? T(0.7 - 0.2im) : T(0.7), T(-0.4)
        default = IB.default_algorithm(IB.gemm!, T)
        algorithms = sweep ? (default, IB.Reference(), IB.Vectorized{2,2}()) : (default,)
        for alg in algorithms, active in (alg === default ? (!sweep,) : (true, false))
            Tα, TA, TB, Tβ = active ? (Active, Duplicated, Duplicated, Active) :
                                       (Const, Duplicated, Const, Const)
            test_reverse(IB.gemm!, Duplicated, (ta, Const), (tb, Const), (α, Tα), (A, TA),
                         (B, TB), (β, Tβ), (C, Duplicated), (alg, Const); rng)
        end
        Tα, TA, Tβ = sweep ? (Const, Const, Const) : (Duplicated, Duplicated, Duplicated)
        test_forward(IB.gemm!, Duplicated, (ta, Const), (tb, Const), (α, Tα), (A, TA),
                     (B, Duplicated), (β, Tβ), (C, Duplicated); rng)
        sweep && continue
        # A real α with complex arrays has a real cotangent.
        T <: Complex && test_reverse(IB.gemm!, Duplicated, (ta, Const), (tb, Const),
                                     (0.5, Active), (A, Duplicated), (B, Const), (β, Const),
                                     (C, Duplicated); rng)
    end
    # One array as A and B: the contributions of both roles add in its shadow.
    gram!(α, A, β, C) = IB.gemm!('N', 'C', α, A, A, β, C)
    for T in (sweep ? (ComplexF64,) : (Float64,))
        A, C = test_randn(rng, T, 3, 4), test_randn(rng, T, 3, 3)
        α, β = T <: Complex ? T(0.7 - 0.2im) : T(0.7), T(-0.4)
        test_reverse(gram!, Duplicated, (α, Active), (A, Duplicated), (β, Active),
                     (copy(C), Duplicated); rng)
        test_forward(gram!, Duplicated, (α, Duplicated), (A, Duplicated), (β, Duplicated),
                     (copy(C), Duplicated); rng)
    end
    for T in (Float64, ComplexF64), side in ('L', 'R'), (uplo, ta, diag) in (('U', 'N', 'N'),
                                                                          ('L', 'T', 'U'),
                                                                          ('U', 'C', 'N'))
        m, n = 3, 2
        q = side == 'L' ? m : n
        A = test_randn(rng, T, q, q) + T(3)I
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.8 + 0.3im) : T(0.8)
        Tα, TA = sweep ? (Const, Const) : (Active, Duplicated)
        test_reverse(IB.trsm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                     (diag, Const), (α, Tα), (A, TA), (B, Duplicated); rng)
        sweep && continue
        test_forward(IB.trsm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                     (diag, Const), (α, Duplicated), (A, Duplicated), (B, Duplicated); rng)
    end
end
