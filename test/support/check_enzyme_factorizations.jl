# The Enzyme rules of the factorizations, solves and inverses against finite
# differences for one element type, in both modes. The flags are values of one
# compiled rule: both triangles, both diagonals and every transposition run.
using Enzyme, EnzymeTestUtils
using LinearAlgebra, Random, StableRNGs
const IB = InnerBLAS
function check_enzyme_factorizations(::Type{T}) where {T}
    rng = StableRNG(5203)
    # Wrappers that discard the status, so that the checks see the arrays.
    potrf_w!(u, A) = (IB.potrf!(u, A); nothing)
    potri_w!(u, A) = (IB.potri!(u, A); nothing)
    trtri_w!(u, d, A) = (IB.trtri!(u, d, A); nothing)
    getrf_w!(A, p) = (IB.getrf!(A, p); nothing)
    for u in ('L', 'U')
        X = test_randn(rng, T, 3, 3)
        A = X * X' + T(3) * I
        test_reverse(potrf_w!, Const, (u, Const), (copy(A), Duplicated); rng)
        test_forward(potrf_w!, Const, (u, Const), (copy(A), Duplicated); rng)
        F = copy(A)
        IB.potrf!(u, F)
        B = test_randn(rng, T, 3, 2)
        test_reverse(IB.potrs!, Duplicated, (u, Const), (F, Duplicated), (B, Duplicated); rng)
        test_forward(IB.potrs!, Duplicated, (u, Const), (F, Duplicated), (B, Duplicated); rng)
        test_reverse(potri_w!, Const, (u, Const), (copy(F), Duplicated); rng)
        test_forward(potri_w!, Const, (u, Const), (copy(F), Duplicated); rng)
        R = test_randn(rng, T, 3, 3) / 2 + T(2) * I
        for d in ('N', 'U')
            test_reverse(trtri_w!, Const, (u, Const), (d, Const), (copy(R), Duplicated); rng)
            test_forward(trtri_w!, Const, (u, Const), (d, Const), (copy(R), Duplicated); rng)
        end
    end
    # Rectangular factorizations: the rows of L below the leading block and
    # the columns of U to its right.
    for (m, n) in ((4, 2), (2, 4))
        M = test_randn(rng, T, m, n)
        test_reverse(getrf_w!, Const, (copy(M), Duplicated), (zeros(Int, 2), Const); rng)
        test_forward(getrf_w!, Const, (copy(M), Duplicated), (zeros(Int, 2), Const); rng)
    end
    M = test_randn(rng, T, 3, 3) + T(2) * I
    test_reverse(getrf_w!, Const, (copy(M), Duplicated), (zeros(Int, 3), Const); rng)
    test_forward(getrf_w!, Const, (copy(M), Duplicated), (zeros(Int, 3), Const); rng)
    F, p = copy(M), zeros(Int, 3)
    IB.getrf!(F, p)
    B = test_randn(rng, T, 3, 2)
    for t in ('N', 'T', 'C')
        test_reverse(IB.getrs!, Duplicated, (t, Const), (F, Duplicated), (p, Const),
                     (B, Duplicated); rng)
        test_forward(IB.getrs!, Duplicated, (t, Const), (F, Duplicated), (p, Const),
                     (B, Duplicated); rng)
    end
    return nothing
end
