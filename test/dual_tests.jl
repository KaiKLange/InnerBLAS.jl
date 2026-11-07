# Dual numbers through the reference kernels with a local test type.
# `TestDual` is a real number with a value and
# one tangent. Its `==`, `iszero` and `isone` read the value only, as the
# fallbacks of Base do for a dual type; `exact_zero` and `exact_one` read
# both fields, so a scalar with a zero value and a nonzero tangent takes no
# quick path; and `drops_components` is true for every floating-point
# compute type, so a dual scalar with primal arrays is rejected before any
# write.
#
# The contract (doc/design.md, section 2): the order of the tangent
# arithmetic is fixed by the scalar operations of the dual type, here
# `fma(a, b, c) = (fma(a.v, b.v, c.v), fma(a.v, b.t, fma(a.t, b.v, c.t)))`,
# and the kernels apply those operations in the documented order of the
# reference kernels. The promise covers the dual execution itself: the bits
# of a value are not those of a separate value-only call when a scalar with
# a zero value and a nonzero tangent skips a quick path that the value-only
# call takes, so the value comparison below uses finite operands, for which
# `fma(0, x, y)` is `y` exactly.

@testsetup module DualType
using InnerBLAS
export TestDual, value, tangent, dual_randn

struct TestDual <: Real
    v::Float64
    t::Float64
end
TestDual(x::TestDual) = x
TestDual(x::Real) = TestDual(Float64(x), 0.0)
Base.promote_rule(::Type{TestDual}, ::Type{<:Real}) = TestDual
Base.convert(::Type{TestDual}, x::Real) = TestDual(x)
Base.:+(a::TestDual, b::TestDual) = TestDual(a.v + b.v, a.t + b.t)
Base.:-(a::TestDual, b::TestDual) = TestDual(a.v - b.v, a.t - b.t)
Base.:-(a::TestDual) = TestDual(-a.v, -a.t)
Base.:*(a::TestDual, b::TestDual) = TestDual(a.v * b.v, fma(a.v, b.t, a.t * b.v))
Base.:/(a::TestDual, b::TestDual) = TestDual(a.v / b.v, (a.t * b.v - a.v * b.t) / b.v^2)
Base.fma(a::TestDual, b::TestDual, c::TestDual) =
    TestDual(fma(a.v, b.v, c.v), fma(a.v, b.t, fma(a.t, b.v, c.t)))
Base.zero(::Type{TestDual}) = TestDual(0.0, 0.0)
Base.one(::Type{TestDual}) = TestDual(1.0, 0.0)
# The value alone, as the fallbacks of Base read a dual number.
Base.iszero(a::TestDual) = iszero(a.v)
Base.isone(a::TestDual) = isone(a.v)
Base.:(==)(a::TestDual, b::TestDual) = a.v == b.v
Base.:<(a::TestDual, b::TestDual) = a.v < b.v
Base.abs(a::TestDual) = TestDual(abs(a.v), flipsign(a.t, a.v))
Base.isnan(a::TestDual) = isnan(a.v)
Base.isinf(a::TestDual) = isinf(a.v)
Base.isfinite(a::TestDual) = isfinite(a.v)
Base.Float64(a::TestDual) = a.v
Base.hash(a::TestDual, h::UInt) = hash((a.v, a.t), h)
# Every field.
InnerBLAS.exact_zero(a::TestDual) = iszero(a.v) & iszero(a.t)
InnerBLAS.exact_one(a::TestDual) = isone(a.v) & iszero(a.t)
InnerBLAS.drops_components(::Type{TestDual}, ::Type{R}) where {R<:AbstractFloat} = true

value(a::TestDual) = a.v
tangent(a::TestDual) = a.t
value(A::AbstractArray) = value.(A)
tangent(A::AbstractArray) = tangent.(A)
dual_randn(rng, dims...) = [TestDual(randn(rng), randn(rng)) for _ in CartesianIndices(dims)]
end

@testitem "dual: tangents propagate through the reference kernels" tags = [:other] setup = [
    TestUtils, DualType,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1701)
    worst = WorstRatios()
    T = TestDual
    R = BigFloat
    # A dual scalar with a zero value takes no quick path, and one with a
    # value of one takes no quick path either: its tangent still scales.
    scalars = (TestDual(0.0, 1.0), TestDual(1.0, 1.0))
    # The exact tangent of a product α op(A) x + β y, in BigFloat, and the
    # magnitudes of its terms: the derivative is the sum of the products
    # with one factor replaced by its tangent.
    big(A) = R.(A)
    function tangent_terms(α, β, A, x, y)
        αv, αt, βv, βt = big(α.v), big(α.t), big(β.v), big(β.t)
        Av, At, xv, xt = big(value(A)), big(tangent(A)), big(value(x)), big(tangent(x))
        exact = αt .* (Av * xv) .+ αv .* (At * xv .+ Av * xt)
        S = abs(αt) .* (abs.(Av) * abs.(xv)) .+
            abs(αv) .* (abs.(At) * abs.(xv) .+ abs.(Av) * abs.(xt))
        if y !== nothing
            yv, yt = big(value(y)), big(tangent(y))
            exact = exact .+ βt .* yv .+ βv .* yt
            S = S .+ abs(βt) .* abs.(yv) .+ abs(βv) .* abs.(yt)
        end
        return exact, S
    end
    # The tangent of a product kernel has the depth of the value plus the
    # two further roundings of each tangent term.
    tangent_bound(S, D) = product_bound(S, 2D + 2, 1, 0, Float64)
    # The values against the value-only call: bit for bit, except that a
    # scalar with a zero value and a nonzero tangent computes `0 * y`, whose
    # zero can be negative where the value-only call writes a positive zero
    # (doc/design.md, section 2); then the values are compared as numbers.
    function values_match(r, ref, α, β)
        iszero(α.v) && (β === nothing || iszero(β.v)) && return value(r) == ref
        return bits_equal(value(r), ref)
    end
    for (m, n, k) in ((1, 1, 1), (3, 2, 4), (5, 7, 6), (8, 8, 20)), α in scalars, β in scalars
        x, y = dual_randn(rng, n), dual_randn(rng, m)
        A = dual_randn(rng, m, n)
        # axpy!, axpby! and scal! on vectors of one length.
        v, w = dual_randn(rng, n), dual_randn(rng, n)
        r = IB.axpy!(α, v, copy(w))
        @test values_match(r, IB.axpy!(α.v, value(v), value(w), IB.Reference()), α, TestDual(1.0, 0.0))
        exact, S = tangent_terms(α, TestDual(1.0, 0.0), reshape(v, n, 1), [TestDual(1.0, 0.0)], w)
        D = IB.rounding_depth(IB.axpy!, IB.Reference(), Float64, n)
        @test record!(worst, (:axpy, α, β), error_ratio(tangent(r), vec(exact), tangent_bound(vec(S), D))) <= 1
        r = IB.axpby!(α, v, β, copy(w))
        @test values_match(r, IB.axpby!(α.v, value(v), β.v, value(w), IB.Reference()), α, β)
        exact, S = tangent_terms(α, β, reshape(v, n, 1), [TestDual(1.0, 0.0)], w)
        D = IB.rounding_depth(IB.axpby!, IB.Reference(), Float64, n)
        @test record!(worst, (:axpby, α, β), error_ratio(tangent(r), vec(exact), tangent_bound(vec(S), D))) <= 1
        r = IB.scal!(α, copy(w))
        @test values_match(r, IB.scal!(α.v, value(w), IB.Reference()), α, nothing)
        exact, S = tangent_terms(α, TestDual(0.0, 0.0), reshape(w, n, 1), [TestDual(1.0, 0.0)], nothing)
        D = IB.rounding_depth(IB.scal!, IB.Reference(), Float64, n)
        @test record!(worst, (:scal, α, β), error_ratio(tangent(r), vec(exact), tangent_bound(vec(S), D))) <= 1
        # gemv! with every transpose flag.
        for trans in ('N', 'T', 'C')
            Aop = trans == 'N' ? A : permutedims(A)
            r = IB.gemv!(trans, α, Aop, x, β, copy(y))
            @test values_match(r, IB.gemv!(trans, α.v, value(Aop), value(x), β.v, value(y),
                                           IB.Reference()), α, β)
            exact, S = tangent_terms(α, β, A, x, y)
            D = IB.rounding_depth(IB.gemv!, IB.Reference(), Float64, m, n)
            @test record!(worst, (:gemv, trans, α, β),
                          error_ratio(tangent(r), exact, tangent_bound(S, D))) <= 1
        end
        # ger!, geru! and gerc!: A + α y xᵀ.
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            r = f(α, y, x, copy(A))
            @test values_match(r, f(α.v, value(y), value(x), value(A), IB.Reference()), α,
                               TestDual(1.0, 0.0))
            exact, S = tangent_terms(α, TestDual(1.0, 0.0), reshape(y, m, 1), [TestDual(1.0, 0.0)],
                                     nothing)
            exact = exact * transpose(big(value(x))) .+ α.v .* (big(value(y)) * transpose(big(tangent(x)))) .+
                    big(tangent(A))
            S = S * transpose(abs.(big(value(x)))) .+
                abs(α.v) .* (abs.(big(value(y))) * transpose(abs.(big(tangent(x))))) .+ abs.(big(tangent(A)))
            D = IB.rounding_depth(f, IB.Reference(), Float64, m, n)
            @test record!(worst, (nameof(f), α, β),
                          error_ratio(tangent(r), exact, tangent_bound(S, D))) <= 1
        end
        # gemm!, syrk! and herk!: with an inner dimension k.
        B = dual_randn(rng, k, m)
        C = dual_randn(rng, m, m)
        r = IB.gemm!('T', 'N', α, B, B, β, copy(C))
        @test values_match(r, IB.gemm!('T', 'N', α.v, value(B), value(B), β.v, value(C),
                                       IB.Reference()), α, β)
        exact, S = tangent_terms(α, β, permutedims(B), B, C)
        D = IB.rounding_depth(IB.gemm!, IB.Reference(), Float64, m, m, k)
        @test record!(worst, (:gemm, α, β), error_ratio(tangent(r), exact, tangent_bound(S, D))) <= 1
        for (f, uplo) in ((IB.syrk!, 'U'), (IB.herk!, 'L'))
            r = f(uplo, 'T', α, B, β, copy(C))
            ref = f(uplo, 'T', α.v, value(B), β.v, value(C), IB.Reference())
            rows(j) = uplo == 'U' ? (1:j) : (j:m)
            D = IB.rounding_depth(f, IB.Reference(), Float64, m, k)
            for j in 1:m, i in rows(j)
                @test values_match(r[i, j], ref[i, j], α, β)
                @test record!(worst, (nameof(f), α, β),
                              error_ratio(tangent(r[i, j]), exact[i, j], tangent_bound(S[i, j], D))) <= 1
            end
        end
        # An exactly zero β does not read the output.
        r = IB.gemv!('N', α, A, x, TestDual(0.0, 0.0), fill(TestDual(NaN, NaN), m))
        @test all(isfinite, value(r)) && all(isfinite, tangent(r))
        r = IB.axpby!(α, v, TestDual(0.0, 0.0), fill(TestDual(NaN, NaN), n))
        @test all(isfinite, value(r)) && all(isfinite, tangent(r))
        r = IB.gemm!('T', 'N', α, B, B, TestDual(0.0, 0.0), fill(TestDual(NaN, NaN), m, m))
        @test all(isfinite, value(r)) && all(isfinite, tangent(r))
    end
    report(worst, "dual tangents")
end

@testitem "dual: rejections before any write" tags = [:other] setup = [TestUtils, DualType] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(1702)
    x, y = randn(rng, 4), randn(rng, 4)
    A = randn(rng, 4, 4)
    α = TestDual(1.0, 1.0)
    # A dual scalar with primal arrays: its tangent has no place in the
    # compute type.
    for f in ((y) -> IB.axpy!(α, x, y), (y) -> IB.axpby!(α, x, 1.0, y),
              (y) -> IB.axpby!(1.0, x, α, y), (y) -> IB.scal!(α, y),
              (y) -> IB.gemv!('N', α, A, x, 1.0, y), (y) -> IB.rot!(x, y, 1.0, α),
              (y) -> IB.rot!(x, y, α, 1.0))
        y1 = copy(y)
        @test_throws ArgumentError f(y1)
        @test bits_equal(y1, y)
    end
    for f in ((C) -> IB.ger!(α, x, y, C), (C) -> IB.gemm!('N', 'N', α, A, A, 1.0, C),
              (C) -> IB.syrk!('U', 'N', α, A, 1.0, C), (C) -> IB.trsm!('L', 'U', 'N', 'N', α, A, C))
        C1 = copy(A)
        @test_throws ArgumentError f(C1)
        @test bits_equal(C1, A)
    end
    # Solves and norms of a dual type are not supported.
    d = dual_randn(rng, 4)
    Ad = dual_randn(rng, 4, 4)
    for f in ((v) -> IB.trsv!('U', 'N', 'N', Ad, v), (v) -> IB.trsm!('L', 'U', 'N', 'N', one(TestDual), Ad, reshape(v, 4, 1)))
        v = copy(d)
        @test_throws ArgumentError f(v)
        @test bits_equal(v, d)
    end
    @test_throws ArgumentError IB.nrm2(d)
    @test_throws ArgumentError IB.rotg(d[1], d[2])
    # The products of a dual type run; their support is the generic path.
    @test IB.trmv!('U', 'N', 'N', Ad, copy(d)) isa Vector{TestDual}
end
