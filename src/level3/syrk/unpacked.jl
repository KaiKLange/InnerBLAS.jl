# The tiled driver of the triangle of a product, for `syrk!` and `herk!` with
# `B = A`: the register tiles of `gemm!`, applied to the triangle of `C` off
# its diagonal blocks.
#
# Evaluation: each element of the triangle receives the operations of the
# unpacked driver of `gemm!`, from zero over each block of `kc` steps of the
# inner dimension, with `β` for the first block and a real 1 for the later
# ones; with `kc >= k`, one block. These are the operations of the reference
# kernel on the blocks, so the results are those of `gemm!` with the same
# algorithm on the triangle.
#
# Traversal, for each block of steps: the columns of `C` in groups of `NR`.
# A group of columns `j, ..., j + nr - 1` has a diagonal block of `nr × nr`
# elements, computed by tiles of one vector that store only the elements of
# the triangle (`rank_k_diagonal_tiles!`). The rows below it, for the lower
# triangle, or above it, for the upper one, are whole rows of the group in
# the triangle, which the row traversal of `gemm!` covers with its tiles and
# edges. The columns after the last group form the last diagonal block, by a
# tile of `NR` columns that ends at column `n`; in the upper triangle, the
# rows above it take the tiles of `NR` columns that end at column `n` and
# store only these columns, as in `gemm!`. The diagonal blocks hold `n nr / 2` of the
# `n^2 / 2` elements. A triangle with `n < max(W, NR)`, for which the tiles
# of whole vectors and NR columns do not fit, takes tiles of one vector and
# of NR columns or fewer on all of it (`rank_k_small!`), or for one element
# and for few rows and steps with `A` by rows the tiles of one column
# (`rank_k_columns!`, `small_tiles`). With `A` by rows, so does a triangle
# of fewer than `rank_k_small_rows` rows.
#
# The flags take the panels of the unpacked `gemm!`: for `op(A) = A`, the
# tiles read the rows of `op(A)` as vectors from the columns of `A` and
# `op(B)` from the columns or the rows of `B`. For transposed `op(A)` and
# `op(B) = B`, each vector spans columns of stored `A` at one inner step;
# row-block loads read contiguous inner steps from those columns and
# transpose them in registers. For both transposed, the driver computes the
# other triangle of `transpose(C) = op(B)ᵀ op(A)ᵀ`, stored into rows of `C`.
# Complex HERK conjugates the appropriate factor. A strided `C` whose rows are
# not contiguous, with columns with unit stride of `A` and `B`, takes the same
# tiles, which load and store its elements one at a time (`OutputPanel`);
# other layouts run the loops of the reference kernel on the same blocks.
#
# The triangle selects only the rows of each group of columns, so the driver
# takes it as a Bool, `lower`, and one compiled driver serves both triangles.

rank_k_kernel!(alg::Unpacked, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag, fb::OpFlag,
               α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix, β::DriverScalar,
               C::AbstractMatrix, n::Int, k::Int, ws) =
    rank_k_blocks!(alg, k, lay, herm, uplo isa Lower, fa, fb, α, A, B, β, C, n, k)

# BySize: the packed driver with a workspace for the products that reach the
# threshold of the flag of op(A), and for operands without unit-stride
# columns when the workspace holds the packed blocks, as `gemm!` takes them
# (`packs_strided`); the unpacked driver on the same blocks of kc steps
# otherwise, with the same bits. For op(A) = A and an order in
# `triangle_orders` (`runs_triangle`), the thresholds do not select: the
# unpacked driver runs at every inner dimension, with the tile of
# `triangle_tile`, and the packed driver serves only the operands of
# `triangle_packs`. The packed driver takes the blocks of `triangle_blocks`
# (`rank_k_packed`); the conditions and the workspace are those of
# `alg.packed`. Every other unpacked route runs the tile of `alg.unpacked`.
# The branches call the drivers with tiles of static types.
function rank_k_kernel!(alg::BySize, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
                        fb::OpFlag, α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
                        β::DriverScalar, C::AbstractMatrix, n::Int, k::Int, ws)
    if runs_triangle(alg, fa, n)
        if ws !== nothing && triangle_packs(alg, ws, fa, A, B, C, n, k)
            rank_k_kernel!(rank_k_packed(alg, eltype(C), n, k), lay, herm, uplo, fa, fb, α,
                           A, B, β, C, n, k, ws)
        else
            rank_k_blocks!(triangle_tile(alg.unpacked, eltype(C)), alg.packed.kc, lay, herm,
                           uplo isa Lower, fa, fb, α, A, B, β, C, n, k)
        end
    elseif ws !== nothing &&
           (rank_k_driver_packs(alg, eltype(C), fa, fb, n, k) ||
            packs_strided(alg, ws, A, B, C, n, n, k) ||
            packs_conflicting(alg, ws, fa, A, n, k))
        rank_k_kernel!(rank_k_packed(alg, eltype(C), n, k), lay, herm, uplo, fa, fb, α, A, B,
                       β, C, n, k, ws)
    else
        rank_k_blocks!(alg.unpacked, alg.packed.kc, lay, herm, uplo isa Lower, fa, fb, α, A,
                       B, β, C, n, k)
    end
    return nothing
end
# The tile of the unpacked driver on the route of `triangle_orders` for the
# unpacked algorithm of a `BySize` and the element type `T`. The first tile
# of the register file `:avx512` (`first_avx512_tile`) takes a tile of fewer
# rows and 8 columns with the same vectors and the same block of the rows
# of `A`: 3 vectors by 8 columns with 1 step for the real tile of 4 vectors
# by 6 columns with 2 steps, and 1 vector by 8 columns for the complex tile
# of 2 vectors by 6 columns. On a triangle of an order of the range the tall
# tile computes whole tiles for the groups of columns that cross the
# diagonal. The narrow tile has 24 accumulators (complex: 8 pairs) for the
# 24 (12 pairs) of the tile that it replaces, and the bits of the driver do
# not depend on the tile. Every other tile is its own: a tile of another
# register file, of another vector width, or a real pattern with a complex
# type. The test reads type parameters, so each call of the driver has one
# static tile. The unpacked driver of `gemm!` takes the tile of its pass of
# 8 columns for outputs of few rows from this mapping (`few_rows_tile`) and
# runs one vector of the real tile.
@inline triangle_tile(alg::Unpacked, ::Type{T}) where {T} =
    triangle_tile(alg, T, Val(first_avx512_tile(alg, T)))
@inline triangle_tile(alg::Unpacked, ::Type, ::Val) = alg
@inline triangle_tile(::Unpacked{W,R,NR,KU,KB}, ::Type{<:Union{Float32,Float64}},
                      ::Val{true}) where {W,R,NR,KU,KB} = Unpacked{W,3,8,1,KB}()
@inline triangle_tile(::Unpacked{W,R,NR,KU,KB}, ::Type{<:Union{ComplexF32,ComplexF64}},
                      ::Val{true}) where {W,R,NR,KU,KB} = Unpacked{W,1,8,1,KB}()
# Whether a product on a triangle of order `n` takes the route of
# `triangle_orders`: for op(A) = A and an order in the range. The flag is a
# type, so the drivers of a transposed op(A) hold no code of the route.
@inline runs_triangle(alg::BySize, fa::OpFlag, n::Int) =
    fa isa NoTrans && n in alg.triangle_orders
# Whether a product on that route packs: operands without unit-stride
# columns, and columns of `A` that the conflict rule packs and that are at
# least `RANK_K_TRIANGLE_CONFLICT_BYTES` apart in either direction, each
# when the workspace holds the packed blocks.
@inline triangle_packs(alg::BySize, ws::Workspace, fa::OpFlag, A::AbstractMatrix,
                       B::AbstractMatrix, C::AbstractMatrix, n::Int, k::Int) =
    packs_strided(alg, ws, A, B, C, n, n, k) ||
    (packs_conflicting(alg, ws, fa, A, n, k) &&
     abs(stride(A, 2)) * sizeof(eltype(A)) >= RANK_K_TRIANGLE_CONFLICT_BYTES)
# The packed algorithm of a product on a triangle of order `n` with `k`
# steps: `alg.packed`, with the blocks of `triangle_blocks` for an order in
# the orders of the rule and at least their first order of steps.
@inline rank_k_packed(alg::BySize, ::Type{T}, n::Int, k::Int) where {T} =
    block_packed(alg.packed, alg.triangle_blocks, T, n, min(n, k), n)
# Select packing by operand orientation and the rank-k thresholds.
# Small transposed-A products with stored B use the threshold matched to
# their one-vector column groups. With both operands transposed, the driver
# computes transpose(C) with whole tiles and uses rank_k_transposed.
# `rank_k_packs_some` combines these cases for workspace sizing.
@inline rank_k_packs(alg::BySize, fa::OpFlag, n::Integer, k::Integer) =
    packs(fa isa NoTrans ? alg.rank_k : alg.rank_k_transposed, n, n, k)
@inline function rank_k_driver_packs(alg::BySize, ::Type{T}, fa::OpFlag, fb::OpFlag,
                                     n::Integer, k::Integer) where {T}
    fa isa NoTrans && return packs(alg.rank_k, n, n, k)
    small = fb isa NoTrans && n < rank_k_small_rows(T)
    return packs(small ? alg.rank_k_small : alg.rank_k_transposed, n, n, k)
end
@inline rank_k_packs_some(alg::BySize, ::Type{T}, n::Integer, k::Integer) where {T} =
    packs(alg.rank_k, n, n, k) || packs(alg.rank_k_transposed, n, n, k) ||
    (n < rank_k_small_rows(T) && packs(alg.rank_k_small, n, n, k))

# Pack stored-A products whose column stride is a multiple of
# `RANK_K_CONFLICT_BYTES` bytes, from 32
# steps and `rank_k_conflict_rows` rows, when the workspace holds the packed
# blocks. Unpacked tiles revisit
# many columns, which can map to the same cache sets at such strides;
# contiguous packed blocks avoid that spacing. Both drivers use the same reduction blocks and give the same bits.
const RANK_K_CONFLICT_BYTES = 1024
# The least stride of the rule for the orders of `triangle_orders`. On that
# route the unpacked driver was faster than the packed one for columns 1024
# and 2048 bytes apart at 32, 64 and 128 steps, and slower at 128 steps for
# columns 3072 bytes apart and from 64 steps for 4096 and 8192 bytes, with
# the tiles and the orders of the `:avx512` profile on a Xeon W-2145.
const RANK_K_TRIANGLE_CONFLICT_BYTES = 3072
@inline function packs_conflicting(alg::BySize, ws::Workspace, fa::OpFlag,
                                   A::AbstractMatrix{T}, n::Int, k::Int) where {T}
    return fa isa NoTrans && T <: BlasFloat && k >= 32 && n >= rank_k_conflict_rows(T) &&
           layout(A) isa UnitStride &&
           (stride(A, 2) * sizeof(T)) % RANK_K_CONFLICT_BYTES == 0 &&
           length(ws) >= gemm_workspace_size(T, n, n, k, alg.packed)
end
@inline rank_k_conflict_rows(::Type{Float64}) = 24
@inline rank_k_conflict_rows(::Type{Float32}) = 48
@inline rank_k_conflict_rows(::Type{<:Complex}) = 16
@inline rank_k_conflict_rows(::Type) = typemax(Int)

@noinline function rank_k_blocks!(::Unpacked{W,R,NR,KU,KB}, kc::Int, lay::Layout, herm::Val,
                                  lower::Bool, fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                  A::AbstractMatrix{T}, B::AbstractMatrix, β::DriverScalar,
                                  C::AbstractMatrix, n::Int, k::Int) where {W,R,NR,KU,KB,T}
    check_vectorized(:syrk!, A, B, C)
    check_vectorized_length(:syrk!, n)
    check_vectorized_length(:syrk!, k)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A B C begin
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            rank_k_panels!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), kc, lower, fa, fb, α,
                           A, B, β, c, n, k)
        end
        herm === Val(true) && T <: Complex && real_diagonal!(C, n)
    elseif T <: BlasFloat && lay isa NonUnitStride && !rows_contiguous_by_type(C) &&
           layout(A, B) isa UnitStride
        GC.@preserve A B C begin
            rank_k_panels!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), kc, lower, fa, fb, α,
                           A, B, β, ColumnAddress(C), n, k)
        end
        herm === Val(true) && T <: Complex && real_diagonal!(C, n)
    elseif lower
        rank_k_blocks_reference!(kc, lay, herm, Lower(), fa, fb, α, A, B, β, C, n, k)
    else
        rank_k_blocks_reference!(kc, lay, herm, Upper(), fa, fb, α, A, B, β, C, n, k)
    end
    return nothing
end

# The blocks of `rank_k_blocks!` on columns with unit stride of `A` and `B` and
# the triangle of `C` at `c`: a `ColumnPanel`, or a `ColumnAddress` for a `C`
# whose rows are not contiguous, which the tiles store one element at a time.
@inline function rank_k_panels!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, ::Val{KB}, kc::Int,
                                lower::Bool, fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                A::AbstractMatrix{T}, B::AbstractMatrix, β::DriverScalar, c,
                                n::Int, k::Int) where {W,R,NR,KU,KB,T}
    qa = ColumnPanel{T}(first_address(A), stride(A, 2))
    qb = ColumnPanel{T}(first_address(B), stride(B, 2))
    rank_k_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), T, kc, lower, fa, fb, α, qa, qb,
                  β, c, n, k)
    return nothing
end

# The blocks of steps on the panels `qa` and `qb` of `A` and `B` by columns,
# in the compute type `T`: panels of `T`, or converted panels of a widened
# product (`ConvertedPanel`).
@inline function rank_k_loops!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, ::Val{KB}, ::Type{T},
                               kc::Int, lower::Bool, fa::OpFlag, fb::OpFlag, α::DriverScalar,
                               qa, qb, β::DriverScalar, c, n::Int,
                               k::Int) where {W,R,NR,KU,KB,T}
    αt = tile_scalar(T, α)
    βfirst, βlater = tile_scalar(T, β), tile_scalar(T, one(real(T)))
    for (pc, kb, βt) in ProductBlocks(k, kc, βfirst, βlater)
        # The steps pc, ..., pc + kb - 1: the columns of the vector
        # operand and the rows of the broadcast operand from pc on,
        # as in `gemm_unpacked_blocks!`.
        if fa isa NoTrans
            rank_k_block!(Val(W), Val(R), Val(NR), Val(KU), lower,
                          tile_product(T, fa, fb, Val(false)), kb, αt,
                          panel_at(qa, 1, pc),
                          panel_at(fb isa NoTrans ? qb : transposed(qb), pc, 1), βt,
                          c, n)
        elseif fb isa NoTrans
            rank_k_block!(Val(W), Val(R), Val(NR), Val(KU), lower,
                          tile_product(T, fa, fb, Val(false)), kb, αt,
                          panel_at(transposed(qa, Val(KB)), 1, pc),
                          panel_at(qb, pc, 1), βt, c, n)
        else
            # The other triangle of transpose(C) = op(B)ᵀ op(A)ᵀ: a
            # tile of rows of B by columns of A, stored into rows of C.
            rank_k_block!(Val(W), Val(R), Val(NR), Val(KU), !lower,
                          tile_product(T, fb, fa, Val(true)), kb, αt,
                          panel_at(qb, 1, pc), panel_at(qa, pc, 1), βt,
                          transposed(c), n)
        end
    end
    return nothing
end

# One block of steps on the triangle: the tiles off the diagonal blocks and
# the diagonal blocks, or for a small triangle the tiles of one vector or of
# one column. A row panel of fewer than `rank_k_small_rows` rows takes the
# tiles of one vector on all of the triangle (`rank_k_small!`) also from
# `max(W, NR)` rows: the edges of the rows off the diagonal blocks, which a
# row panel covers by tiles of halving width, each a pass over the steps
# with its own transposes, cost more there than the rows that the tiles of
# one vector compute and do not store.
@inline function rank_k_block!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                               kb::Int, αt, a, b, βt, c, n::Int) where {W,R,NR,KU}
    if n >= max(W, NR) && !(a isa RowLike && n < rank_k_small_rows(tile_eltype(typeof(a))))
        rank_k_tiles!(Val(W), Val(R), Val(NR), Val(KU), lower, form, kb, αt, a, b, βt, c, n)
        rank_k_diagonal_tiles!(Val(W), Val(NR), Val(KU), lower, form, kb, αt, a, b, βt, c, n)
    elseif n >= max(W, NR) || small_tiles(a, n, W, kb)
        rank_k_small!(Val(W), Val(NR), Val(KU), lower, form, kb, αt, a, b, βt, c, n)
    else
        rank_k_columns!(Val(W), Val(R), Val(KU), lower, form, kb, αt, a, b, βt, c, n)
    end
    return nothing
end

# Below these type-specific orders, transposed row panels use one-vector
# tiles throughout the output triangle, limiting work on unused rows.
@inline rank_k_small_rows(::Type{Float64}) = 40
@inline rank_k_small_rows(::Type{ComplexF64}) = 64
@inline rank_k_small_rows(::Type{<:Union{Float32,ComplexF32}}) = 128
@inline rank_k_small_rows(::Type) = 0

# The tiles of the triangle off the diagonal blocks: groups of NR columns,
# then, in the upper triangle, the rows above the columns after them.
@inline function rank_k_tiles!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                               k::Int, α, a, b, β, c, n::Int) where {W,R,NR,KU}
    j = 1
    while j + NR - 1 <= n
        rank_k_rows!(Val(W), Val(R), Val(NR), Val(KU), lower, form, k, α, a, b, β, c, n, j)
        j += NR
    end
    # The columns after the last group: in the lower triangle their rows are
    # those of their diagonal block; in the upper one, the rows above it, by
    # tiles of NR columns that end at column n and store only these columns.
    j <= n && !lower && j > 1 &&
        gemm_rows_last!(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, β, c, j - 1,
                        n - NR + 1, j, n)
    return nothing
end

# The rows of the group of columns j, ..., j + nr - 1 outside its diagonal
# block: rows j + nr, ..., n below it for the lower triangle, rows 1, ...,
# j - 1 above it for the upper one.
@inline function rank_k_rows!(::Val{W}, ::Val{R}, ::Val{nr}, ::Val{KU}, lower::Bool, form,
                              k::Int, α, a, b, β, c, n::Int, j::Int) where {W,R,nr,KU}
    i, m = lower ? (j + nr, n) : (1, j - 1)
    i <= m || return nothing
    i = gemm_row_vectors!(Val(W), Val(R), Val(nr), Val(KU), form, k, α, a, b, β, c, m, i, j)
    i <= m && gemm_row_edge!(Val(W), Val(R), Val(nr), Val(KU), form, k, α, a, b, β, c, m, i,
                             j)
    return nothing
end

# For n < max(W,NR), process groups of columns with one-vector tiles and
# triangle-restricted stores. Column panels mask missing rows; row panels
# repeat the last valid row in unused lanes. small_tiles selects this path.
# Keep it out of line to limit the small-call driver's code size.
@noinline function rank_k_small!(::Val{W}, ::Val{NR}, ::Val{KU}, lower::Bool, form, k::Int, α,
                               a, b, β, c, n::Int) where {W,NR,KU}
    j = 1
    while j + NR - 1 <= n
        rank_k_small_group!(Val(W), Val(NR), Val(KU), lower, form, k, α, a, b, β, c, n, j)
        j += NR
    end
    j <= n && rank_k_small_last!(Val(W), Val(NR - 1), Val(KU), lower, form, k, α, a, b, β, c,
                                 n, j)
    return nothing
end
# The last group, of the n - j + 1 < NR columns j, ..., n, for the widths
# w, w - 1, ..., 1.
@inline function rank_k_small_last!(::Val{W}, ::Val{w}, ::Val{KU}, lower::Bool, form,
                                    k::Int, α, a, b, β, c, n::Int, j::Int) where {W,w,KU}
    if n - j + 1 == w || w == 1
        rank_k_small_group!(Val(W), Val(w), Val(KU), lower, form, k, α, a, b, β, c, n, j)
    else
        rank_k_small_last!(Val(W), Val(w - 1), Val(KU), lower, form, k, α, a, b, β, c, n, j)
    end
    return nothing
end
# Choose multi-column tiles only when enough rows are useful. Column panels
# mask missing lanes, but row panels load all W lanes. Very short row panels
# with few inner steps use one-column tiles to avoid excess work; longer
# reductions use independent columns to overlap accumulator dependencies.
@inline small_tiles(::ColumnPanel, n::Int, W::Int, k::Int) = n > 1
@inline small_tiles(a::ConvertedPanel, n::Int, W::Int, k::Int) = small_tiles(a.panel, n, W, k)
@inline small_tiles(::RowPanel{<:Real}, n::Int, W::Int, k::Int) =
    2n > W || (n >= 3 && k >= 32) || (n == 2 && k >= 128)
@inline small_tiles(::RowPanel{<:Complex}, n::Int, W::Int, k::Int) =
    n >= 3 && (4n > W || k >= 32)

# One-column tiles for a single element or row panels below small_tiles's
# threshold. Each column visits only its contiguous rows in the triangle,
# using gemm_row_vectors! and gemm_row_edge!.
@inline function rank_k_columns!(::Val{W}, ::Val{R}, ::Val{KU}, lower::Bool, form, k::Int, α,
                                 a, b, β, c, n::Int) where {W,R,KU}
    for j in 1:n
        i, m = lower ? (j, n) : (1, j)
        i = gemm_row_vectors!(Val(W), Val(R), Val(1), Val(KU), form, k, α, a, b, β, c, m, i,
                              j)
        i <= m && gemm_row_edge!(Val(W), Val(R), Val(1), Val(KU), form, k, α, a, b, β, c, m,
                                 i, j)
    end
    return nothing
end

# The elements of the triangle in the columns g, ..., g + w - 1: rows g, ..., n
# for the lower one and 1, ..., g + w - 1 for the upper one, in pieces of at
# most W rows, each by a tile from the piece or, near the last row, from row
# n - W + 1, so that its W rows are rows of C; for n < W from row 1, with
# its n rows.
@inline function rank_k_small_group!(::Val{W}, ::Val{w}, ::Val{KU}, lower::Bool, form,
                                     k::Int, α, a, b, β, c, n::Int, g::Int) where {W,w,KU}
    jl = g + w - 1
    lo, row_last = lower ? (g, n) : (1, jl)
    while lo <= row_last
        hi = min(lo + W - 1, row_last)
        t = max(min(lo, n - W + 1), 1)
        lanes = triangle_lanes(Val(w), lower, g, g, jl, lo, hi, t)
        gemm_tile_lanes!(RegisterTile{W,1,w,KU}(), form, k, α, panel_at(a, t, 1),
                         panel_at(b, 1, g), β, panel_at(c, t, g), lanes, n >= W ? nothing : min(W, n - t + 1))
        lo = hi + 1
    end
    return nothing
end

# The diagonal blocks of the groups of columns by tiles of one vector that
# store only the elements of the triangle (`gemm_tile_lanes!`), for
# `n >= max(W, NR)`. The columns after the last group form the last diagonal
# block, by a tile of NR columns that ends at column n and stores only their
# elements.
@inline function rank_k_diagonal_tiles!(::Val{W}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                                        k::Int, α, a, b, β, c, n::Int) where {W,NR,KU}
    j = 1
    while j + NR - 1 <= n
        rank_k_diagonal_block!(Val(W), Val(NR), Val(KU), lower, form, k, α, a, b, β, c, n, j,
                               j, j + NR - 1)
        j += NR
    end
    j <= n && rank_k_diagonal_block!(Val(W), Val(NR), Val(KU), lower, form, k, α, a, b, β, c,
                                     n, n - NR + 1, j, n)
    return nothing
end

# The elements of the triangle in rows and columns jf, ..., jl, by the tiles
# of columns g, ..., g + NR - 1, g <= jf: the rows in pieces of at most W,
# each by a tile that starts at the piece or, near the last row, at row
# n - W + 1. All W input rows exist, so only the output triangle needs masks.
@inline function rank_k_diagonal_block!(::Val{W}, ::Val{NR}, ::Val{KU}, lower::Bool, form,
                                        k::Int, α, a, b, β, c, n::Int, g::Int, jf::Int,
                                        jl::Int) where {W,NR,KU}
    lo = jf
    while lo <= jl
        hi = min(lo + W - 1, jl)
        t = min(lo, n - W + 1)
        lanes = triangle_lanes(Val(NR), lower, g, jf, jl, lo, hi, t)
        gemm_tile_lanes!(RegisterTile{W,1,NR,KU}(), form, k, α, panel_at(a, t, 1),
                         panel_at(b, 1, g), β, panel_at(c, t, g), lanes, nothing)
        lo = hi + 1
    end
    return nothing
end

# The lanes of each column g, ..., g + NR - 1 of a tile from row t that hold
# elements of the triangle in rows lo, ..., hi; none for a column outside
# jf, ..., jl. A function of its arguments, so that the closure captures no
# variable that a loop assigns, which Julia would allocate.
@inline function triangle_lanes(::Val{NR}, lower::Bool, g::Int, jf::Int, jl::Int, lo::Int,
                                hi::Int, t::Int) where {NR}
    return ntuple(Val(NR)) do q
        col = g + q - 1
        row_first = col < jf || col > jl ? hi + 1 : lower ? max(lo, col) : lo
        row_last = lower ? hi : min(hi, col)
        return (row_first - t + 1, row_last - t + 1)
    end
end

