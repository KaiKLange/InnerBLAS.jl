# Tests of `nrm2` with the Reference algorithm. The bound is relative to the
# exact norm `r`, `|r̂ - r| <= γ(D) r + (1 + γ(D))/2 μ η`, with the depth and
# weight of the kernel.

@testitem "nrm2: accuracy" setup = [TestUtils] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(50)
    alg = IB.Reference()
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for n in [collect(sizes_upto(1, 1)); random_sizes(rng, 4, 4, 400)]
            x = randn(rng, T, n)
            r = IB.nrm2(x, alg)
            @test r isa real(T)
            exact = IB.nrm2(to_reference(x))
            R = real(reference_type(T))
            @test exact ≈ sqrt(sum(abs2, to_reference(x); init=zero(R)))
            D = IB.rounding_depth(IB.nrm2, alg, T, n)
            μ = IB.underflow_weight(IB.nrm2, alg, T, n)
            ratio = error_ratio(r, exact, product_bound(exact, D, 1, μ, T))
            @test record!(worst, T, ratio) <= 1
            # OpenBLAS computes a scaled sum of squares whose order is unknown.
            # The library depth D' = 4m + 2, four roundings per real component
            # and then the square root and the scaling, is the assumption that
            # the plan (section 3.1) and the harness adapter in
            # bench/backends.jl state for it.
            m = T <: Complex ? 2n : n
            library = BLAS.nrm2(x)
            bound = (gamma_bound(D, T) + gamma_bound(4m + 2, T)) * exact
            ratio = error_ratio(r, to_reference(library), bound)
            @test record!(worst, (T, :BLAS), ratio) <= 1
        end
    end
    report(worst, "nrm2")
end

@testitem "nrm2: large sizes" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(52)
    alg = IB.Reference()
    worst = WorstRatios()
    for (T, n) in ((Float32, 1_000_000), (ComplexF32, 500_000), (Float64, 100_000),
                   (ComplexF64, 50_000))
        x = randn(rng, T, n)
        D = IB.rounding_depth(IB.nrm2, alg, T, n)
        @test D * unit_roundoff(T) <= 1 / 10
        exact = IB.nrm2(to_reference(x))
        bound = product_bound(exact, D, 1, IB.underflow_weight(IB.nrm2, alg, T, n), T)
        @test record!(worst, (T, n), error_ratio(IB.nrm2(x), exact, bound)) <= 1
    end
    report(worst, "nrm2, large sizes")
end

@testitem "nrm2: extreme magnitudes" setup = [TestUtils] begin
    const IB = InnerBLAS
    assert_fp_environment()
    alg = IB.Reference()
    for R in (Float32, Float64)
        η = nextfloat(zero(R))
        big_ = floatmax(R) / 4
        tiny = floatmin(R)
        cases = [
            [big_, big_],                   # squares overflow without scaling
            [big_, one(R), tiny],           # big and medium; small discarded
            [tiny, tiny, tiny],             # small only
            [η, η],                         # subnormal norm √2 η, rounded to η
            [η, 3η, 2η],
            [one(R), η],                    # medium and small combined
            [sqrt(tiny), η, 2 * sqrt(tiny)],
            [R(3), R(4)],
            [floatmax(R)],
            [-big_, zero(R), -tiny],
            [zero(R), -zero(R)],
        ]
        for x in cases, T in (R, Complex{R})
            v = T <: Complex ? complex.(x, reverse(x)) : x
            n = length(v)
            r = IB.nrm2(v, alg)
            exact = IB.nrm2(to_reference(v))
            rounded = R(exact)
            if !isfinite(rounded)
                # The norm itself overflows, as for the complex [floatmax].
                @test r === R(Inf)
                continue
            end
            D = IB.rounding_depth(IB.nrm2, alg, T, n)
            μ = IB.underflow_weight(IB.nrm2, alg, T, n)
            @test error_ratio(r, exact, product_bound(exact, D, 1, μ, T)) <= 1
            # The result is finite and nonzero when the rounded norm is.
            iszero(rounded) || @test isfinite(r) && !iszero(r)
        end
        @test IB.nrm2([R(3), R(4)]) === R(5)
        @test IB.nrm2([η, η]) === η
    end
end

@testitem "nrm2: long vectors" setup = [TestUtils] begin
    const IB = InnerBLAS
    alg = IB.Reference()
    # The medium accumulator would overflow without the moves: 1024 squares of
    # 64 exceed floatmax(Float16), and 2^24 squares of 2^104 exceed floatmax
    # of Float32.
    @test IB.nrm2(fill(Float16(8), 1024)) === Float16(256)
    @test IB.nrm2(fill(2.0f0^52, 2^24)) === 2.0f0^64
    @test IB.nrm2(fill(complex(2.0f0^52, 2.0f0^52), 2^23)) === 2.0f0^64
    # The small accumulator of Float16 would overflow after about 64 squares.
    for (v, n) in ((Float16(2^-8), 1000), (Float16(8), 1500), (Float16(100), 50))
        x = fill(v, n)
        r = IB.nrm2(x)
        exact = sqrt(big(n)) * big(v)
        D = IB.rounding_depth(IB.nrm2, alg, Float16, n)
        u = big(eps(Float16)) / 2
        @test D * u < 1
        bound = D * u / (1 - D * u) * exact + big(nextfloat(zero(Float16)))
        @test abs(big(r) - exact) <= bound
        @test isfinite(r)
    end
    # The moves count in the depth where they can occur.
    @test IB.nrm2_moves(Float64, 10^9) == 0
    @test IB.nrm2_moves(Float32, 2^24) == 2
    @test IB.rounding_depth(IB.nrm2, alg, Float32, 2^24) == 2^24 + 7
    @test IB.nrm2_moves(Float16, 1024) == 1024 ÷ 8 + 1024 ÷ 32
end

@testitem "nrm2: Float16 scaling" begin
    const IB = InnerBLAS
    # Every finite nonnegative Float16 value, including the boundary between
    # medium and large components. Scaled squares must retain relative accuracy.
    D = IB.rounding_depth(IB.nrm2, IB.Reference(), Float16, 1)
    u = Float64(eps(Float16)) / 2
    γ = D * u / (1 - D * u)
    η = Float64(nextfloat(zero(Float16)))
    for bits in UInt16(0):UInt16(0x7bff)
        x = reinterpret(Float16, bits)
        r = IB.nrm2([x])
        @test isfinite(r)
        @test abs(Float64(r) - Float64(x)) <= γ * Float64(x) + (1 + γ) * η / 2
    end
    @test IB.nrm2(Float16[8.125]) === Float16(8.125)
    # The adjusted threshold still leaves room to move a medium accumulator
    # before its next update overflows.
    @test IB.nrm2(fill(Float16(64), 16)) === Float16(256)
end

@testitem "nrm2: Inf and NaN" setup = [TestUtils] begin
    const IB = InnerBLAS
    for R in (Float32, Float64)
        η = nextfloat(zero(R))
        big_ = floatmax(R) / 4
        for (x, expected) in (([one(R), R(Inf)], R(Inf)), ([R(-Inf), η], R(Inf)),
                              ([big_, R(-Inf)], R(Inf)), ([R(NaN), one(R)], R(NaN)),
                              ([R(Inf), R(NaN)], R(NaN)), ([R(NaN), R(Inf)], R(NaN)),
                              ([η, R(NaN)], R(NaN)), ([big_, R(NaN), η], R(NaN)))
            @test isequal(IB.nrm2(x), expected)
            @test isequal(IB.nrm2(complex.(x, zero(R))), expected)
            @test isequal(IB.nrm2(complex.(zero(R), x)), expected)
        end
    end
end

@testitem "nrm2: layouts, allocation and concurrent calls" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(51)
    for T in (Float64, ComplexF32)
        x = randn(rng, T, 23)
        for (_, v) in vector_variants(x)
            @test bits_equal(IB.nrm2(v), IB.nrm2(x))
        end
        @test isempty(allocations(IB.nrm2, Vector{T}))
        @test isempty(allocations(IB.nrm2, typeof(view(zeros(T, 4), 4:-1:1))))
        @test isempty(allocations(IB.nrm2, Vector{T}, IB.Reference))
    end
    @test IB.nrm2([3, 4]) === 5.0
    @test IB.nrm2(big.([3.0, 4.0])) == 5
    x = randn(rng, 1000)
    @test concurrent_results_match(_ -> IB.nrm2(x), () -> nothing, (x,))
end

@testitem "nrm2: constants and depth" begin
    const IB = InnerBLAS
    @test IB.nrm2_constants(Float16) == Float16.((2.0^-7, 2.0^6, 2.0^12, 2.0^-13))
    @test IB.nrm2_constants(Float64) == (2.0^-511, 2.0^486, 2.0^537, 2.0^-538)
    @test IB.nrm2_constants(Float32) == (2.0f0^-63, 2.0f0^52, 2.0f0^75, 2.0f0^-76)
    # Components between two checks for moves.
    @test IB.nrm2_block(Float16) == 2
    @test IB.nrm2_block(Float32) == 2^21
    @test IB.nrm2_block(Float64) == 2^49
    alg = IB.Reference()
    @test IB.rounding_depth(IB.nrm2, alg, Float64, 0) == 0
    @test IB.rounding_depth(IB.nrm2, alg, Float64, 10) == 15
    @test IB.rounding_depth(IB.nrm2, alg, ComplexF64, 10) == 25
    @test IB.underflow_weight(IB.nrm2, alg, Float64, 10) == 1
    @test_throws ArgumentError IB.nrm2(Float64[], IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.nrm2([3.0, 4.0], IB.Vectorized{2,1}())
end
