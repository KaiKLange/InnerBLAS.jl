@testitem "arithmetic: promoted Float16 and fused subnormals" tags = [:other] begin
    const IB = InnerBLAS
    a = Float16(244)
    b = Int8(126)
    c = reinterpret(Float16, 0x9138)
    expected = Float16(fma(Float64(a), Float64(b), Float64(c)))
    @test expected == Float16(30736)
    @test IB.fma(a, b, c) === expected
    for update! in (IB.axpy!, (a, x, y) -> IB.axpby!(a, x, one(a), y))
        y = [c]
        update!(a, [b], y)
        @test only(y) === expected
        y = [complex(c, c)]
        update!(a, [complex(b, b)], y)
        @test only(y) === complex(expected, expected)
    end
    a64 = -1.9755843364301585e-162
    b64 = 1.2822690965404757e-162
    @test IB.fma(a64, b64, -0.0) === -nextfloat(0.0)
    @test IB.fma(big"2", big"3", big"4") == 10
end

@testitem "arithmetic: Float16 rounding without the runtime conversion" tags = [:other] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    # `float16_round_odd` rounds to Float32 to odd, then to Float16. It must
    # give the bits of `Float16(x)`, the correctly rounded conversion, for
    # every Float64 except the payload of a NaN.
    same(a, b) = a === b || (isnan(a) && isnan(b))
    rng = StableRNG(4711)
    # Every Float16 value and both neighbors of each midpoint between
    # adjacent values, at the distance of one Float64 ulp and of one Float32
    # ulp, and the midpoint itself.
    values = Float64[]
    for u in 0x0000:0x7bff
        h = reinterpret(Float16, u)
        lo = Float64(h)
        hi = Float64(nextfloat(h))
        mid = (lo + hi) / 2
        f = Float64(eps(Float32(mid)))
        append!(values, (lo, mid, prevfloat(mid), nextfloat(mid), mid - f, mid + f,
                         mid - f / 2, mid + f / 2, hi))
    end
    # The overflow threshold 65520, Float32 overflow, the subnormal range of
    # both formats, and the special values.
    append!(values, (65504.0, 65519.99999999999, 65520.0, 65520.00000000001,
                     Float64(floatmax(Float32)), nextfloat(Float64(floatmax(Float32))),
                     prevfloat(Inf), 1e300, 2.0^-24, 2.0^-25, nextfloat(2.0^-25),
                     prevfloat(2.0^-25), 3 * 2.0^-26, 2.0^-149, 2.0^-150, 2.0^-151,
                     1e-300, nextfloat(0.0), 0.0, Inf, NaN))
    # Random bit patterns over the whole Float64 range and over the range
    # that Float16 represents.
    append!(values, reinterpret.(Float64, rand(rng, UInt64, 100_000)))
    append!(values, ldexp.(1 .+ rand(rng, 100_000), rand(rng, -30:17, 100_000)))
    append!(values, -values)
    @test count(v -> !same(IB.float16_round_odd(v), Float16(v)), values) == 0
    @test count(v -> !same(IB.float16_round(v), Float16(v)), values) == 0
    # The fused Float16 operation against its definition: the Float64 fma
    # rounded to Float16, for random bit patterns, values near rounding
    # boundaries and every special value.
    specials = Float16[0, -0.0, 1, -1, Inf, -Inf, NaN, floatmax(Float16), -floatmax(Float16),
                       nextfloat(Float16(0)), -nextfloat(Float16(0)), floatmin(Float16),
                       prevfloat(floatmin(Float16)), Float16(1.0009765625), Float16(2048)]
    triples = vec(NTuple{3,Float16}[(a, b, c) for a in specials, b in specials, c in specials])
    for _ in 1:200_000
        push!(triples, Tuple(reinterpret.(Float16, rand(rng, UInt16, 3))))
    end
    for a in Float16.(1:2048), e in -14:15
        c = Float16(ldexp(1.0, e))
        for s in (c, -c, nextfloat(c), prevfloat(c))
            push!(triples, (a, Float16(1.0009765625), s))
        end
    end
    mismatches = count(triples) do (a, b, c)
        !same(IB.fma(a, b, c), Float16(fma(Float64(a), Float64(b), Float64(c))))
    end
    @test mismatches == 0
end

@testitem "arithmetic: Boolean outputs reject before writes" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Bool, Complex{Bool})
        x = T[true, true]
        y = T[false, true]
        for call in (
            y -> IB.axpy!(true, x, y),
            y -> IB.axpby!(true, x, true, y),
            y -> IB.gemv!('N', true, T[1 0; 1 1], x, true, y),
            y -> IB.trmv!('L', 'N', 'N', T[1 0; 1 1], y),
        )
            out = copy(y)
            @test_throws ArgumentError call(out)
            @test out == y
        end
        for call in (
            A -> IB.ger!(true, x, x, A),
            A -> IB.gemm!(true, T[1 0; 1 1], T[1 0; 1 1], true, A),
        )
            A = T[0 1; 1 0]
            before = copy(A)
            @test_throws ArgumentError call(A)
            @test A == before
        end
    end
end

@testitem "rotg: finite inputs with overflowing norm" tags = [:other] begin
    for T in (Float16, Float32, Float64)
        for a in (floatmax(T), -floatmax(T)), b in (floatmax(T), -floatmax(T))
            c, s, r = InnerBLAS.rotg(a, b)
            @test isinf(r)
            @test isfinite(c) && isfinite(s)
            @test abs(Float64(c)^2 + Float64(s)^2 - 1) <= 4eps(T)
            @test abs(Float64(c) * sign(b) - Float64(s) * sign(a)) <= 4eps(T)
        end
    end
end

@testitem "rotg: Float16 scaled rotations" tags = [:other] begin
    using Random, StableRNGs
    rng = StableRNG(917)
    eta = nextfloat(Float16(0))
    pairs = [(ComplexF16(0, eta), ComplexF16(127eta, 255eta))]
    for exponent in -24:15, j in 1:12
        scale = ldexp(1.0, exponent)
        a = ComplexF16(scale * randn(rng), scale * randn(rng))
        b = ComplexF16(scale * randn(rng), scale * randn(rng))
        isfinite(a) && isfinite(b) && push!(pairs, (a, b))
    end
    for (a, b) in pairs
        c, s, r = InnerBLAS.rotg(a, b)
        ah, bh, sh = ComplexF64(a), ComplexF64(b), ComplexF64(s)
        ch = Float64(c)
        @test abs(ch^2 + abs2(sh) - 1) <= 8eps(Float16)
        @test abs(ch * bh - conj(sh) * ah) <= 8eps(Float16) * hypot(abs(ah), abs(bh))
        if isfinite(r)
            @test abs(ch * ah + sh * bh - ComplexF64(r)) <=
                8eps(Float16) * hypot(abs(ah), abs(bh)) + Float64(eta)
        end
    end
end

@testitem "arithmetic: accumulator tuple replacement" tags = [:other, :allocation] begin
    using SIMD
    const IB = InnerBLAS
    function check_replacement(::Val{N}, ::Type{T}) where {N,T}
        t = ntuple(i -> T(i), Val(N))
        v = T(-1)
        output = Ref(t)
        for i in 1:N
            result = @inferred IB.tuple_replace(t, v, i)
            @test all(j -> result[j] === (j == i ? v : t[j]), 1:N)
            @test (@allocated output[] = IB.tuple_replace(t, v, i)) == 0
            @test output[] === result
        end
        @test_throws BoundsError IB.tuple_replace(t, v, 0)
        @test_throws BoundsError IB.tuple_replace(t, v, N + 1)
    end
    for N in (1, 4, 32, 33, 64), T in (Float64, Vec{4,Float32}, Vec{8,Int64})
        check_replacement(Val(N), T)
    end
end

@testitem "arithmetic: exact zero, one and real tests" tags = [:other] setup = [TestUtils] begin
    # A number with a component beside its real part that is neither Real
    # nor Complex takes the generic test: zero of the difference from its
    # real part.
    struct Pair2 <: Number
        a::Float64
        b::Float64
    end
    Base.real(p::Pair2) = p.a
    Base.isreal(p::Pair2) = iszero(p.b)
    InnerBLAS.exact_zero(p::Pair2) = iszero(p.a) & iszero(p.b)
    @test InnerBLAS.exact_real(Pair2(1.0, 0.0))
    @test !InnerBLAS.exact_real(Pair2(1.0, 2.0))
    # A number type with the conversion interface alone, without
    # subtraction or promotion: a real scalar of a public call.
    struct WrappedScalar <: Number
        value::Float64
    end
    Base.zero(::Type{WrappedScalar}) = WrappedScalar(0.0)
    Base.real(a::WrappedScalar) = a.value
    Base.isreal(::WrappedScalar) = true
    Base.convert(::Type{Float64}, a::WrappedScalar) = a.value
    @test InnerBLAS.axpy!(WrappedScalar(2.0), [1.0], [3.0], InnerBLAS.Reference()) == [5.0]
    @test InnerBLAS.axpy!(WrappedScalar(2.0), [1.0], [3.0]) == [5.0]
    const IB = InnerBLAS
    # For the types of Base the tests are iszero, isone and isreal, with
    # signed zeros equal to zero.
    for a in (0.0, -0.0, 0.0f0)
        @test IB.exact_zero(a) && !IB.exact_one(a) && IB.exact_real(a)
        @test IB.exact_zero(complex(a, -a)) && IB.exact_real(complex(a, -a))
    end
    @test IB.exact_one(1.0) && IB.exact_one(1.0f0) && !IB.exact_zero(1.0)
    @test IB.exact_one(1.0 - 0.0im) && !IB.exact_one(1.0 + 1e-300im) && !IB.exact_one(-1.0 + 0im)
    @test !IB.exact_zero(1e-300 + 0.0im) && !IB.exact_zero(0.0 + 1e-300im)
    @test IB.exact_real(2.0 + 0.0im) && IB.exact_real(2.0 - 0.0im) && !IB.exact_real(2.0 + 1e-300im)
    @test IB.exact_zero(0) && IB.exact_one(1) && IB.exact_one(1 // 1) && !IB.exact_zero(NaN)
    @test !IB.drops_components(Float64, Float32) && !IB.drops_components(Int, Float64)
    # A number type whose conversion to the compute type drops a component
    # raises before any element is written.
    struct Tagged <: Real
        value::Float64
        tag::Float64
    end
    Base.Float64(a::Tagged) = a.value
    Base.convert(::Type{Float64}, a::Tagged) = a.value
    Base.promote_rule(::Type{Tagged}, ::Type{Float64}) = Float64
    IB.drops_components(::Type{Tagged}, ::Type{R}) where {R<:AbstractFloat} = true
    x, y = [1.0, 2.0], [3.0, 4.0]
    y0 = copy(y)
    @test_throws ArgumentError IB.axpy!(Tagged(2.0, 1.0), x, y)
    @test y == y0
    C = [1.0 2.0; 3.0 4.0]
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, C, C, Tagged(0.0, 1.0), C)
    @test_throws ArgumentError IB.scal!(Tagged(1.0, 0.0), x)
    @test x == [1.0, 2.0]
    @test occursin("components", sprint(showerror,
                                        try IB.scal!(Tagged(1.0, 0.0), x) catch e; e end))
end
