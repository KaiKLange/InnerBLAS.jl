# Reference kernel of `axpy!`.
#
# Evaluation: for i = 1, ..., n, `y[i] = fma(α, x[i], y[i])` for a real type
# (`fma_axpy`). For a complex type each real component is two explicit `fma`:
# `yr = fma(αr, xr, fma(-αi, xi, yr)); yi = fma(αr, xi, fma(αi, xr, yi))`, and
# one `fma` per component when `α` or `x` is real.
#
# Rounding depth: `D = 1` for a real and `D = 2` for a complex type, for
# n >= 1. Each `fma` can underflow once, with no scalar applied later: `μ = 1`
# for a real type, and `√2 · 2` for a complex type with a complex `α` or
# `√2 · 1` with a real `α`.
#
# Empty operations have zero rounding depth and underflow weight.

function axpy_kernel!(::ReferenceAlgorithm, ::Layout, α::Number, x::AbstractVector,
                      y::AbstractVector, n::Int)
    @inbounds for i in 1:n
        y[i] = store_value(eltype(y), fma_axpy(α, x[i], y[i]))
    end
    return nothing
end

function rounding_depth(::typeof(axpy!), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    return T <: Complex ? 2 : 1
end

function underflow_weight(::typeof(axpy!), ::Reference, ::Type{T}, α::Number,
                          n::Integer) where {T<:Number}
    check_dims(n)
    αT = convert_scalar(:axpy!, :α, T, α)
    n == 0 && return 0
    T <: Complex || return 1
    return mul_up(SQRT2_UP, αT isa Real ? 1.0 : 2.0)
end
