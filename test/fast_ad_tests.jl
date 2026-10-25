@testitem "Enzyme rules: Fast level 1 differentiation" begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261026)
    x, y = [1.0, 2.0, 3.0], [4.0, 5.0, 6.0]
    @test ForwardDiff.gradient(v -> IB.dot(v, y, IB.Fast()), x) == y
    # A scalar with zero value still contributes its tangent to the update.
    tangent = ForwardDiff.derivative(0.0) do a
        out = zero(a) .+ y
        IB.axpy!(a, x, out, IB.Fast())
        sum(out)
    end
    @test tangent == sum(x)
    for f in (IB.dot, IB.dotu)
        test_forward(f, Duplicated, (x, Duplicated), (y, Duplicated),
                     (IB.Fast(), Const); rng)
        test_reverse(f, Active, (x, Duplicated), (y, Duplicated),
                     (IB.Fast(), Const); rng)
    end
    test_forward(IB.nrm2, Duplicated, (x, Duplicated), (IB.Fast(), Const); rng)
    test_reverse(IB.nrm2, Active, (x, Duplicated), (IB.Fast(), Const); rng)
    test_forward(IB.axpy_dot!, Duplicated, (0.7, Duplicated), (x, Duplicated),
                 (copy(y), Duplicated), (copy(x), Duplicated), (IB.Fast(), Const); rng)
    test_reverse(IB.axpy_dot!, Active, (0.7, Active), (x, Duplicated),
                 (copy(y), Duplicated), (copy(x), Duplicated), (IB.Fast(), Const); rng)
end
