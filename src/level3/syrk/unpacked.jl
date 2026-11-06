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
# not contiguous, with unit-stride columns of `A` and `B`, takes the same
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
# otherwise, with the same bits.
function rank_k_kernel!(alg::BySize, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
                        fb::OpFlag, α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
                        β::DriverScalar, C::AbstractMatrix, n::Int, k::Int, ws)
    if ws !== nothing &&
       (rank_k_driver_packs(alg, eltype(C), fa, fb, n, k) ||
        packs_strided(alg, ws, A, B, C, n, n, k) ||
        packs_conflicting(alg, ws, fa, A, n, k))
        rank_k_kernel!(alg.packed, lay, herm, uplo, fa, fb, α, A, B, β, C, n, k, ws)
    else
        rank_k_blocks!(alg.unpacked, alg.packed.kc, lay, herm, uplo isa Lower, fa, fb, α, A,
                       B, β, C, n, k)
    end
    return nothing
end
# Whether an n × n product with inner dimension k and the flag fa of op(A)
# takes the packed algorithm of `alg` when the call has a workspace: by the
# threshold of the flag (`rank_k_packs`, which the weighted and widened
# products take), and for the drivers of `syrk!`, `herk!` and `gemmt!` by
# `rank_k_small` for a transposed op(A), op(B) = B and fewer than
# `rank_k_small_rows` rows of the element type T, whose unpacked triangle
# takes one-vector column groups (`rank_k_driver_packs`). With both flags
# transposed, the unpacked driver computes transpose(C) from the columns of
# B with whole tiles, and the threshold stays `rank_k_transposed`: on the
# Xeon W-2145, `gemmt!` so with the cuts of `rank_k_small` took up to 1.11
# times as long (Float32 of 32 rows, ComplexF32 of 44 to 47 rows).
# `rank_k_packs_some`: whether some of them does, the products that need a
# workspace.
@inline rank_k_packs(alg::BySize, fa::OpFlag, n::Integer, k::Integer) =
    packs(fa isa NoTrans ? alg.rank_k : alg.rank_k_transposed, n, n, k)
@inline function rank_k_driver_packs(alg::BySize, ::Type{T}, fa::OpFlag, fb::OpFlag,
                                     n::Integer, k::Integer) where {T}
    fa isa NoTrans && return packs(alg.rank_k, n, n, k)
    small = fb isa NoTrans && n < rank_k_small_rows(T)
    return packs(small ? alg.rank_k_small : alg.rank_k_transposed, n, n, k)
end
@inline rank_k_packs_some(alg::BySize, n::Integer, k::Integer) =
    packs(alg.rank_k, n, n, k) || packs(alg.rank_k_transposed, n, n, k) ||
    packs(alg.rank_k_small, n, n, k)

# Whether a product with `op(A) = A` whose columns lie a multiple of
# `RANK_K_CONFLICT_BYTES` apart takes the packed algorithm when the workspace
# holds its packed blocks: from `rank_k_conflict_rows` rows and 32 steps,
# below the threshold `rank_k`. Each tile of the unpacked driver reads one
# column of `A` per step, and such columns fall into at most 4 of the 64
# sets of a cache of 32 KiB and 8 ways, so the reads of a block of steps
# evict each other; the packed blocks are contiguous. On a Xeon W-2145,
# `syrk!` and `herk!` with `'N'` at leading dimensions of 256, 512 and 1024
# took 0.46 to 0.94 times as long packed from these orders (Float64 of 32
# rows and Float32 with 32 steps at a leading dimension of 256, 0.97 to
# 1.03), and 1.5 to 1.9 times
# as long unpacked as with a leading dimension 8 elements longer; fewer rows
# took up to 1.84 times as long packed. A call of `potrf!` on a matrix of
# such an order runs its trailing updates so. The bits are those of either
# driver.
const RANK_K_CONFLICT_BYTES = 1024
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

# The blocks of `rank_k_blocks!` on unit-stride columns of `A` and `B` and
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

# The orders below which a row panel (`op(A)` transposed) takes the tiles of
# one vector on all of the triangle, per compute type. On a Xeon W-2145,
# `syrk!` and `herk!` with `op(A)` transposed, without packing, took 0.4 to
# 0.95 times as long below these orders with the default tiles and those of
# the `:avx512` profile, and up to 1.09 times as long from them (Float64
# from 48 rows, the lower triangle at 64 steps).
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
# mask missing lanes; row panels load all W lanes, so very short row panels
# with few steps `k` use the one-column path instead. Its tiles of one
# column run one chain of `fma` per element, one tile after another, which
# bounds them by latency for more steps: on a Xeon W-2145, real triangles of
# 3 to 8 rows took 0.27 to 0.76 times as long by the tiles of one vector
# from 64 steps, and 1.15 to 1.24 times as long at 16 steps; of 2 rows, 0.57
# to 0.76 times from 512 steps and 0.82 to 1.08 at 64. Complex triangles of
# 3 and 4 rows with 16 complex lanes took 0.67 to 0.83 times as long from
# 64 steps; of 2 rows, up to 1.7 times.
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

