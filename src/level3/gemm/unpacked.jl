# The unpacked driver of `gemm!` (doc/design.md, section 7):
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
# Traversal: groups of `NR` columns of `C`, then the `n % NR` columns left by
# tiles of that many columns (`gemm_narrow!`), or, on a zero-padded
# micro-panel of the packed driver, by a tile of `NR` columns that stores only
# those columns (`gemm_rows_last!`), over all rows or over blocks of rows
# (`gemm_row_blocks!`, `column_block_rows`). In a group, tiles of `R` vectors of `W` rows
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
# take the tiles of one column. With `A` by columns, a tile of one vector
# adds a tile of `NR ÷ w` vectors for 1 and 2 columns, at most 4 for a
# complex type, where that is more than one vector (`narrow_vectors`). The
# nine pairs of
# flags of a complex type give nine forms and layouts.
#
# The four flag pairs of a real type, all with columns with unit stride:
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
# of the factors, so the swap keeps the order of the reference kernel. A
# strided `C` whose rows are not contiguous, with columns with unit stride of `A`
# and `B`, takes the same tiles, which load and store its elements one at a
# time (`OutputPanel`). Other layouts run the loops of the reference kernel,
# with the same bits.

gemm_kernel!(alg::Unpacked, lay::Layout, fa::OpFlag, fb::OpFlag, α::DriverScalar,
             A::AbstractMatrix, B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix,
             m::Int, n::Int, k::Int) =
    gemm_unpacked_blocks!(alg, k, lay, fa, fb, α, A, B, β, C, m, n, k)

# The spans of `A` of the traversal of an unpacked algorithm in bytes:
# `(row_span, column_span)`.
@inline block_spans(alg::Unpacked) = (alg.row_span, alg.column_span)

# The unpacked driver on blocks of kc steps of the inner dimension, one after
# the other: the first block with β, the later ones with a real 1, whose
# product with C is exact, as the packed driver adds them (`BySize`). With
# kc >= k, one block: the bits of the reference kernel. Other layouts run the
# loops of the reference kernel on the same blocks.
@noinline function gemm_unpacked_blocks!(alg::Unpacked{W,R,NR,KU,KB}, kc::Int, lay::Layout,
                                         fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                         A::AbstractMatrix{T}, B::AbstractMatrix,
                                         β::DriverScalar, C::AbstractMatrix, m::Int, n::Int,
                                         k::Int) where {W,R,NR,KU,KB,T}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    few = few_rows_tile(alg, T, lay, fa, fb)
    if few_rows(few, m, n)
        gemm_few_rows!(few, kc, α, A, B, β, C, m, k)
    elseif T <: BlasFloat && lay isa UnitStride
        GC.@preserve A B C begin
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            gemm_unpacked_panels!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), block_spans(alg),
                                  kc, fa, fb, α, A, B, β, c, m, n, k)
        end
    elseif T <: BlasFloat && lay isa NonUnitStride && !rows_contiguous_by_type(C) &&
           layout(A, B) isa UnitStride
        GC.@preserve A B C begin
            gemm_unpacked_panels!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), block_spans(alg),
                                  kc, fa, fb, α, A, B, β, ColumnAddress(C), m, n, k)
        end
    else
        reference_blocks!(kc, lay, fa, fb, α, A, B, β, C, m, n, k)
    end
    return nothing
end

# The blocks of `gemm_unpacked_blocks!` on columns with unit stride of `A` and `B`
# and the tile of `C` at `c`: a `ColumnPanel`, or a `ColumnAddress` for a `C`
# whose rows are not contiguous, which the tiles store one element at a time.
@inline function gemm_unpacked_panels!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, ::Val{KB},
                                       spans::NTuple{2,Int}, kc::Int, fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                       A::AbstractMatrix{T}, B::AbstractMatrix,
                                       β::DriverScalar, c, m::Int, n::Int,
                                       k::Int) where {W,R,NR,KU,KB,T}
    a = ColumnPanel{T}(first_address(A), stride(A, 2))
    b = ColumnPanel{T}(first_address(B), stride(B, 2))
    gemm_unpacked_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), T, spans, kc, fa, fb, α, a,
                         b, β, c, m, n, k)
    return nothing
end

# The blocks of steps on the panels `a` and `b` of `A` and `B` by columns, in
# the compute type `T`: panels of `T`, or converted panels of a widened
# product (`ConvertedPanel`), with the spans `(row_span, column_span)` of the
# unpacked algorithm (`block_spans`).
@inline function gemm_unpacked_loops!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, ::Val{KB},
                                      ::Type{T}, spans::NTuple{2,Int}, kc::Int, fa::OpFlag, fb::OpFlag,
                                      α::DriverScalar, a, b, β::DriverScalar, c, m::Int,
                                      n::Int, k::Int) where {W,R,NR,KU,KB,T}
    αt = tile_scalar(T, α)
    βfirst, βlater = tile_scalar(T, β), tile_scalar(T, one(real(T)))
    for (pc, kb, βt) in ProductBlocks(k, kc, βfirst, βlater)
        # Steps pc, ..., pc + kb - 1: the columns of the vector
        # operand and the rows of the broadcast operand from pc on.
        if fa isa NoTrans
            mb = column_block_rows(Val(W), Val(R), T, kb, m, spans)
            i = 1
            while i <= m
                rows = min(mb, m - i + 1)
                gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU),
                               tile_product(T, fa, fb, Val(false)), kb, αt,
                               panel_at(a, i, pc),
                               panel_at(fb isa NoTrans ? b : transposed(b), pc, 1), βt,
                               panel_at(c, i, 1), rows, n)
                i += rows
            end
        elseif fb isa NoTrans
            gemm_row_blocks!(Val(W), Val(R), Val(NR), Val(KU), T, spans[1],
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
    return nothing
end

# Outputs of 8 columns and at most one vector of rows with `op(A) = A` and
# `op(B) = B` of Float32 or Float64, all three with unit-stride columns, for
# the first tile of the register file `:avx512` (`first_avx512_tile`), 4
# vectors by 6 columns with 2 steps: one vector of rows by 6 columns holds 6
# of the 24 accumulators of the tile, and the 2 columns left after the
# group of 6 take a second pass over `A`. The driver runs the 8 columns in
# one pass with one vector of the tile of the route of the triangle orders
# (`triangle_tile`), 8 columns with 1 step, masked to the rows. Every
# element of `C` receives the inner product of the tile in the order of
# the steps, so the bits do not depend on the schedule. On the Xeon W-2145
# the pass takes 0.67 to 0.87 of the time of the groups of 6 and 2 columns
# with 1 and 8 callers, at 8 to 4,096 steps. With 2 and 3 whole vectors of
# rows a pass of that tile took 0.76 to 0.98 of the time and 1.14 in one
# cell, and with one and a half vectors 0.92 to 1.05 from 256 steps, so
# these rows keep the groups, as do other column counts, for which a
# leading pass of 8 columns gains less than 5% or loses at some inner
# dimension (bench/results/2026-12-24_xeon_caller_remedies/README.md,
# section "Thin and small gemm! routes").
# Every other tile, element type, layout and column count keeps the groups
# of `NR` columns: the tile test reads type parameters, so the drivers of
# other tiles hold no code of the rule. The driver of the tile tests the
# shape once, in front of its loops over the blocks, and the pass is a
# function of its own: a test inside those loops changes the registers of
# the loops and adds 1 to 2 ns to a product of every other shape (the
# same section, "Verification of the pass").
#
# The tile of the pass of 8 columns, or `nothing` without the rule.
@inline few_rows_tile(alg::Unpacked{W,R,NR,KU}, ::Type{T}, ::UnitStride, ::NoTrans,
                      ::NoTrans) where {W,R,NR,KU,T<:Union{Float32,Float64}} =
    few_rows_tile(Unpacked{W,R,NR,KU,W}(), T, Val(first_avx512_tile(alg, T)))
@inline few_rows_tile(::Unpacked, ::Type, ::Layout, ::OpFlag, ::OpFlag) = nothing
@inline few_rows_tile(alg::Unpacked, ::Type{T}, ::Val{true}) where {T} = triangle_tile(alg, T)
@inline few_rows_tile(::Unpacked, ::Type, ::Val{false}) = nothing
# Whether an `m × n` output takes the pass: the columns of the tile of 8
# columns and at most one vector of rows.
@inline few_rows(::Nothing, m::Int, n::Int) = false
@inline few_rows(::Unpacked{W,V,G}, m::Int, n::Int) where {W,V,G} = n == G && m <= W
# The `G` columns on all `m <= W` rows by one tile of one vector, masked to
# the rows (`gemm_row_edge!`), on the blocks of `kc` steps of
# `gemm_unpacked_blocks!`. The pass is a function of its own, so that the
# driver of every other shape holds one test of `m` and `n` and one call
# outside its loops.
@noinline function gemm_few_rows!(::Unpacked{W,V,G,U}, kc::Int, α::DriverScalar,
                                  A::AbstractMatrix{T}, B::AbstractMatrix, β::DriverScalar,
                                  C::AbstractMatrix, m::Int, k::Int) where {W,V,G,U,T}
    form = tile_product(T, NoTrans(), NoTrans(), Val(false))
    αt = tile_scalar(T, α)
    βfirst, βlater = tile_scalar(T, β), tile_scalar(T, one(real(T)))
    GC.@preserve A B C begin
        a = ColumnPanel{T}(first_address(A), stride(A, 2))
        b = ColumnPanel{T}(first_address(B), stride(B, 2))
        c = ColumnPanel{T}(first_address(C), stride(C, 2))
        for (pc, kb, βt) in ProductBlocks(k, kc, βfirst, βlater)
            gemm_row_edge!(Val(W), Val(1), Val(G), Val(U), form, kb, αt, panel_at(a, 1, pc),
                           panel_at(b, pc, 1), βt, c, m, 1, 1)
        end
    end
    return nothing
end

# Keep at most `span` bytes of the vector operand, the `row_span` of the
# algorithm, live across all output columns. Round row blocks to whole
# register tiles. Tiles are independent within an inner block, so this
# scheduling preserves results.
@inline function gemm_row_blocks!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, ::Type{T},
                                  span::Int, form, kb::Int, α, a, b, β, c, m::Int,
                                  n::Int) where {W,R,NR,KU,T}
    mb = row_block_rows(Val(W), Val(R), T, kb, span)
    mb >= m && return gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), form, kb, α, a, b, β,
                                     c, m, n)
    i = 1
    while i <= m
        rows = min(mb, m - i + 1)
        gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), form, kb, α, panel_at(a, i, 1), b,
                       β, panel_at(c, i, 1), rows, n)
        i += rows
    end
    return nothing
end
@inline row_block_rows(::Val{W}, ::Val{R}, ::Type{T}, kb::Int, span::Int) where {W,R,T} =
    max(R * W, fld(span ÷ (kb * sizeof(T)), R * W) * R * W)
# Stored A streams by columns. Keep all rows together while its kb columns
# fit the `column_span`; otherwise use row blocks of the `row_span` to reuse a
# smaller part of A across output columns.
@inline column_block_rows(::Val{W}, ::Val{R}, ::Type{T}, kb::Int, m::Int,
                          (row_span, column_span)::NTuple{2,Int}) where {W,R,T} =
    m * kb * sizeof(T) < column_span ? m :
    row_block_rows(Val(W), Val(R), T, kb, row_span)

# The form of the tile's products for the flag of the vector operand, the
# flag of the broadcast operand, and whether the broadcast operand is the
# first factor (`TileProduct`). A real tile has one form.
@inline tile_product(::Type{T}, fv::OpFlag, fu::OpFlag, ::Val{S}) where {T<:Real,S} =
    TileProduct{false,false,false}()
@inline tile_product(::Type{T}, fv::OpFlag, fu::OpFlag, ::Val{S}) where {T<:Complex,S} =
    TileProduct{fv isa ConjTrans,fu isa ConjTrans,S}()

# Process full NR-column groups, then the remainder. A padded micro-panel
# permits full-width input loads, but only valid output columns may be stored.
# Without padding, use a register tile of the exact remaining width.
@inline function gemm_unpacked!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α,
                                a, b, β, c, m::Int, n::Int,
                                padded::Bool=false) where {W,R,NR,KU}
    j = 1
    while j + NR - 1 <= n
        gemm_rows!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, j)
        j += NR
    end
    if j <= n && padded
        gemm_rows_last!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, m, j, j,
                        n)
    elseif j <= n
        gemm_narrow!(Val(W), Val(R), Val(NR - 1), Val(KU), Val(R * NR), form, k, α, a,
                     panel_at(b, 1, j), β, panel_at(c, 1, j), m, n - j + 1)
    end
    return nothing
end

# An exact-width tile shares A across the remaining n < NR columns.
# For a column panel with one vector per tile, narrow outputs can use
# more row vectors while keeping the original accumulator count. Finish
# remaining rows with one-vector tiles. Wider original tiles keep their row
# shape to bound register pressure. Every sum keeps its arithmetic order.
@inline function gemm_narrow!(::Val{W}, ::Val{R}, ::Val{w}, ::Val{KU}, ::Val{Q}, form,
                              k::Int, α, a, b, β, c, m::Int, n::Int) where {W,R,w,KU,Q}
    if n == w || w == 1
        i = gemm_narrow_vectors!(Val(W), narrow_vectors(Val(W), Val(R), Val(w), Val(Q), a), Val(w),
                                 Val(KU), form, k, α, a, b, β, c, m)
        i = gemm_row_vectors!(Val(W), Val(R), Val(w), Val(KU), form, k, α, a, b, β, c, m, i,
                              1)
        i <= m && gemm_narrow_edge!(Val(W), Val(R), Val(w), Val(KU), form, k, α, a, b, β, c, m,
                                    i)
    else
        gemm_narrow!(Val(W), Val(R), Val(w - 1), Val(KU), Val(Q), form, k, α, a, b, β, c, m,
                     n)
    end
    return nothing
end

# The vectors of the tiles of `w` columns that run before those of `R`
# vectors, for a tile of one vector, `R = 1` and `Q = NR`, with `A` by
# columns and `w <= NARROW_TILE_COLUMNS`: `Q ÷ w` for a real type, and
# `min(NARROW_COMPLEX_VECTORS, Q ÷ w)` for a complex one, and at most the
# `MAX_ITERATION_LANES ÷ W` vectors of a register tile; none (0) otherwise
# or when that is not more than one. A complex accumulator of the default
# tile takes two dependent `fma` per step, so 4 vectors of one column give
# the chains of the 6 columns of the tile; on the Xeon W-2145, with
# AVX-512 and AVX2 code, 6 vectors of one column took 1.04 to 1.28 times
# as long as 4, except for products of 24 rows.
const NARROW_TILE_COLUMNS = 2
const NARROW_COMPLEX_VECTORS = 4
@inline function narrow_vectors(::Val{W}, ::Val{R}, ::Val{w}, ::Val{Q},
                                ::ColumnPanel{<:Real}) where {W,R,w,Q}
    V = R == 1 && w <= NARROW_TILE_COLUMNS ? min(Q ÷ w, MAX_ITERATION_LANES ÷ W) : 0
    return V > 1 ? Val(V) : Val(0)
end
@inline function narrow_vectors(::Val{W}, ::Val{R}, ::Val{w}, ::Val{Q},
                                ::ColumnPanel{<:Complex}) where {W,R,w,Q}
    V = R == 1 && w <= NARROW_TILE_COLUMNS ?
        min(NARROW_COMPLEX_VECTORS, Q ÷ w, MAX_ITERATION_LANES ÷ W) : 0
    return V > 1 ? Val(V) : Val(0)
end
@inline narrow_vectors(::Val{W}, ::Val{R}, ::Val{w}, ::Val{Q}, a) where {W,R,w,Q} = Val(0)

# Tiles of `V` vectors by the `w` columns while they fit, out of line, so
# that products with fewer rows take one comparison; returns the first row
# left.
@inline gemm_narrow_vectors!(::Val{W}, ::Val{0}, ::Val{w}, ::Val{KU}, form, k::Int, α, a, b,
                             β, c, m::Int) where {W,w,KU} = 1
@inline function gemm_narrow_vectors!(::Val{W}, ::Val{V}, ::Val{w}, ::Val{KU}, form, k::Int,
                                      α, a, b, β, c, m::Int) where {W,V,w,KU}
    m < V * W && return 1
    return gemm_narrow_tiles!(Val(W), Val(V), Val(w), Val(KU), form, k, α, a, b, β, c, m)
end
@noinline function gemm_narrow_tiles!(::Val{W}, ::Val{V}, ::Val{w}, ::Val{KU}, form, k::Int,
                                      α, a, b, β, c, m::Int) where {W,V,w,KU}
    i = 1
    while i + V * W - 1 <= m
        gemm_tile!(RegisterTile{W,V,w,KU}(), form, k, α, panel_at(a, i, 1),
                   panel_at(b, 1, 1), β, panel_at(c, i, 1))
        i += V * W
    end
    return i
end

# The rows i, ..., m of the w columns of a narrow product after its tiles of
# whole vectors: by the masked tile of w columns for `A` by columns, and for
# `A` by rows by the edges of one column, which need no tiles of w columns
# for each width of their vectors.
@inline gemm_narrow_edge!(::Val{W}, ::Val{R}, ::Val{w}, ::Val{KU}, form, k::Int, α, a, b, β,
                          c, m::Int, i::Int) where {W,R,w,KU} =
    gemm_row_edge!(Val(W), Val(R), Val(w), Val(KU), form, k, α, a, b, β, c, m, i, 1)
@inline function gemm_narrow_edge!(::Val{W}, ::Val{R}, ::Val{w}, ::Val{KU}, form, k::Int, α,
                                   a::RowLike, b, β, c, m::Int, i::Int) where {W,R,w,KU}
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
                                a::RowLike, b, β, c, m::Int, i::Int, g::Int, jf::Int,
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
@inline gemm_row_edge!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form, k::Int, α, a::RowLike,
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
    a isa RowLike || return i
    return gemm_row_vectors!(Val(W), Val(R ÷ 2), Val(NR), Val(KU), form, k, α, a, b, β, c,
                             m, i, j)
end

rounding_depth(f::typeof(gemm!), ::Unpacked, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, m, n, k)
underflow_weight(f::typeof(gemm!), ::Unpacked, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n, k)
