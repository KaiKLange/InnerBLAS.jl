# Reference kernel of `scal!`.
#
# Evaluation: for i = 1, ..., n, `x[i] = scale(α, x[i])`: `α * x[i]` for a
# real `α`, one product per real component, and for a complex `α` of complex
# data `(fma(-αi, xi, αr*xr), fma(αi, xr, αr*xi))`.
#
# Rounding depth: `D = 1` for a real and `D = 2` for a complex type, for
# n >= 1, the largest over the scalars. Each product and `fma` can underflow
# once, with no scalar applied later: `μ = 1` for a real type, and `√2 · 2` for
# a complex type with a complex `α` or `√2 · 1` with a real `α`.
#
# Empty operations have zero rounding depth and underflow weight.

function scal_kernel!(::ReferenceAlgorithm, ::Layout, α::Number, x::AbstractVector, n::Int)
    @inbounds for i in 1:n
        x[i] = store_value(eltype(x), scale(α, x[i]))
    end
    return nothing
end

function rounding_depth(::typeof(scal!), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    return T <: Complex ? 2 : 1
end

function underflow_weight(::typeof(scal!), ::Reference, ::Type{T}, α::Number,
                          n::Integer) where {T<:Number}
    check_dims(n)
    αT = convert_scalar(:scal!, :α, T, α)
    n == 0 && return 0
    T <: Complex || return 1
    return mul_up(SQRT2_UP, αT isa Real ? 1.0 : 2.0)
end
