# The rules with several directions in one call (`BatchDuplicated`)
# against finite differences. One item per part bounds the compilation of
# an item.
using Enzyme, EnzymeTestUtils
using LinearAlgebra, Random, StableRNGs
const IB = InnerBLAS
function check_enzyme_batch_products()
    rng = StableRNG(5213)
    B = BatchDuplicated
    # A width above one calls the kernel once: forward, the rule of each
    # direction after the first reads the restored inputs of the call and
    # takes the outputs and the result of the first direction; reverse, one
    # augmented primal and its tape serve the reverse rule of each direction.
    T = ComplexF64
    α, β = T(0.6 - 0.3im), T(0.2 + 0.4im)
    A, Bm, C = test_randn(rng, T, 3, 2), test_randn(rng, T, 2, 4), test_randn(rng, T, 3, 4)
    test_reverse(IB.gemm!, B, ('N', Const), ('N', Const), (α, Active), (A, B), (Bm, B),
                 (β, Active), (copy(C), B); rng)
    test_forward(IB.gemm!, B, ('N', Const), ('N', Const), (α, B), (A, B), (Bm, B), (β, B),
                 (copy(C), B); rng)
    test_reverse(IB.gemm!, B, (α, Active), (transpose(Bm), B), (adjoint(A), B), (β, Active),
                 (test_randn(rng, T, 4, 3), B); rng)
    x, y = test_randn(rng, T, 4), test_randn(rng, T, 4)
    test_reverse(IB.dotc, Active, (x, B), (y, B); rng)
    test_forward(IB.geqrf!, B, (test_randn(rng, T, 4, 3), B), (zeros(T, 3), B); rng)
    test_reverse(IB.hecong!, B, ('L', Const), ('N', Const), ('U', Const), (0.6, Active),
                 (test_randn(rng, T, 3, 3), B), (test_randn(rng, T, 2, 3), B), (0.2, Active),
                 (test_randn(rng, T, 2, 2), B), (zeros(UInt8, 1 << 16), Const); rng)
    # A call without a rule, here on a packed operand, raises an explicit
    # error rather than letting Enzyme differentiate the vectorized code.
    Bs = test_randn(rng, Float64, 256, 8)
    PB = IB.pack_b('N', Bs, zeros(UInt8, IB.packed_b_size(Float64, 256, 8)))
    ws = zeros(UInt8, IB.gemm_workspace_size(PB, 4))
    f(A, C) = (IB.gemm!('N', 1.0, A, PB, 0.0, C, ws); sum(C))
    @test_throws ArgumentError autodiff(Reverse, f, Active,
                                        Duplicated(test_randn(rng, Float64, 4, 256),
                                                   zeros(4, 256)),
                                        Duplicated(zeros(4, 8), zeros(4, 8)))
    return nothing
end
function check_enzyme_batch_rules(::Type{T}) where {T}
    rng = StableRNG(5214)
    B = BatchDuplicated
    # Rules whose tangents read the outputs of the call, factorizations with a
    # status, scalar results, batches and products on a triangle.
    A3 = test_randn(rng, T, 3, 3) + T(3)I
    H3 = A3 * A3' + I
    X2 = test_randn(rng, T, 3, 2)
    a = T <: Complex ? T(0.7 - 0.2im) : T(0.7)
    for side in ('L', 'R')
        M = side == 'L' ? test_randn(rng, T, 3, 2) : test_randn(rng, T, 2, 3)
        test_forward(IB.trsm!, B, (side, Const), ('U', Const), ('N', Const), ('N', Const),
                     (a, B), (A3, B), (copy(M), B); rng)
        test_reverse(IB.trsm!, B, (side, Const), ('L', Const), ('C', Const), ('N', Const),
                     (a, Active), (A3, B), (copy(M), B); rng)
        test_forward(IB.trmm!, B, (side, Const), ('L', Const), ('T', Const), ('U', Const),
                     (a, B), (A3, B), (copy(M), B); rng)
    end
    test_forward(IB.potrf!, B, ('L', Const), (copy(H3), B); rng)
    test_reverse(IB.potrf!, B, ('U', Const), (copy(H3), B); rng)
    test_forward(IB.getrf!, B, (copy(A3), B), (zeros(Int, 3), Const); rng)
    test_reverse(IB.potrs!, B, ('L', Const), (Matrix(cholesky(Hermitian(H3)).L), B),
                 (copy(X2), B); rng)
    x3, y3 = test_randn(rng, T, 3), test_randn(rng, T, 3)
    test_forward(IB.dotu, B, (x3, B), (y3, B); rng)
    test_forward(IB.nrm2, B, (x3, B); rng)
    test_reverse(IB.nrm2, Active, (x3, B); rng)
    test_forward(IB.axpy!, B, (a, B), (x3, B), (copy(y3), B); rng)
    test_reverse(IB.scal!, B, (a, Active), (copy(x3), B); rng)
    test_forward(IB.gemv!, B, ('C', Const), (a, B), (A3, B), (x3, B), (T(0.3), B),
                 (copy(y3), B); rng)
    test_reverse(IB.ger!, B, (a, Active), (x3, B), (y3, B), (copy(A3), B); rng)
    test_forward(IB.trsv!, B, ('U', Const), ('C', Const), ('N', Const), (A3, B),
                 (copy(x3), B); rng)
    test_reverse(IB.gemv_batch!, B, ('N', Const), (a, Active), (A3, B), (X2, B),
                 (T(0.3), Active), (test_randn(rng, T, 3, 2), B); rng)
    test_forward(IB.syr2k!, B, ('U', Const), ('N', Const), (a, B), (X2, B),
                 (test_randn(rng, T, 3, 2), B), (T(0.4), B), (copy(H3), B); rng)
    test_reverse(IB.symm!, B, ('L', Const), ('U', Const), (a, Active), (A3, B), (X2, B),
                 (T(0.4), Active), (test_randn(rng, T, 3, 2), B); rng)
    test_forward(IB.sygst!, B, (1, Const), ('L', Const), (copy(H3), B),
                 (Matrix(cholesky(Hermitian(H3 + 2I)).L), B),
                 (zeros(UInt8, 1 << 16), Const); rng)
    return nothing
end
