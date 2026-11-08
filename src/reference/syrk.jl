# Reference kernel of `syrk!` and `herk!`.
#
# Evaluation: for each element `(i, j)` of the triangle, column by column, the
# operations of the reference `gemm!`: the sum `s` over `p = 1, ..., k` in
# increasing order of `op(A)[i, p] * op(B)[p, j]`, where `B = A` and `op(B)`
# is the transpose of `op(A)` for `syrk!` and its adjoint for `herk!`,
# accumulated from zero with `fma_dot`, and then the store
# `fma_axpy(α, s, scale(β, C[i, j]))`, with `-0.0` in place of `β*C[i, j]` when
# `β == 0`. For `herk!` of a complex type, the diagonal element is the real
# part of that value, `fma(α, real(s), β*real(C[i, i]))`, with an imaginary
# part `+0.0`.
#
# Rounding depth and underflow weight: those of the reference `gemm!` with
# inner dimension `k`.

function rank_k_kernel!(alg::ReferenceAlgorithm, ::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
                        fb::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                        β::Number, C::AbstractMatrix, n::Int, k::Int, ws=nothing)
    S = widened(alg, accumulator_type(eltype(A), eltype(B), eltype(C)))
    R = real(S)
    negzero = beta_zero_term(α, S, typeof(scale(β, zero(eltype(C)))))
    @inbounds for j in 1:n, i in triangle_rows(uplo, j, n)
        s = zero(S)
        for p in 1:k
            a = widen_to(R, fa isa NoTrans ? A[i, p] : A[p, i])
            b = widen_to(R, fb isa NoTrans ? B[p, j] : B[j, p])
            s = fma_dot(s, op_conj(fa, a), op_conj(fb, b))
        end
        v = rank_k_store(herm, i == j, α, s, β, C, i, j, negzero)
        C[i, j] = store_value(eltype(C), v)
    end
    return C
end

# The store of one element: that of gemm!, and for the diagonal of herk! of a
# complex type its real part, from the real part of C[i, i].
@inline function rank_k_store(::Val{herm}, diagonal::Bool, α, s, β, C, i, j,
                              negzero) where {herm}
    if herm && diagonal && eltype(C) <: Complex
        R = real(eltype(C))
        t = exact_zero(β) ? -zero(R) : β * real(C[i, i])
        return complex(fma(α, real(s), t), zero(R))
    end
    t = exact_zero(β) ? negzero : scale(β, C[i, j])
    return fma_axpy(α, s, t)
end
