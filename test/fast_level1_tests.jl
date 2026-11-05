@testitem "Fast level 1: selection and layouts" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, Int),
        n in (0:49..., 129), stride in (1, 2)
        x = T[mod(i, 7) - 3 for i in 1:(stride * n)]
        y = T[mod(i, 5) - 2 for i in 1:(stride * n)]
        T <: Complex && (x .+= T(0, 1); y .-= T(0, 2))
        x = view(x, 1:stride:length(x))
        y = view(y, 1:stride:length(y))
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test isequal(f(x, y, IB.Fast()), f(x, y))
        end
        for f in (IB.asum, IB.iamax)
            @test isequal(f(x, IB.Fast()), f(x))
        end
        if T !== Int
            @test isequal(IB.nrm2(x, IB.Fast()), IB.nrm2(x))
            @test isequal(IB.nrm2(IB.sumsq(x, IB.Fast())), IB.nrm2(x, IB.Fast()))
        end
        for (f, makeargs) in (
            (IB.copy!, () -> (copy(y), x)),
            (IB.swap!, () -> (copy(x), copy(y))),
            (IB.fill!, () -> (copy(y), 2)),
            (IB.scal!, () -> (2, copy(y))),
            (IB.axpy!, () -> (2, x, copy(y))),
            (IB.axpby!, () -> (2, x, 0, copy(y))),
            (IB.rot!, () -> (copy(x), copy(y), 1, 2)),
            (IB.axpy_dot!, () -> (2, x, copy(y), x)))
            args, expected = makeargs(), makeargs()
            @test isequal(f(args..., IB.Fast()), f(expected...))
            @test isequal(args, expected)
        end
    end
    for (a, b) in ((3.0, 4.0), (3 + 2im, 4 - 1im), (0.0, Inf))
        @test isequal(IB.rotg(a, b, IB.Fast()), IB.rotg(a, b))
    end
    # Mixed types must use the generic path rather than the promoted SIMD path.
    x, y = Float32[1, 2, 3], Float64[4, 5, 6]
    @test IB.dot(x, y, IB.Fast()) === IB.dot(x, y, IB.Reference())
    @test IB.axpy!(2, x, copy(y), IB.Fast()) == IB.axpy!(2, x, copy(y))
    @test IB.copy!(zeros(Int, 3), x, IB.Fast()) == [1, 2, 3]
    @test IB.dot(BigFloat.(x), BigFloat.(y), IB.Fast()) == 32
end

@testitem "Fast level 1: bounds and validation" begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16), n in (0, 7, 129)
        for (f, scalars) in ((IB.dot, ()), (IB.dotc, ()), (IB.dotu, ()),
                             (IB.asum, ()), (IB.nrm2, ()), (IB.axpy!, (2,)),
                             (IB.scal!, (2,)), (IB.axpby!, (2, 3)), (IB.rot!, (1, 2)))
            for inner in (IB.default_algorithm(f, T), IB.Reference())
                @test IB.rounding_depth(f, IB.Fast(), T, n) >=
                      IB.rounding_depth(f, inner, T, n)
                @test IB.underflow_weight(f, IB.Fast(), T, scalars..., n) >=
                      IB.underflow_weight(f, inner, T, scalars..., n)
            end
            @test_throws ArgumentError IB.rounding_depth(f, IB.Fast(), T, -1)
        end
    end
    x, y = ones(3), ones(2)
    @test_throws DimensionMismatch IB.axpy!(1, x, y, IB.Fast())
    @test y == ones(2)
    @test_throws ArgumentError IB.axpy!(1im, x, x, IB.Fast())
    @test_throws ArgumentError IB.dot(Number[1], Number[1], IB.Fast())
    @test IB.nrm2([1, 2], IB.Fast()) === IB.nrm2([1, 2])
    y = fill(NaN, 3)
    @test IB.axpby!(2, x, 0, y, IB.Fast()) == fill(2.0, 3)
    @test IB.iamax([2.0, NaN, NaN], IB.Fast()) == 2
    @test IB.iamax([2.0, -2.0], IB.Fast()) == 1
    @test isfinite(IB.nrm2([floatmax(Float64) / 2, 1.0], IB.Fast()))
    y = [2.0, 3.0, 4.0]
    @test IB.axpy_dot!(2, x, y, y, IB.Fast()) == IB.dot(y, y, IB.Fast())
end

@testitem "Fast level 1: allocation" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        x, y = ones(T, 17), ones(T, 17)
        for (f, args) in ((IB.dot, (x, y)), (IB.dotc, (x, y)), (IB.dotu, (x, y)),
                          (IB.asum, (x,)), (IB.iamax, (x,)), (IB.nrm2, (x,)),
                          (IB.sumsq, (x,)), (IB.copy!, (x, y)), (IB.swap!, (x, y)),
                          (IB.fill!, (x, 2)), (IB.scal!, (2, x)), (IB.axpy!, (2, x, y)),
                          (IB.axpby!, (2, x, 0, y)), (IB.rot!, (x, y, 1, 2)),
                          (IB.rotg, (one(T), one(T))), (IB.axpy_dot!, (2, x, y, x)))
            @test isempty(allocations(f, map(typeof, args)..., typeof(IB.Fast())))
        end
    end
end

@testitem "Fast level 1: alignment peeling of the reductions" setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(41)
    # A view of n elements `off` elements past a multiple of 64 bytes.
    function placed(T, n, off)
        buf = test_randn(rng, T, n + 64)
        first = Int((-UInt(pointer(buf))) & UInt(63)) ÷ sizeof(T) + off
        return view(buf, (first + 1):(first + n))
    end
    reference_asum(x) = sum(a -> abs(real(a)) + abs(imag(a)), to_reference(x))
    reference_nrm2(x) = sqrt(sum(abs2, to_reference(x)))
    with_part(c::Real, part, v) = oftype(c, v)
    with_part(c::Complex, part, v) =
        part == 1 ? complex(oftype(real(c), v), imag(c)) : complex(real(c), oftype(real(c), v))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        e = 64 ÷ sizeof(T)
        d = IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))
        W, U = typeof(d).parameters
        # The dot products of ComplexF32 take two accumulators from
        # FAST_DOT_COMPLEXF32 elements, and their head from half the bytes.
        Ud = typeof(IB.fast_dot_width(d, zeros(T, IB.FAST_DOT_COMPLEXF32))).parameters[2]
        tdot = IB.PEEL_DOT_BYTES ÷ Ud ÷ sizeof(T)
        kernels = Any[(IB.asum, IB.PEEL_ASUM_BYTES ÷ sizeof(T)),
                      (IB.nrm2, IB.PEEL_NRM2_BYTES ÷ sizeof(T)),
                      (IB.dotc, tdot), (IB.dotu, tdot), (IB.dot, tdot)]
        for (f, t) in kernels, n in (t - 1, t, t + 1, t + 2W + 3), off in 0:(e - 1)
            x, y = placed(T, n, off), placed(T, n, off)
            args = f in (IB.asum, IB.nrm2) ? (x,) : (x, y)
            computed = f(args..., IB.Fast())
            # Below the threshold and for an aligned operand, the default bits,
            # with the accumulators of `fast_dot_width` for the dot products.
            plain = f in (IB.asum, IB.nrm2) ? f(args...) : f(args..., IB.fast_dot_width(d, x))
            (n < t || off == 0) && @test isequal(computed, plain)
            D = IB.rounding_depth(f, IB.Fast(), T, n)
            μ = IB.underflow_weight(f, IB.Fast(), T, n)
            if f === IB.asum
                exact = reference_asum(x)
                bound = product_bound(exact, D, 1, μ, T)
            elseif f === IB.nrm2
                exact = reference_nrm2(x)
                bound = product_bound(exact, D, 1, μ, T)
                @test error_ratio(IB.nrm2(IB.sumsq(x, IB.Fast())), exact, bound) <= 1
            else
                exact = f(to_reference(x), to_reference(y))
                bound = product_bound(abs_dot(x, y), D, complex_factor(T, 1, 0), μ, T)
            end
            @test error_ratio(computed, exact, bound) <= 1
            # Exceptional values in the head, at its end, in the masked lanes of
            # its vector and in the tail.
            n >= t || continue
            h = (e - off) % e
            for p in unique(filter(p -> 1 <= p <= n, [1, h, h + 1, W, W + 1, n - W, n]))
                for v in (Inf, NaN), part in (T <: Complex ? (1, 2) : (1,))
                    xv = copyto!(placed(T, n, off), x)
                    xv[p] = with_part(xv[p], part, v)
                    a = length(args) == 1 ? (xv,) : (xv, y)
                    @test classes_match([f(a..., IB.Fast())], [f(a..., IB.Reference())])
                end
            end
        end
        # The norms of tiny and huge components, which take the small and large
        # accumulators and their moves after the head.
        n = IB.PEEL_NRM2_BYTES ÷ sizeof(T) + 5
        for scale in (floatmin(R) * 16, floatmax(R) / R(2)^(ndigits(n; base=2) + 4)),
            off in (1, e - 1)
            x = placed(T, n, off)
            x .*= scale
            exact = reference_nrm2(x)
            bound = product_bound(exact, IB.rounding_depth(IB.nrm2, IB.Fast(), T, n), 1,
                                  IB.underflow_weight(IB.nrm2, IB.Fast(), T, n), T)
            @test error_ratio(IB.nrm2(x, IB.Fast()), exact, bound) <= 1
        end
        # axpy_dot! updates y with the bits of axpy! and returns the inner
        # product of z with the updated y.
        t = IB.PEEL_AXPY_DOT_VECTORS * W
        for n in (t - 1, t, t + 2W + 3), off in 0:(e - 1), same in (false, true)
            x, y0, z = placed(T, n, off), placed(T, n, off), placed(T, n, off)
            α = T <: Complex ? T(0.5, -0.25) : T(0.5)
            y = copyto!(placed(T, n, off), y0)
            zz = same ? y : z
            r = IB.axpy_dot!(α, x, y, zz, IB.Fast())
            y1 = IB.axpy!(α, x, copy(y0))
            @test y == y1
            exact = IB.dotc(to_reference(same ? y1 : z), to_reference(y1))
            bound = product_bound(abs_dot(same ? y1 : z, y1),
                                  IB.rounding_depth(IB.dotc, IB.Fast(), T, n),
                                  complex_factor(T, 1, 0),
                                  IB.underflow_weight(IB.dotc, IB.Fast(), T, n), T)
            @test error_ratio(r, exact, bound) <= 1
            if n < t || off == 0
                y2 = copyto!(placed(T, n, off), y0)
                @test isequal(r, IB.axpy_dot!(α, x, y2, same ? y2 : z))
            end
        end
        # Operands at different offsets within a cache line take no head.
        n = IB.PEEL_DOT_BYTES ÷ sizeof(T)
        x, y = placed(T, n, 1), placed(T, n, 2)
        @test isequal(IB.dotc(x, y, IB.Fast()), IB.dotc(x, y, IB.fast_dot_width(d, x)))
        y = view(collect(y), 1:2:n)
        xs = view(x, 1:2:n)
        @test isequal(IB.dotc(xs, y, IB.Fast()), IB.dotc(xs, y, IB.fast_dot_width(d, xs)))
        y, z = placed(T, n, 1), placed(T, n, 2)
        y1, y2 = copy(y), copy(y)
        @test isequal(IB.axpy_dot!(2, x, y1, z, IB.Fast()), IB.axpy_dot!(2, x, y2, z))
    end
end

@testitem "Fast level 1: allocation of the peeled paths" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x = view(ones(T, 8192), 2:8192)
        V = typeof(x)
        for f in (IB.asum, IB.nrm2, IB.sumsq)
            @test isempty(allocations(f, V, typeof(IB.Fast())))
        end
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test isempty(allocations(f, V, V, typeof(IB.Fast())))
        end
        @test isempty(allocations(IB.axpy_dot!, T, V, V, V, typeof(IB.Fast())))
    end
end

@testitem "Fast level 1: two accumulators for ComplexF32 dot products" setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2381)
    t = IB.FAST_DOT_COMPLEXF32
    for T in (ComplexF32, ComplexF64, Float32), n in (t - 1, t, t + 37, 4t), f in (IB.dot, IB.dotc, IB.dotu)
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        d = IB.default_algorithm(f, x, y)
        expected = T === ComplexF32 && n >= t ? IB.Vectorized{16,2}() : d
        @test IB.fast_dot_width(d, x) === expected
        r = f(x, y, IB.Fast())
        @test isequal(r, f(x, y, expected))
        exact = f(to_reference(x), to_reference(y))
        bound = product_bound(abs_dot(x, y), IB.rounding_depth(f, IB.Fast(), T, n),
                              complex_factor(T, 1, 0), IB.underflow_weight(f, IB.Fast(), T, n), T)
        @test error_ratio(r, exact, bound) <= 1
        @test IB.rounding_depth(f, IB.Fast(), T, n) >= IB.rounding_depth(f, IB.Vectorized{16,2}(), T, n)
    end
    x = ones(ComplexF32, 2t)
    @test isempty(allocations(IB.dotc, typeof(x), typeof(x), typeof(IB.Fast())))
end

@testitem "Fast level 1: lengths of views with a step range" setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2383)
    # A vector of `typemax(Int)` elements, for views with long step ranges.
    struct LongVector <: AbstractVector{Float64} end
    Base.size(::LongVector) = (typemax(Int),)
    Base.getindex(::LongVector, i::Int) = 0.0
    # The length of a step-range view without its division at step one, and
    # no length of another stride for the unit-stride size rules.
    p = collect(1.0:40.0)
    for a in 1:6, s in (-3, -2, -1, 1, 2, 3), b in 1:40
        v = view(p, a:s:b)
        @test IB.vector_length(v) === length(v)
        @test IB.unit_length(v) == (s == 1 ? length(v) : 0)
    end
    # Long ranges, whose difference of the ends is exact in Float64 below
    # 2^52 and takes the integer division from there.
    for (a, s, b) in ((1, 3, 2^52 - 2), (1, 2, 2^52 + 1), (2^52 + 1, -1, 1), (2^53, -7, 5),
                      (1, 3, 2^60), (5, 2^61, 2^62), (2^62, -1, 1), (3, -2, 4), (9, 5, 2))
        v = view(LongVector(), a:s:b)
        @test v isa SubArray{Float64,1,LongVector,Tuple{StepRange{Int,Int}}}
        @test IB.vector_length(v) === length(v)
    end
    # The Fast entries select as with a unit range at step one; a strided
    # operand takes no head and the accumulators of the default.
    t = IB.FAST_DOT_COMPLEXF32
    for n in (8, t - 1, t, 2t), st in (1, 2)
        x = test_randn(rng, ComplexF32, st * n + 1)
        y = test_randn(rng, ComplexF32, st * n + 1)
        xs, ys = view(x, 2:st:(st * n + 1)), view(y, 2:st:(st * n + 1))
        d = IB.default_algorithm(IB.dotc, xs, ys)
        @test IB.fast_dot_width(d, xs) === (n >= t && st == 1 ? IB.Vectorized{16,2}() : d)
        @test isequal(IB.dotc(xs, ys, IB.Fast()), IB.dotc(xs, ys, IB.fast_dot_width(d, xs)))
    end
    x = view(randn(rng, 64), 2:1:63)
    @test isempty(allocations(IB.dotc, typeof(x), typeof(x), typeof(IB.Fast())))
end
