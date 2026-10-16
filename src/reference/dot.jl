# Reference kernel of `dotc`, `dotu` and `dot`.
#
# Evaluation: one accumulator per real component, starting at zero, updated for
# i = 1, ..., n with explicit `fma` on real components (`fma_dot`). For a real
# type this is `s = fma(x[i], y[i], s)`. For a complex type both real products
# of each complex product enter the same accumulator, real parts first:
# `sr = fma(xr, yr, sr); sr = fma(-xi, yi, sr); si = fma(xr, yi, si);
# si = fma(xi, yr, si)`, with the signs of `xi` flipped for `dotc`. The
# accumulators have the type of a sum of products of the two element types, and
# each element is converted to their real type before it is conjugated or
# negated (`widen_to`).
#
# Rounding depth: a term created by the i-th update is rounded by that `fma`
# and every later one of its chain, so `D = n` for a real and `D = 2n` for a
# complex type. Every `fma` can underflow once, with no scalar applied later:
# `μ = n` for a real type, and `√2 · 2n` for a complex type.

function dot_kernel(alg::ReferenceAlgorithm, ::Layout, flag::Union{Trans,ConjTrans},
                    x::AbstractVector, y::AbstractVector, n::Int)
    s = zero(dot_result_type(alg, x, y))
    R = real(typeof(s))
    @inbounds for i in 1:n
        s = fma_dot(s, op_conj(flag, widen_to(R, x[i])), widen_to(R, y[i]))
    end
    return s
end

const DotKernel = Union{typeof(dot),typeof(dotc),typeof(dotu)}

function rounding_depth(::DotKernel, ::Reference, ::Type{T}, n::Integer) where {T<:Number}
    check_dims(n)
    return T <: Complex ? 2 * Int(n) : Int(n)
end

function underflow_weight(::DotKernel, ::Reference, ::Type{T}, n::Integer) where {T<:Number}
    check_dims(n)
    return T <: Complex ? mul_up(SQRT2_UP, up(2n)) : Int(n)
end
