# The rules of the factorizations, solves and inverses pass the arguments after
# the arrays, a workspace and an algorithm, to the primal call only
# (`rest` in ext/enzyme/cholesky.jl and lu.jl); their derivative code is that
# of the calls without them, which test/enzyme_tests.jl checks for both
# element types and every flag. One real case per rule checks that form.
@testitem "Enzyme rules: the factorization rules accept a workspace and Fast" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261110)
    ws() = zeros(UInt8, 1 << 14)
    potrf_fast(u, A) = (IB.potrf!(u, A, ws(), IB.Fast()); nothing)
    getrf_fast(A) = (IB.getrf!(A, zeros(Int, size(A, 1)), ws(), IB.Fast()); nothing)
    trtri_fast(u, d, A) = (IB.trtri!(u, d, A, ws(), IB.Fast()); nothing)
    potri_fast(u, A) = (IB.potri!(u, A, ws(), IB.Fast()); nothing)
    solve_fast(f, args...) = f(args..., ws(), IB.Fast())
    A, G = [4.0 1; 1 3], [1.0 3; 4 2]
    F, B = [2.0 0.2; 0.1 3], randn(rng, 2, 2)
    for (f, args) in (
        (potrf_fast, (('U', Const), (A, Duplicated))),
        (getrf_fast, ((G, Duplicated),)),
        (trtri_fast, (('L', Const), ('N', Const), (copy(F), Duplicated))),
        (potri_fast, (('U', Const), (copy(F), Duplicated))))
        test_forward(f, Const, args...; rng)
        test_reverse(f, Const, args...; rng)
    end
    for args in (((IB.potrs!, Const), ('L', Const), (F, Duplicated), (B, Duplicated)),
                 ((IB.getrs!, Const), ('T', Const), (F, Duplicated), ([2, 2], Const),
                  (B, Duplicated)))
        test_forward(solve_fast, Duplicated, args...; rng)
        test_reverse(solve_fast, Duplicated, args...; rng)
    end
end
