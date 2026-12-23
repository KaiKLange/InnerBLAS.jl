# Tests of `sumsq` and `SumOfSquares`: the norm of the sums gives the bits of
# `nrm2` for every algorithm, size, layout and magnitude, with the depth of
# `nrm2`; the norm of combined parts is within the bound of the combined
# depth, also when the combinations move accumulators; the combination is
# commutative and does not overflow; the errors and allocation.

@testitem "sumsq: the norm of the sums gives the bits of nrm2" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3601)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16)
        R = real(T)
        algs = Any[IB.Reference(), IB.default_algorithm(IB.nrm2, T)]
        IB.is_blas_type(T) &&
            append!(algs, [IB.Vectorized{4,1}(), IB.Vectorized{8,3}(), IB.Nrm2Sequential{8,2}()])
        T <: Real && R !== Float64 && push!(algs, IB.Widened{Float64}(IB.Reference()))
        for n in [0:33; 64; 100; 257], scale in (R(1), floatmin(R), floatmax(R) / 4, eps(R))
            x = test_randn(rng, T, n) .* scale
            # A small, a large and a subnormal component among the others.
            n >= 3 && (x[1] = sqrt(floatmax(R)); x[2] = floatmin(R) / 8; x[3] = 3 * floatmin(R))
            for alg in algs, xv in (x, view(repeat(x, 2), 1:2:(2n)))
                s = IB.sumsq(xv, alg)
                @test s isa IB.SumOfSquares{typeof(IB.nrm2(xv, alg))}
                @test bits_equal(IB.nrm2(s), IB.nrm2(xv, alg))
                @test s.depth == IB.rounding_depth(IB.nrm2, alg, T, n)
            end
        end
    end
    for T in (Float16, ComplexF16), inner in (IB.Reference(), IB.Fast())
        alg = IB.Widened{Float32}(inner)
        x = ones(T, 32)
        s = IB.sumsq(x, alg)
        @test s.depth == IB.rounding_depth(IB.nrm2, alg, T, length(x))
        @test s.depth == IB.sumsq(promote_type(Float32, T).(x), IB.Reference()).depth
    end
    # Serial accumulation loses the small squares one by one.
    x = [1.0; fill(2.0^-27, 15)]
    alg = IB.Widened{Float64}(IB.Fast())
    @test IB.sumsq(x, alg) === IB.sumsq(x, IB.Fast())
    @test bits_equal(IB.nrm2(IB.sumsq(x, alg)), IB.nrm2(x, alg))
    # Infinite and NaN components, and norms beyond floatmax.
    for x in ([Inf, 1.0], [1.0, -Inf], [NaN, Inf], [1.0, NaN], [floatmax(), floatmax()],
              [-0.0], [floatmax(), 0.0])
        for alg in (IB.Reference(), IB.Vectorized{4,2}())
            @test bits_equal(IB.nrm2(IB.sumsq(x, alg)), IB.nrm2(x, alg); nan_bits=false)
        end
    end
    @test IB.sumsq(Float32[]) === IB.SumOfSquares{Float32}(0, 0, 0, 0)
    @test IB.default_algorithm(IB.sumsq, zeros(ComplexF32, 2)) ===
          IB.default_algorithm(IB.nrm2, zeros(ComplexF32, 2)) ===
          IB.default_algorithm(IB.sumsq, ComplexF32)
end

@testitem "sumsq: the norm of combined parts" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(3602)
    worst = WorstRatios()
    fold(x, parts, alg) = foldl(IB.sumsq, (IB.sumsq(view(x, r), alg) for r in parts))
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 17, 300, 4099),
        c in (1, 2, 3, 8)

        R = real(T)
        for scale in (R(1), floatmin(R), floatmax(R) / (4 * n)), alg in (IB.Reference(),
                                                                         IB.default_algorithm(IB.nrm2, T))
            x = test_randn(rng, T, n) .* scale
            parts = collect(Iterators.partition(1:n, cld(n, c)))
            s = fold(x, parts, alg)
            depths = [IB.rounding_depth(IB.nrm2, alg, T, length(r)) for r in parts]
            @test s.depth <= maximum(depths) + 3 * (length(parts) - 1)
            exact = IB.nrm2(to_reference(x))
            ratio = error_ratio(IB.nrm2(s), exact, product_bound(exact, s.depth, 1, 1, T))
            @test record!(worst, (T, nameof(typeof(alg))), ratio) <= 1
            # One part gives the bits of nrm2.
            c == 1 && @test bits_equal(IB.nrm2(s), IB.nrm2(x, alg))
        end
    end
    report(worst, "sumsq")
    # Float16 parts whose medium sums exceed 2^13 move to the large
    # accumulator when combined; the norm, above the largest medium sum,
    # stays within the bound.
    h = Float16.(fill(60, 40))
    s = foldl(IB.sumsq, (IB.sumsq(view(h, r)) for r in Iterators.partition(1:40, 3)))
    @test s.big > 0
    exact = sqrt(40 * 60.0^2)
    @test abs(Float64(IB.nrm2(s)) - exact) <= Float64(gamma_bound(s.depth, Float16)) * exact
    # Sums at the largest values that a kernel leaves do not overflow.
    m = ldexp(1.0, 1023)
    a = IB.SumOfSquares{Float64}(m, m, 0.0, 10)
    @test isfinite(IB.sumsq(a, a).medium) && isfinite(IB.sumsq(a, a).big)
    @test IB.sumsq(a, a).depth == 13
end

@testitem "sumsq: commutative combination, errors and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3603)
    for T in (Float64, ComplexF32)
        a = IB.sumsq(test_randn(rng, T, 37) .* floatmin(real(T)))
        b = IB.sumsq(test_randn(rng, T, 12) .* 4)
        @test IB.sumsq(a, b) === IB.sumsq(b, a)
        x = test_randn(rng, T, 40)
        call(out) = (out[1] = IB.nrm2(IB.sumsq(IB.sumsq(view(x, 1:15)), IB.sumsq(view(x, 16:40))));
                     out)
        @test concurrent_results_match(call, () -> zeros(real(T), 1), (x,))
        @test isempty(allocations(IB.sumsq, Vector{T}))
        @test isempty(allocations(IB.sumsq, typeof(view(x, 1:2:40))))
        @test isempty(allocations(IB.sumsq, Vector{T}, typeof(IB.default_algorithm(IB.nrm2, T))))
        @test isempty(allocations(IB.sumsq, typeof(a), typeof(a)))
        @test isempty(allocations(IB.nrm2, typeof(a)))
    end
    @test_throws ArgumentError IB.sumsq(Vector{Real}([1.0]))
    @test_throws ArgumentError IB.sumsq(Float16[1], IB.Vectorized{4,2}())
    @test_throws ArgumentError IB.sumsq([1.0], IB.Widened{Float64}(IB.Vectorized{4,2}()))
    @test_throws ArgumentError IB.sumsq(["a"])
    @test_throws MethodError IB.sumsq(IB.sumsq([1.0]), IB.sumsq([1.0f0]))
end

@testitem "sumsq: the depth of a peeled schedule counts the head" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        default = IB.default_algorithm(IB.nrm2, T)
        W, U = typeof(default).parameters
        peeled = IB.Peeled{W,U}()
        n = cld(IB.PEEL_NRM2_BYTES, sizeof(T)) + 3W
        buffer = ones(T, n + 64)
        # Unit-stride views at every offset of the buffer within a cache line.
        heads = 0
        for offset in 0:(64 ÷ sizeof(T) - 1)
            x = view(buffer, (offset + 1):(offset + n))
            h = IB.peel_count(T, pointer(x))
            s = IB.sumsq(x, peeled)
            plain = IB.rounding_depth(IB.nrm2, default, T, n)
            @test s.depth == plain + (0 < h < W ? 2 : 0)
            @test s.depth <= IB.rounding_depth(IB.nrm2, IB.Fast(), T, n)
            @test IB.sumsq(x, IB.Fast()).depth <= IB.rounding_depth(IB.nrm2, IB.Fast(), T, n)
            @test IB.nrm2(s) === IB.nrm2(x, peeled)
            heads += 0 < h < W
        end
        @test heads > 0
        # Below the size of peeling the schedule and its depth are the default's.
        short = view(buffer, 2:(W + 2))
        @test IB.sumsq(short, peeled).depth == IB.rounding_depth(IB.nrm2, default, T, W + 1)
    end
end
