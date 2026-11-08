# Tests of `nrm2` with the Reference algorithm and the default algorithm. The
# bound is relative to the exact norm `r`, `|r̂ - r| <= γ(D) r + (1 + γ(D))/2 μ η`,
# with the depth and weight of the kernel.

@testitem "nrm2: accuracy" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(50)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        dflt = IB.default_algorithm(IB.nrm2, zeros(T, 1))
        W, U = typeof(dflt).parameters
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 4, 4, 400)]
            x = test_randn(rng, T, n)
            exact = IB.nrm2(to_reference(x))
            R = real(reference_type(T))
            @test exact ≈ sqrt(sum(abs2, to_reference(x); init=zero(R)))
            for alg in (IB.Reference(), dflt)
                r = IB.nrm2(x, alg)
                @test r isa real(T)
                D = IB.rounding_depth(IB.nrm2, alg, T, n)
                μ = IB.underflow_weight(IB.nrm2, alg, T, n)
                ratio = error_ratio(r, exact, product_bound(exact, D, 1, μ, T))
                @test record!(worst, (T, nameof(typeof(alg))), ratio) <= 1
            end
            r = IB.nrm2(x)
            D = IB.rounding_depth(IB.nrm2, dflt, T, n)
            # OpenBLAS computes a scaled sum of squares whose order is unknown.
            # The library depth D' = 4m + 2, four roundings per real component
            # and then the square root and the scaling, is the assumption that
            # doc/design.md (section 1) and the harness adapter in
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

@testitem "nrm2: large sizes" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(52)
    worst = WorstRatios()
    for (T, n) in ((Float32, 1_000_000), (ComplexF32, 500_000), (Float64, 100_000),
                   (ComplexF64, 50_000))
        x = test_randn(rng, T, n)
        exact = IB.nrm2(to_reference(x))
        for alg in (IB.Reference(), IB.default_algorithm(IB.nrm2, x))
            D = IB.rounding_depth(IB.nrm2, alg, T, n)
            @test D * unit_roundoff(T) <= 1 / 10
            bound = product_bound(exact, D, 1, IB.underflow_weight(IB.nrm2, alg, T, n), T)
            @test record!(worst, (T, n, nameof(typeof(alg))),
                          error_ratio(IB.nrm2(x, alg), exact, bound)) <= 1
        end
    end
    report(worst, "nrm2, large sizes")
end

@testitem "nrm2: extreme magnitudes" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for R in (Float32, Float64), alg in (IB.Reference(), IB.Vectorized{2,1}(),
                                         IB.Vectorized{2,3}())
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
        @test IB.nrm2([R(3), R(4)], alg) === R(5)
        @test IB.nrm2([η, η], alg) === η
    end
end

@testitem "nrm2: block ends fit the index type" tags = [:other] begin
    const IB = InnerBLAS
    for I in (Int32, Int64)
        # The default Float64 block on Int32 has B = 2^29 and step = 16:
        # the full block span wraps to zero, even for a 16-element vector.
        @test IB.nrm2_block_end(I(1), I(16), I(2^29), I(16)) === I(16)
        @test IB.nrm2_block_end(I(1), I(8), I(2^29), I(8)) === I(8)
        for (i, n, B, step) in ((1, 100, 2, 16), (33, 100, 2, 16),
                                 (65, 96, 2, 16), (65, 95, 2, 16),
                                 (65, 97, 2, 16), (1, 100, typemax(I), 16),
                                 (typemax(I) - 31, typemax(I), 2, 16))
            expected = min(big(n), big(i) - 1 + big(B) * step)
            @test IB.nrm2_block_end(I(i), I(n), I(B), I(step)) === I(expected)
        end
    end
end

@testitem "nrm2: long vectors" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    alg = IB.Reference()
    # The medium accumulator would overflow without the moves: 1024 squares of
    # 64 exceed floatmax(Float16), and 2^24 squares of 2^104 exceed floatmax
    # of Float32.
    @test IB.nrm2(fill(Float16(8), 1024)) === Float16(256)
    for alg in (IB.Reference(), IB.Vectorized{16,1}(), IB.Vectorized{4,2}())
        @test IB.nrm2(fill(2.0f0^52, 2^24), alg) === 2.0f0^64
        @test IB.nrm2(fill(complex(2.0f0^52, 2.0f0^52), 2^23), alg) === 2.0f0^64
    end
    # Moves of the Float16 accumulators with a useful bound, D u <= 1/10: the
    # small one moves after about 32 squares of nearly 2^-7, and the medium
    # one after about 9 squares of 63.
    for (v, n) in ((prevfloat(Float16(2^-7)), 100), (Float16(63), 40))
        x = fill(v, n)
        exact = sqrt(big(n)) * big(v)
        D = IB.rounding_depth(IB.nrm2, alg, Float16, n)
        μ = IB.underflow_weight(IB.nrm2, alg, Float16, n)
        @test D * unit_roundoff(Float16) <= 1 / 10
        @test error_ratio(IB.nrm2(x), exact, product_bound(exact, D, 1, μ, Float16)) <= 1
    end
    # The small accumulator of Float16 would overflow after about 64 squares;
    # these lengths give D u above 1/2, so the bound only shows that the
    # result is finite and of the right magnitude.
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
    # The move counts and blocks do not shift past the width of the integer:
    # on 32-bit systems 1 << 51 is zero, which the division would reject.
    @test IB.fld_pow2(Int32(5), 51) === Int32(0)
    @test IB.fld_pow2(typemax(Int32), 30) === Int32(1)
    @test IB.fld_pow2(Int32(2^30), 31) === Int32(0)
    @test IB.fld_pow2(typemax(Int64), 62) === 1
    @test IB.fld_pow2(10^9, 51) === 0 && IB.fld_pow2(2^52, 51) === 2
    @test IB.max_shift(Int32) == 30 && IB.max_shift(Int64) == 62
    @test Int32(1) << IB.max_shift(Int32) > 0
end

@testitem "nrm2: Float16 scaling" tags = [:other] begin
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

@testitem "nrm2: Inf and NaN" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    for R in (Float32, Float64)
        η = nextfloat(zero(R))
        big_ = floatmax(R) / 4
        for (x, expected) in (([one(R), R(Inf)], R(Inf)), ([R(-Inf), η], R(Inf)),
                              ([big_, R(-Inf)], R(Inf)), ([R(NaN), one(R)], R(NaN)),
                              ([R(Inf), R(NaN)], R(NaN)), ([R(NaN), R(Inf)], R(NaN)),
                              ([η, R(NaN)], R(NaN)), ([big_, R(NaN), η], R(NaN)))
            # Padded with ones, so that the exceptional values fall in vector
            # lanes of the Vectorized kernels.
            padded = [ones(R, 9); x; ones(R, 20)]
            for alg in (IB.Reference(), IB.Vectorized{2,1}(), IB.Vectorized{4,3}()),
                v in (x, padded)
                @test isequal(IB.nrm2(v, alg), expected)
                @test isequal(IB.nrm2(complex.(v, zero(R)), alg), expected)
                @test isequal(IB.nrm2(complex.(zero(R), v), alg), expected)
            end
        end
    end
end

@testitem "nrm2: zeros and the groups of medium lanes" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(53)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        tsml = IB.nrm2_constants(R)[1]
        alg = IB.default_algorithm(IB.nrm2, zeros(T, 1))
        W, U = typeof(alg).parameters
        V = IB.raw_type(Val(W), T)
        group = 16 * U * W
        # Both kinds of group add the same squares to the medium accumulators.
        x = test_randn(rng, T, 3 * group)
        x[3:7:end] .= 0
        ms = ntuple(_ -> V(Tuple(abs.(test_randn(rng, R, length(V))))), Val(U))
        medium_group(nonzero, x) =
            IB.nrm2_medium_group(nonzero, Val(W), ms, IB.UnitStride(), x, 1, length(x),
                                 V(tsml))
        a = medium_group(Val(false), x)
        b = medium_group(Val(true), x)
        @test a[1] === b[1] && a[2] === b[2] && a[4] === b[4]
        # The smallest value is a zero, which is not small; a component just
        # below t_sml is, and one at t_sml is not.
        @test IB.hmin(a[3]) == 0 && all(iszero, Tuple(b[3]))
        for (v, small) in ((prevfloat(tsml), true), (tsml, false),
                           (nextfloat(zero(R)), true))
            y = copy(x)
            y[end - 3] = T(v)
            @test any(!iszero, Tuple(medium_group(Val(true), y)[3])) == small
        end
        # A first group of zeros makes the later groups keep the smallest
        # nonzero values; a later group of small components must still be
        # classified: squared unscaled, they would underflow to zero.
        for (x, later) in (([zeros(T, group); fill(T(tsml / 2^30), 3 * group)], :small),
                               ([zeros(T, group); test_randn(rng, T, 2 * group)], :medium),
                               ([test_randn(rng, T, group); zeros(T, 5);
                                 fill(T(tsml / 2^30), 2 * group)], :small))
            n = length(x)
            exact = IB.nrm2(to_reference(x))
            for a in (alg, IB.Reference())
                D = IB.rounding_depth(IB.nrm2, a, T, n)
                μ = IB.underflow_weight(IB.nrm2, a, T, n)
                @test error_ratio(IB.nrm2(x, a), exact,
                                  product_bound(exact, D, 1, μ, T)) <= 1
            end
            later === :small && @test IB.nrm2(x) > 0
        end
        # After a group of small components the next groups are classified at
        # once, until a group of medium and zero lanes; each pattern enters and
        # leaves that mode, or stays in it to the end.
        small = T(tsml / 2^20)
        for x in ([fill(small, 3 * group); test_randn(rng, T, 3 * group)],
                  [fill(small, 2 * group); zeros(T, 2 * group); fill(small, group + 5)],
                  [test_randn(rng, T, group); fill(small, 2 * group); test_randn(rng, T, group)],
                  [fill(small, 2 * group); T(4 * IB.nrm2_constants(R)[2]);
                   fill(small, 2 * group)],
                  [fill(small, 2 * group); fill(T(NaN), 3); fill(small, group)],
                  fill(small, 5 * group + 3))
            n = length(x)
            exact = IB.nrm2(to_reference(x))
            D = IB.rounding_depth(IB.nrm2, alg, T, n)
            μ = IB.underflow_weight(IB.nrm2, alg, T, n)
            r = IB.nrm2(x, alg)
            if isnan(exact)
                @test isnan(r)
            else
                @test error_ratio(r, exact, product_bound(exact, D, 1, μ, T)) <= 1
            end
        end
    end
end

@testitem "nrm2: layouts, allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(51)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x = test_randn(rng, T, 23)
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

@testitem "nrm2: one element gives the bits of the vector path" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(53)
    # One element takes no vector setup: a real one its absolute value, a
    # complex one with medium or zero parts the root of the sum of the
    # rounded squares, others the vector of their parts. Every value of
    # parts at and around the medium bounds, zeros of both signs,
    # subnormals, Inf and NaN, on every layout, gives the bits of the vector
    # path (`nrm2_short`, `vnrm2`), and sumsq the same sums.
    for R in (Float32, Float64)
        tsml, tbig, _, _ = IB.nrm2_constants(R)
        parts = R[0, -0.0, 1, -3, tsml, prevfloat(tsml), nextfloat(tsml), tbig, nextfloat(tbig),
                  prevfloat(tbig), floatmin(R), nextfloat(zero(R)), floatmax(R), -floatmax(R),
                  R(Inf), R(-Inf), R(NaN), test_randn(rng, R, 6)...,
                  R(1e-30) .* test_randn(rng, R, 3)..., R(1e30) .* test_randn(rng, R, 3)...]
        for T in (R, complex(R))
            W, U = typeof(IB.default_algorithm(IB.nrm2, zeros(T, 1))).parameters
            values = T <: Real ? parts : [complex(a, b) for a in parts for b in parts]
            for z in values
                x = T[z]
                vec = T <: Real ? IB.vnrm2(Val(W), Val(U), IB.UnitStride(), T, x, 1) :
                      IB.nrm2_short(Val(W), Val(U), IB.UnitStride(), T, x, 1)
                T <: Real && @test vec === abs(z)
                for (_, v) in vector_variants(x)
                    @test bits_equal(IB.nrm2(v), vec; nan_bits=false)
                    @test bits_equal(IB.nrm2(v, IB.Fast()), vec; nan_bits=false)
                end
                s = IB.sumsq(x)
                @test bits_equal(IB.nrm2(s), vec; nan_bits=false)
                @test s.depth == IB.rounding_depth(IB.nrm2, IB.Vectorized{W,U}(), T, 1)
            end
            @test isempty(allocations(IB.nrm2, Vector{T}))
            @test isempty(allocations(IB.sumsq, Vector{T}))
        end
    end
end

@testitem "nrm2: sequential vector groups, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(802)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(IB.default_algorithm(IB.nrm2, zeros(T, 1))).parameters
        ordinary = IB.Vectorized{W,U}()
        sequential = IB.Nrm2Sequential{W,U}()
        @test IB.rounding_depth(IB.nrm2, sequential, T, 3W * U) ==
              IB.rounding_depth(IB.nrm2, ordinary, T, 3W * U)
        for n in 0:(3W * U + 1)
            x = test_randn(rng, T, n)
            for v in (x, view([x; x], 1:2:(2n)))
                @test bits_equal(IB.nrm2(v, sequential), IB.nrm2(v, ordinary))
            end
        end
        R = real(T)
        tsml, tbig = IB.nrm2_constants(R)
        for value in (zero(T), T(tsml / 2), T(tbig * 2), T(Inf), T(NaN))
            x = fill(value, 16W * U + 1)
            @test isequal(IB.nrm2(x, sequential), IB.nrm2(x, ordinary))
        end
        # Zero mode starts after a full group. Exercise another complete
        # iteration, plus transitions back to classified small/large data.
        for n in (17W * U - 1, 17W * U, 33W * U + 1),
            value in (zero(T), T(tsml / 2), T(tbig * 2))
            x = ones(T, n)
            x[1] = zero(T)
            x[16W * U + 1] = value
            for v in (x, view(repeat(x; inner=2), 1:2:(2n)))
                @test bits_equal(IB.nrm2(v, sequential), IB.nrm2(v, ordinary))
            end
        end
        @test isempty(allocations(IB.nrm2, Vector{T}, typeof(sequential)))
    end
    @test_throws ArgumentError IB.asum([1.0], IB.Nrm2Sequential{8,2}())
end

@testitem "nrm2: constants and depth" tags = [:other] begin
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
    @test_throws ArgumentError IB.nrm2(Float16[], IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.nrm2(big.([3.0, 4.0]), IB.Vectorized{2,1}())
    # Lane constants for 16 lanes of Float32 (Vectorized{16,1}): c = 5. The
    # default Float32 kernel, Vectorized{16,2}, has 32 lanes.
    @test IB.nrm2_lane_threshold(Float32, 16) == 2.0f0^122
    @test IB.nrm2_lane_block(Float32, 16) == 2^16
    @test IB.nrm2_lane_moves(Float32, 16, 2^20) == 4
    @test IB.nrm2_lane_moves(Float64, 8, 10^9) == 0
    @test IB.nrm2_lane_threshold(Float32, 32) == 2.0f0^121
    @test IB.nrm2_lane_block(Float32, 32) == 2^15
    # 1000 real components in 8 lanes: 125 squares and one partial vector per
    # lane, no moves, no accumulator tree, 3 levels of lane tree and 5 for the
    # combination.
    @test IB.rounding_depth(IB.nrm2, IB.Vectorized{8,1}(), Float64, 1000) == 126 + 3 + 5
    @test IB.rounding_depth(IB.nrm2, IB.Vectorized{8,1}(), Float64, 0) == 0
    # The lane moves, which no Float32 or Float64 input reaches for the small
    # accumulator: lanes above h_L move, scaled exactly, from a_sml to medium
    # accumulator 1 and from every medium accumulator to a_big; the other
    # lanes stay.
    V = IB.Vec{4,Float64}
    _, _, ssml, sbig = IB.nrm2_constants(Float64)
    hl = V(2.0^1018)
    sm = V((2.0^1019, 2.0^1017, 0.0, 0.0))
    ms = (V((2.0^-50, 2.0, 2.0^1019, 0.0)), V((0.0, 0.0, 0.0, 2.0^1019)))
    bg = V((0.0, 0.0, 0.0, 2.0^-50))
    sm, ms, bg = IB.nrm2_lane_move(sm, ms, bg, hl, V(inv(ssml)), V(sbig))
    @test Tuple(sm) === (0.0, 2.0^1017, 0.0, 0.0)
    @test Tuple(ms[1]) === (2.0^-50 + 2.0^-55, 2.0, 0.0, 0.0)
    @test Tuple(ms[2]) === (0.0, 0.0, 0.0, 0.0)
    @test Tuple(bg) === (0.0, 0.0, 2.0^-57, 2.0^-50 + 2.0^-57)
    @test IB.underflow_weight(IB.nrm2, IB.Vectorized{8,1}(), Float64, 10) == 1
end

@testitem "nrm2: norms just below floatmax are finite" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    # The rounding errors that the depth allows can carry a norm just below
    # floatmax above it in the final scaling; the result is then floatmax,
    # within the error bound. A norm above floatmax by more than the bound
    # still overflows.
    for alg in (IB.Reference(), IB.Vectorized{8,2}(), IB.Vectorized{4,1}(),
                IB.Vectorized{16,3}())
        # The exact norm is 0.35 ulp below floatmax.
        x = fill(1.8949349467377208e307, 90)
        @test big(x[1]) * sqrt(big(90)) < floatmax(Float64)
        @test isfinite(IB.nrm2(x, alg))
        @test isfinite(IB.nrm2(complex.(x[1:45], x[46:90]), alg))
        for R in (Float32, Float64)
            @test IB.nrm2(fill(floatmax(R), 4), alg) === R(Inf)
            @test IB.nrm2(fill(floatmax(R) / 2, 5), alg) === R(Inf)
            @test IB.nrm2([floatmax(R), zero(R)], alg) === floatmax(R)
        end
    end
    # Float16 runs the reference kernel; the exact norm is 65480.
    @test IB.nrm2(fill(Float16(13096), 25)) === floatmax(Float16)
    # Near floatmax every result is finite or Inf as the exact norm decides,
    # up to the error bound.
    for R in (Float32, Float64), n in (2, 3, 7, 18, 90, 1000), k in 0:8
        v = floatmax(R) / sqrt(R(n)) * (1 - k * eps(R))
        x = fill(v, n)
        exact = sqrt(big(n)) * big(v)
        for alg in (IB.Reference(), IB.default_algorithm(IB.nrm2, x))
            r = IB.nrm2(x, alg)
            D = IB.rounding_depth(IB.nrm2, alg, R, n)
            u = big(eps(R)) / 2
            if exact <= floatmax(R)
                @test isfinite(r)
            end
            if isfinite(r)
                @test abs(big(r) - exact) <= D * u / (1 - D * u) * exact
            else
                @test exact > floatmax(R)
            end
        end
    end
end
