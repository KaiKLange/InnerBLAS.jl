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

@testitem "Fast level 1: alignment peeling of asum and complex dot products" setup = [TestUtils] begin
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
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        e = 64 ÷ sizeof(T)
        d = IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))
        W, U = typeof(d).parameters
        kernels = Any[(IB.asum, IB.PEEL_ASUM_BYTES ÷ sizeof(T))]
        T <: Complex &&
            push!(kernels, (IB.dotc, IB.PEEL_DOT_BYTES ÷ U ÷ sizeof(T)),
                  (IB.dotu, IB.PEEL_DOT_BYTES ÷ U ÷ sizeof(T)))
        for (f, t) in kernels, n in (t - 1, t, t + 1, t + 2W + 3), off in 0:(e - 1)
            x, y = placed(T, n, off), placed(T, n, off)
            args = f === IB.asum ? (x,) : (x, y)
            computed = f(args..., IB.Fast())
            # Below the threshold and for an aligned operand, the default bits.
            (n < t || off == 0) && @test isequal(computed, f(args...))
            if f === IB.asum
                exact = reference_asum(x)
                bound = product_bound(exact, IB.rounding_depth(f, IB.Fast(), T, n), 1,
                                      IB.underflow_weight(f, IB.Fast(), T, n), T)
            else
                exact = f(to_reference(x), to_reference(y))
                bound = product_bound(abs_dot(x, y), IB.rounding_depth(f, IB.Fast(), T, n),
                                      complex_factor(T, 1, 0),
                                      IB.underflow_weight(f, IB.Fast(), T, n), T)
            end
            @test error_ratio(computed, exact, bound) <= 1
            # Exceptional values in the head, at its end, in the masked lanes of
            # its vector and in the tail.
            n >= t || continue
            h = (e - off) % e
            for p in unique(filter(p -> 1 <= p <= n, [1, h, h + 1, W, W + 1, n - W, n]))
                for v in (Inf, NaN), part in (T <: Complex ? (1, 2) : (1,))
                    xv = copyto!(placed(T, n, off), x)
                    c = xv[p]
                    xv[p] = T <: Real ? T(v) : part == 1 ? complex(oftype(real(c), v), imag(c)) :
                            complex(real(c), oftype(real(c), v))
                    a = f === IB.asum ? (xv,) : (xv, y)
                    @test classes_match([f(a..., IB.Fast())], [f(a..., IB.Reference())])
                end
            end
        end
        # Complex operands at different offsets within a cache line take no head.
        if T <: Complex
            n = IB.PEEL_DOT_BYTES ÷ sizeof(T)
            x, y = placed(T, n, 1), placed(T, n, 2)
            @test isequal(IB.dotc(x, y, IB.Fast()), IB.dotc(x, y))
            y = view(collect(y), 1:2:n)
            @test isequal(IB.dotc(view(x, 1:2:n), y, IB.Fast()), IB.dotc(view(x, 1:2:n), y))
        end
    end
    # Real dot products keep the default.
    x, y = placed(Float64, 8192, 3), placed(Float64, 8192, 3)
    @test isequal(IB.dot(x, y, IB.Fast()), IB.dot(x, y))
end

@testitem "Fast level 1: allocation of the peeled paths" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x = view(ones(T, 8192), 2:8192)
        V = typeof(x)
        @test isempty(allocations(IB.asum, V, typeof(IB.Fast())))
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test isempty(allocations(f, V, V, typeof(IB.Fast())))
        end
    end
end
