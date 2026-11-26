@testitem "Fast level 1: selection and layouts" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, Int),
        n in (0:49..., 129), stride in (1, 2)
        x = T[mod(i, 7) - 3 for i in 1:(stride * n)]
        y = T[mod(i, 5) - 2 for i in 1:(stride * n)]
        T <: Complex && (x .+= T(0, 1); y .-= T(0, 2))
        x = view(x, 1:stride:length(x))
        y = view(y, 1:stride:length(y))
        # The elements are small integers, so every order of the sums is
        # exact and the selections of Fast give the values of the reference.
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test isequal(f(x, y, IB.Fast()), f(x, y, IB.Reference()))
        end
        for f in (IB.asum, IB.iamax)
            @test isequal(f(x, IB.Fast()), f(x, IB.Reference()))
        end
        if T !== Int
            @test rounding_close(IB.nrm2(x, IB.Fast()), IB.nrm2(x, IB.Reference()), n)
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
            @test isequal(f(args..., IB.Fast()), f(expected..., IB.Reference()))
            @test isequal(args, expected)
        end
    end
    for (a, b) in ((3.0, 4.0), (3 + 2im, 4 - 1im), (0.0, Inf))
        @test isequal(IB.rotg(a, b, IB.Fast()), IB.rotg(a, b, IB.Reference()))
    end
    # Mixed types must use the generic path rather than the promoted SIMD path.
    x, y = Float32[1, 2, 3], Float64[4, 5, 6]
    @test IB.dot(x, y, IB.Fast()) === IB.dot(x, y, IB.Reference())
    @test IB.axpy!(2, x, copy(y), IB.Fast()) == IB.axpy!(2, x, copy(y), IB.Reference())
    @test IB.copy!(zeros(Int, 3), x, IB.Fast()) == [1, 2, 3]
    @test IB.dot(BigFloat.(x), BigFloat.(y), IB.Fast()) == 32
end

@testitem "Fast level 1: bounds and validation" tags = [:other] begin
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
    @test IB.nrm2([1, 2], IB.Fast()) === IB.nrm2([1, 2], IB.Reference())
    # The internal algorithms raise the error of an unsupported algorithm on
    # a kernel without their loop.
    z = ones(16)
    @test_throws ArgumentError IB.asum(z, IB.Interleaved{4,2}())
    @test_throws ArgumentError IB.nrm2(z, IB.Masked{8,4}())
    @test_throws ArgumentError IB.axpy!(1, z, copy(z), IB.Masked{8,4}())
    @test_throws ArgumentError IB.axpy!(1, z, copy(z), IB.Peeled{8,4}())
    @test_throws ArgumentError IB.scal!(2, copy(z), IB.Peeled{8,4}())
    y = fill(NaN, 3)
    @test IB.axpby!(2, x, 0, y, IB.Fast()) == fill(2.0, 3)
    @test IB.iamax([2.0, NaN, NaN], IB.Fast()) == 2
    @test IB.iamax([2.0, -2.0], IB.Fast()) == 1
    @test isfinite(IB.nrm2([floatmax(Float64) / 2, 1.0], IB.Fast()))
    y = [2.0, 3.0, 4.0]
    @test IB.axpy_dot!(2, x, y, y, IB.Fast()) == IB.dot(y, y, IB.Fast())
end

@testitem "Fast level 1: allocation" tags = [:other, :allocation] setup = [TestUtils] begin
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

@testitem "Fast level 1: alignment peeling of the reductions" tags = [:other] setup = [TestUtils] begin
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
        # The complex dot products take the head of `Interleaved` from
        # INTERLEAVED_PEEL_BYTES, the real ones that of `Peeled`.
        tdot = (T <: Complex ? IB.INTERLEAVED_PEEL_BYTES : IB.PEEL_DOT_BYTES ÷ U) ÷ sizeof(T)
        Wa, Ua = typeof(IB.default_algorithm(IB.asum, zeros(T, 1))).parameters
        kernels = Any[(IB.asum, IB.PEEL_ASUM_BYTES ÷ sizeof(T)),
                      (IB.nrm2, IB.PEEL_NRM2_BYTES ÷ sizeof(T)),
                      (IB.dotc, tdot), (IB.dotu, tdot), (IB.dot, tdot)]
        for (f, t) in kernels, n in (t - 1, t, t + 1, t + 2W + 3), off in 0:(e - 1)
            x, y = placed(T, n, off), placed(T, n, off)
            args = f in (IB.asum, IB.nrm2) ? (x,) : (x, y)
            computed = f(args..., IB.Fast())
            # Below the threshold the masked tails (`Masked`) of the real dot
            # products and of asum, and for an aligned operand the default
            # bits, except that asum takes FAST_ASUM_WIDE_U accumulators on
            # both sides of its threshold. The complex dot products take
            # `Interleaved` at every size.
            Ua4 = IB.FAST_ASUM_WIDE_U
            plain = f === IB.nrm2 ? f(x) :
                    f === IB.asum ? (n < t ? f(x, IB.Masked{Wa,Ua4}()) :
                                     f(x, IB.Vectorized{Wa,Ua4}())) :
                    T <: Complex ? f(x, y, IB.fast_interleaved(T)) :
                    n < t ? f(x, y, IB.Masked{W,U}()) : f(x, y)
            (n < t || off == 0 || T <: Complex && length(args) == 2) &&
                @test isequal(computed, plain)
            # From its threshold, asum peels with FAST_ASUM_WIDE_U accumulators.
            f === IB.asum && n >= t && @test isequal(computed, f(x, IB.Peeled{Wa,Ua4}()))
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
                alg = n < t ? IB.Masked{W,U}() : d
                @test isequal(r, IB.axpy_dot!(α, x, y2, same ? y2 : z, alg))
            end
        end
        # Operands at different offsets within a cache line take no head.
        n = IB.PEEL_DOT_BYTES ÷ sizeof(T)
        x, y = placed(T, n, 1), placed(T, n, 2)
        @test isequal(IB.dotc(x, y, IB.Fast()),
                      IB.dotc(x, y, T <: Complex ? IB.fast_interleaved(T) : d))
        y = view(collect(y), 1:2:n)
        xs = view(x, 1:2:n)
        @test isequal(IB.dotc(xs, y, IB.Fast()), IB.dotc(xs, y, d))
        y, z = placed(T, n, 1), placed(T, n, 2)
        y1, y2 = copy(y), copy(y)
        @test isequal(IB.axpy_dot!(2, x, y1, z, IB.Fast()), IB.axpy_dot!(2, x, y2, z, d))
    end
end

@testitem "Fast level 1: allocation of the peeled paths" tags = [:other, :allocation] setup = [TestUtils] begin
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

@testitem "Fast level 1: masked tails and interleaved complex dot products" tags = [:other, :allocation] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2381)
    # The algorithm of the Fast entries: the default below W elements and at
    # multiples of W, and the complex dot products from FAST_INTERLEAVED_MIN
    # elements. Aligned operands from the sizes of `Peeled` take the bits of
    # the default, except for asum, which keeps FAST_ASUM_WIDE_U accumulators.
    function selected(f, x)
        T = eltype(x)
        n = length(x)
        if f === IB.asum
            d = IB.default_algorithm(IB.asum, x)
            W, U = typeof(d).parameters
            IB.peel_size(IB.asum, x) && return IB.Peeled{W,IB.FAST_ASUM_WIDE_U}()
            n * sizeof(T) >= IB.FAST_ASUM_WIDE_BYTES && return IB.Masked{W,IB.FAST_ASUM_WIDE_U}()
            return n >= W && n % W != 0 ? IB.Masked{W,U}() : d
        end
        d = IB.default_algorithm(IB.dotc, x, x)
        if T <: Complex && f !== IB.axpy_dot!
            return n >= IB.FAST_INTERLEAVED_MIN ? IB.fast_interleaved(T) : d
        end
        W, U = typeof(d).parameters
        IB.peel_size(f === IB.axpy_dot! ? f : IB.dotc, d, x) && return d
        f === IB.axpy_dot! && return IB.masked_update_tail(d, x) ? IB.Masked{W,U}() : d
        return n >= W && n % W != 0 ? IB.Masked{W,U}() : d
    end
    reference_asum(x) = sum(a -> abs(real(a)) + abs(imag(a)), to_reference(x);
                            init=zero(real(reference_type(eltype(x)))))
    function check_dot(f, x, y, alg)
        n = length(x)
        r = f(x, y, alg)
        exact = f(to_reference(x), to_reference(y))
        T = eltype(x)
        bound = product_bound(abs_dot(x, y), IB.rounding_depth(f, alg, T, n),
                              complex_factor(T, 1, 0), IB.underflow_weight(f, alg, T, n), T)
        return error_ratio(r, exact, bound) <= 1
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))
        W, U = typeof(d).parameters
        # The vectors of one block of the selected loop.
        Wi, Ui = T <: Complex ? typeof(IB.fast_interleaved(T)).parameters : (W, U)
        span = Ui * Wi
        sizes = [sizes_upto(1, span)..., 3span + 1, random_sizes(rng, 4, 3span, 2000)...]
        for n in sizes
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            for f in (IB.dot, IB.dotc, IB.dotu)
                alg = selected(f, x)
                r = f(x, y, IB.Fast())
                @test isequal(r, f(x, y, alg))
                @test check_dot(f, x, y, alg)
                @test check_dot(f, x, y, IB.Fast())
                @test IB.rounding_depth(f, IB.Fast(), T, n) >= IB.rounding_depth(f, alg, T, n)
                @test IB.underflow_weight(f, IB.Fast(), T, n) >= IB.underflow_weight(f, alg, T, n)
                # Views offset by one element and strided operands; the other
                # layouts run the default.
                xv, yv = view([zero(T); x], 2:(n + 1)), view([y; zero(T)], 1:n)
                @test check_dot(f, xv, yv, IB.Fast())
                for (xs, ys) in ((view(repeat(x, 2), 1:2:(2n)), y), (x, view(reverse(y), n:-1:1)))
                    @test isequal(f(xs, ys, IB.Fast()), f(xs, ys, d))
                end
            end
            ra = IB.asum(x, IB.Fast())
            alg = selected(IB.asum, x)
            @test isequal(ra, IB.asum(x, alg))
            ex = reference_asum(x)
            @test error_ratio(ra, ex, product_bound(ex, IB.rounding_depth(IB.asum, alg, T, n), 1,
                                                    IB.underflow_weight(IB.asum, alg, T, n), T)) <= 1
            @test IB.rounding_depth(IB.asum, IB.Fast(), T, n) >= IB.rounding_depth(IB.asum, alg, T, n)
            # axpy_dot! updates y with the bits of axpy!, only within its
            # elements, and returns the inner product of z with the updated y.
            for same in (false, true), α in (T(1) / 3, T <: Complex ? T(0.5, -0.25) : T(-2))
                buf = [y; fill(T(7), 3W)]
                yy = view(buf, 1:n)
                zz = same ? yy : x
                r = IB.axpy_dot!(α, x, yy, zz, IB.Fast())
                y1 = IB.axpy!(α, x, copy(y))
                @test yy == y1
                @test all(==(T(7)), buf[(n + 1):end])
                y2 = copy(y)
                @test isequal(r, IB.axpy_dot!(α, x, y2, same ? y2 : x, selected(IB.axpy_dot!, x)))
                @test check_dot(IB.dotc, same ? y1 : x, y1, IB.Fast())
            end
        end
        # Exceptional values in every position of a call with a masked tail,
        # and a nonfinite α in axpy_dot!, whose masked lanes stay out.
        n = 2span + W ÷ 2 + 1
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        for p in unique([1, W, W + 1, span, span + 1, n - 1, n]), v in (Inf, NaN),
            part in (T <: Complex ? (1, 2) : (1,))
            xv = copy(x)
            c = xv[p]
            xv[p] = T <: Real ? T(v) : part == 1 ? T(complex(v, imag(c))) : T(complex(real(c), v))
            for f in (IB.dot, IB.dotc, IB.dotu)
                @test classes_match([f(xv, y, IB.Fast())], [f(xv, y, IB.Reference())])
            end
            @test classes_match([IB.asum(xv, IB.Fast())], [IB.asum(xv, IB.Reference())])
        end
        for α in (T(Inf), T(NaN))
            y1, y2 = copy(y), copy(y)
            r = IB.axpy_dot!(α, x, y1, x, IB.Fast())
            @test isequal(y1, IB.axpy!(α, x, copy(y)))
            @test classes_match([r], [IB.axpy_dot!(α, x, y2, x, IB.Reference())])
        end
        # Interleaved operands at the same offset within a cache line take a
        # head from INTERLEAVED_PEEL_BYTES.
        if T <: Complex
            t = IB.INTERLEAVED_PEEL_BYTES ÷ sizeof(T)
            for n in (t - 1, t, t + 2Wi + 3), off in (0, 1, 3)
                px, py = test_randn(rng, T, n + 8), test_randn(rng, T, n + 8)
                x, y = view(px, (1 + off):(n + off)), view(py, (1 + off):(n + off))
                for f in (IB.dot, IB.dotc, IB.dotu)
                    @test check_dot(f, x, y, IB.Fast())
                end
            end
        end
        # Fast with a profile takes the same selections and bits.
        for p in (IB.Fast(IB.gemm_profile(T, :avx2)), IB.Fast(IB.Tuned())), n in (W + 1, 3span + 1)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            for f in (IB.dot, IB.dotc, IB.dotu)
                @test isequal(f(x, y, p), f(x, y, IB.Fast()))
            end
            @test isequal(IB.asum(x, p), IB.asum(x, IB.Fast()))
            y1, y2 = copy(y), copy(y)
            @test isequal(IB.axpy_dot!(T(2), x, y1, x, p), IB.axpy_dot!(T(2), x, y2, x, IB.Fast()))
            @test isequal(y1, y2)
        end
        x, y = ones(T, 17), ones(T, 17)
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test isempty(allocations(f, typeof(x), typeof(y), typeof(selected(f, x))))
        end
        @test isempty(allocations(IB.asum, typeof(x), typeof(selected(IB.asum, x))))
        @test isempty(allocations(IB.axpy_dot!, T, typeof(x), typeof(x), typeof(x),
                                  typeof(selected(IB.axpy_dot!, x))))
    end
    # asum takes FAST_ASUM_WIDE_U accumulators from FAST_ASUM_WIDE_BYTES.
    for T in (Float32, ComplexF64)
        t = IB.FAST_ASUM_WIDE_BYTES ÷ sizeof(T)
        for n in (t - 1, t, t + 5)
            x = test_randn(rng, T, n)
            @test isequal(IB.asum(x, IB.Fast()), IB.asum(x, selected(IB.asum, x)))
        end
    end
end

@testitem "Fast level 1: lengths of views with a step range" tags = [:other, :allocation] setup = [TestUtils] begin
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
    # operand takes the default.
    for T in (ComplexF32, Float64), n in (8, 255, 256, 512), st in (1, 2)
        x = test_randn(rng, T, st * n + 1)
        y = test_randn(rng, T, st * n + 1)
        xs, ys = view(x, 2:st:(st * n + 1)), view(y, 2:st:(st * n + 1))
        d = IB.default_algorithm(IB.dotc, xs, ys)
        W, U = typeof(d).parameters
        alg = st == 2 ? d : T <: Complex ? IB.fast_interleaved(T) :
              n % W != 0 ? IB.Masked{W,U}() : d
        @test isequal(IB.dotc(xs, ys, IB.Fast()), IB.dotc(xs, ys, alg))
    end
    x = view(randn(rng, 64), 2:1:63)
    @test isempty(allocations(IB.dotc, typeof(x), typeof(x), typeof(IB.Fast())))
end
