# Tests of `axpy_dot!`: the update has the bits of `axpy!` and the result
# those of `dotc` on the updated vector, for every algorithm, size, layout,
# scalar and element type, with `z === y` and `z` aliasing `x`; the quick
# path of α = 0; mixed types; the errors before any write and allocation.

@testitem "axpy_dot!: the bits of axpy! followed by dotc" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3701)
    strided(v) = view(repeat(v; inner=2), 1:2:(2length(v)))
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16)
        R = real(T)
        dflt = IB.default_algorithm(IB.dotc, T)
        algs = Any[nothing, IB.Reference()]
        if IB.is_blas_type(T)
            W, U = typeof(dflt).parameters
            append!(algs, [dflt, IB.Vectorized{W,1}(), IB.Vectorized{4,3}()])
            sizes = [collect(0:(3 * U * W)); 1001]
        else
            push!(algs, IB.Widened{Float64}(IB.Reference()))
            sizes = [0:20; 257]
        end
        scalars = T <: Complex ? (T(0.5), R(2), T(0.25 - 0.75im), zero(T)) : (T(0.5), one(T), zero(T))
        for n in sizes, alg in algs, α in scalars
            x0, y0, z0 = test_randn(rng, T, n), test_randn(rng, T, n), test_randn(rng, T, n)
            for (lx, ly, lz) in ((copy, copy, copy), (strided, strided, strided),
                                 (copy, copy, strided), (strided, copy, copy)), same in (false, true)

                x, y = lx(x0), ly(y0)
                z = same ? y : lz(z0)
                expected_y = copy(y0)
                single = alg isa IB.Widened ? alg : IB.Reference()
                IB.axpy!(α, x0, expected_y, single)
                expected_z = same ? expected_y : z0
                expected = alg === nothing ? IB.dotc(expected_z, expected_y) :
                           IB.dotc(expected_z, expected_y, alg)
                got = alg === nothing ? IB.axpy_dot!(α, x, y, z) : IB.axpy_dot!(α, x, y, z, alg)
                @test bits_equal(got, expected)
                @test bits_equal(collect(y), expected_y)
            end
        end
    end
end

@testitem "axpy_dot!: aliases, quick paths and mixed types" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3702)
    for T in (Float64, ComplexF32), n in (0, 5, 70)
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        # z aliases x, which is only read.
        y1 = copy(y)
        expected_y = IB.axpy!(2, x, copy(y))
        @test bits_equal(IB.axpy_dot!(2, x, y1, x), IB.dotc(x, expected_y))
        @test bits_equal(y1, expected_y)
        # α = 0 reads neither x nor writes y.
        y2 = copy(y)
        @test bits_equal(IB.axpy_dot!(0, fill(T(NaN), n), y2, x), IB.dotc(x, y))
        @test bits_equal(y2, y)
        n == 0 && @test IB.axpy_dot!(1, x, copy(y), x) === zero(T)
    end
    # A narrower y rounds each updated element, and the dot product reads the
    # stored values.
    x, z = randn(rng, 9), randn(rng, 9)
    y = randn(rng, Float32, 9)
    expected_y = IB.axpy!(1 / 3, x, copy(y))
    @test IB.default_algorithm(IB.axpy_dot!, x, y, z) === IB.Reference()
    @test bits_equal(IB.axpy_dot!(1 / 3, x, y, z), IB.dotc(z, expected_y))
    @test bits_equal(y, expected_y)
    # A widened algorithm widens the update and its α as well: α = 1e-8 is
    # zero in Float16 but not in Float32.
    W = IB.Widened{Float32}(IB.Reference())
    h, yh = Float16[65504], Float16[0]
    @test IB.axpy_dot!(1e-8, h, copy(yh), h) == 0 && IB.axpy!(1e-8, h, copy(yh)) == yh
    yw = copy(yh)
    r = IB.axpy_dot!(1e-8, h, yw, h, W)
    @test bits_equal(yw, IB.axpy!(1e-8, h, copy(yh), W)) && yw[1] > 0
    @test bits_equal(r, IB.dotc(h, yw, W))
    # The defaults are those of dotc.
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16)
        @test IB.default_algorithm(IB.axpy_dot!, T) === IB.default_algorithm(IB.dotc, T)
    end
    # The accuracy of the result: the bound of dotc on the updated vector,
    # against the exact value and against BLAS.
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 7, 100, 3000)
        x, y, z = test_randn(rng, T, n), test_randn(rng, T, n), test_randn(rng, T, n)
        for alg in (IB.Reference(), IB.default_algorithm(IB.axpy_dot!, x, y, z))
            y1 = copy(y)
            r = IB.axpy_dot!(T(0.5), x, y1, z, alg)
            S = abs_dot(z, y1)
            D = IB.rounding_depth(IB.dotc, alg, T, n)
            μ = IB.underflow_weight(IB.dotc, alg, T, n)
            bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
            ratio = error_ratio(r, dot(to_reference(z), to_reference(y1)), bound)
            @test record!(worst, (T, nameof(typeof(alg))), ratio) <= 1
            ratio = error_ratio(r, to_reference(dot(z, y1)), library_bound(S, D, n, T))
            @test record!(worst, (T, :BLAS), ratio) <= 1
        end
    end
    report(worst, "axpy_dot!")
end

@testitem "axpy_dot!: errors before any write and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        x, y, z = ones(T, 4), ones(T, 4), ones(T, 4)
        yc = copy(y)
        @test_throws DimensionMismatch IB.axpy_dot!(1, ones(T, 3), yc, z)
        @test_throws DimensionMismatch IB.axpy_dot!(1, x, yc, ones(T, 5))
        @test_throws ArgumentError IB.axpy_dot!(1, x, yc, ones(Float16, 4), IB.Vectorized{4,2}())
        @test_throws ArgumentError IB.axpy_dot!(1, x, yc, z, IB.Widened{Float64}(IB.Vectorized{4,2}()))
        @test_throws ArgumentError IB.axpy_dot!(1, x, yc, z, IB.default_algorithm(IB.gemm!, T))
        T <: Real && @test_throws ArgumentError IB.axpy_dot!(1im, x, yc, z)
        T <: Complex && @test_throws ArgumentError IB.axpy_dot!(1, x, real.(yc), z)
        @test_throws ArgumentError IB.axpy_dot!(1, x, zeros(Int, 4), z)
        @test yc == y
        V = Vector{T}
        @test isempty(allocations(IB.axpy_dot!, T, V, V, V))
        @test isempty(allocations(IB.axpy_dot!, real(T), V, V, V))
        @test isempty(allocations(IB.axpy_dot!, T, V, V, V, typeof(IB.Reference())))
        S = typeof(view(ones(T, 8), 1:2:8))
        @test isempty(allocations(IB.axpy_dot!, T, S, S, S))
    end
end
