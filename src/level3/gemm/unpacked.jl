# The unpacked driver of `gemm!` (implementation plan, section 3.7):
# register tiles (`gemm_tile!`) applied directly to the operands.
#
# Evaluation: each element of `C` is the tile's inner product over the whole
# inner dimension, from zero in the order of `p`, and the store of `gemv!`,
# which are the operations of the reference kernel. The results are its bits
# for every tile and every traversal. The driver does not split the inner
# dimension: a driver that adds blocks of `kc` steps to `C` stores each
# element once per block, which changes the bits.
#
# Traversal: groups of `NR` columns of `C`, then single columns. In a group,
# tiles of `R` vectors of `W` rows while they fit, then tiles of `R ÷ 2, R ÷ 4,
# ..., 1` vectors as many as fit, then single vectors of halving width down to
# one row, as the blocks of `gemv!` do. For each tile of `RW × NR`, the bottom
# edge adds about `log2 W + log2 R` tiles and the right edge one tile with one
# column: for the default tile, `R = 1`, 4 tiles for Float64 and 5 for
# Float32, each with `NR` columns and with one, are compiled per layout.
#
# The four flag pairs of a real type, all with unit-stride columns:
# - `A*B` and `A*transpose(B)`: the tile reads the rows of `op(A)` as vectors
#   from the columns of `A`, and the elements of `op(B)` from the columns of
#   `B` (`ColumnPanel`) or from its rows (`RowPanel`).
# - `transpose(A)*B`: the rows of `op(A)` are rows of `A`, which the tile
#   reads one element at a time at the stride of the columns of `A` into the
#   same vectors. On a Xeon W-2145 this ran at about a quarter of the speed of
#   `A*B`, and its loop keeps stack accesses with AVX2 code.
# - `transpose(A)*transpose(B)`: computed as `transpose(C) = B*A`, a tile of
#   rows of `B` by columns of `A` stored into rows of `C`. The product of two
#   elements is the same in either order, `fma(a, b, s) == fma(b, a, s)`, so
#   the bits are those of `C = op(A)*op(B)`.
# Complex types, which have no tile yet, and other layouts run the loops of
# the reference kernel, with the same bits.

@noinline function gemm_kernel!(::Unpacked{W,R,NR,KU}, lay::Layout, fa::OpFlag,
                                fb::OpFlag, α::Number, A::AbstractMatrix{T},
                                B::AbstractMatrix, β::Number, C::AbstractMatrix, m::Int,
                                n::Int, k::Int) where {W,R,NR,KU,T}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    if T <: Union{Float32,Float64} && lay isa UnitStride
        GC.@preserve A B C begin
            a = ColumnPanel{T}(first_address(A), stride(A, 2))
            b = ColumnPanel{T}(first_address(B), stride(B, 2))
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            if fa isa NoTrans
                gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), k, α, a,
                               fb isa NoTrans ? b : transposed(b), β, c, m, n)
            elseif fb isa NoTrans
                gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), k, α, transposed(a), b, β,
                               c, m, n)
            else
                # transpose(C) = B*A: a tile of rows of B by columns of A,
                # stored into rows of C.
                gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), k, α, b, a, β,
                               transposed(c), n, m)
            end
        end
    else
        gemm_kernel!(Reference(), lay, fa, fb, α, A, B, β, C, m, n, k)
    end
    return nothing
end

# Groups of NR columns, then single columns.
@inline function gemm_unpacked!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, k::Int, α, a, b,
                                β, c, m::Int, n::Int) where {W,R,NR,KU}
    j = 1
    while j + NR - 1 <= n
        gemm_rows!(Val(W), Val(R), Val(NR), Val(KU), k, α, a, b, β, c, m, j)
        j += NR
    end
    while j <= n
        gemm_rows!(Val(W), Val(R), Val(1), Val(KU), k, α, a, b, β, c, m, j)
        j += 1
    end
    return nothing
end

# All rows of the columns `j, ..., j + NR - 1`.
@inline function gemm_rows!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, k::Int, α, a, b, β,
                            c, m::Int, j::Int) where {W,R,NR,KU}
    i = gemm_row_vectors!(Val(W), Val(R), Val(NR), Val(KU), k, α, a, b, β, c, m, 1, j)
    gemm_row_narrow!(Val(W ÷ 2), Val(NR), Val(KU), k, α, a, b, β, c, m, i, j)
    return nothing
end

# Tiles of R vectors while they fit, then of R ÷ 2, ..., 1; returns the first
# row left.
@inline gemm_row_vectors!(::Val{W}, ::Val{0}, ::Val{NR}, ::Val{KU}, k::Int, α, a, b, β, c,
                          m::Int, i::Int, j::Int) where {W,NR,KU} = i
@inline function gemm_row_vectors!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, k::Int, α, a,
                                   b, β, c, m::Int, i::Int, j::Int) where {W,R,NR,KU}
    while i + R * W - 1 <= m
        gemm_tile!(RegisterTile{W,R,NR,KU}(), k, α, panel_at(a, i, 1), panel_at(b, 1, j), β,
                   panel_at(c, i, j))
        i += R * W
    end
    return gemm_row_vectors!(Val(W), Val(R ÷ 2), Val(NR), Val(KU), k, α, a, b, β, c, m, i,
                             j)
end

# Single vectors of w = W/2, W/4, ..., 1 rows, each if it fits.
@inline gemm_row_narrow!(::Val{0}, ::Val{NR}, ::Val{KU}, k::Int, α, a, b, β, c, m::Int,
                         i::Int, j::Int) where {NR,KU} = nothing
@inline function gemm_row_narrow!(::Val{w}, ::Val{NR}, ::Val{KU}, k::Int, α, a, b, β, c,
                                  m::Int, i::Int, j::Int) where {w,NR,KU}
    if i + w - 1 <= m
        gemm_tile!(RegisterTile{w,1,NR,KU}(), k, α, panel_at(a, i, 1), panel_at(b, 1, j), β,
                   panel_at(c, i, j))
        i += w
    end
    return gemm_row_narrow!(Val(w ÷ 2), Val(NR), Val(KU), k, α, a, b, β, c, m, i, j)
end

# The transpose of a matrix stored by columns, as a panel with unit-stride
# rows.
@inline transposed(p::ColumnPanel{T}) where {T} = RowPanel{T}(p.p, p.cs)

# The panel whose first element is element (i, j) of `p`.
@inline panel_at(p::ColumnPanel{T}, i::Int, j::Int) where {T} =
    ColumnPanel{T}(pointer(p, i, j), p.cs)
@inline panel_at(p::RowPanel{T}, i::Int, j::Int) where {T} =
    RowPanel{T}(pointer(p, i, j), p.rs)

default_algorithm(::typeof(gemm!), A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} =
    Unpacked{default_width(T),1,6,1}()

rounding_depth(f::typeof(gemm!), ::Unpacked, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, m, n, k)
underflow_weight(f::typeof(gemm!), ::Unpacked, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n, k)
