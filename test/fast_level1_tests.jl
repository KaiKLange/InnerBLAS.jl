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
