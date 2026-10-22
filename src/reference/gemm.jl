# Reference kernel of `gemm!`.
#
# Evaluation: for each element `C[i, j]`, column by column, the sum `s` over
# the inner index `p = 1, ..., k` in increasing order of
# `op(A)[i, p] * op(B)[p, j]`, accumulated from zero with explicit `fma` on
# real components as in the reference `gemv!` (`fma_dot`), and then stored as
# `fma_axpy(α, s, scale(β, C[i, j]))`, with `-0.0` in place of `β*C[i, j]`
# when `β == 0`, without reading `C[i, j]`. These are the operations of the
# reference `gemv!` for each element (`src/reference/gemv.jl`), whose
# comments state the complex store; the accumulator type and the widening of
# each element before conjugation are the same. An element of `op(A)` or
# `op(B)` is conjugated for `ConjTrans()`.
#
# Rounding depth and underflow weight: those of the reference `gemv!` with
# `k` columns, for every element: `D = k + 1` for a real and `2k + 2` for a
# complex type when `k >= 1`, and `μ = |α| k + 2` for a real type.

function gemm_kernel!(alg::ReferenceAlgorithm, ::Layout, fa::OpFlag, fb::OpFlag, α::Number,
                      A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                      m::Int, n::Int, k::Int)
    S = widened(alg, accumulator_type(eltype(A), eltype(B), eltype(C)))
    R = real(S)
    negzero = beta_zero_term(α, S, typeof(scale(β, zero(eltype(C)))))
    @inbounds for j in 1:n, i in 1:m
        s = zero(S)
        for p in 1:k
            a = widen_to(R, fa isa NoTrans ? A[i, p] : A[p, i])
            b = widen_to(R, fb isa NoTrans ? B[p, j] : B[j, p])
            s = fma_dot(s, op_conj(fa, a), op_conj(fb, b))
        end
        t = exact_zero(β) ? negzero : scale(β, C[i, j])
        C[i, j] = fma_axpy(α, s, t)
    end
    return C
end

function rounding_depth(::typeof(gemm!), alg::Reference, ::Type{T}, m::Integer, n::Integer,
                        k::Integer) where {T<:Number}
    check_dims(m, n, k)
    (m == 0 || n == 0) && return 0
    return rounding_depth(gemv!, alg, T, m, k)
end

function underflow_weight(::typeof(gemm!), alg::Reference, ::Type{T}, α::Number,
                          m::Integer, n::Integer, k::Integer) where {T<:Number}
    check_dims(m, n, k)
    αT = convert_scalar(:gemm!, :α, T, α)
    return underflow_weight(gemv!, alg, T, αT, m, k)
end

# Machine integers with `op(A) = A`: wrapping arithmetic is exact modulo 2^n,
# so every order of the terms gives the bits of the order above, and the
# columns of C take `β C` and then the columns of A scaled by `α op(B)[p, j]`,
# which reads A along its columns. On a Xeon W-2145 this takes a tenth of the
# time of the order above at orders 64 to 512, as long as the generic `mul!`
# of LinearAlgebra. `Checked` and `Saturating`, whose results depend on the
# order, keep the order above.
function gemm_kernel!(::Reference, ::Layout, ::NoTrans, fb::OpFlag, α::Number,
                      A::AbstractMatrix{<:Base.BitInteger}, B::AbstractMatrix{<:Base.BitInteger},
                      β::Number, C::AbstractMatrix{<:Base.BitInteger}, m::Int, n::Int, k::Int)
    S = accumulator_type(eltype(A), eltype(B), eltype(C))
    a, b = convert(S, α), convert(S, β)
    @inbounds for j in 1:n
        if exact_zero(b)
            for i in 1:m
                C[i, j] = zero(S)
            end
        else
            for i in 1:m
                C[i, j] = b * convert(S, C[i, j])
            end
        end
        for p in 1:k
            t = a * convert(S, fb isa NoTrans ? B[p, j] : B[j, p])
            for i in 1:m
                C[i, j] = convert(S, C[i, j]) + convert(S, A[i, p]) * t
            end
        end
    end
    return C
end
