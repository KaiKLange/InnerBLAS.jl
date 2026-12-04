# Scalar arithmetic with a fixed evaluation. A complex operation is written as
# real operations with explicit `fma`, so that the rounding of every real
# component is fixed by this source and not by the compiler or by the complex
# arithmetic of Base. A real factor of a mixed real and complex operation
# multiplies each component once; it is not treated as a complex number with a
# zero imaginary part, which would add roundings and turn `0 * Inf` into NaN.

"""
    fma(a, b, c)

`a*b + c` rounded once after promoting scalar operands to one type.
Float32 and Float64 use the LLVM fused operation on every target, including
its correctly rounded library fallback on targets without hardware FMA.
Other types use `Base.fma`, except for `Float16`. Julia computes a `Float16` fma as a `Float32` multiply-add
rounded again to `Float16`, which can differ from the correctly rounded result
and gives `Inf` for some results below the overflow threshold. This method
computes in `Float64` and rounds once more to `Float16`. The result is
correctly rounded: the product is exact in `Float64`, and when the sum is not,
the smaller term is too small to move the sum across a `Float16` rounding
boundary. The final rounding is `float16_round`.
"""
@inline fma(a, b, c) = Base.fma(a, b, c)
@inline fma(a::Number, b::Number, c::Number) = fma(promote(a, b, c)...)
@inline fma(a::T, b::T, c::T) where {T<:Number} = Base.fma(a, b, c)
@inline fma(a::T, b::T, c::T) where {T<:Union{Float32,Float64}} =
    Core.Intrinsics.fma_float(a, b, c)
@inline fma(a::Float16, b::Float16, c::Float16) =
    float16_round(fma(Float64(a), Float64(b), Float64(c)))

"""
    float16_round(x::Float64)

`Float16(x)`, rounded to nearest with ties to even, computed in two steps
without the conversion routine of the compiler runtime. On x86 without the
AVX512-FP16 extension, LLVM converts `Float64` to `Float16` with a call to
`__truncdfhf2`, which costs about 6 ns and stops vectorization. This
function rounds `x` to odd at the 24 significant bits of `Float32`: it
clears the 29 lower significand bits of `x` and sets the lowest kept bit
when a cleared bit was set. The result converts to `Float32` exactly, and the
conversion from `Float32`, one instruction with the F16C extension, rounds it
to `Float16`. Rounding to odd with at least two more significand bits than
the target gives the correctly rounded result of the second rounding: 24
bits against 11. Below the normal range of `Float32`, where the conversion
to `Float32` rounds again, and above its range, every result is a signed
zero or an infinity in `Float16` either way. A NaN stays a NaN, with an
unspecified payload. On AArch64 the direct conversion is one instruction
and is used instead.
"""
@inline function float16_round(x::Float64)
    @static if Sys.ARCH === :aarch64
        return Float16(x)
    else
        return float16_round_odd(x)
    end
end

@inline function float16_round_odd(x::Float64)
    low = (UInt64(1) << 29) - 1
    u = reinterpret(UInt64, x)
    # (u & low) + low carries into bit 29 exactly when a low bit is set.
    sticky = ((u & low) + low) & (low + 1)
    return Float16(Float32(reinterpret(Float64, (u | sticky) & ~low)))
end

"""
    fma_dot(s, a, b)

`s + a*b` for an accumulator `s`, with explicit `fma` on real components. A
complex product adds both of its real products to the same component of `s`,
the product of the real parts first:

    sr = fma(-ai, bi, fma(ar, br, sr))
    si = fma(ai, br, fma(ar, bi, si))

A real `a` or `b` contributes one `fma` per component of `s`.
"""
@inline fma_dot(s::Real, a::Real, b::Real) = fma(a, b, s)
@inline function fma_dot(s::Complex, a::Complex, b::Complex)
    sr, si = reim(s)
    ar, ai = reim(a)
    br, bi = reim(b)
    return complex(fma(-ai, bi, fma(ar, br, sr)), fma(ai, br, fma(ar, bi, si)))
end
@inline function fma_dot(s::Complex, a::Real, b::Complex)
    return complex(fma(a, real(b), real(s)), fma(a, imag(b), imag(s)))
end
@inline function fma_dot(s::Complex, a::Complex, b::Real)
    return complex(fma(real(a), b, real(s)), fma(imag(a), b, imag(s)))
end
@inline fma_dot(s::Complex, a::Real, b::Real) = complex(fma(a, b, real(s)), imag(s))

"""
    fma_axpy(α, x, y)

`α*x + y` with explicit `fma` on real components. For complex `α` and `x` the
product with the imaginary part of `α` is added first:

    yr = fma(αr, xr, fma(-αi, xi, yr))
    yi = fma(αr, xi, fma(αi, xr, yi))

A real `α` or `x` contributes one `fma` per component of `y`. With `y = -0.0`
the result is the rounded product `α*x`, including its sign, because adding
`-0.0` is exact.
"""
@inline fma_axpy(α::Real, x::Real, y::Real) = fma(α, x, y)
@inline function fma_axpy(α::Complex, x::Complex, y::Complex)
    αr, αi = reim(α)
    xr, xi = reim(x)
    yr, yi = reim(y)
    return complex(fma(αr, xr, fma(-αi, xi, yr)), fma(αr, xi, fma(αi, xr, yi)))
end
@inline function fma_axpy(α::Real, x::Complex, y::Complex)
    return complex(fma(α, real(x), real(y)), fma(α, imag(x), imag(y)))
end
@inline function fma_axpy(α::Complex, x::Real, y::Complex)
    return complex(fma(real(α), x, real(y)), fma(imag(α), x, imag(y)))
end
@inline fma_axpy(α::Real, x::Real, y::Complex) = complex(fma(α, x, real(y)), imag(y))

"""
    scale(β, y)

`β*y` with a fixed evaluation. For complex `β` and `y`:

    tr = fma(-βi, yi, βr*yr)
    ti = fma(βi, yr, βr*yi)

A real factor multiplies each component of the other once.
"""
@inline scale(β::Real, y::Real) = β * y
@inline scale(β::Real, y::Complex) = complex(β * real(y), β * imag(y))
@inline scale(β::Complex, y::Real) = complex(real(β) * y, imag(β) * y)
@inline function scale(β::Complex, y::Complex)
    βr, βi = reim(β)
    yr, yi = reim(y)
    return complex(fma(-βi, yi, βr * yr), fma(βi, yr, βr * yi))
end

"""
    divide(t, a)

`t / a` with a fixed evaluation. A real divisor divides each component of `t`
once. A complex divisor takes Smith's algorithm with explicit `fma`: with
`(c, d, p, q) = (ar, ai, tr, ti)` when `|ar| >= |ai|`, and
`(ai, ar, ti, tr)` otherwise,

    r = d / c
    e = fma(d, r, c)
    xr = fma(q, r, p) / e
    xi = fma(-p, r, q) / e    (first case)
    xi = fma(p, r, -q) / e    (second case)

The second case negates the operands of the `fma` rather than its result:
`-fma(x, y, z)` and `fma(-x, y, -z)` differ in the sign of an exact zero, and
the AArch64 backend of LLVM selects a fused negated multiply-add for a negated
`fma` result, which changes that sign (llvm/llvm-project#188554). Base's complex
division takes another algorithm, which can change between Julia versions.
Without underflow or overflow, each component of the result differs from that
of the exact quotient `x` by at most `γ(4)|x|`: the three roundings after `r`
give `γ(3)` relative to the component, and the rounding of `r` moves it by at
most `u|x|`. `divide_parts` (src/simd/arithmetic.jl) is the vector form
that the `trsm!` tiles use; the two must change together to keep the bits of
`Reference`.
"""
@inline divide(t::Number, a::Real) = t / a
@inline divide(t::Complex, a::Real) = complex(real(t) / a, imag(t) / a)
@inline function divide(t::Complex, a::Complex)
    tr, ti = reim(t)
    ar, ai = reim(a)
    s = abs(ar) >= abs(ai)
    c, d = s ? (ar, ai) : (ai, ar)
    p, q = s ? (tr, ti) : (ti, tr)
    r = d / c
    e = fma(d, r, c)
    return complex(fma(q, r, p) / e, fma(s ? -p : p, r, s ? q : -q) / e)
end

"""
    exact_zero(a) -> Bool
    exact_one(a) -> Bool
    exact_real(a) -> Bool

Whether every component of `a` is exactly zero, whether `a` is exactly one
(a real part of one and every other component zero), and whether every
component of `a` other than its real part is zero. The quick paths of the
kernels, the reference kernels and the output finish decide on their scalars
with these tests, not with `iszero`, `isone` and `isreal`, whose fallbacks
can read a value only: a number type with further components, such as a dual
number, defines them for all of its components, so that a scalar with a zero
value and a nonzero component is not dropped. For the types of Base they are
`iszero`, `isone` and `isreal`.
"""
exact_zero(a::Real) = iszero(a)
exact_zero(a::Complex) = exact_zero(real(a)) & exact_zero(imag(a))
exact_one(a::Real) = isone(a)
exact_one(a::Complex) = exact_one(real(a)) & exact_zero(imag(a))
exact_real(a::Real) = true
exact_real(a::Complex) = exact_zero(imag(a))
# Another number type answers with its own `isreal`, the test that the
# conversion of a scalar to a real type relies on; a type with components
# that `isreal` does not read defines `exact_real` itself.
exact_real(a::Number) = isreal(a)

"""
    branch_value(a)

The part of a computed number that the data-dependent branches read: the
pivot tests of the factorizations and inverses and the comparison of the
keys of `iamax`, which selects the pivots of `getrf!`. It is `a` itself, and
for a dual number its value, recursively for a nested dual, so that the
partials follow the branches of the value and never select one. The package
extension for ForwardDiff defines it for `Dual`, whose comparisons and
`iszero` also read the partials.
"""
branch_value(a::Number) = a

"""
    drops_components(S, R) -> Bool

Whether the conversion of a scalar of type `S` to the real compute type `R`
drops components of the scalar, so that `convert_scalar` raises an
`ArgumentError` before any element of an output is written. `false` for
every pair of types unless a type defines otherwise: a dual number type
defines it as `true` unless the compute type is itself, a dual of the same
tag and partial count whose value type keeps the components of the scalar's
value, or a dual nested over such a type.
"""
drops_components(::Type{S}, ::Type{R}) where {S,R} = false
"""
    real_components(a) -> Tuple

`(a,)` for a real `a` and `(real(a), imag(a))` for a complex `a`.
"""
@inline real_components(a::Real) = (a,)
@inline real_components(a::Complex) = reim(a)

"""
    product_type(Ta, Tb) -> Type

The type of a sum of products of an element of type `Ta` and one of type `Tb`:
the type of the accumulators of an inner product.
"""
product_type(::Type{Ta}, ::Type{Tb}) where {Ta,Tb} =
    typeof(zero(Ta) * zero(Tb) + zero(Ta) * zero(Tb))

"""
    accumulator_type(Ta, Tb, To) -> Type

The type of the accumulators of an inner product of elements of types `Ta` and
`Tb` whose result is stored in an output of type `To`: the type of a sum of
products after each factor is promoted with the real type of `To`. The
accumulators thus have the precision of the compute type, the promotion of all
three types, and are complex only if a factor is complex.
"""
accumulator_type(::Type{Ta}, ::Type{Tb}, ::Type{To}) where {Ta,Tb,To} =
    product_type(promote_type(Ta, real(To)), promote_type(Tb, real(To)))

"""
    widen_to(R, a)

`a` with its components converted to the real type `R`: a real number becomes
an `R` and a complex number a `Complex{R}`. The kernels widen each element to
the real type of their accumulators before they conjugate or negate it, so
that these operations happen in the compute type; in `Int8`, `-Int8(-128)`
overflows to `-128`. When the compute type itself is too narrow for the
result, its own arithmetic applies.
"""
@inline widen_to(::Type{R}, a::Real) where {R<:Real} = convert(R, a)
@inline widen_to(::Type{R}, a::Complex) where {R<:Real} = convert(Complex{R}, a)

"""
    store_value(S, x)

`x` prepared for a store into an array of element type `S`: `x` itself,
which the store converts, except for `Float16` and `ComplexF16` from
`Float64` components, which round once with `float16_round`, and for
`Core.BFloat16` from `Float32` or `Float64`, which is converted here with
integer arithmetic. The conversion of Base from `Float64` to `Float16` is a
call of the compiler runtime on x86 without AVX512-FP16, which rounds some
subnormal results twice, and one correctly rounding instruction on other
targets; `float16_round` gives the correctly rounded value on every machine,
as the vector stores do (`lanes`). For `Core.BFloat16`, a `Float32`
rounds to nearest, ties to even, as the vector stores do (`store_lanes`); a
`Float64` rounds once, through a `Float32` rounded to odd, which has more
than two extra bits at every exponent of `BFloat16`. A NaN becomes a quiet
NaN of the same sign. BFloat16s.jl converts with LLVM's `fptrunc`, whose
code depends on the target and the package version: CPUs with AVX512-BF16
(Zen 4, Sapphire Rapids) take an instruction that flushes subnormal values
to zero. This conversion keeps subnormal values and gives the same bits on
every machine and in the scalar and vector paths of one call.
"""
@inline store_value(::Type, x) = x
@inline store_value(::Type{Float16}, x::Float64) = float16_round(x)
@inline store_value(::Type{ComplexF16}, x::ComplexF64) =
    complex(float16_round(real(x)), float16_round(imag(x)))
@inline store_value(::Type{Core.BFloat16}, x::Float32) =
    reinterpret(Core.BFloat16, bfloat16_bits(x))
@inline store_value(::Type{Core.BFloat16}, x::Float64) =
    reinterpret(Core.BFloat16, bfloat16_bits(float32_round_odd(x)))

@inline function bfloat16_bits(x::Float32)
    b = reinterpret(UInt32, x)
    x != x && return ((b >> 16) | 0x00000040) % UInt16
    return ((b + (0x00007fff + ((b >> 16) & 0x00000001))) >> 16) % UInt16
end

# `x` rounded to a `Float32` toward zero, with the last bit set when the
# rounding is inexact (rounding to odd), so that a second rounding to a
# format with at least two fewer bits gives the correctly rounded value. A
# value beyond the largest `Float32` becomes the largest with its last bit
# set, which rounds to an infinity of `BFloat16`.
@inline function float32_round_odd(x::Float64)
    f = Float32(x)
    d = Float64(f)
    (d == x || x != x) && return f
    b = reinterpret(UInt32, f)
    abs(d) > abs(x) && (b -= 0x00000001)
    return reinterpret(Float32, b | 0x00000001)
end

# Replace one accumulator without changing the tuple's element type. Explicit
# positions keep long register tuples free of closure-inference limits.
@generated function tuple_replace(t::NTuple{N,T}, v::T, i::Int) where {N,T}
    values = [:(ifelse(i == $j, v, t[$j])) for j in 1:N]
    return quote
        $(Expr(:meta, :inline))
        @boundscheck 1 <= i <= $N || throw(BoundsError(t, i))
        return ($(values...),)
    end
end

# Fixed-size accumulator tuples must not take Base.map's allocating path for
# long tuples. Generate one expression per position for every accepted tile.
@generated function tuple_map(f, tuples::Vararg{Tuple,N}) where {N}
    N > 0 || return :(())
    count = fieldcount(first(tuples))
    all(t -> fieldcount(t) == count, tuples) ||
        return :(throw(DimensionMismatch("tuple lengths must agree")))
    values = [:(f($( [:(tuples[$j][$i]) for j in 1:N]... ))) for i in 1:count]
    return Expr(:block, Expr(:meta, :inline), Expr(:tuple, values...))
end
