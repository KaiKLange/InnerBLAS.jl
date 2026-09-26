# Tests of `dotc`, `dotu` and `dot` with the Reference algorithm: accuracy in
# higher precision with the kernel's depth and underflow weight, comparison
# with LinearAlgebra.BLAS, layouts, reproducibility, allocation and concurrent
# calls.

@testitem "dot: accuracy" setup = [TestUtils] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(30)
    alg = IB.Reference()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for n in [collect(sizes_upto(1, 1)); random_sizes(rng, 4, 4, 400)]
            x = randn(rng, T, n)
            y = randn(rng, T, n)
            S = abs_dot(x, y)
            for f in (IB.dotc, IB.dotu, IB.dot)
                computed = f(x, y, alg)
                exact = f(to_reference(x), to_reference(y))
                D = IB.rounding_depth(f, alg, T, n)
                μ = IB.underflow_weight(f, alg, T, n)
                bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
                @test error_ratio(computed, exact, bound) <= 1
                library = f === IB.dotu && T <: Complex ? BLAS.dotu(x, y) : dot(x, y)
                @test error_ratio(computed, to_reference(library),
                                  library_bound(S, D, n, T)) <= 1
            end
        end
    end
end

@testitem "dot: subnormal products" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(31)
    alg = IB.Reference()
    # The products lie in the subnormal range, where the underflow term governs.
    for (T, s) in ((Float32, 2.0f0^-70), (Float64, 2.0^-540), (ComplexF32, 2.0f0^-70),
                   (ComplexF64, 2.0^-540))
        for n in (1, 2, 7, 64)
            x = s .* randn(rng, T, n)
            y = s .* randn(rng, T, n)
            exact = IB.dotc(to_reference(x), to_reference(y))
            D = IB.rounding_depth(IB.dotc, alg, T, n)
            μ = IB.underflow_weight(IB.dotc, alg, T, n)
            bound = product_bound(abs_dot(x, y), D, complex_factor(T, 1, 0), μ, T)
            @test error_ratio(IB.dotc(x, y), exact, bound) <= 1
        end
    end
end

@testitem "dot: evaluation, layouts and mixed types" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(32)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x = randn(rng, T, 13)
        y = randn(rng, T, 13)
        # The documented evaluation, written out.
        s = zero(T)
        for i in 1:13
            s = IB.fma_dot(s, conj(x[i]), y[i])
        end
        @test bits_equal(IB.dotc(x, y), s)
        @test bits_equal(IB.dot(x, y), IB.dotc(x, y))
        T <: Real && @test bits_equal(IB.dotu(x, y), IB.dotc(x, y))
        # Every layout gives the same bits, as does a repeated call.
        for ((_, xv), (_, yv)) in zip(vector_variants(x), reverse(vector_variants(y)))
            @test bits_equal(IB.dotc(xv, yv), IB.dotc(x, y))
            @test bits_equal(IB.dotu(xv, yv), IB.dotu(x, y))
        end
        @test bits_equal(IB.dotc(x, y), IB.dotc(x, y))
    end
    # Mixed element types accumulate in the promoted type; a real factor is not
    # treated as complex, so Inf in the other factor does not produce NaN.
    x = randn(rng, Float32, 5)
    y = randn(rng, ComplexF64, 5)
    @test IB.dotc(x, y) isa ComplexF64
    @test IB.dotc(x, y) ≈ sum(Float64.(x) .* y)
    @test IB.dotc([2.0], [complex(Inf, 0.0)]) === complex(Inf, 0.0)
    @test IB.dotu([complex(Inf, 0.0)], [2.0]) === complex(Inf, 0.0)
    @test IB.dotc(big.([1.0, 2.0]), big.([3.0, 4.0])) == 11
end

@testitem "dot: allocation and concurrent calls" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        W = typeof(view(zeros(T, 4), 1:2:3))
        for f in (IB.dotc, IB.dotu, IB.dot)
            @test isempty(allocations(f, V, V))
            @test isempty(allocations(f, W, V))
            @test isempty(allocations(f, V, V, IB.Reference))
        end
    end
    x = randn(Xoshiro(33), ComplexF64, 500)
    y = randn(Xoshiro(34), ComplexF64, 500)
    @test concurrent_results_match(_ -> IB.dotc(x, y), () -> nothing, (x, y))
end

@testitem "dot: depth and underflow weight" begin
    const IB = InnerBLAS
    alg = IB.Reference()
    @test IB.rounding_depth(IB.dotc, alg, Float64, 10) == 10
    @test IB.rounding_depth(IB.dot, alg, ComplexF32, 10) == 20
    @test IB.rounding_depth(IB.dotu, alg, Float32, 0) == 0
    @test IB.underflow_weight(IB.dotc, alg, Float64, 10) == 10
    @test IB.underflow_weight(IB.dotc, alg, ComplexF64, 10) >= 20 * sqrt(big(2))
    @test_throws ArgumentError IB.rounding_depth(IB.dotc, alg, Float64, -1)
end
