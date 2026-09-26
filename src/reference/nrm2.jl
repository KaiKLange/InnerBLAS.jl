# Reference kernel of `nrm2`.
#
# Evaluation: the LAPACK 3.10 algorithm (Anderson 2017), in one pass for
# i = 1, ..., n over the real components, converted to the real result type R.
# Components above `t_big` are scaled by `s_big` and their squares added to
# `a_big`, components below `t_sml` are scaled by `s_sml` and added to `a_sml`,
# the others are added unscaled to `a_med`, each with `a = fma(v, v, a)`. The
# accumulators are then combined as in LAPACK's `dnrm2`, with `a_med` added to
# `a_big` by `fma(a_med * s_big, s_big, a_big)`. The thresholds and scale
# factors are powers of two computed from the precision and exponent range of
# R (theory, section "The Euclidean norm"). The scalings of the components are
# exact, and a square in `a_sml` that is subnormal is a multiple of the
# smallest subnormal number, so the accumulation does not underflow. A NaN
# component gives NaN; otherwise an infinite component gives Inf.
#
# Rounding depth. With m real components (m = n for a real and 2n for a
# complex type), `D = m + 5` bounds the relative error as `γ(D) r`. Each
# accumulator's value is its exact sum of squares times a product of at most
# m rounding factors (1 + δ)^±1. The worst case combines `a_med` and `a_sml`,
# each with at most m - 1 terms: their square roots, the quotient of the
# smaller by the larger, its square, the sum with one, the square of the
# larger and the product give the sum of squares with at most 2m + 6 factors,
# and the final square root halves that count and adds one: m + 4. The last
# rounding covers the relative effect of the underflows that the combination
# can produce in the quotient, its square and `a_med * s_big`, each far below
# the unit roundoff, and of the small accumulator that is discarded when
# `a_big` is nonzero.
#
# Underflow: the only absolute errors are one subnormal rounding of
# `sqrt(a_sml) / s_sml`, either the result or the smaller root of the combined
# case, whose error reaches the result with a factor at most one. So `μ = 1`.

function nrm2_kernel(::Reference, ::Layout, x::AbstractVector)
    R = nrm2_result_type(x)
    tsml, tbig, ssml, sbig = nrm2_constants(R)
    asml = amed = abig = zero(R)
    @inbounds for i in eachindex(x)
        for a in real_components(x[i])
            ax = abs(convert(R, a))
            if ax > tbig
                v = ax * sbig
                abig = fma(v, v, abig)
            elseif ax < tsml
                v = ax * ssml
                asml = fma(v, v, asml)
            else
                amed = fma(ax, ax, amed)
            end
        end
    end
    return nrm2_combine(asml, amed, abig, ssml, sbig)
end

"""
    nrm2_constants(R) -> (t_sml, t_big, s_sml, s_big)

The thresholds and scale factors of the LAPACK 3.10 norm for the floating-point
type `R` with precision `p` and exponent range `e_min` to `e_max`:
`t_sml = 2^⌈e_min/2⌉`, `t_big = 2^⌊(e_max - p + 2)/2⌋`,
`s_sml = 2^-⌊(e_min - p + 1)/2⌋` and `s_big = 2^-⌈(e_max + p)/2⌉`.
"""
function nrm2_constants(::Type{R}) where {R<:AbstractFloat}
    p = precision(R)
    emin = exponent(floatmin(R))
    emax = exponent(floatmax(R))
    tsml = ldexp(one(R), cld(emin, 2))
    tbig = ldexp(one(R), fld(emax - p + 2, 2))
    ssml = ldexp(one(R), -fld(emin - p + 1, 2))
    sbig = ldexp(one(R), -cld(emax + p, 2))
    return (tsml, tbig, ssml, sbig)
end

# The combination of LAPACK's dnrm2. The small accumulator is not used when
# `a_big` is nonzero; its contribution is below the unit roundoff.
function nrm2_combine(asml::R, amed::R, abig::R, ssml::R, sbig::R) where {R}
    if abig > 0
        if amed > 0 || isnan(amed)
            abig = fma(amed * sbig, sbig, abig)
        end
        return sqrt(abig) / sbig
    elseif asml > 0
        if amed > 0 || isnan(amed)
            ymed = sqrt(amed)
            ysml = sqrt(asml) / ssml
            ymin, ymax = ysml > ymed ? (ymed, ysml) : (ysml, ymed)
            q = ymin / ymax
            return sqrt(ymax * ymax * (one(R) + q * q))
        end
        return sqrt(asml) / ssml
    end
    return sqrt(amed)
end

function rounding_depth(::typeof(nrm2), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    m = T <: Complex ? 2 * Int(n) : Int(n)
    return m + 5
end

function underflow_weight(::typeof(nrm2), ::Reference, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return n == 0 ? 0 : 1
end
