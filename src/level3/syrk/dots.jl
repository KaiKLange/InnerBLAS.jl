# The triangle of a product by inner products, for `syrk!`, `herk!` and
# `gemmt!` with `Fast` (`rank_k_dots`): each element of the triangle is the
# element of the `Vectorized` `gemm!` with the same flags
# (`src/level3/gemm/dots.jl`), one inner product of `W` chains over the
# whole inner dimension, where the register tiles run one chain per element.
#
# Traversal: the columns of `C` in groups of `DOTS_ROW_COLUMNS`. The rows of
# a group below its diagonal block, for the lower triangle, or above it, for
# the upper one, are one product of the `Vectorized` `gemm!`; each column of
# the diagonal block is one more, of its rows in the triangle. The groups
# change the speed only: each element is the same inner product in every
# product that contains it.

"""
    RANK_K_DOTS_FLOAT64 = 512

The triangles that `syrk!`, `herk!` and `gemmt!` with `Fast` compute by the
inner products of the `Vectorized` `gemm!`: arrays of one BLAS element type
with unit-stride columns and the shapes at which `gemm!` with `Fast` takes
them (`GEMM_DOTS_INNER`): `op(A)` transposed or conjugated and `op(B) = B`
(for `syrk!` and `herk!`, `B = A`), an inner dimension of at least
`GEMM_DOTS_INNER` (256), an order of at most `alg.gemm_dots_max` (32) and an
`op(A)` of at most `GEMM_DOTS_BYTES`, and for Float64 with more than 4 rows
an inner dimension of at least `RANK_K_DOTS_FLOAT64`. Each element then has
the bits of that element of `gemm!` with `Fast` and the same flags. On a
Xeon W-2145 these triangles took 0.08 to 0.97 times the time of the tiles
of the default with a workspace (Float32 0.10 to 0.91, ComplexF32 0.08 to
0.73, ComplexF64 0.15 to 0.57, Float64 0.25 to 0.97), the least for few
rows and long inner dimensions; Float64 from 8 rows at 256 steps took 1.01
to 1.17 times as long.
"""
const RANK_K_DOTS_FLOAT64 = 512

@inline function rank_k_dots(alg::Algorithm, fa::OpFlag, fb::OpFlag, ::Type{T}, n::Int,
                             k::Int, arrays::AbstractMatrix...) where {T}
    return gemm_dots(alg, fa, fb, T, n, n, k) &&
           (T !== Float64 || n <= 4 || k >= RANK_K_DOTS_FLOAT64) &&
           all(a -> eltype(a) === T, arrays) && layout(arrays...) isa UnitStride
end

# The triangle `lower` of `C = α op(A) op(B) + β C` of order `n >= 1` with
# `k >= 1` and the scalars converted to the compute type, by the
# `Vectorized` algorithm `alg` of `gemm!`; a real diagonal for `herm`.
@noinline function rank_k_dots!(alg::Vectorized, herm::Val, lower::Bool, fa::OpFlag,
                                fb::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                                β::Number, C::AbstractMatrix, n::Int, k::Int)
    H = DOTS_ROW_COLUMNS
    j = 1
    while j <= n
        h = min(H, n - j + 1)
        last = j + h - 1
        for q in j:last
            rank_k_dots_block!(alg, fa, fb, α, A, B, β, C, lower ? (q:last) : (j:q), q:q, k)
        end
        rows = lower ? ((last + 1):n) : (1:(j - 1))
        isempty(rows) || rank_k_dots_block!(alg, fa, fb, α, A, B, β, C, rows, j:last, k)
        j += h
    end
    herm === Val(true) && eltype(C) <: Complex && real_diagonal!(C, n)
    return nothing
end

# The rows `rows` and columns `cols` of C by one product of `gemm!`.
@inline function rank_k_dots_block!(alg::Vectorized, fa::OpFlag, fb::OpFlag, α::Number,
                                    A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                    C::AbstractMatrix, rows::UnitRange{Int},
                                    cols::UnitRange{Int}, k::Int)
    a = fa isa NoTrans ? view(A, rows, :) : view(A, :, rows)
    b = fb isa NoTrans ? view(B, :, cols) : view(B, cols, :)
    c = view(C, rows, cols)
    gemm_kernel!(alg, layout(a, b, c), fa, fb, α, a, b, β, c, length(rows), length(cols), k)
    return nothing
end
