# Tests of `axpy!`: the Reference algorithm and, in the accuracy and large-size
# items, the default algorithm.

@testitem "axpy!: accuracy" setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(40)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7), T(-2.5))
        for n in [collect(sizes_upto(1, 1)); random_sizes(rng, 3, 4, 300)], α in scalars
            x = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
            exact = IB.axpy!(to_reference(α), to_reference(x), to_reference(y0))
            S = abs(to_reference(α)) .* abs.(to_reference(x)) .+ abs.(to_reference(y0))
            library = BLAS.axpy!(T(α), x, copy(y0))
            # The reference algorithm and the default, each with its own depth.
            for alg in (IB.Reference(), IB.default_algorithm(IB.axpy!, x, y0))
                y = IB.axpy!(α, x, copy(y0), alg)
                D = IB.rounding_depth(IB.axpy!, alg, T, n)
                μ = IB.underflow_weight(IB.axpy!, alg, T, α, n)
                bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
                key = (T, typeof(α), nameof(typeof(alg)))
                @test record!(worst, key, error_ratio(y, exact, bound)) <= 1
                ratio = error_ratio(y, to_reference(library), library_bound(S, D, 1, T))
                @test record!(worst, (key..., :BLAS), ratio) <= 1
            end
        end
    end
    report(worst, "axpy!")
end

@testitem "axpy!: large sizes" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(44)
    alg = IB.Reference()
    worst = WorstRatios()
    for (T, α) in ((Float32, 0.7f0), (Float64, -1.9), (ComplexF32, ComplexF32(0.3, -1.1)),
                   (ComplexF64, 0.5))
        # A remainder vector and a tail after many main-loop iterations: n mod
        # U W is 27 for U W = 32 and 11 for U W = 16.
        n = 100_027
        x = test_randn(rng, T, n)
        y0 = test_randn(rng, T, n)
        W, U = typeof(IB.default_algorithm(IB.axpy!, x, y0)).parameters
        @test n % (U * W) >= W && n % W != 0
        y = IB.axpy!(α, x, copy(y0))
        exact = IB.axpy!(to_reference(α), to_reference(x), to_reference(y0))
        S = abs(to_reference(α)) .* abs.(to_reference(x)) .+ abs.(to_reference(y0))
        D = IB.rounding_depth(IB.axpy!, alg, T, n)
        μ = IB.underflow_weight(IB.axpy!, alg, T, α, n)
        bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
        @test record!(worst, (T, n), error_ratio(y, exact, bound)) <= 1
    end
    report(worst, "axpy!, large sizes")
end

@testitem "axpy!: exceptional values" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(45)
    # Compared with the reference kernel in higher precision and with the
    # plain expression α*x + y, which forms the same real products.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        x0 = test_randn(rng, T, 7)
        y0 = test_randn(rng, T, 7)
        xs = [[x0]; exceptional_copies(x0)]
        ys = [[y0]; exceptional_copies(y0)]
        for α in scalars, x in xs, y in ys
            computed = IB.axpy!(α, x, copy(y))
            αr = to_reference(α)
            xr = to_reference(x)
            yr = to_reference(y)
            @test classes_match(computed, IB.axpy!(αr, xr, copy(yr)))
            @test classes_match(computed, αr .* xr .+ yr)
        end
    end
end

@testitem "axpy!: evaluation and layouts" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(41)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for α in scalars
            x = test_randn(rng, T, 11)
            y0 = test_randn(rng, T, 11)
            y = IB.axpy!(α, x, copy(y0))
            @test bits_equal(y, IB.fma_axpy.(α, x, y0))
            if T <: Complex && α isa Complex
                αr, αi = reim(α)
                xr, xi = reim(x[3])
                yr, yi = reim(y0[3])
                @test bits_equal(y[3], complex(fma(αr, xr, fma(-αi, xi, yr)),
                                               fma(αr, xi, fma(αi, xr, yi))))
            end
            # Each output owns its storage; compare every pair of layouts
            # with a dense call of the same explicit algorithm.
            for alg in (IB.Reference(), IB.default_algorithm(IB.axpy!, x, y0)),
                (_, xv) in vector_variants(x), (_, yv) in vector_variants(y0)
                expected = IB.axpy!(α, x, copy(y0), alg)
                IB.axpy!(α, xv, yv, alg)
                @test bits_equal(collect(yv), expected)
            end
        end
    end
    x, y0 = test_randn(rng, Float32, 11), test_randn(rng, ComplexF64, 11)
    expected = IB.axpy!(0.75, x, copy(y0), IB.Reference())
    for (_, xv) in vector_variants(x), (_, yv) in vector_variants(y0)
        @test bits_equal(IB.axpy!(0.75, xv, yv, IB.Reference()), expected)
    end
    # Mixed element types: real data added to complex data.
    y = [1.0 + 2.0im, -1.0 + 0.5im]
    IB.axpy!(2.0, [1.0, Inf], y)
    @test bits_equal(y, [3.0 + 2.0im, complex(Inf, 0.5)])
end

@testitem "axpy!: allocation and concurrent calls" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        W = typeof(view(zeros(T, 4), 1:2:3))
        @test isempty(allocations(IB.axpy!, T, V, V))
        @test isempty(allocations(IB.axpy!, real(T), W, V))
        @test isempty(allocations(IB.axpy!, Float64, V, W))
        @test isempty(allocations(IB.axpy!, Int, V, V, IB.Reference))
    end
    x = randn(StableRNG(42), 300)
    y0 = randn(StableRNG(43), 300)
    call(out) = (copyto!(out, y0); IB.axpy!(0.25, x, out))
    @test concurrent_results_match(call, () -> zeros(300), (x, y0))
end

@testitem "axpy!: depth and underflow weight" begin
    const IB = InnerBLAS
    alg = IB.Reference()
    @test IB.rounding_depth(IB.axpy!, alg, Float64, 0) == 0
    @test IB.rounding_depth(IB.axpy!, alg, Float64, 5) == 1
    @test IB.rounding_depth(IB.axpy!, alg, ComplexF64, 5) == 2
    @test IB.underflow_weight(IB.axpy!, alg, Float32, 3.0, 5) == 1
    @test IB.underflow_weight(IB.axpy!, alg, ComplexF32, 3.0, 5) >= sqrt(big(2))
    @test IB.underflow_weight(IB.axpy!, alg, ComplexF32, 3.0im, 5) >= 2 * sqrt(big(2))
end

@testitem "elementwise bounds: empty operations and scalar validation" begin
    const IB = InnerBLAS
    for alg in (IB.Reference(), IB.Vectorized{4,2}()), T in (Float32, Float64, ComplexF32, ComplexF64)
        for f in (IB.axpy!, IB.scal!)
            @test IB.underflow_weight(f, alg, T, one(real(T)), 0) == 0
            @test IB.underflow_weight(f, alg, T, one(T), 0) == 0
            @test IB.underflow_weight(f, alg, T, one(T), 1) > 0
            @test_throws ArgumentError IB.underflow_weight(f, alg, T, one(T), -1)
        end
        @test IB.underflow_weight(IB.axpby!, alg, T, one(T), one(T), 0) == 0
        @test IB.underflow_weight(IB.axpby!, alg, T, one(T), one(T), 1) > 0
        @test_throws ArgumentError IB.underflow_weight(IB.axpby!, alg, T, one(T), one(T), -1)
        if T <: Real
            @test_throws ArgumentError IB.underflow_weight(IB.axpy!, alg, T, 1im, 0)
            @test_throws ArgumentError IB.underflow_weight(IB.scal!, alg, T, 1im, 0)
            @test_throws ArgumentError IB.underflow_weight(IB.axpby!, alg, T, 1im, 1, 0)
            @test_throws ArgumentError IB.underflow_weight(IB.axpby!, alg, T, 1, 1im, 0)
        end
    end
end
