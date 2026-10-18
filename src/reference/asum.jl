# Reference kernels of `asum` and `iamax`.
#
# `asum` evaluation: one accumulator `s` of the result type, starting at zero,
# updated for i = 1, ..., n by `s = s + |x[i]|` for a real type, and by
# `s = (s + |re x[i]|) + |im x[i]|` for a complex type (`asum_add`), with
# each element converted to the result type before its absolute value
# (`widen_to`), so that the absolute value of the smallest integer wraps
# only when the result type is that integer type. The absolute values are
# exact.
#
# Rounding depth: a term is rounded by its own addition and every later one,
# so `D = n` for a real and `D = 2n` for a complex type. Additions in the
# subnormal range are exact and nothing else rounds: `μ = 0`.
#
# `iamax` evaluation: the keys in increasing index order; the first NaN key
# returns its index, and otherwise a key replaces the running maximum only if
# it is larger, so the first of equal maxima is kept. The comparisons are
# exact.

@inline asum_add(s, a::Real) = s + abs(a)
@inline asum_add(s, a::Complex) = (s + abs(real(a))) + abs(imag(a))

function asum_kernel(alg::ReferenceAlgorithm, ::Layout, x::AbstractVector, n::Int)
    s = zero(asum_result_type(alg, x))
    R = typeof(s)
    @inbounds for i in 1:n
        s = asum_add(s, widen_to(R, x[i]))
    end
    return s
end

function rounding_depth(::typeof(asum), ::Reference, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    return T <: Complex ? 2 * Int(n) : Int(n)
end

function underflow_weight(::typeof(asum), ::Algorithm, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return 0
end

function iamax_kernel(alg::ReferenceAlgorithm, ::Layout, x::AbstractVector, n::Int)
    # The keys in the real type of the compute type: those of the element
    # type, or of the widened type under `Widened`.
    R = real(compute_type(alg, x))
    best = iamax_key(widen_to(R, @inbounds x[1]))
    isnan(best) && return 1
    k = 1
    @inbounds for i in 2:n
        key = iamax_key(widen_to(R, x[i]))
        isnan(key) && return i
        if branch_value(key) > branch_value(best)
            best = key
            k = i
        end
    end
    return k
end
