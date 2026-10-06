# Reference kernels of `trsv!` and `trmv!`.
#
# `trsv!`: the loops of the reference `trsm!` on the left with `α = 1` for one
# column. For each element in the order of the substitution, from the first
# for a lower triangular `op(A)`, `t = x[i]`, then
# `t = fma_dot(t, -op(A)[i, p], x[p])` for the elements `p` solved before it in
# that order, and `x[i] = divide(t, op(A)[i, i])`, or `t` for a unit diagonal.
#
# `trmv!`: for each element, from the first for an upper triangular `op(A)` and
# from the last for a lower one, `s = 0`, then `s = fma_dot(s, op(A)[i, p], x[p])`
# for the columns `p` of row `i` of the triangle from the diagonal outward,
# `p = i, i + 1, ..., n` for an upper and `p = i, i - 1, ..., 1` for a lower
# triangular `op(A)`, with `op(A)[i, i] = 1` for a unit diagonal, which is not
# read, and `x[i] = s`. The elements of `x` that a later element reads are not
# written before it. This is the order of the reference BLAS, which lets both
# a traversal by rows and one by columns run in place.
#
# Rounding depth: that of `trsm!` for `trsv!`, `n + 1` for a real and `2n + 4`
# for a complex type; for `trmv!`, the inner product of `n` terms, `n` for a
# real and `2n` for a complex type.

function trsv_kernel!(::Reference, ::Layout, flags::TrsmFlags, fa::OpFlag,
                      A::AbstractMatrix, x::AbstractVector, n::Int)
    T = compute_type(A, x)
    R = real(T)
    forward = flags.forward
    @inbounds for s in 1:n
        i = forward ? s : n - s + 1
        t = convert(T, x[i])
        for q in 1:(s - 1)
            p = forward ? q : n - q + 1
            a = widen_to(R, op_getindex(fa, A, i, p))
            t = fma_dot(t, -a, widen_to(R, x[p]))
        end
        x[i] = flags.unit ? t : divide(t, widen_to(R, op_getindex(fa, A, i, i)))
    end
    return x
end

function trmv_kernel!(::Reference, ::Layout, lower::Bool, unit::Bool, fa::OpFlag,
                      A::AbstractMatrix, x::AbstractVector, n::Int)
    S = accumulator_type(eltype(A), eltype(x), eltype(x))
    R = real(S)
    @inbounds for s in 1:n
        i = lower ? n - s + 1 : s
        acc = zero(S)
        for p in (lower ? (i:-1:1) : (i:n))
            a = p == i && unit ? one(R) : widen_to(R, op_getindex(fa, A, i, p))
            acc = fma_dot(acc, a, widen_to(R, x[p]))
        end
        x[i] = acc
    end
    return x
end

function rounding_depth(::typeof(trsv!), alg::Union{Reference,Vectorized}, ::Type{T},
                        n::Integer) where {T<:Number}
    return rounding_depth(trsm!, Reference(), T, n)
end
function rounding_depth(::typeof(trmv!), alg::Union{Reference,Vectorized}, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    return T <: Complex ? 2 * Int(n) : Int(n)
end
underflow_weight(::typeof(trsv!), alg::Union{Reference,Vectorized}, ::Type{T},
                 n::Integer) where {T<:Number} = underflow_weight(trsm!, Reference(), T, 1, n)
function underflow_weight(::typeof(trmv!), alg::Union{Reference,Vectorized}, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return T <: Complex ? mul_up(SQRT2_UP, up(2 * Int(n))) : Int(n)
end
