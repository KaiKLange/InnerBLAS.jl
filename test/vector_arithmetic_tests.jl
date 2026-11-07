# The vector forms of the scalar orders, lane by lane, against the written
# models: `split_scale` and `split_axpy` (`scale`, `fma_axpy`), `split_fma`
# and the eight forms of `tile_fma` (`fma_dot`), and `divide_parts`
# (`divide`). The lanes hold signed zeros, infinities, NaN, subnormals and
# normal values, so that every special case of the IEEE operations passes
# through the same operations in the vector and the scalar form. The sign and
# payload of a NaN are not compared.

@testsetup module LaneCases
using InnerBLAS, Random, SIMD
const IB = InnerBLAS
export lane_values, special_lanes, lanes, WIDTHS

const WIDTHS = ((Float32, 8), (Float64, 4))

# The special values of a real type, with values near the extremes of the
# exponent range.
function special_lanes(::Type{R}) where {R}
    η = nextfloat(zero(R))
    return R[0, -0.0, Inf, -Inf, NaN, η, -η, 3η, floatmin(R), -floatmin(R), floatmax(R),
             -floatmax(R), 1, -1, 1.5, -2.25, 1 + eps(R), prevfloat(one(R)), 2^-20, -2^30]
end

# The complex numbers whose parts are the lanes of two vectors.
lanes(re::Vec, im::Vec) = collect(complex.(Tuple(re), Tuple(im)))

# `n` vectors of `W` lanes: each lane a special value with probability 1/2
# and a normal random value otherwise.
function lane_values(rng, ::Type{R}, ::Val{W}, n) where {R,W}
    specials = special_lanes(R)
    draw() = rand(rng) < 0.5 ? rand(rng, specials) : R(randn(rng))
    return [Vec{W,R}(ntuple(_ -> draw(), Val(W))) for _ in 1:n]
end
end

@testitem "vector arithmetic: split scale and axpy follow the scalar orders" tags = [:other] setup = [
    TestUtils, LaneCases,
] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2026)
    for (R, W) in WIDTHS
        V = Vec{W,R}
        scalars = (R(0.75), R(-0.0), R(0), R(Inf), Complex{R}(0.5, -0.25),
                   Complex{R}(0, 1), Complex{R}(Inf, 1), Complex{R}(NaN, 0))
        for _ in 1:25, α in scalars
            xr, xi, yr, yi = lane_values(rng, R, Val(W), 4)
            x, y = lanes(xr, xi), lanes(yr, yi)
            tr, ti = IB.split_scale(α, yr, yi)
            @test bits_equal(lanes(tr, ti), scale_written.(α, y); nan_bits=false)
            ur, ui = IB.split_axpy(α, xr, xi, yr, yi)
            @test bits_equal(lanes(ur, ui), fma_axpy_written.(α, x, y); nan_bits=false)
        end
    end
end

@testitem "vector arithmetic: split and tile products follow fma_dot" tags = [:other] setup = [
    TestUtils, LaneCases,
] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2027)
    for (R, W) in WIDTHS
        for _ in 1:25
            sr, si, ar, ai, br, bi = lane_values(rng, R, Val(W), 6)
            s, a, b = lanes(sr, si), lanes(ar, ai), lanes(br, bi)
            for conj_a in (false, true)
                tr, ti = IB.split_fma(Val(conj_a), sr, si, ar, ai, br, bi)
                expected = fma_dot_written.(s, conj_a ? conj.(a) : a, b)
                @test bits_equal(lanes(tr, ti), expected; nan_bits=false)
            end
            # The vector operand `a` and the broadcast operand `b`, conjugated
            # as the form states; with SWAP the broadcast operand is the first
            # factor. The exchanged form gives the same operations with the
            # operands exchanged.
            for CV in (false, true), CU in (false, true), SWAP in (false, true)
                form = IB.TileProduct{CV,CU,SWAP}()
                tr, ti = IB.tile_fma(form, sr, si, ar, ai, br, bi)
                v = CV ? conj.(a) : a
                u = CU ? conj.(b) : b
                expected = SWAP ? fma_dot_written.(s, u, v) : fma_dot_written.(s, v, u)
                @test bits_equal(lanes(tr, ti), expected; nan_bits=false)
                @test IB.exchanged(form) === IB.TileProduct{CU,CV,!SWAP}()
                tr, ti = IB.tile_fma(IB.exchanged(form), sr, si, br, bi, ar, ai)
                @test bits_equal(lanes(tr, ti), expected; nan_bits=false)
            end
        end
    end
end

@testitem "vector arithmetic: divide_parts follows divide" tags = [:other] setup = [
    TestUtils, LaneCases,
] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2028)
    for (R, W) in WIDTHS
        V = Vec{W,R}
        # Divisors in both branches of Smith's algorithm, with equal parts,
        # and with an infinite or zero part.
        divisors = (Complex{R}(3, -0.5), Complex{R}(0.25, 4), Complex{R}(2, 2),
                    Complex{R}(-2, 2), Complex{R}(0, 1), Complex{R}(1, 0), Complex{R}(Inf, 1),
                    Complex{R}(1, Inf), Complex{R}(floatmax(R), 1), Complex{R}(1, floatmin(R)),
                    Complex{R}(nextfloat(zero(R)), 1))
        for _ in 1:10, a in divisors
            tr1, ti1, tr2, ti2 = lane_values(rng, R, Val(W), 4)
            parts = IB.divide_parts(V, (tr1, tr2), (ti1, ti2), a)
            for (r, (tr, ti)) in enumerate(((tr1, ti1), (tr2, ti2)))
                t = lanes(tr, ti)
                @test bits_equal(lanes(parts[r]...), written_divide.(t, a); nan_bits=false)
                @test bits_equal(IB.divide.(t, a), written_divide.(t, a); nan_bits=false)
            end
        end
    end
end
