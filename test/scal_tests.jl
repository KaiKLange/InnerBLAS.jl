# Tests of `scal!` with the Reference algorithm and the default algorithm,
# which gives the same bits.

@testitem "scal!: accuracy" setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(70)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7), T(-2.5))
        for n in [collect(0:20); random_sizes(rng, 3, 21, 300)], α in scalars
            x0 = test_randn(rng, T, n)
            exact = IB.scal!(to_reference(α), to_reference(x0))
            S = abs(to_reference(α)) .* abs.(to_reference(x0))
            for alg in (IB.Reference(), IB.default_algorithm(IB.scal!, x0))
                x = IB.scal!(α, copy(x0), alg)
                D = IB.rounding_depth(IB.scal!, alg, T, n)
                μ = IB.underflow_weight(IB.scal!, alg, T, α, n)
                bound = product_bound(S, D, complex_factor(T, α, 0), μ, T)
                @test record!(worst, (T, typeof(α)), error_ratio(x, exact, bound)) <= 1
            end
            library = BLAS.scal!(n, T(α), copy(x0), 1)
            x = IB.scal!(α, copy(x0))
            D = IB.rounding_depth(IB.scal!, IB.Reference(), T, n)
            ratio = error_ratio(x, to_reference(library), library_bound(S, D, 1, T))
            @test record!(worst, (T, typeof(α), :BLAS), ratio) <= 1
        end
    end
    report(worst, "scal!")
end

@testitem "scal!: evaluation and layouts" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(71)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for α in scalars, n in (1, 11, 40)
            x0 = test_randn(rng, T, n)
            x = IB.scal!(α, copy(x0), IB.Reference())
            @test bits_equal(x, IB.scale.(α, x0))
            if α isa Complex
                αr, αi = reim(α)
                xr, xi = reim(x0[1])
                @test bits_equal(x[1], complex(fma(-αi, xi, αr * xr), fma(αi, xr, αr * xi)))
            end
            for alg in (IB.Reference(), IB.default_algorithm(IB.scal!, x0)),
                (_, xv) in vector_variants(x0)
                IB.scal!(α, xv, alg)
                @test bits_equal(collect(xv), x)
            end
        end
    end
    # Generic element types take the reference kernel.
    @test IB.scal!(2, big.([1.5, -3])) == big.([3, -6])
    @test IB.scal!(1 // 2, [1 // 3, 2]) == [1 // 6, 1]
end

@testitem "scal!: quick paths and exceptional values" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(72)
    for T in (Float32, ComplexF64), alg in (IB.Reference(), IB.Vectorized{4,2}())
        # α == 0 writes zeros without reading x, so NaN and Inf do not propagate.
        x = nan_filled(T, 13)
        x[3] = T(Inf)
        @test IB.scal!(0, x, alg) === x
        @test bits_equal(x, zeros(T, 13))
        @test bits_equal(IB.scal!(zero(T), T[-1, NaN], alg), zeros(T, 2))
        # α == 1 leaves x unwritten, bit for bit.
        x = T[-0.0, NaN, 2]
        @test bits_equal(IB.scal!(one(T), x, alg), T[-0.0, NaN, 2])
        @test IB.scal!(T(3), T[], alg) == T[]
        # Inf and NaN entries propagate as in the reference kernel in higher
        # precision and as in the plain product.
        x0 = test_randn(rng, T, 9)
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for x in exceptional_copies(x0), α in scalars
            computed = IB.scal!(α, copy(x), alg)
            @test classes_match(computed, IB.scal!(to_reference(α), to_reference(x)))
            @test classes_match(computed, to_reference(α) .* to_reference(x))
        end
    end
    # The quick paths test the converted α.
    x = Float32[NaN, 1]
    @test bits_equal(IB.scal!(big"1e-400", x), Float32[0, 0])
    x = Float32[NaN, 1]
    @test bits_equal(IB.scal!(1 + 1e-10, x), Float32[NaN, 1])
end

@testitem "scal!: errors, allocation and concurrent calls" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    @test_throws ArgumentError IB.scal!(1.0im, zeros(2))
    @test_throws ArgumentError IB.scal!(2.0, view(zeros(4), Base.IdentityUnitRange(2:3)))
    @test_throws ArgumentError IB.scal!(2.0, big.(ones(2)), IB.Vectorized{2,1}())
    @test_throws InexactError IB.scal!(0.5, [1, 2])
    x = zeros(2)
    IB.scal!(2.0 + 0im, x)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        @test isempty(allocations(IB.scal!, T, V))
        @test isempty(allocations(IB.scal!, real(T), S))
        @test isempty(allocations(IB.scal!, Int, V, IB.Reference))
    end
    x0 = randn(StableRNG(73), 300)
    call(out) = (copyto!(out, x0); IB.scal!(0.25, out))
    @test concurrent_results_match(call, () -> zeros(300), (x0,))
    alg = IB.Vectorized{8,2}()
    @test IB.rounding_depth(IB.scal!, alg, Float64, 0) == 0
    @test IB.rounding_depth(IB.scal!, alg, Float64, 5) == 1
    @test IB.rounding_depth(IB.scal!, alg, ComplexF64, 5) == 2
    @test IB.underflow_weight(IB.scal!, alg, Float32, 3.0, 5) == 1
    @test IB.underflow_weight(IB.scal!, alg, ComplexF32, 3.0, 5) >= sqrt(big(2))
    @test IB.underflow_weight(IB.scal!, alg, ComplexF32, 3.0im, 5) >= 2 * sqrt(big(2))
end
