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
# Traversal: groups of `NR` columns of `C`, then the columns left by a tile of
# `NR` columns over the group before them, or, for `n < NR`, tiles of `n`
# columns (`gemm_narrow!`). In a group, tiles of `R` vectors of `W` rows
# while they fit, then the remaining rows: for `A` by columns one tile of as
# many vectors as they need, masked to them; for `A` by rows tiles of
# `R ÷ 2, R ÷ 4, ..., 1` vectors as many as fit and single vectors of halving
# width down to one row (`gemm_rows!`). For each tile of `RW × NR`, the
# bottom edge adds `R` tiles, `log2 W + log2 R` with `A` by rows: for the
# default
# tile, `R = 1`, 2 tiles are compiled per layout, form of the products and
# number of columns from 1 to `NR`, and with `A` by rows 4 for Float64, 5
# for Float32, 3 for ComplexF64 and 4 for ComplexF32 with `NR` columns and
# one, and 1 with 2 to `NR - 1` columns, whose rows after the whole vectors
# take the tiles of one column. The nine pairs of flags of a complex type
# give nine forms and layouts.
#
# The four flag pairs of a real type, all with unit-stride columns:
# - `A*B` and `A*transpose(B)`: the tile reads the rows of `op(A)` as vectors
#   from the columns of `A`, and the elements of `op(B)` from the columns of
#   `B` (`ColumnPanel`) or from its rows (`RowPanel`).
# - `transpose(A)*B`: the rows of `op(A)` are rows of `A`, which the tile
#   reads in blocks of KB steps, KB contiguous elements of each row transposed
#   in registers, and the steps after them one element at a time
#   (`gemm_tile_accumulate`), with scalar fallbacks for unsupported block shapes.
# - `transpose(A)*transpose(B)`: computed as `transpose(C) = B*A`, a tile of
#   rows of `B` by columns of `A` stored into rows of `C`, transposed in
#   registers (`row_store!`). The product of two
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
# Shared reduction schedule for GEMM and rank-k drivers. Public entry checks
# ensure k >= 0 and kc > 0 for a nonempty reduction. State counts completed
# steps, so the final iteration cannot overflow at k == typemax(Int).
struct ProductBlocks{B,L}
    k::Int
    kc::Int
    beta_first::B
    beta_later::L
end
Base.IteratorSize(::Type{<:ProductBlocks}) = Base.SizeUnknown()
Base.IteratorEltype(::Type{<:ProductBlocks}) = Base.EltypeUnknown()
@inline function Base.iterate(blocks::ProductBlocks, completed::Int=0)
    completed >= blocks.k && return nothing
    count = min(blocks.kc, blocks.k - completed)
    beta = completed == 0 ? blocks.beta_first : blocks.beta_later
    return ((completed + 1, count, beta), completed + count)
end

@noinline function gemm_unpacked_blocks!(::Unpacked{W,R,NR,KU,KB}, kc::Int, lay::Layout,
                                         fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                         A::AbstractMatrix{T}, B::AbstractMatrix,
                                         β::DriverScalar, C::AbstractMatrix, m::Int, n::Int,
                                         k::Int) where {W,R,NR,KU,KB,T}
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
            for (pc, kb, βt) in ProductBlocks(k, kc, βfirst, βlater)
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
                                   panel_at(transposed(a, Val(KB)), 1, pc),
                                   panel_at(b, pc, 1), βt, c, m, n)
                else
                    # transpose(C) = B*A: a tile of rows of B by columns of A,
                    # stored into rows of C.
                    gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU),
                                   tile_product(T, fb, fa, Val(true)), kb, αt,
                                   panel_at(b, 1, pc), panel_at(a, pc, 1), βt,
                                   transposed(c), n, m)
                end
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

# Groups of NR columns, then the columns left: with `n >= NR`, or with
# `padded`, which states that NR columns of `b` can be read from every
# group, by tiles of NR columns that store only those columns
# (`gemm_rows_last!`): ending at column n, over columns of the group before
# them, or reading the zeros of a padded micro-panel. Otherwise, for
# `n < NR`, by tiles of n columns (`gemm_narrow!`).
@inline function gemm_unpacked!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α,
                                a, b, β, c, m::Int, n::Int,
                                padded::Bool=false) where {W,R,NR,KU}
    j = 1
    while j + NR - 1 <= n
        gemm_rows!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, j)
        j += NR
    end
    if j <= n && (padded || n >= NR)
        g = padded ? j : n - NR + 1
        gemm_rows_last!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, g, j,
                        n)
    elseif j <= n
        gemm_narrow!(Val(W), Val(R), Val(NR - 1), Val(KU), form, k, α, a, b, β, c, m, n)
    end
    return nothing
end

# Process n < NR columns together with a tile of n columns. This reuses A
# across columns and provides independent accumulator chains.
@inline function gemm_narrow!(::Val{W}, ::Val{R}, ::Val{w}, ::Val{KU}, form, k::Int, α, a,
                              b, β, c, m::Int, n::Int) where {W,R,w,KU}
    if n == w || w == 1
        i = gemm_row_vectors!(Val(W), Val(R), Val(w), Val(KU), form, k, α, a, b, β, c, m, 1,
                              1)
        i <= m && gemm_narrow_edge!(Val(W), Val(R), Val(w), Val(KU), form, k, α, a, b, β, c, m,
                                    i)
    else
        gemm_narrow!(Val(W), Val(R), Val(w - 1), Val(KU), form, k, α, a, b, β, c, m, n)
    end
    return nothing
end

# The rows i, ..., m of the w columns of a narrow product after its tiles of
# whole vectors: by the masked tile of w columns for `A` by columns, and for
# `A` by rows by the edges of one column, which need no tiles of w columns
# for each width of their vectors.
@inline gemm_narrow_edge!(::Val{W}, ::Val{R}, ::Val{w}, ::Val{KU}, form, k::Int, α, a, b, β,
                          c, m::Int, i::Int) where {W,R,w,KU} =
    gemm_row_edge!(Val(W), Val(R), Val(w), Val(KU), form, k, α, a, b, β, c, m, i, 1)
@inline function gemm_narrow_edge!(::Val{W}, ::Val{R}, ::Val{w}, ::Val{KU}, form, k::Int, α,
                                   a::RowPanel, b, β, c, m::Int, i::Int) where {W,R,w,KU}
    for j in 1:w
        gemm_row_edge!(Val(W), Val(1), Val(1), Val(KU), form, k, α, a, b, β, c, m, i, j)
    end
    return nothing
end

# All rows of the columns jf, ..., jl, by tiles of the columns g, ..., g + NR - 1
# that store only those (`gemm_tile_lanes!`): tiles of R vectors, then the
# rows left: a tile of as many vectors as they need with masked loads for `A`
# by columns, and for `A` by rows tiles of one vector and then the tiles of
# one column of `gemm_rows!`.
@inline function gemm_rows_last!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a,
                                 b, β, c, m::Int, g::Int, jf::Int,
                                 jl::Int) where {W,R,NR,KU}
    full = column_lanes(Val(NR), g, jf, jl, R * W)
    i = 1
    while i + R * W - 1 <= m
        gemm_tile_lanes!(RegisterTile{W,R,NR,KU}(), form, k, α, panel_at(a, i, 1),
                         panel_at(b, 1, g), β, panel_at(c, i, g), full, nothing)
        i += R * W
    end
    i <= m && gemm_row_last!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, g,
                             jf, jl)
    return nothing
end
# The rows i, ..., m, fewer than R W: a tile of `cld(m - i + 1, W)` vectors.
@inline function gemm_row_last!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a,
                                b, β, c, m::Int, i::Int, g::Int, jf::Int,
                                jl::Int) where {W,R,NR,KU}
    rows = m - i + 1
    if R == 1 || rows > (R - 1) * W
        gemm_tile_lanes!(RegisterTile{W,R,NR,KU}(), form, k, α, panel_at(a, i, 1),
                         panel_at(b, 1, g), β, panel_at(c, i, g),
                         column_lanes(Val(NR), g, jf, jl, rows), rows)
    else
        gemm_row_last!(Val(W), Val(R - 1), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, g,
                       jf, jl)
    end
    return nothing
end
@inline function gemm_row_last!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α,
                                a::RowPanel, b, β, c, m::Int, i::Int, g::Int, jf::Int,
                                jl::Int) where {W,R,NR,KU}
    if R > 1
        full = column_lanes(Val(NR), g, jf, jl, W)
        while i + W - 1 <= m
            gemm_tile_lanes!(RegisterTile{W,1,NR,KU}(), form, k, α, panel_at(a, i, 1),
                             panel_at(b, 1, g), β, panel_at(c, i, g), full, nothing)
            i += W
        end
    end
    if i <= m
        for j in jf:jl
            gemm_row_edge!(Val(W), Val(1), Val(1), Val(KU), form, k, α, a, b, β, c, m, i, j)
        end
    end
    return nothing
end

# Rank-k tiles share a masked compiled method for column panels; row panels
# use the unmasked form. The caller supplies the number of readable rows.
@inline whole_rows(::Union{ColumnPanel,SplitPanel}, W::Int) = W
@inline whole_rows(::RowPanel, W::Int) = nothing

# The lanes 1, ..., last of the columns jf, ..., jl of a tile of the columns
# g, ..., g + NR - 1, and none of the others.
@inline column_lanes(::Val{NR}, g::Int, jf::Int, jl::Int, last::Int) where {NR} =
    ntuple(q -> jf <= g + q - 1 <= jl ? (1, last) : (1, 0), Val(NR))

# Process columns j through j + NR - 1 with full R-vector tiles. A column-panel
# row edge uses one masked tile; a row-panel edge uses smaller tiles and
# halving vector widths because its strided row elements cannot share a
# contiguous masked load.
@inline function gemm_rows!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a, b,
                            β, c, m::Int, j::Int) where {W,R,NR,KU}
    i = gemm_row_vectors!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, 1, j)
    i <= m && gemm_row_edge!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, j)
    return nothing
end
# Rows i through m after the full tiles: a column panel uses cld(m-i+1, W)
# vectors, masking only a partial final vector; a row panel has fewer than W
# rows and uses the row-edge path.
@inline function gemm_row_edge!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a,
                                b, β, c, m::Int, i::Int, j::Int) where {W,R,NR,KU}
    rows = m - i + 1
    if rows == R * W
        gemm_tile!(RegisterTile{W,R,NR,KU}(), form, k, α, panel_at(a, i, 1), panel_at(b, 1, j),
                   β, panel_at(c, i, j))
    elseif R == 1 || rows > (R - 1) * W
        gemm_tile_edge!(RegisterTile{W,R,NR,KU}(), form, k, α, panel_at(a, i, 1),
                        panel_at(b, 1, j), β, panel_at(c, i, j), rows)
    else
        gemm_row_edge!(Val(W), Val(R - 1), Val(NR), Val(KU), form, k, α, a, b, β, c, m, i, j)
    end
    return nothing
end
@inline gemm_row_edge!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a::RowPanel,
                       b, β, c, m::Int, i::Int, j::Int) where {W,R,NR,KU} =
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

# Tiles of R vectors while they fit, then, for a row panel, of R ÷ 2, ..., 1;
# returns the first row left.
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
    a isa RowPanel || return i
    return gemm_row_vectors!(Val(W), Val(R ÷ 2), Val(NR), Val(KU), form, k, α, a, b, β, c,
                             m, i, j)
end

# The transpose of a matrix stored by columns, as a panel with unit-stride
# rows, read in blocks of `KB` steps as the vector operand of a tile.
@inline transposed(p::ColumnPanel{T}, ::Val{KB}=Val(1)) where {T,KB} =
    RowPanel{T,KB}(p.p, p.cs)

# The panel whose first element is element (i, j) of `p`.
@inline panel_at(p::ColumnPanel{T}, i::Int, j::Int) where {T} =
    ColumnPanel{T}(pointer(p, i, j), p.cs)
@inline panel_at(p::RowPanel{T,KB}, i::Int, j::Int) where {T,KB} =
    RowPanel{T,KB}(pointer(p, i, j), p.rs)
@inline panel_at(p::SplitPanel{F}, i::Int, j::Int) where {F} =
    SplitPanel{F}(pointer(p, i, j), p.mr)

rounding_depth(f::typeof(gemm!), ::Unpacked, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, m, n, k)
underflow_weight(f::typeof(gemm!), ::Unpacked, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n, k)
