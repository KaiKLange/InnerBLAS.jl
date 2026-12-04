# The integer arithmetic of the algorithms `Checked` and `Saturating`: number
# types that hold a machine integer and implement the operations of the
# reference kernels in checked or saturating arithmetic. The algorithms make
# them the compute type (`widened`), so every reference kernel runs its loops
# on them and stores plain integers.

"""
    CheckedInt{T}(x) <: Real
    SaturatingInt{T}(x) <: Real

A machine integer `x` of type `T` whose sums, differences, products,
negation and absolute value are checked (`Base.Checked`: an `OverflowError`
for a result outside `T`) or saturating (the nearest of `typemin(T)` and
`typemax(T)` for such a result). The multiply-add of the kernels is a
product followed by a sum, each checked or saturated. They are the compute
types of [`Checked`](@ref) and [`Saturating`](@ref) and convert to integers
by their value.
"""
struct CheckedInt{T<:Base.BitInteger} <: Real
    x::T
    CheckedInt{T}(x::Real) where {T<:Base.BitInteger} = new{T}(convert(T, x))
end
struct SaturatingInt{T<:Base.BitInteger} <: Real
    x::T
    SaturatingInt{T}(x::Real) where {T<:Base.BitInteger} = new{T}(convert(T, x))
end
@doc (@doc CheckedInt) SaturatingInt

const ArithmeticInt{T} = Union{CheckedInt{T},SaturatingInt{T}}

CheckedInt{T}(a::CheckedInt) where {T<:Base.BitInteger} = CheckedInt{T}(a.x)
SaturatingInt{T}(a::SaturatingInt) where {T<:Base.BitInteger} = SaturatingInt{T}(a.x)
(::Type{S})(a::ArithmeticInt) where {S<:Base.BitInteger} = S(a.x)
Base.convert(::Type{S}, a::ArithmeticInt) where {S<:Integer} = convert(S, a.x)
# A real number converts by its value, as to the integer type, so that a
# scalar such as 2.0 or 2//1 is accepted and 2.5 raises an `InexactError`.
Base.convert(::Type{I}, a::Real) where {I<:ArithmeticInt} = I(a)
Base.convert(::Type{I}, a::I) where {I<:ArithmeticInt} = a
Base.convert(::Type{CheckedInt{T}}, a::CheckedInt) where {T} = CheckedInt{T}(a.x)
Base.convert(::Type{SaturatingInt{T}}, a::SaturatingInt) where {T} = SaturatingInt{T}(a.x)

Base.promote_rule(::Type{CheckedInt{T}}, ::Type{S}) where {T,S<:Integer} =
    CheckedInt{promote_type(T, S)}
Base.promote_rule(::Type{CheckedInt{T}}, ::Type{CheckedInt{S}}) where {T,S} =
    CheckedInt{promote_type(T, S)}
Base.promote_rule(::Type{SaturatingInt{T}}, ::Type{S}) where {T,S<:Integer} =
    SaturatingInt{promote_type(T, S)}
Base.promote_rule(::Type{SaturatingInt{T}}, ::Type{SaturatingInt{S}}) where {T,S} =
    SaturatingInt{promote_type(T, S)}

Base.zero(::Type{I}) where {T,I<:ArithmeticInt{T}} = I(zero(T))
Base.one(::Type{I}) where {T,I<:ArithmeticInt{T}} = I(one(T))
Base.zero(a::ArithmeticInt) = zero(typeof(a))
Base.one(a::ArithmeticInt) = one(typeof(a))
Base.typemin(::Type{I}) where {T,I<:ArithmeticInt{T}} = I(typemin(T))
Base.typemax(::Type{I}) where {T,I<:ArithmeticInt{T}} = I(typemax(T))

Base.:(==)(a::I, b::I) where {I<:ArithmeticInt} = a.x == b.x
Base.:(<)(a::I, b::I) where {I<:ArithmeticInt} = a.x < b.x
Base.:(<=)(a::I, b::I) where {I<:ArithmeticInt} = a.x <= b.x
Base.isless(a::I, b::I) where {I<:ArithmeticInt} = isless(a.x, b.x)
Base.signbit(a::ArithmeticInt) = signbit(a.x)
Base.hash(a::ArithmeticInt, h::UInt) = hash(a.x, h)
Base.show(io::IO, a::I) where {I<:ArithmeticInt} = print(io, nameof(I), "(", a.x, ")")

Base.:+(a::CheckedInt{T}, b::CheckedInt{T}) where {T} =
    CheckedInt{T}(Base.Checked.checked_add(a.x, b.x))
Base.:-(a::CheckedInt{T}, b::CheckedInt{T}) where {T} =
    CheckedInt{T}(Base.Checked.checked_sub(a.x, b.x))
Base.:*(a::CheckedInt{T}, b::CheckedInt{T}) where {T} =
    CheckedInt{T}(Base.Checked.checked_mul(a.x, b.x))
Base.:-(a::CheckedInt{T}) where {T} = CheckedInt{T}(Base.Checked.checked_neg(a.x))
Base.abs(a::CheckedInt{T}) where {T} = CheckedInt{T}(Base.Checked.checked_abs(a.x))

# A result outside T saturates to the bound on the side of the exact result.
function Base.:+(a::SaturatingInt{T}, b::SaturatingInt{T}) where {T}
    r, o = Base.add_with_overflow(a.x, b.x)
    return SaturatingInt{T}(o ? (b.x < zero(T) ? typemin(T) : typemax(T)) : r)
end
function Base.:-(a::SaturatingInt{T}, b::SaturatingInt{T}) where {T}
    r, o = Base.sub_with_overflow(a.x, b.x)
    return SaturatingInt{T}(o ? (b.x > zero(T) ? typemin(T) : typemax(T)) : r)
end
function Base.:*(a::SaturatingInt{T}, b::SaturatingInt{T}) where {T}
    r, o = Base.mul_with_overflow(a.x, b.x)
    return SaturatingInt{T}(o ? ((a.x < zero(T)) != (b.x < zero(T)) ? typemin(T) :
                                 typemax(T)) : r)
end
Base.:-(a::SaturatingInt{T}) where {T} = zero(SaturatingInt{T}) - a
Base.abs(a::SaturatingInt{T}) where {T} = a.x < zero(T) ? -a : a

# The multiply-add of the kernels: the product, then the sum.
@inline fma(a::I, b::I, c::I) where {I<:ArithmeticInt} = a * b + c
@inline fma(a::Complex{I}, b::Complex{I}, c::Complex{I}) where {I<:ArithmeticInt} = a * b + c

# The complex forms subtract the product of the imaginary parts where the
# floating-point forms (src/arithmetic.jl) negate a factor: a negation is an
# operation of its own, which leaves the range of an unsigned type for every
# nonzero value and of a signed type for `typemin`. The order of the terms is
# that of the floating-point forms, and without an overflow the result is the
# exact one. The first argument has the compute type; the others can hold the
# stored integers. `fma_dot` converts the components of its factors to the
# compute type, since the product of two stored integers would wrap; each
# product of `fma_axpy` and `scale` has a factor of the compute type.
const IntegerComponent = Union{ArithmeticInt,Base.BitInteger}
@inline function fma_dot(s::Complex{I}, a::Complex{<:IntegerComponent},
                         b::Complex{<:IntegerComponent}) where {I<:ArithmeticInt}
    sr, si = reim(s)
    ar, ai = convert(I, real(a)), convert(I, imag(a))
    br, bi = convert(I, real(b)), convert(I, imag(b))
    return complex(fma(ar, br, sr) - ai * bi, fma(ai, br, fma(ar, bi, si)))
end
@inline function fma_axpy(α::Complex{<:ArithmeticInt}, x::Complex{<:IntegerComponent},
                          y::Complex{<:IntegerComponent})
    αr, αi = reim(α)
    xr, xi = reim(x)
    yr, yi = reim(y)
    return complex(fma(αr, xr, yr - αi * xi), fma(αr, xi, fma(αi, xr, yi)))
end
@inline function scale(β::Complex{<:ArithmeticInt}, y::Complex{<:IntegerComponent})
    βr, βi = reim(β)
    yr, yi = reim(y)
    return complex(βr * yr - βi * yi, fma(βi, yr, βr * yi))
end


# The compute type of the integer arithmetic for the promoted type T: the
# wrapper of a machine integer and of its complex type; a wrapper is its own.
integer_arithmetic(::Checked, ::Type{T}) where {T<:Base.BitInteger} = CheckedInt{T}
integer_arithmetic(::Saturating, ::Type{T}) where {T<:Base.BitInteger} = SaturatingInt{T}
integer_arithmetic(alg::IntegerArithmetic, ::Type{Complex{T}}) where {T<:Base.BitInteger} =
    Complex{integer_arithmetic(alg, T)}
integer_arithmetic(::IntegerArithmetic, ::Type{T}) where {T<:ArithmeticInt} = T
integer_arithmetic(::IntegerArithmetic, ::Type{Complex{T}}) where {T<:ArithmeticInt} =
    Complex{T}
integer_arithmetic(alg::IntegerArithmetic, ::Type{T}) where {T} = throw_integer_type(alg, T)

@noinline throw_integer_type(alg::IntegerArithmetic, ::Type{T}) where {T} =
    throw(ArgumentError("$(nameof(typeof(alg))) needs machine integer element types or " *
                        "their complex types, got $T"))

# The stored type of a compute type: the integer of a wrapper.
storage_of(::Type{T}) where {T} = T
storage_of(::Type{<:ArithmeticInt{T}}) where {T} = T
storage_of(::Type{Complex{I}}) where {T,I<:ArithmeticInt{T}} = Complex{T}

# The value that a reduction returns: the integer of a wrapper.
integer_value(a) = a
integer_value(a::ArithmeticInt) = a.x
integer_value(a::Complex{<:ArithmeticInt}) = complex(real(a).x, imag(a).x)

# The column operations of the integer gemm! and gemv!: c = b c, and
# c = c + a t element by element in the arithmetic of the compute type S,
# each term the product and then the sum.
#
# Wrapping arithmetic, for `Reference`, in the integer type, which the loops
# vectorize.
@inline function scale_column!(::Reference, ::Type{S}, c::AbstractVector, b, m::Int) where {S}
    @inbounds for i in 1:m
        c[i] = exact_zero(b) ? zero(S) : b * convert(S, c[i])
    end
    return c
end
@inline function update_column!(::Reference, ::Type{S}, c::AbstractVector, a::AbstractVector,
                                t, m::Int) where {S}
    @inbounds for i in 1:m
        c[i] = convert(S, c[i]) + convert(S, a[i]) * t
    end
    return c
end
# The integers of at most 32 bits: a product and a sum of two of them are
# exact in the type of twice the width, so the loops compute each in it and
# check its range, or clamp it to the range, which they vectorize. A checked
# step that leaves the range raises an `OverflowError` after the step, with
# the column holding the wrapped values of that step.
const NarrowInt = Union{Int8,Int16,Int32,UInt8,UInt16,UInt32}
@inline function scale_column!(::IntegerArithmetic, ::Type{I}, c::AbstractVector, b,
                               m::Int) where {T<:NarrowInt,I<:ArithmeticInt{T}}
    exact_zero(b) && return fill!(c, zero(T))
    return update_column!(nothing, I, c, c, b, m, true)
end
@inline update_column!(::IntegerArithmetic, ::Type{I}, c::AbstractVector, a::AbstractVector, t,
                       m::Int) where {T<:NarrowInt,I<:ArithmeticInt{T}} =
    update_column!(nothing, I, c, a, t, m, false)
# c = a t (scale) or c = c + a t in the type of twice the width.
@inline function update_column!(::Nothing, ::Type{I}, c::AbstractVector, a::AbstractVector, t,
                                m::Int, scale::Bool) where {T,I<:ArithmeticInt{T}}
    W = widen(T)
    lo, hi = W(typemin(T)), W(typemax(T))
    tw = W(t.x)
    if I <: SaturatingInt
        @inbounds @simd for i in 1:m
            q = clamp(W(a[i]) * tw, lo, hi)
            c[i] = (scale ? q : clamp(W(c[i]) + q, lo, hi)) % T
        end
    else
        out = false
        @inbounds @simd for i in 1:m
            q = W(a[i]) * tw
            s = scale ? q : W(c[i]) + q
            out |= (q < lo) | (q > hi) | (s < lo) | (s > hi)
            c[i] = s % T
        end
        out && throw_column_overflow(T)
    end
    return c
end
# Checked 64-bit integers: the overflow flags of the machine operations.
@inline function update_column!(::Checked, ::Type{CheckedInt{T}}, c::AbstractVector,
                                a::AbstractVector, t, m::Int) where {T<:Union{Int64,UInt64}}
    tx = t.x
    out = false
    @inbounds for i in 1:m
        q, o1 = Base.mul_with_overflow(T(a[i]), tx)
        s, o2 = Base.add_with_overflow(T(c[i]), q)
        out |= o1 | o2
        c[i] = s
    end
    out && throw_column_overflow(T)
    return c
end
# The other types, Int128 and UInt128, Saturating 64-bit integers, and the
# scaling of Checked 64-bit integers: the operations of the compute type,
# element by element.
@inline function scale_column!(::IntegerArithmetic, ::Type{S}, c::AbstractVector, b,
                               m::Int) where {S}
    @inbounds for i in 1:m
        c[i] = exact_zero(b) ? zero(S) : b * convert(S, c[i])
    end
    return c
end
@inline function update_column!(::IntegerArithmetic, ::Type{S}, c::AbstractVector,
                                a::AbstractVector, t, m::Int) where {S}
    @inbounds for i in 1:m
        c[i] = convert(S, c[i]) + convert(S, a[i]) * t
    end
    return c
end

@noinline throw_column_overflow(::Type{T}) where {T} =
    throw(OverflowError("a product or a sum left the range of $T"))
