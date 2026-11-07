# Tests of `copy!`, `swap!` and `fill!`, which are exact: every result is
# compared bit for bit, for every layout and both algorithms.

@testitem "copy!: exact copies" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(60)
    for T in (Float32, Float64, ComplexF32, ComplexF64, BigFloat)
        for n in [collect(0:20); random_sizes(rng, 3, 21, 300)]
            x = T <: BigFloat ? big.(randn(rng, n)) : test_randn(rng, T, n)
            # Signed zeros and a NaN with a payload are copied as they are.
            if n >= 3 && !(T <: BigFloat)
                x[1] = -zero(T)
                x[2] = T <: Complex ?
                       complex(reinterpret(real(T), ~zero(Base.uinttype(real(T)))), 1) :
                       reinterpret(T, ~zero(Base.uinttype(T)))
            end
            for ((_, xv), (_, yv)) in zip(vector_variants(x), reverse(vector_variants(x)))
                fill!(yv, zero(T))
                @test IB.copy!(yv, xv) === yv
                @test bits_equal(collect(yv), x)
                fill!(yv, zero(T))
                IB.copy!(yv, xv, IB.Reference())
                @test bits_equal(collect(yv), x)
            end
            if T <: LinearAlgebra.BlasFloat
                @test bits_equal(IB.copy!(zeros(T, n), x),
                                 BLAS.blascopy!(n, x, 1, zeros(T, n), 1))
            end
        end
    end
    # Mixed element types convert each element as setindex! does.
    y = zeros(Float32, 3)
    IB.copy!(y, [0.1, 1e300, -2.0])
    @test bits_equal(y, Float32[0.1, Inf, -2.0])
    z = zeros(ComplexF64, 2)
    IB.copy!(z, [1.5f0, -0.0f0])
    @test bits_equal(z, ComplexF64[1.5, -0.0])
end

@testitem "swap!: exact exchange" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(61)
    for T in (Float32, Float64, ComplexF32, ComplexF64, BigFloat)
        for n in [collect(0:20); random_sizes(rng, 3, 21, 300)]
            x = T <: BigFloat ? big.(randn(rng, n)) : test_randn(rng, T, n)
            y = T <: BigFloat ? big.(randn(rng, n)) : test_randn(rng, T, n)
            n >= 2 && (x[2] = nan_value(T); y[1] = -zero(T))
            for alg in (nothing, IB.Reference())
                for ((_, xv), (_, yv)) in zip(vector_variants(x),
                                              reverse(vector_variants(y)))
                    r = alg === nothing ? IB.swap!(xv, yv) : IB.swap!(xv, yv, alg)
                    @test r[1] === xv && r[2] === yv
                    @test bits_equal(collect(xv), y) && bits_equal(collect(yv), x)
                end
            end
        end
    end
end

@testitem "fill!: every element" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(62)
    for T in (Float32, Float64, ComplexF32, ComplexF64, BigFloat)
        values = T <: Complex ? (T(1.5, -2), real(T)(-0.0), nan_value(T)) :
                 (T(1.5), -zero(T), nan_value(T))
        for n in [collect(0:20); random_sizes(rng, 3, 21, 300)], a in values
            # The output is NaN-filled, so an element that is not written fails.
            x0 = T <: BigFloat ? fill(big(NaN), n) : nan_filled(T, n)
            for alg in (nothing, IB.Reference()), (_, xv) in vector_variants(x0)
                r = alg === nothing ? IB.fill!(xv, a) : IB.fill!(xv, a, alg)
                @test r === xv
                @test bits_equal(collect(xv), fill(convert(T, a), n))
            end
        end
    end
    # The value is converted once to the element type.
    @test bits_equal(IB.fill!(zeros(Float32, 2), 0.1), Float32[0.1, 0.1])
    @test bits_equal(IB.fill!(zeros(ComplexF64, 2), 2), ComplexF64[2, 2])
    @test bits_equal(IB.fill!(zeros(2), 3 + 0im), [3.0, 3.0])
end

@testitem "copy!, swap!, fill!: errors" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    @test_throws DimensionMismatch IB.copy!(zeros(3), zeros(4))
    @test_throws DimensionMismatch IB.swap!(zeros(3), zeros(4))
    @test_throws ArgumentError IB.copy!(zeros(2), zeros(ComplexF64, 2))
    @test_throws ArgumentError IB.copy!(Float64[], ComplexF64[])
    @test_throws ArgumentError IB.swap!(zeros(2), zeros(Float32, 2))
    @test_throws ArgumentError IB.fill!(zeros(2), 1.0im)
    x = [1, 2]
    @test_throws InexactError IB.fill!(x, 0.5)
    @test x == [1, 2]
    v = view(zeros(4), Base.IdentityUnitRange(2:3))
    @test_throws ArgumentError IB.copy!(v, v)
    @test_throws ArgumentError IB.swap!(v, v)
    @test_throws ArgumentError IB.fill!(v, 0.0)
    # Vectorized needs one BLAS element type for all arrays.
    @test_throws ArgumentError IB.copy!(zeros(2), zeros(Float32, 2), IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.fill!(big.(zeros(2)), 1, IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.swap!([1, 2], [3, 4], IB.Vectorized{2,1}())
end

@testitem "copy!, swap!, fill!: allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        for A in (V, S), B in (V, S)
            @test isempty(allocations(IB.copy!, A, B))
            @test isempty(allocations(IB.swap!, A, B))
        end
        @test isempty(allocations(IB.fill!, V, real(T)))
        @test isempty(allocations(IB.fill!, S, T))
        @test isempty(allocations(IB.copy!, V, Vector{Float32}))
        @test isempty(allocations(IB.fill!, Vector{Int}, Int, IB.Reference))
    end
    x = randn(StableRNG(63), 300)
    @test concurrent_results_match(out -> IB.copy!(out, x), () -> zeros(300), (x,))
    @test concurrent_results_match(out -> IB.fill!(out, 0.25), () -> zeros(300), (x,))
    # swap! writes both arguments; each task owns both.
    y = randn(StableRNG(64), 300)
    function swapped(out)
        a, b = out
        copyto!(a, x)
        copyto!(b, y)
        IB.swap!(a, b)
        return [a; b]
    end
    @test concurrent_results_match(swapped, () -> (zeros(300), zeros(300)), (x, y))
end
