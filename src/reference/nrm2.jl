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
# R (theory, section "The Euclidean norm"). The large threshold is at least
# `t_sml / s_big`, so even the smallest square in `a_big` is normal. This
# raises the LAPACK threshold for Float16, whose exponent range is narrow
# relative to its precision. The scalings of the components are
# exact, and a square in `a_sml` that is subnormal is a multiple of the
# smallest subnormal number, so the accumulation does not underflow. A NaN
# component gives NaN; otherwise an infinite component gives Inf.
#
# A square added to `a_med` is at most `t_big²`. The accumulator can overflow
# on long vectors, especially with Float16 or Float32. The components are
# processed in blocks of `nrm2_block(R)`, and after each block, when `a_sml`
# exceeds `h = 2^e_max`, about half of `floatmax`, it is moved to `a_med` by
# `fma(a_sml * s_sml⁻¹, s_sml⁻¹, a_med)` and restarts at zero; then, when
# `a_med` exceeds `h`, it is moved to `a_big` by
# `fma(a_med * s_big, s_big, a_big)` and restarts at zero. A block is short
# enough that neither accumulator overflows within it. The scalings are exact,
# because the moved values are at least `h` and their scaled values are normal
# (`nrm2_constants` checks this). `a_big` needs no move: it overflows only if
# the norm exceeds `floatmax`.
#
# The moves are checked once per block, not once per component, and a move
# scales the selected accumulator or zero (`nrm2_move`). The compiler may
# evaluate a rare branch for every component and select the result; scaling
# an unselected small `a_med` by `s_big²` would give a subnormal product, which
# x86 processors handle in microcode, about a hundred cycles.
#
# Rounding depth. With m real components (m = n for a real and 2n for a
# complex type), `D = m + 5 + t` bounds the relative error as `γ(D) r`, where
# `t` bounds the number of moves: a move of `a_med` needs at least
# `h / t_big²` squares, and one of `a_sml` at least `h / (t_sml s_sml)²`
# (`nrm2_moves`). Each accumulator's value is its exact sum of squares times a
# product of at most m + t rounding factors (1 + δ)^±1. The worst case
# combines `a_med` and `a_sml`: their square roots, the quotient of the
# smaller by the larger, its square, the sum with one, the square of the
# larger and the product give the sum of squares with at most 2(m + t) + 6
# factors, and the final square root halves that count and adds one: m + t +
# 4. The last rounding covers the relative effect of the underflows that the
# combination can produce in the quotient, its square and `a_med * s_big`,
# each far below the unit roundoff, and of the small accumulator that is
# discarded when `a_big` is nonzero. For Float64, `t = 0` below 2^51
# components.
#
# Underflow: the only absolute errors are one subnormal rounding of
# `sqrt(a_sml) / s_sml`, either the result or the smaller root of the combined
# case, whose error reaches the result with a factor at most one. So `μ = 1`.

function nrm2_kernel(alg::ReferenceAlgorithm, ::Layout, x::AbstractVector, n::Int,
                     out::Union{NormResult,NormSums})
    R = nrm2_result_type(alg, x)
    tsml, tbig, ssml, sbig = nrm2_constants(R)
    h = nrm2_move_threshold(R)
    ssml_inv = inv(ssml)
    # Elements per block; a complex element has two components.
    b = max(nrm2_block(R) ÷ (eltype(x) <: Complex ? 2 : 1), 1)
    asml = amed = abig = zero(R)
    for j in 1:b:n
        @inbounds for i in j:min(j + b - 1, n)
            for a in real_components(x[i])
                asml, amed, abig = nrm2_add(asml, amed, abig, abs(convert(R, a)),
                                            tsml, tbig, ssml, sbig)
            end
        end
        asml, amed, abig = nrm2_move(asml, amed, abig, h, ssml_inv, sbig)
    end
    depth = () -> rounding_depth(nrm2, Reference(), eltype(x), n)
    out isa NormSums && return (asml, amed, abig, depth)
    return nrm2_combine(asml, amed, abig, ssml, sbig, depth)
end

# Add the square of the absolute component `ax` to the accumulator of its
# magnitude, scaled for the large and the small one.
@inline function nrm2_add(asml::R, amed::R, abig::R, ax::R, tsml::R, tbig::R, ssml::R,
                          sbig::R) where {R}
    if ax > tbig
        v = ax * sbig
        abig = fma(v, v, abig)
    elseif ax < tsml
        v = ax * ssml
        asml = fma(v, v, asml)
    else
        amed = fma(ax, ax, amed)
    end
    return (asml, amed, abig)
end

# Move `a_sml` to `a_med` if it exceeds `h`, then `a_med` to `a_big`. The value
# to move is selected before it is scaled: zero when no move is due, whose
# scaling and addition are exact. The compiler may evaluate the move without a
# branch, and scaling an unselected small accumulator would give a subnormal
# product.
@inline function nrm2_move(asml::R, amed::R, abig::R, h::R, ssml_inv::R, sbig::R) where {R}
    over = asml > h
    amed = fma(ifelse(over, asml, zero(R)) * ssml_inv, ssml_inv, amed)
    asml = ifelse(over, zero(R), asml)
    over = amed > h
    abig = fma(ifelse(over, amed, zero(R)) * sbig, sbig, abig)
    amed = ifelse(over, zero(R), amed)
    return (asml, amed, abig)
end

"""
    nrm2_constants(R) -> (t_sml, t_big, s_sml, s_big)

The thresholds and scale factors for a floating-point type `R` with precision
`p` and exponent range `e_min` to `e_max`. The LAPACK 3.10 formulas are
`t_sml = 2^⌈e_min/2⌉`, `s_sml = 2^-⌊(e_min - p + 1)/2⌋` and
`s_big = 2^-⌈(e_max + p)/2⌉`. The large threshold is
`t_big = max(2^⌊(e_max - p + 2)/2⌋, t_sml / s_big)`; the second term keeps
scaled large squares normal for types with a narrow exponent range, such as
`Float16`.
"""
function nrm2_constants(::Type{R}) where {R<:AbstractFloat}
    p = precision(R)
    emin = exponent(floatmin(R))
    emax = exponent(floatmax(R))
    tsml = ldexp(one(R), cld(emin, 2))
    ssml = ldexp(one(R), -fld(emin - p + 1, 2))
    sbig = ldexp(one(R), -cld(emax + p, 2))
    tbig = max(ldexp(one(R), fld(emax - p + 2, 2)), tsml / sbig)
    # The moves of long vectors scale values of at least h = 2^e_max; the
    # scaled values must be normal for the scaling to be exact.
    h = nrm2_move_threshold(R)
    (h * sbig * sbig >= floatmin(R) && h * inv(ssml) * inv(ssml) >= floatmin(R)) ||
        error("nrm2: the scalings of $R are not exact")
    # The accumulator can reach h before the next square triggers a move.
    tbig * tbig < h || error("nrm2: the exponent range of $R is too narrow")
    return (tsml, tbig, ssml, sbig)
end

"""
    nrm2_move_threshold(R) -> R

`h = 2^e_max`: an accumulator above `h` is moved to the next scaled one.
"""
nrm2_move_threshold(::Type{R}) where {R<:AbstractFloat} =
    ldexp(one(R), exponent(floatmax(R)))

"""
    nrm2_block(R) -> Int

The number of real components between two checks for moves: the largest power
of two `B` with `B * t_big² <= h / 4`, `B * (t_sml * s_sml)² <= h / 4` and
`B <= 2^(p-2)` for the precision `p` of `R`. Within a block, the exact sum of
an accumulator that starts at most at `h` stays below `1.25 h`, and the
rounding of `B` additions raises it by a factor below `(1 + u)^B < e^(1/4)`,
so it stays below `1.65 h < floatmax`. For Float64, `B = 2^49`; for Float16,
`B = 2`.
"""
function nrm2_block(::Type{R}) where {R<:AbstractFloat}
    tsml, tbig, ssml, _ = nrm2_constants(R)
    e = exponent(nrm2_move_threshold(R)) - 2
    k = min(e - 2 * exponent(tbig), e - 2 * exponent(tsml * ssml), precision(R) - 2,
            max_shift(Int))
    k >= 0 || error("nrm2: the exponent range of $R is too narrow")
    return 1 << k
end

"""
    nrm2_moves(R, m) -> Int

An upper bound of the number of moves between accumulators in a norm of `m`
real components of type `R`: a move of `a_med` needs more than `h / t_big²`
squares and one of `a_sml` more than `h / (t_sml s_sml)²`.
"""
function nrm2_moves(::Type{R}, m::Integer) where {R<:AbstractFloat}
    tsml, tbig, ssml, _ = nrm2_constants(R)
    e = exponent(nrm2_move_threshold(R))
    per_med = e - 2 * exponent(tbig)
    per_sml = e - 2 * exponent(tsml * ssml)
    return fld_pow2(Int(m), per_med) + fld_pow2(Int(m), per_sml)
end

"""
    max_shift(I) -> Int

The largest `k` for which `one(I) << k` is positive: 62 for `Int64` and 30
for `Int32`. The blocks of `nrm2` are at most `2^max_shift(Int)` components,
a bound that only shortens a block on 32-bit systems, whose arrays are
shorter than it.
"""
max_shift(::Type{I}) where {I<:Integer} = 8 * sizeof(I) - 2

"""
    fld_pow2(m, per) -> typeof(m)

`fld(m, 2^per)` for `m >= 0` without overflow: zero when `2^per` exceeds the
largest value of the type of `m`, where the shift `1 << per` would give zero.
"""
fld_pow2(m::I, per::Integer) where {I<:Integer} =
    per >= 8 * sizeof(I) - 1 ? zero(I) : fld(m, one(I) << per)

# The combination of LAPACK's dnrm2. The small accumulator is not used when
# `a_big` is nonzero; its contribution is below the unit roundoff. `depth()`
# returns the rounding depth D of the kernel; it is evaluated only when the
# final scaling overflows (`nrm2_saturate`).
function nrm2_combine(asml::R, amed::R, abig::R, ssml::R, sbig::R, depth::F) where {R,F}
    if abig > 0
        if amed > 0 || isnan(amed)
            abig = fma(amed * sbig, sbig, abig)
        end
        y = sqrt(abig)
        r = y / sbig
        isinf(r) && isfinite(y) && return nrm2_saturate(y, sbig, depth())
        return r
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

"""
    nrm2_saturate(y, sbig, D) -> R

The norm `y / sbig` of an accumulator whose scaled root `y` is finite but whose
unscaled norm overflows. The rounding errors that the depth `D` allows can
carry a norm a little below `floatmax` above it; when `y / sbig` exceeds
`floatmax` by at most the error bound `γ(D)`, the exact norm may be
representable and the result is `floatmax`, which is within the bound.
Otherwise the exact norm exceeds `floatmax` and the result is `Inf`.
`floatmax(R) * sbig` is exact, because `sbig` is a power of two.
"""
function nrm2_saturate(y::R, sbig::R, D::Int) where {R}
    Du = D * (eps(R) / 2)
    Du < 1 || return R(Inf)
    t = floatmax(R) * sbig
    return y <= t + t * (Du / (1 - Du)) ? floatmax(R) : R(Inf)
end

function rounding_depth(::typeof(nrm2), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    m = T <: Complex ? 2 * Int(n) : Int(n)
    R = typeof(sqrt(abs2(zero(T))))
    return m + 5 + nrm2_moves(R, m)
end

function underflow_weight(::typeof(nrm2), ::Reference, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return n == 0 ? 0 : 1
end
