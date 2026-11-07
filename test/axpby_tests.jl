# Tests of `axpby!` with the Reference algorithm and the default algorithm,
# which gives the same bits.

@testsetup module AxpbyScalars
# The scalar pairs: real and complex α and β for complex types.
scalar_pairs(::Type{T}) where {T<:Real} = ((T(0.7), T(-2.5)), (T(-1.25), T(0.3)))
function scalar_pairs(::Type{T}) where {T<:Complex}
    R = real(T)
    return ((R(0.7), R(-2.5)), (T(0.3 - 1.1im), R(0.5)), (R(1.5), T(-0.2 + 0.9im)),
            (T(0.3 - 1.1im), T(-0.2 + 0.9im)))
end
export scalar_pairs
end

@testitem "axpby!: accuracy" tags = [:other] setup = [TestUtils, AxpbyScalars] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(80)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for n in [collect(0:20); random_sizes(rng, 3, 21, 300)], (α, β) in scalar_pairs(T)
            x = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
            αr, βr = to_reference(α), to_reference(β)
            exact = IB.axpby!(αr, to_reference(x), βr, to_reference(y0))
            S = abs(αr) .* abs.(to_reference(x)) .+ abs(βr) .* abs.(to_reference(y0))
            K = complex_factor(T, α, β)
            for alg in (IB.Reference(), IB.default_algorithm(IB.axpby!, x, y0))
                y = IB.axpby!(α, x, β, copy(y0), alg)
                D = IB.rounding_depth(IB.axpby!, alg, T, n)
                μ = IB.underflow_weight(IB.axpby!, alg, T, α, β, n)
                bound = product_bound(S, D, K, μ, T)
                @test record!(worst, (T, typeof(α), typeof(β)),
                              error_ratio(y, exact, bound)) <= 1
            end
            library = BLAS.axpby!(T(α), x, T(β), copy(y0))
            y = IB.axpby!(α, x, β, copy(y0))
            D = IB.rounding_depth(IB.axpby!, IB.Reference(), T, n)
            ratio = error_ratio(y, to_reference(library), library_bound(S, D, 1, T))
            @test record!(worst, (T, typeof(α), typeof(β), :BLAS), ratio) <= 1
        end
    end
    report(worst, "axpby!")
end

@testitem "axpby!: evaluation and layouts" tags = [:other] setup = [TestUtils, AxpbyScalars] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(81)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (α, β) in scalar_pairs(T)
        x = test_randn(rng, T, 37)
        y0 = test_randn(rng, T, 37)
        y = IB.axpby!(α, x, β, copy(y0), IB.Reference())
        @test bits_equal(y, fma_axpy_written.(α, x, scale_written.(β, y0)))
        # β == 0 gives the scaled copy of scal!.
        @test bits_equal(IB.axpby!(α, x, zero(β), nan_filled(T, 37), IB.Reference()),
                         IB.scal!(α, copy(x), IB.Reference()))
        for alg in (IB.Reference(), IB.default_algorithm(IB.axpby!, x, y0)),
            βv in (β, zero(β))
            # With β == 0 the output is NaN-filled: it must not be read.
            y_in = iszero(βv) ? nan_filled(T, 37) : y0
            expected = IB.axpby!(α, x, βv, copy(y_in), IB.Reference())
            for ((_, xv), (_, yv)) in zip(vector_variants(x),
                                          reverse(vector_variants(y_in)))
                IB.axpby!(α, xv, βv, yv, alg)
                @test bits_equal(collect(yv), expected)
            end
        end
    end
    # Mixed element types: real data added to complex data.
    y = [1.0 + 2.0im, -1.0 + 0.5im]
    IB.axpby!(2.0, [1.0, Inf], 0.5, y)
    @test bits_equal(y, [2.5 + 1.0im, complex(Inf, 0.25)])
end

@testitem "axpby!: quick paths and exceptional values" tags = [:other] setup = [TestUtils,
                                                                AxpbyScalars] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(82)
    for T in (Float32, ComplexF64), alg in (IB.Reference(), IB.Vectorized{4,2}())
        y0 = T[1, -2, 3]
        # α == 0: x is not read, and y = β*y.
        y = copy(y0)
        IB.axpby!(zero(T), nan_filled(T, 3), T(2), y, alg)
        @test bits_equal(y, T[2, -4, 6])
        y = T[-0.0, NaN, 2]
        IB.axpby!(zero(T), nan_filled(T, 3), one(T), y, alg)
        @test bits_equal(y, T[-0.0, NaN, 2])
        y = nan_filled(T, 3)
        IB.axpby!(zero(T), nan_filled(T, 3), zero(T), y, alg)
        @test bits_equal(y, zeros(T, 3))
        # β == 0 overwrites NaN without reading it.
        y = nan_filled(T, 3)
        IB.axpby!(T(2), y0, zero(T), y, alg)
        @test bits_equal(y, 2 .* y0)
        @test IB.axpby!(one(T), T[], one(T), T[], alg) == T[]
        # Inf and NaN entries propagate as in the reference kernel in higher
        # precision and as in the plain expression.
        x0 = test_randn(rng, T, 7)
        yb = test_randn(rng, T, 7)
        for x in [[x0]; exceptional_copies(x0)], y in [[yb]; exceptional_copies(yb)],
            (α, β) in scalar_pairs(T)
            computed = IB.axpby!(α, x, β, copy(y), alg)
            αr, βr = to_reference(α), to_reference(β)
            @test classes_match(computed,
                                IB.axpby!(αr, to_reference(x), βr, to_reference(y)))
            @test classes_match(computed, αr .* to_reference(x) .+ βr .* to_reference(y))
        end
    end
end

@testitem "axpby!: errors, allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    x = ones(4)
    @test_throws DimensionMismatch IB.axpby!(1.0, x, 1.0, ones(3))
    @test_throws ArgumentError IB.axpby!(1.0im, x, 1.0, ones(4))
    @test_throws ArgumentError IB.axpby!(1.0, x, 1.0im, ones(4))
    @test_throws ArgumentError IB.axpby!(1.0, complex.(x), 1.0, ones(4))
    v = view(ones(4), Base.IdentityUnitRange(2:3))
    @test_throws ArgumentError IB.axpby!(1.0, v, 1.0, v)
    @test_throws ArgumentError IB.axpby!(1.0, Float32.(x), 2.0, ones(4),
                                         IB.Vectorized{2,1}())
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        @test isempty(allocations(IB.axpby!, T, V, T, V))
        @test isempty(allocations(IB.axpby!, real(T), S, T, V))
        @test isempty(allocations(IB.axpby!, T, V, real(T), S))
        @test isempty(allocations(IB.axpby!, Int, V, Int, V, IB.Reference))
    end
    x = test_randn(StableRNG(83), Float64, 300)
    y0 = test_randn(StableRNG(84), Float64, 300)
    call(out) = (copyto!(out, y0); IB.axpby!(0.25, x, -1.5, out))
    @test concurrent_results_match(call, () -> zeros(300), (x, y0))
    alg = IB.Vectorized{8,2}()
    @test IB.rounding_depth(IB.axpby!, alg, Float64, 0) == 0
    @test IB.rounding_depth(IB.axpby!, alg, Float64, 3) == 2
    @test IB.rounding_depth(IB.axpby!, alg, ComplexF64, 3) == 4
    @test IB.underflow_weight(IB.axpby!, alg, Float32, 3.0, 2.0, 5) == 2
    @test IB.underflow_weight(IB.axpby!, alg, ComplexF32, 3.0, 2.0, 5) >= 2 * sqrt(big(2))
    @test IB.underflow_weight(IB.axpby!, alg, ComplexF32, 3.0im, 2.0, 5) >= 3 * sqrt(big(2))
    @test IB.underflow_weight(IB.axpby!, alg, ComplexF32, 3.0im, 2.0im, 5) >=
          4 * sqrt(big(2))
end
