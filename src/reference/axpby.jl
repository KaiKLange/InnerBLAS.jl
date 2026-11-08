# Reference kernel of `axpby!`.
#
# Evaluation: for i = 1, ..., n, `y[i] = fma_axpy(α, x[i], scale(β, y[i]))`.
# For a real type this is `fma(α, x[i], β*y[i])`. For a complex type `scale`
# forms `t = β*y[i]` with one product per component for a real `β` and
# `(fma(-βi, yi, βr*yr), fma(βi, yr, βr*yi))` for a complex `β`, and `fma_axpy`
# adds `α*x[i]` with one `fma` per component for a real `α` and two for a
# complex `α`. With `β == 0` the entry point calls `scale_copy_kernel!`,
# `y[i] = scale(α, x[i])`.
#
# Rounding depth: `D = 2` for a real type; for a complex type the roundings of
# `scale` (1 or 2) and of `fma_axpy` (1 or 2) add up to at most `D = 4`. The
# quick paths have smaller depths. Every product and `fma` can underflow once,
# with no scalar applied later: `μ = 2` for a real type, and for a complex
# type `√2` times the roundings per component, `(1 or 2) + (1 or 2)` for a
# real or complex `β` and `α`.
#
# Empty operations have zero rounding depth and underflow weight.

function axpby_kernel!(::ReferenceAlgorithm, ::Layout, α::Number, x::AbstractVector, β::Number,
                       y::AbstractVector, n::Int)
    @inbounds for i in 1:n
        y[i] = store_value(eltype(y), fma_axpy(α, x[i], scale(β, y[i])))
    end
    return nothing
end

function scale_copy_kernel!(::ReferenceAlgorithm, ::Layout, α::Number, x::AbstractVector,
                            y::AbstractVector, n::Int)
    @inbounds for i in 1:n
        y[i] = store_value(eltype(y), scale(α, x[i]))
    end
    return nothing
end

function rounding_depth(::typeof(axpby!), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    return T <: Complex ? 4 : 2
end

function underflow_weight(::typeof(axpby!), ::Reference, ::Type{T}, α::Number, β::Number,
                          n::Integer) where {T<:Number}
    check_dims(n)
    αT = convert_scalar(:axpby!, :α, T, α)
    βT = convert_scalar(:axpby!, :β, T, β)
    n == 0 && return 0
    T <: Complex || return 2
    roundings = (αT isa Real ? 1.0 : 2.0) + (βT isa Real ? 1.0 : 2.0)
    return mul_up(SQRT2_UP, roundings)
end
