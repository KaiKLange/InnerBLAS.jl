# The unpacked driver of `gemm!` (implementation plan, section 3.7):
# register tiles (`gemm_tile!`) applied directly to the operands.
#
# Evaluation: each element of `C` is the tile's inner product over the whole
# inner dimension, from zero in the order of `p`, and the store of `gemv!`,
# which are the operations of the reference kernel. The results are its bits
# for every tile and every traversal. `Unpacked` does not split the inner
# dimension: a driver that adds blocks of `kc` steps to `C` stores each
# element once per block, which changes the bits. `BySize` runs this driver on
# the blocks of `kc` steps of its packed driver (`gemm_unpacked_blocks!`), so
# that both give the same bits.
#
# Traversal: groups of `NR` columns of `C`, then single columns. In a group,
# tiles of `R` vectors of `W` rows while they fit, then tiles of `R ÷ 2, R ÷ 4,
# ..., 1` vectors as many as fit, then the remaining rows: one masked tile of
# one vector for `A` by columns, single vectors of halving width down to one
# row for `A` by rows (`gemm_rows!`). For each tile of `RW × NR`, the bottom
# edge adds about `log2 R + 1` tiles, `log2 W + log2 R` with `A` by rows,
# and the right edge one tile with one column: for the default tile, `R = 1`,
# 2 tiles, each with `NR` columns and with one, are compiled per layout and
# form of the products, and with `A` by rows 4 for Float64, 5 for Float32,
# 3 for ComplexF64 and 4 for ComplexF32. The nine pairs of flags of a complex
# type give nine forms and layouts.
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
# Complex types take the same paths with the complex tile, whose form of the
# products (`TileProduct`) conjugates an operand of the flag `'C'` and, for
# `transpose(C) = B*A`, makes the broadcast operand, of `A`, the first factor:
# a complex product adds the two products of its imaginary part in the order
# of the factors, so the swap keeps the order of the reference kernel. Other
# layouts run the loops of the reference kernel, with the same bits.

gemm_kernel!(alg::Unpacked, lay::Layout, fa::OpFlag, fb::OpFlag, α::DriverScalar,
             A::AbstractMatrix, B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix,
             m::Int, n::Int, k::Int) =
    gemm_unpacked_blocks!(alg, k, lay, fa, fb, α, A, B, β, C, m, n, k)

# The unpacked driver on blocks of kc steps of the inner dimension, one after
# the other: the first block with β, the later ones with a real 1, whose
# product with C is exact, as the packed driver adds them (`BySize`). With
# kc >= k, one block: the bits of the reference kernel. Other layouts run the
# loops of the reference kernel on the same blocks.
@noinline function gemm_unpacked_blocks!(::Unpacked{W,R,NR,KU}, kc::Int, lay::Layout,
                                         fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                         A::AbstractMatrix{T}, B::AbstractMatrix,
                                         β::DriverScalar, C::AbstractMatrix, m::Int, n::Int,
                                         k::Int) where {W,R,NR,KU,T}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A B C begin
            a = ColumnPanel{T}(first_address(A), stride(A, 2))
            b = ColumnPanel{T}(first_address(B), stride(B, 2))
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            αt = tile_scalar(T, α)
            βfirst, βlater = tile_scalar(T, β), tile_scalar(T, one(real(T)))
            pc = 1
            while pc <= k
                kb = min(kc, k - pc + 1)
                βt = pc == 1 ? βfirst : βlater
                # Steps pc, ..., pc + kb - 1: the columns of the vector
                # operand and the rows of the broadcast operand from pc on.
                if fa isa NoTrans
                    gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU),
                                   tile_product(T, fa, fb, Val(false)), kb, αt,
                                   panel_at(a, 1, pc),
                                   panel_at(fb isa NoTrans ? b : transposed(b), pc, 1), βt,
                                   c, m, n)
                elseif fb isa NoTrans
                    gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU),
                                   tile_product(T, fa, fb, Val(false)), kb, αt,
                                   panel_at(transposed(a), 1, pc), panel_at(b, pc, 1), βt,
                                   c, m, n)
                else
                    # transpose(C) = B*A: a tile of rows of B by columns of A,
                    # stored into rows of C.
                    gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU),
                                   tile_product(T, fb, fa, Val(true)), kb, αt,
                                   panel_at(b, 1, pc), panel_at(a, pc, 1), βt,
                                   transposed(c), n, m)
                end
                pc += kb
            end
        end
    else
        reference_blocks!(kc, lay, fa, fb, α, A, B, β, C, m, n, k)
    end
    return nothing
end

# The loops of the reference kernel on blocks of kc steps, or on the whole
# inner dimension for kc >= k, with the scalars of the compute type: for
# `ScalarParts`, those of their kinds.
@inline function reference_blocks!(kc::Int, lay::Layout, fa::OpFlag, fb::OpFlag, α::Number,
                                   A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                   C::AbstractMatrix, m::Int, n::Int, k::Int)
    if kc >= k
        gemm_kernel!(Reference(), lay, fa, fb, α, A, B, β, C, m, n, k)
    else
        gemm_blocks_reference!(kc, lay, fa, fb, α, A, B, β, C, m, n, k)
    end
    return nothing
end
@inline reference_blocks!(kc::Int, lay::Layout, fa::OpFlag, fb::OpFlag, α::ScalarParts,
                          A::AbstractMatrix, B::AbstractMatrix, β::ScalarParts,
                          C::AbstractMatrix, m::Int, n::Int, k::Int) =
    with_kinds((a, b) -> reference_blocks!(kc, lay, fa, fb, a, A, B, b, C, m, n, k), α, β)

# `f(α, β)` with the scalars of the kinds of `α` and `β`.
@inline function with_kinds(f, α::ScalarParts, β::ScalarParts)
    a = complex(α.re, α.im)
    b = complex(β.re, β.im)
    if α.complex
        β.complex ? f(a, b) : f(a, β.re)
    else
        β.complex ? f(α.re, b) : f(α.re, β.re)
    end
end

# The scalars of the tile: of the real type itself, and the parts of either
# kind for a complex type (`ScalarParts`).
@inline tile_scalar(::Type{T}, a::T) where {T<:Real} = a
@inline tile_scalar(::Type{Complex{F}}, a::Number) where {F} = ScalarParts(F, a)
@inline tile_scalar(::Type{Complex{F}}, a::ScalarParts{F}) where {F} = a

# The scalars that `gemm!` passes to the drivers of a tiled algorithm: for a
# complex type their parts, so that the drivers compile once for the four
# pairs of real and complex `α` and `β`, as the tiles do; the scalars
# themselves otherwise.
@inline driver_scalar(::Union{Unpacked,Packed,BySize}, ::Type{T},
                       a::Number) where {T<:Complex} = ScalarParts(real(T), a)
@inline driver_scalar(::Algorithm, ::Type, a::Number) = a

# The form of the tile's products for the flag of the vector operand, the
# flag of the broadcast operand, and whether the broadcast operand is the
# first factor (`TileProduct`). A real tile has one form.
@inline tile_product(::Type{T}, fv::OpFlag, fu::OpFlag, ::Val{S}) where {T<:Real,S} =
    TileProduct{false,false,false}()
@inline tile_product(::Type{T}, fv::OpFlag, fu::OpFlag, ::Val{S}) where {T<:Complex,S} =
    TileProduct{fv isa ConjTrans,fu isa ConjTrans,S}()

# Groups of NR columns, then single columns.
@inline function gemm_unpacked!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α,
                                a, b, β, c, m::Int, n::Int) where {W,R,NR,KU}
    j = 1
    while j + NR - 1 <= n
        gemm_rows!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, j)
        j += NR
    end
    while j <= n
        gemm_rows!(Val(W), Val(R), Val(1), Val(KU), form, k, α, a, b, β, c, m, j)
        j += 1
    end
    return nothing
end

# All rows of the columns `j, ..., j + NR - 1`: tiles of whole vectors, then
# the remaining rows: one masked tile (`gemm_tile_edge!`) for `A` by columns,
# and single vectors of halving width for `A` by rows, whose elements a mask
# cannot load together. Loaded one at a time under the mask of every lane,
# the edges of a row panel took up to 2.6 times as long, filled in a loop up
# to 2 times, and gathered under a mask up to 9.5 times, on a Xeon W-2145.
@inline function gemm_rows!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a, b,
                            β, c, m::Int, j::Int) where {W,R,NR,KU}
    i = gemm_row_vectors!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, 1, j)
    i <= m && gemm_row_edge!(Val(W), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, j)
    return nothing
end
@inline gemm_row_edge!(::Val{W}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a, b, β, c, m::Int,
                       i::Int, j::Int) where {W,NR,KU} =
    gemm_tile_edge!(RegisterTile{W,1,NR,KU}(), form, k, α, panel_at(a, i, 1),
                    panel_at(b, 1, j), β, panel_at(c, i, j), m - i + 1)
@inline gemm_row_edge!(::Val{W}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a::RowPanel, b, β, c,
                       m::Int, i::Int, j::Int) where {W,NR,KU} =
    gemm_row_narrow!(Val(W ÷ 2), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, j)

# Single vectors of w = W/2, W/4, ..., 1 rows, each if it fits.
@inline gemm_row_narrow!(::Val{0}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a, b, β, c,
                         m::Int, i::Int, j::Int) where {NR,KU} = nothing
@inline function gemm_row_narrow!(::Val{w}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a, b, β,
                                  c, m::Int, i::Int, j::Int) where {w,NR,KU}
    if i + w - 1 <= m
        gemm_tile!(RegisterTile{w,1,NR,KU}(), form, k, α, panel_at(a, i, 1),
                   panel_at(b, 1, j), β, panel_at(c, i, j))
        i += w
    end
    return gemm_row_narrow!(Val(w ÷ 2), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, j)
end

# Tiles of R vectors while they fit, then of R ÷ 2, ..., 1; returns the first
# row left.
@inline gemm_row_vectors!(::Val{W}, ::Val{0}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a, b,
                          β, c, m::Int, i::Int, j::Int) where {W,NR,KU} = i
@inline function gemm_row_vectors!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int,
                                   α, a, b, β, c, m::Int, i::Int,
                                   j::Int) where {W,R,NR,KU}
    while i + R * W - 1 <= m
        gemm_tile!(RegisterTile{W,R,NR,KU}(), form, k, α, panel_at(a, i, 1),
                   panel_at(b, 1, j), β, panel_at(c, i, j))
        i += R * W
    end
    return gemm_row_vectors!(Val(W), Val(R ÷ 2), Val(NR), Val(KU), form, k, α, a, b, β, c,
                             m, i, j)
end

# The transpose of a matrix stored by columns, as a panel with unit-stride
# rows.
@inline transposed(p::ColumnPanel{T}) where {T} = RowPanel{T}(p.p, p.cs)

# The panel whose first element is element (i, j) of `p`.
@inline panel_at(p::ColumnPanel{T}, i::Int, j::Int) where {T} =
    ColumnPanel{T}(pointer(p, i, j), p.cs)
@inline panel_at(p::RowPanel{T}, i::Int, j::Int) where {T} =
    RowPanel{T}(pointer(p, i, j), p.rs)
@inline panel_at(p::SplitPanel{F}, i::Int, j::Int) where {F} =
    SplitPanel{F}(pointer(p, i, j), p.mr)

rounding_depth(f::typeof(gemm!), ::Unpacked, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, m, n, k)
underflow_weight(f::typeof(gemm!), ::Unpacked, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n, k)
