# Reference kernels of `rot!` and `rotg`.
#
# `rot!` evaluation: for i = 1, ..., n, from the old values `xi = x[i]` and
# `yi = y[i]`, `x[i] = fma_axpy(s, yi, scale(c, xi))` and
# `y[i] = fma_axpy(-conj(s), xi, scale(c, yi))`. For a real type this is
# `fma(s, yi, c*xi)` and `fma(-s, xi, c*yi)`. For a complex type `scale` forms
# one product per component with the real `c`, and `fma_axpy` adds the
# product with `s` by one `fma` per component for a real `s` and two for a
# complex `s`. The negation and conjugation of `s` are exact.
#
# Rounding depth: `D = 2` for a real type and a real `s`, and `D = 3` for a
# complex `s`; the method returns 3 for every complex type. Every product and
# `fma` can underflow once, with no scalar applied later: `μ = 2` for a real
# type, and for a complex type `√2` times the roundings per component,
# `1 + 1` for a real and `1 + 2` for a complex `s`.
#
# `rotg` evaluation: the algorithm of Anderson (2017) in the form of the
# reference BLAS `drotg` and `zrotg`, with `safmin` the smallest normal number
# (the Fortran `radix**max(minexponent - 1, 1 - maxexponent)`), `safmax =
# 1/safmin` (LAPACK's `la_constants`, as in lartg) and `rtmin = sqrt(safmin)`.
# This upper scale differs from drotg/zrotg near the upper range and the
# complex thresholds, so their bits need not agree. Where the Fortran
# source leaves the evaluation to the compiler, it is fixed here: a sum of
# squares `p² + q²` is `fma(p, p, q*q)`, `p*q + r` is `fma(p, q, r)`, a complex
# number divided or multiplied by a real one is scaled component by component,
# and a complex product is `scale`. For real inputs below `safmin`, `c` and `s`
# are the scaled inputs divided by their scaled norm, rather than the inputs
# divided by `r` as in `drotg`, whose `r` can be subnormal: `drotg(η, η)`
# gives `c = s = 1`.

function rot_kernel!(::ReferenceAlgorithm, ::Layout, c::Real, s::Number, x::AbstractVector,
                     y::AbstractVector, n::Int)
    t = -conj(s)
    @inbounds for i in 1:n
        xi = x[i]
        yi = y[i]
        x[i] = store_value(eltype(x), fma_axpy(s, yi, scale(c, xi)))
        y[i] = store_value(eltype(y), fma_axpy(t, xi, scale(c, yi)))
    end
    return nothing
end

# Integer arithmetic subtracts the products with `s` from `c*yi` instead of
# negating `s`, which leaves the range of an unsigned type (src/integers.jl).
# The terms keep the order of `fma_axpy(-conj(s), xi, scale(c, yi))`.
function rot_kernel!(::IntegerArithmetic, ::Layout, c::Real, s::Number, x::AbstractVector,
                     y::AbstractVector, n::Int)
    @inbounds for i in 1:n
        xi = x[i]
        yi = y[i]
        x[i] = store_value(eltype(x), fma_axpy(s, yi, scale(c, xi)))
        y[i] = store_value(eltype(y), rot_difference(c, s, xi, yi))
    end
    return nothing
end

@inline rot_difference(c, s::Real, xi::Real, yi::Real) = scale(c, yi) - s * xi
@inline rot_difference(c, s::Real, xi::Complex, yi::Complex) =
    complex(c * real(yi) - s * real(xi), c * imag(yi) - s * imag(xi))
@inline function rot_difference(c, s::Complex, xi::Complex, yi::Complex)
    sr, si = reim(s)
    xr, xim = reim(xi)
    return complex((c * real(yi) - si * xim) - sr * xr, (c * imag(yi) + si * xr) - sr * xim)
end

function rounding_depth(::typeof(rot!), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    return T <: Complex ? 3 : 2
end

function underflow_weight(::typeof(rot!), ::Reference, ::Type{T}, c::Number, s::Number,
                          n::Integer) where {T<:Number}
    check_dims(n)
    convert_cosine(:rot!, T, c)
    sT = convert_scalar(:rot!, :s, T, s)
    T <: Complex || return 2
    return mul_up(SQRT2_UP, sT isa Real ? 2.0 : 3.0)
end

"""
    rotg_constants(R) -> (safmin, safmax, rtmin)

The constants of `rotg` for a floating-point type `R`: `safmin`, the smallest
normal number, or a larger power of two if `1/safmin` would overflow;
`safmax = 1/safmin`; and `rtmin = sqrt(safmin)`.
"""
function rotg_constants(::Type{R}) where {R<:AbstractFloat}
    safmin = ldexp(one(R), max(exponent(floatmin(R)), -exponent(floatmax(R))))
    return (safmin, inv(safmin), sqrt(safmin))
end

# Float16 needs a scale below safmin for tiny inputs: otherwise even the
# scaled sum of squares can be subnormal. Its largest finite scale is also
# safe because division, rather than a reciprocal, applies the scale.
@inline rotg_scale(m::R, lo::R, hi::R) where {R} = clamp(m, lo, hi)
@inline rotg_scale(m::Float16, lo::Float16, hi::Float16) = m

@inline function rotg_kernel(::Reference, a::R, b::R) where {R<:AbstractFloat}
    safmin, safmax, _ = rotg_constants(R)
    anorm = abs(a)
    bnorm = abs(b)
    iszero(bnorm) && return (one(R), zero(R), a)
    iszero(anorm) && return (zero(R), one(R), b)
    # The sign of r follows the input of larger magnitude, with b on a tie.
    big = anorm > bnorm
    m = ifelse(big, anorm, bnorm)
    scl = rotg_scale(m, safmin, safmax)
    p = a / scl
    q = b / scl
    rs = copysign(sqrt(fma(p, p, q * q)), ifelse(big, a, b))
    r = scl * rs
    # With scl = safmin both inputs were below safmin and are scaled up
    # exactly, and r can be subnormal, rounded far more than rs. Float16
    # and an overflowing norm also use ratios of the scaled values.
    (R === Float16 || scl == safmin || (isinf(r) && isfinite(rs))) && return (p / rs, q / rs, r)
    return (a / r, b / r, r)
end

function rotg_kernel(::Reference, f::Complex{R}, g::Complex{R}) where {R<:AbstractFloat}
    safmin, safmax, rtmin = rotg_constants(R)
    iszero(g) && return (one(R), zero(Complex{R}), f)
    if iszero(f)
        gr, gi = reim(g)
        # A real or imaginary g has the exact modulus |gr| or |gi|.
        if iszero(gr) || iszero(gi)
            d = iszero(gr) ? abs(gi) : abs(gr)
            return (zero(R), cdiv(conj(g), d), complex(d))
        end
        g1 = max(abs(gr), abs(gi))
        if g1 > rtmin && g1 < sqrt(safmax / 2)
            d = sqrt(abssq(g))
            return (zero(R), cdiv(conj(g), d), complex(d))
        end
        u = rotg_scale(g1, safmin, safmax)
        gs = cdiv(g, u)
        d = sqrt(abssq(gs))
        return (zero(R), cdiv(conj(gs), d), complex(d * u))
    end
    f1 = max(abs(real(f)), abs(imag(f)))
    g1 = max(abs(real(g)), abs(imag(g)))
    rtmax = sqrt(safmax / 4)
    if f1 > rtmin && f1 < rtmax && g1 > rtmin && g1 < rtmax
        f2 = abssq(f)
        return rotg_parts(f, g, f2, f2 + abssq(g), safmin, rtmin, 2 * rtmax)
    end
    # Scale f and g by u, or f separately by v when f/u would lose accuracy;
    # then w = v/u relates the two scalings.
    u = rotg_scale(max(f1, g1), safmin, safmax)
    gs = cdiv(g, u)
    g2 = abssq(gs)
    if f1 / u < rtmin
        v = rotg_scale(f1, safmin, safmax)
        w = v / u
        fs = cdiv(f, v)
        f2 = abssq(fs)
        h2 = fma(f2, w * w, g2)
    else
        w = one(R)
        fs = cdiv(f, u)
        f2 = abssq(fs)
        h2 = f2 + g2
    end
    c, s, r = rotg_parts(fs, gs, f2, h2, safmin, rtmin, 2 * rtmax)
    return (c * w, s, scale(u, r))
end

# c, s and r from f, g, f2 = |f|² and h2 = |f|² + |g|² of scaled inputs.
@inline function rotg_parts(f::Complex{R}, g::Complex{R}, f2::R, h2::R, safmin::R, rtmin::R,
                            rtmax::R) where {R}
    if f2 >= h2 * safmin
        # safmin <= f2/h2 <= 1, and h2/f2 is finite.
        c = sqrt(f2 / h2)
        r = cdiv(f, c)
        if f2 > rtmin && h2 < rtmax
            s = scale(conj(g), cdiv(f, sqrt(f2 * h2)))
        else
            s = scale(conj(g), cdiv(r, h2))
        end
    else
        # f2/h2 can be subnormal and h2/f2 can overflow.
        d = sqrt(f2 * h2)
        c = f2 / d
        r = c >= safmin ? cdiv(f, c) : scale(h2 / d, f)
        s = scale(conj(g), cdiv(f, d))
    end
    return (c, s, r)
end

# |z|² as fma(re, re, im*im), and a complex number divided by a real one.
@inline abssq(z::Complex) = fma(real(z), real(z), imag(z) * imag(z))
@inline cdiv(z::Complex, d::Real) = complex(real(z) / d, imag(z) / d)
