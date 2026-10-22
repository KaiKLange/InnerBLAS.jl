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
