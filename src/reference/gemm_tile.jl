# Reference kernel of the matrix product's register tile (`gemm_tile!`).
#
# Evaluation: for each element of the `mr × nr` tile, the sum `s` over the
# inner index `p = 1, ..., kc` in increasing order, accumulated from zero with
# explicit `fma`, and then stored as `C[i, j] = fma(α, s, β*C[i, j])`, or
# `fma(α, s, -0.0)` when `β == 0`, without reading `C[i, j]`. These are the
# operations of the real `gemv!` for each element (`src/reference/gemv.jl`).
# Real types only.
#
# Rounding depth: for kc >= 1, the product terms have depth `kc + 1` and the
# term `β*C[i, j]` depth 2, so `D = kc + 1`; for kc = 0 the result is
# `fma(α, 0, β*C[i, j])`, with depth 1. Underflow: `μ = |α| kc + 2`.

"""
    gemm_tile_reference!(α, A, B, β, C) -> C

Overwrite `C` (`mr × nr`) with `α*A*B + β*C` for `A` of size `mr × kc` and `B`
of size `kc × nr`, element by element in the order of the microkernel
`gemm_tile!`. Real types only; generic over the element type, so `BigFloat`
operands give higher-precision results.
"""
function gemm_tile_reference!(α::Real, A::AbstractMatrix{<:Real}, B::AbstractMatrix{<:Real},
                              β::Real, C::AbstractMatrix{<:Real})
    mr, kc = size(A)
    size(B, 1) == kc && size(C) == (mr, size(B, 2)) ||
        throw(DimensionMismatch("gemm_tile_reference!: A is $(size(A)), B is " *
                                "$(size(B)), C is $(size(C))"))
    S = eltype(C)
    @inbounds for j in axes(C, 2), i in axes(C, 1)
        s = zero(S)
        for p in 1:kc
            s = fma(S(A[i, p]), S(B[p, j]), s)
        end
        t = iszero(β) ? -zero(S) : S(β) * C[i, j]
        C[i, j] = fma(S(α), s, t)
    end
    return C
end
