# Tests of `dotc`, `dotu` and `dot` with the Reference and the default
# algorithm: accuracy in higher precision with the kernel's depth and
# underflow weight, comparison with LinearAlgebra.BLAS, large sizes,
# exceptional values, layouts, reproducibility, allocation and concurrent calls.

@testitem "dot: accuracy" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(30)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for n in [collect(sizes_upto(1, 1)); random_sizes(rng, 4, 4, 400)]
            x = test_randn(rng, T, n)
            y = test_randn(rng, T, n)
            S = abs_dot(x, y)
            # The reference algorithm and the default, each with its own depth.
            for f in (IB.dotc, IB.dotu, IB.dot),
                alg in (IB.Reference(), IB.default_algorithm(f, x, y))

                computed = f(x, y, alg)
                exact = f(to_reference(x), to_reference(y))
                D = IB.rounding_depth(f, alg, T, n)
                μ = IB.underflow_weight(f, alg, T, n)
                bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
                ratio = error_ratio(computed, exact, bound)
                @test record!(worst, (nameof(f), T, nameof(typeof(alg))), ratio) <= 1
                library = f === IB.dotu && T <: Complex ? BLAS.dotu(x, y) : dot(x, y)
                bound = library_bound(S, D, n, T)
                ratio = error_ratio(computed, to_reference(library), bound)
                @test record!(worst, (nameof(f), T, nameof(typeof(alg)), :BLAS), ratio) <= 1
            end
        end
    end
    report(worst, "dot")
end

@testitem "dot: large sizes" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(35)
    worst = WorstRatios()
    # Sizes that leave a scalar tail after many main-loop iterations, and for
    # the defaults with U > 1, the real types and ComplexF64, also remainder
    # vectors; the ComplexF32 default has U = 1 and no remainder vectors.
    for (T, n) in ((Float32, 200_035), (ComplexF32, 100_005), (Float64, 20_011),
                   (ComplexF64, 10_011))
        x = test_randn(rng, T, n)
        y = test_randn(rng, T, n)
        S = abs_dot(x, y)
        for f in (IB.dotc, IB.dotu)
            # The default algorithm, with its own depth.
            alg = IB.default_algorithm(f, x, y)
            W, U = typeof(alg).parameters
            @test n % W != 0
            U > 1 && @test n % (U * W) >= W
            D = IB.rounding_depth(f, alg, T, n)
            # The bound stays useful: D u <= 1/10.
            @test D * unit_roundoff(T) <= 1 / 10
            μ = IB.underflow_weight(f, alg, T, n)
            bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
            ratio = error_ratio(f(x, y), f(to_reference(x), to_reference(y)), bound)
            @test record!(worst, (nameof(f), T, n), ratio) <= 1
        end
    end
    report(worst, "dot, large sizes")
end

@testitem "dot: exceptional values" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(36)
    # The class of each component is compared with the reference kernel in
    # higher precision and with the plain sum of products, which forms the same
    # real products in another order.
    function plain(conjugate, x, y)
        xr = to_reference(x)
        yr = to_reference(y)
        init = zero(eltype(xr)) * zero(eltype(yr))
        return sum((conjugate ? conj(a) : a) * b for (a, b) in zip(xr, yr); init)
    end
    # Length 7 runs only the scalar tail of the defaults. Length 2UW + W + 3
    # puts the values exceptional_copies places at the first, middle and last
    # positions into a main-loop vector, a later main-loop vector and the
    # tail; the copies with a value at 2UW + 2 put it into a remainder vector,
    # and those are also run on every layout.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))).parameters
        for n in (7, 2U * W + W + 3)
            x0 = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
            p = 2U * W + 2
            extra(v) = n < p ? typeof(v)[] :
                       [setindex!(copy(v), T(e), p) for e in EXCEPTIONAL_VALUES]
            xs = [[x0]; exceptional_copies(x0); extra(x0)]
            ys = [[y0]; exceptional_copies(y0); extra(y0)]
            for x in xs, y in ys, (f, conjugate) in ((IB.dotc, true), (IB.dotu, false))
                computed = f(x, y)
                @test classes_match([computed], [f(to_reference(x), to_reference(y))])
                @test classes_match([computed], [plain(conjugate, x, y)])
            end
            for x in extra(x0), (_, xv) in vector_variants(x),
                (_, yv) in vector_variants(y0)
                @test classes_match([IB.dotc(xv, yv)], [IB.dotc(x, y0)])
            end
        end
    end
end

@testitem "dot: subnormal products" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(31)
    # The products, about s², lie in the subnormal range, where the underflow
    # term governs: 2^-140 for Float32 and 2^-1064 for Float64, above the
    # smallest subnormal numbers 2^-149 and 2^-1074.
    for (T, s) in ((Float32, 2.0f0^-70), (Float64, 2.0^-532), (ComplexF32, 2.0f0^-70),
                   (ComplexF64, 2.0^-532))
        for n in (1, 2, 7, 64)
            x = s .* test_randn(rng, T, n)
            y = s .* test_randn(rng, T, n)
            exact = IB.dotc(to_reference(x), to_reference(y))
            for alg in (IB.Reference(), IB.default_algorithm(IB.dotc, x, y))
                D = IB.rounding_depth(IB.dotc, alg, T, n)
                μ = IB.underflow_weight(IB.dotc, alg, T, n)
                bound = product_bound(abs_dot(x, y), D, complex_factor(T, 1, 0), μ, T)
                @test error_ratio(IB.dotc(x, y, alg), exact, bound) <= 1
            end
        end
    end
end

@testitem "dot: evaluation, layouts and mixed types" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(32)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x = test_randn(rng, T, 13)
        y = test_randn(rng, T, 13)
        # The documented evaluation, written out.
        s = zero(T)
        for i in 1:13
            s = fma_dot_written(s, conj(x[i]), y[i])
        end
        @test bits_equal(IB.dotc(x, y, IB.Reference()), s)
        # The kernels' fma_dot is the written-out operation; a different order
        # of the two products changes these bits.
        for i in 1:13
            @test bits_equal(IB.fma_dot(s, x[i], y[i]), fma_dot_written(s, x[i], y[i]))
        end
        @test bits_equal(IB.dot(x, y), IB.dotc(x, y))
        T <: Real && @test bits_equal(IB.dotu(x, y), IB.dotc(x, y))
        # Every pair of layouts preserves the bits of its explicit algorithm.
        for f in (IB.dotc, IB.dotu), alg in (IB.Reference(), IB.default_algorithm(f, x, y)),
            (_, xv) in vector_variants(x), (_, yv) in vector_variants(y)
            @test bits_equal(f(xv, yv, alg), f(x, y, alg))
        end
        @test bits_equal(IB.dotc(x, y), IB.dotc(x, y))
    end
    # Mixed element types accumulate in the promoted type; a real factor is not
    # treated as complex, so Inf in the other factor does not produce NaN.
    x = test_randn(rng, Float32, 5)
    y = test_randn(rng, ComplexF64, 5)
    for f in (IB.dotc, IB.dotu), (_, xv) in vector_variants(x), (_, yv) in vector_variants(y)
        @test bits_equal(f(xv, yv, IB.Reference()), f(x, y, IB.Reference()))
        @test bits_equal(f(xv, yv), f(x, y, IB.Reference()))
    end
    @test IB.dotc(x, y) isa ComplexF64
    @test IB.dotc(x, y) ≈ sum(Float64.(x) .* y)
    @test IB.dotc([2.0], [complex(Inf, 0.0)]) === complex(Inf, 0.0)
    @test IB.dotu([complex(Inf, 0.0)], [2.0]) === complex(Inf, 0.0)
    @test IB.dotc(big.([1.0, 2.0]), big.([3.0, 4.0])) == 11
    # Elements are promoted before conjugation and negation: in Int8,
    # -Int8(-128) is -128.
    @test IB.dotc([Complex{Int8}(0, -128)], [1.0]) === complex(0.0, 128.0)
    @test IB.dotu([Complex{Int8}(0, -128)], [complex(0.0, 1.0)]) === complex(128.0, 0.0)
    @test IB.dotc([Int8(-128)], [complex(0.0, 1.0)]) === complex(0.0, -128.0)
end

@testitem "dot: allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    # Widths, thresholds and row-block paths can differ for every BLAS type.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        W = typeof(view(zeros(T, 4), 1:2:3))
        for f in (IB.dotc, IB.dotu)
            @test isempty(allocations(f, V, V))
            @test isempty(allocations(f, W, V))
            @test isempty(allocations(f, V, V, IB.Reference))
        end
        @test isempty(allocations(IB.dot, V, V))
    end
    x = test_randn(StableRNG(33), ComplexF64, 500)
    y = test_randn(StableRNG(34), ComplexF64, 500)
    @test concurrent_results_match(_ -> IB.dotc(x, y), () -> nothing, (x, y))
    @test concurrent_results_match(_ -> IB.dotu(x, y), () -> nothing, (x, y))
end

@testitem "dot: depth and underflow weight" tags = [:other] begin
    const IB = InnerBLAS
    alg = IB.Reference()
    @test IB.rounding_depth(IB.dotc, alg, Float64, 10) == 10
    @test IB.rounding_depth(IB.dot, alg, ComplexF32, 10) == 20
    @test IB.rounding_depth(IB.dotu, alg, Float32, 0) == 0
    @test IB.underflow_weight(IB.dotc, alg, Float64, 10) == 10
    @test IB.underflow_weight(IB.dotc, alg, ComplexF64, 10) >= 20 * sqrt(big(2))
    @test_throws ArgumentError IB.rounding_depth(IB.dotc, alg, Float64, -1)
end

@testitem "dot: empty inputs still validate the algorithm" tags = [:other] begin
    const IB = InnerBLAS
    alg = IB.Vectorized{2,1}()
    for f in (IB.dot, IB.dotc, IB.dotu)
        @test_throws ArgumentError f(BigFloat[], BigFloat[], alg)
        @test_throws ArgumentError f(Float32[], Float64[], alg)
        @test f(Float32[], Float32[], alg) === 0.0f0
    end
end

@testitem "dot: real vectors of strides 2 and -2" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(37)
    # Real vectors of strides ±2 load only operand elements; their direction
    # is specialized from 2W elements on. The bits match dense copies.
    view_of(v, n, s) = s > 0 ? view(v, 1:s:(s * (n - 1) + 1)) :
                       view(v, (abs(s) * (n - 1) + 1):s:1)
    for T in (Float32, Float64)
        W0 = IB.default_width(T)
        for alg in (IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1)),
                    IB.Vectorized{4,3}(), IB.Vectorized{2,1}())
            W, U = typeof(alg).parameters
            for (sx, sy) in ((2, 2), (-2, 2), (2, -2), (-2, -2), (2, 3), (-2, -1)),
                n in [0:(3U * W + 2W); random_sizes(rng, 2, 100, 3000)]
                px = test_randn(rng, T, abs(sx) * max(n, 1))
                py = test_randn(rng, T, abs(sy) * max(n, 1))
                x = view_of(px, n, sx)
                y = view_of(py, n, sy)
                @test bits_equal(IB.dotc(x, y, alg), IB.dotc(collect(x), collect(y), alg))
            end
        end
    end
end
