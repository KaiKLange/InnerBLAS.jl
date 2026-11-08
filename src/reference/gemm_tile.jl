# Reference kernel of the matrix product's register tile (`gemm_tile!`).
#
# Evaluation: for each element of the `mr × nr` tile, the sum `s` over the
# inner index `p = 1, ..., kc` in increasing order of `A[i, p] * B[p, j]`,
# accumulated from zero with explicit `fma` on real components (`fma_dot`),
# and then stored as `C[i, j] = fma_axpy(α, s, scale(β, C[i, j]))`, with `-0.0`
# in every component in place of `β*C[i, j]` when `β == 0`, without reading
# `C[i, j]`. These are the operations of `gemv!` for each element
# (`src/reference/gemv.jl`). The panels are used as given: a tile with
# conjugated operands or swapped factors (`TileProduct`) gives the bits of
# this kernel applied to the conjugated panels, or to `transpose(B)` and
# `transpose(A)` with the transposed tile.
#
# Rounding depth: for kc >= 1, a real element has depth `kc + 1` and a
# complex one `2kc + 2`, those of `gemv!` with `kc` columns; for kc = 0 the
# result is `α*0 + β*C[i, j]`. Underflow: `μ = |α| kc + 2` for a real type.

"""
    gemm_tile_reference!(α, A, B, β, C) -> C

Overwrite `C` (`mr × nr`) with `α*A*B + β*C` for `A` of size `mr × kc` and `B`
of size `kc × nr`, element by element in the order of the microkernel
`gemm_tile!`. Generic over the element type, so `BigFloat` operands give
higher-precision results.
"""
function gemm_tile_reference!(α::Number, A::AbstractMatrix, B::AbstractMatrix, β::Number,
                              C::AbstractMatrix)
    check_one_based(:gemm_tile_reference!, A, B, C)
    mr, kc = size(A)
    size(B, 1) == kc && size(C) == (mr, size(B, 2)) ||
        throw(DimensionMismatch("gemm_tile_reference!: A is $(size(A)), B is " *
                                "$(size(B)), C is $(size(C))"))
    S = eltype(C)
    # A real scalar stays real (`convert_scalar`).
    αS = α isa Real ? real(S)(α) : S(α)
    βS = β isa Real ? real(S)(β) : S(β)
    @inbounds for j in axes(C, 2), i in axes(C, 1)
        s = zero(S)
        for p in 1:kc
            s = fma_dot(s, S(A[i, p]), S(B[p, j]))
        end
        t = exact_zero(βS) ? -zero(S) : scale(βS, C[i, j])
        C[i, j] = store_value(eltype(C), fma_axpy(αS, s, t))
    end
    return C
end
