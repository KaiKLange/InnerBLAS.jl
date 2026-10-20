# Shared reference types and scalar factors for tests and benchmark checks.
# This file uses only Base and is included in each validation module.

"""
    reference_type(T) -> Type

The type in which exact results and bounds for data of type `T` are computed:
`Float64` for `Float16` and `Float32`, `BigFloat` for `Float64`, `Int128` for
an integer of at most 32 bits, `BigInt` for a wider integer, the rational of
the integer's reference type for a rational, and the complex type of the
corresponding real type for complex `T`. Its error is negligible beside the
bounds being tested, and its exponent range does not overflow for the
products of the tests; an integer reference is exact, and `Int128` holds a
sum of `2^62` products of 32-bit integers.
"""
reference_type(::Type{Float16}) = Float64
reference_type(::Type{Core.BFloat16}) = Float64
reference_type(::Type{Float32}) = Float64
reference_type(::Type{Float64}) = BigFloat
reference_type(::Type{T}) where {T<:Union{Int8,Int16,Int32,UInt8,UInt16,UInt32}} = Int128
reference_type(::Type{T}) where {T<:Union{Int64,Int128,UInt64,UInt128}} = BigInt
reference_type(::Type{Rational{T}}) where {T} = Rational{reference_type(T)}
reference_type(::Type{Complex{T}}) where {T} = Complex{reference_type(T)}

"""
    complex_factor(T, α, β) -> real(reference_type(T))

The factor `K` of the error bound: 1 for a real `T`, `√2` for a complex `T`
with real `α` and `β`, and 2 otherwise (theory, complex product bound).
"""
function complex_factor(::Type{T}, α::Number, β::Number) where {T}
    R = real(reference_type(T))
    T <: Real && return one(R)
    return isreal(α) && isreal(β) ? sqrt(R(2)) : R(2)
end
