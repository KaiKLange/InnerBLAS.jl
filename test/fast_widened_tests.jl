@testitem "Widened Fast dot: selection, accuracy and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, BFloat16s
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    for T in (Float16, BFloat16, Float32, Float64, ComplexF16, ComplexF32, ComplexF64),
        F in (Float32, Float64), n in ((0:193)..., 257), f in (IB.dot, IB.dotc, IB.dotu)
        alg = IB.Widened{F}(IB.Fast())
        S = promote_type(F, T)
        x, y = T.(randn(rng, n)), T.(randn(rng, n))
        T <: Complex && (x .+= T(im) .* T.(randn(rng, n)))
        inner = T === BFloat16 && F === Float64 ? IB.Reference() : IB.default_algorithm(f, S)
        concrete = IB.Widened{F}(inner)
        for (a, b) in ((x, y), (view(x, 1:2:n), view(y, 1:2:n)))
            got = f(a, b, alg)
            @test got isa S
            @test isequal(got, f(a, b, concrete))
            @test IB.rounding_depth(f, alg, T, length(a)) >=
                  IB.rounding_depth(f, concrete, S, length(a))
            @test IB.underflow_weight(f, alg, T, length(a)) >=
                  IB.underflow_weight(f, concrete, S, length(a))
        end
        @test IB.storage_roundings(f, alg, n) == 0
    end
    for f in (IB.dot, IB.dotc, IB.dotu)
        alg = IB.Widened{Float64}(IB.Fast())
        x, y = Float16[1, 2, 3], Float32[4, 5, 6]
        @test f(x, y, alg) === f(x, y, IB.Widened{Float64}(IB.Reference()))
        @test f(Int[1, 2], Int[3, 4], alg) === 11.0
        @test_throws DimensionMismatch f(x, y[1:2], alg)
        @test_throws ArgumentError f(["x"], ["y"], alg)
        @test_throws ArgumentError f(Real[1], Real[2], alg)
        @test isnan(f(Float16[NaN], Float16[1], alg))
        for T in (Float16, ComplexF16, Float32, Float64)
            @test isempty(allocations(f, Vector{T}, Vector{T}, typeof(alg)))
        end
    end
end

@testitem "Enzyme rules: widened Fast dot precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, ForwardDiff, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261026)
    for f in (IB.dot, IB.dotc, IB.dotu),
        alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        x, y = Float32[1, 1, 1], Float32[1e8, 1, -1e8]
        # The middle term survives in Float64 and is lost in Float32.
        @test only(autodiff(Forward, f, Duplicated(x, ones(Float32, 3)),
                            Const(y), Const(alg))) == 1.0
        dx, dy = zeros(Float32, 3), zeros(Float32, 3)
        autodiff(Reverse, f, Active, Duplicated(x, dx), Duplicated(y, dy), Const(alg))
        @test dx == y
        @test dy == x
        # Finite differences use well-scaled operands; cancellation is checked
        # analytically above instead of relaxing their tolerance.
        a, b = [1.0, 2.0, 3.0], [4.0, 5.0, 6.0]
        test_forward(f, Duplicated, (a, Duplicated), (b, Duplicated), (alg, Const); rng)
        test_reverse(f, Active, (a, Duplicated), (b, Duplicated), (alg, Const); rng)
        @test ForwardDiff.gradient(v -> f(v, Float64.(y), alg), Float64.(x)) == Float64.(y)
    end
end
