# Unpacked triangular solves apply register tiles directly to the operands.
# A tile first subtracts terms from earlier solved tiles, then solves its own
# unknowns in substitution order. Every element follows Reference arithmetic.
#
# Left solves visit groups of NR columns and row blocks in substitution order.
# Stored A supplies column vectors; transposed A supplies register-transposed
# W × W blocks where possible and scalar loads at the edges. Large stored
# left solves can instead share TRSV column updates across several right-hand
# sides, using the thresholds in TRSM_COLUMN_ORDERS.
#
# Right solves visit row blocks, then column groups in substitution order.
# Selected tiles use an exact-width remainder group; others finish one column
# at a time. Backward substitution uses panels with negative strides.
#
# A single right-hand side uses TRSV: a column on the left or a row on the
# right. Complex right solves must keep the unknown as the first factor in
# each product, since swapping factors changes the imaginary-part operation
# order. TileProduct supplies that order and the required conjugation.

@inline function trsm_kernel!(::Unpacked{W,R,NR,KU}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix{T},
                                B::AbstractMatrix, m::Int, n::Int,
                                ws=nothing) where {W,R,NR,KU,T}
    return trsm_unpacked!(RegisterTile{W,R,NR,KU}(), lay, flags, fa, α, A, B, m, n)
end

# TRSM does not use row-load blocks. Omit KB from the shared driver so that
# algorithms differing only in that GEMM parameter reuse its specialization.
@noinline function trsm_unpacked!(::RegisterTile{W,R,NR,KU}, lay::Layout,
                                  flags::TrsmFlags, fa::OpFlag, α::Number,
                                  A::AbstractMatrix{T}, B::AbstractMatrix,
                                  m::Int, n::Int) where {W,R,NR,KU,T}
    check_vectorized(:trsm!, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    if T <: BlasFloat && lay isa UnitStride
        trsm_vector!(flags, fa, α, A, B, m, n) && return nothing
        if left_row_form(flags, T, B, m, n) ||
           (is_left(flags) && eltype(B) === T && trsm_many_rhs(T, fa, m, n))
            GC.@preserve A B trsm_left_rows!(flags, fa, α, first_address(A), stride(A, 2),
                                             first_address(B), stride(B, 2), m, n)
            return nothing
        end
        blocks = in_place_blocks(flags, fa, T, m, n)
        blocks || trsm_column_form!(Val(W), flags, fa, α, A, B, m, n) && return nothing
        if right_row_form(flags, fa, T, m, n)
            GC.@preserve A B trsm_right_rows!(Val(W), Val(R), Val(NR), Val(KU), flags, fa, α,
                                              first_address(A), stride(A, 2),
                                              first_address(B), 1, stride(B, 2), m, n)
            return nothing
        end
        if blocks
            GC.@preserve A B trsm_in_place_blocks!(Val(W), Val(R), Val(NR), Val(KU), flags, fa,
                                                   α, first_address(A), stride(A, 2),
                                                   first_address(B), stride(B, 2), m, n)
            return nothing
        end
        w = remainder_columns(Val(W), Val(NR), flags, fa, T, m, n)
        GC.@preserve A B begin
            pa, lda = first_address(A), stride(A, 2)
            pb, ldb = first_address(B), stride(B, 2)
            if is_left(flags)
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, α), pa, lda, pb, ldb, m, n - w)
            elseif wide_right(Val(W), Val(R), Val(NR), T, flags.unit, n)
                trsm_right!(Val(2W), Val(1), Val(NR), Val(KU), flags.forward,
                            tile_product(T, NoTrans(), fa, Val(false)), flags.unit, fa,
                            tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            else
                trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                            tile_product(T, NoTrans(), fa, Val(false)), flags.unit, fa,
                            tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            end
        end
        w > 0 && trsm_columns_solve!(default_triangular(T), flags, α, A, B, m, n, n - w + 1)
    elseif T <: BlasFloat && strided_rows(A, B)
        trsm_vector!(flags, fa, α, A, B, m, n, NonUnitStride()) && return nothing
        GC.@preserve A B begin
            pa, lda = first_address(A), stride(A, 2)
            pb, rs, cs = first_address(B), stride(B, 1), stride(B, 2)
            if is_left(flags)
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, α), pa, lda, pb, cs, m, n, Nothing, rs)
            else
                trsm_right_rows!(Val(W), Val(R), Val(NR), Val(KU), flags, fa, α, pa, lda, pb,
                                 rs, cs, m, n)
            end
        end
    elseif T <: BlasFloat && strided_right(flags, A, B)
        GC.@preserve A B trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                                     tile_product(T, NoTrans(), fa, Val(false)), flags.unit,
                                     fa, tile_scalar(T, α), first_address(A), stride(A, 2),
                                     first_address(B), stride(B, 2), m, n, Nothing,
                                     stride(A, 1))
    else
        trsm_kernel!(Reference(), lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end

# The right solve `X op(A) = α B` as the left solve `op(A)^T X^T = α B^T`,
# whose products have the unknown as their first factor (`trsm_vector!`):
# the left tiles on the rows of `B`, with row stride `rs` and column stride
# `cs`, which read `A` by its columns when `op(A)` is transposed.
@noinline function trsm_right_rows!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, flags::TrsmFlags,
                                  fa::OpFlag, α::Number, pa::Ptr{T}, lda::Int, pb::Ptr,
                                  rs::Int, cs::Int, m::Int, n::Int) where {W,R,NR,KU,T}
    return trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                      tile_product(T, fa isa ConjTrans ? fa : NoTrans(), NoTrans(), Val(true)),
                      flags.unit, fa isa NoTrans ? Trans() : NoTrans(), tile_scalar(T, α),
                      pa, lda, pb, rs, n, m, Nothing, cs)
end

"""
    TRSM_LEFT_ROWS = (least=9, most=448, columns=32, tile=(least=16, order=48, columns=48))
    TRSM_LEFT_ROW_BYTES = (4096, 32768, 131072)

Orders of `A` and least count of right-hand sides with which a left solve of
`Float32` arrays with unit stride by the unpacked tiles, or by `BySize` with
any workspace, runs on the rows of `B`. The transpose of a chunk of columns
of `B` is copied into a buffer on the stack by blocks transposed in
registers, a right tile solves `X^T op(A)^T = α B^T` there with a
right-hand side per lane, and the solution is copied back.

The tile is the right tile of the default algorithm, 2 vectors of 16
right-hand sides by 3 columns, with one exception: a solve by a `BySize` on
x86-64 whose packed algorithm has the first `:avx512` tile of `GEMM_TILES`
(`first_avx512_tile`) runs the register tile of that packed algorithm, 4
vectors of 16 right-hand sides by 6 columns, for the shapes of `tile`:
every order from `tile.order`, and the orders from `tile.least` with at
least `tile.columns` right-hand sides. The other shapes of the form run
the default right tile with every algorithm. The exception holds for the
left `BySize` of the `:avx512` profile wherever it solves (in the `Sided`
of the profile, under `Fast` with the profile, in `potrs!`, `getrs!` and
the blocked factorizations), for a measured profile that keeps the tile,
and for an explicit `BySize` whose packed algorithm states that tile: such
an algorithm states the tile of its row form with its packed tile. The
second and third tiles of `:avx512`, every other tile, an `Unpacked` passed
directly and every algorithm on another architecture keep the default right
tile.

The buffer has the first size of `TRSM_LEFT_ROW_BYTES` when all of `B` fits
it, otherwise the second when it holds the right-hand sides of one tile (32
for the default tile, 64 for the tile of the profile), and the third above
that order. A chunk of the second or third buffer holds whole vectors of
right-hand sides with the default tile and whole tiles with another, so
that only the last chunk runs the tiles of fewer vectors. The left tile solves the rows
of a block one after the other in each column. Each element receives its
terms in the order of the reference with every right tile, so the bits are
the same. On a Xeon W-2145 the row form ran at 1.5 to 2.5 times the rate of
the left tile and of the packed solve for these shapes (24 against 10 GF/s
for 16 × 1024, 64 against 33 for 64 × 2048, 100 against 60 for an order of
256) and slower for fewer right-hand sides; from an order of 512 the rates
are equal or lower. With the default right tile a `Float64` solve took 0.8
to 1.9 times the time of the left tile in this form. `Float64` arrays take
the form with the first `:avx512` tile for the shapes of
[`TRSM_PROFILE_ROWS`](@ref), and complex arrays under `Fast` for the orders
of [`TRSM_FAST_ROWS`](@ref), where the right tile keeps the factor order of
the left tile.
With the tile of the profile the row form took less time than with the
default right tile at every measured shape of `tile` with 8 callers, and
0.83 to 1.01 of that time with one; at the other shapes of the form
(orders 9 to 32 with 32 right-hand sides, order 9 with 48 and 64) it took
0.88 to 1.03 of that time with 8 callers and not less in every case
(`bench/results/2026-12-24_xeon_caller_remedies`, section "trsm! row
form").
"""
const TRSM_LEFT_ROWS = (least=9, most=448, columns=32,
                        tile=(least=16, order=48, columns=48))
const TRSM_LEFT_ROW_BYTES = (4096, 32768, 131072)
@inline left_row_form(flags::TrsmFlags, ::Type{T}, B::AbstractMatrix, m::Int,
                      n::Int) where {T} =
    T === Float32 && eltype(B) === T && is_left(flags) &&
    TRSM_LEFT_ROWS.least <= m <= TRSM_LEFT_ROWS.most && n >= TRSM_LEFT_ROWS.columns

"""
    TRSM_PROFILE_ROWS = (plain=96:128, transposed=96:320, columns=32)

Orders of `A` and least count of right-hand sides with which a left solve of
`Float64` arrays with unit stride runs on the rows of `B` by a `BySize` on
x86-64 whose packed algorithm has the first `:avx512` tile of `GEMM_TILES`
(`first_avx512_tile`), with any workspace. The form is that of
[`TRSM_LEFT_ROWS`](@ref) with the register tile of the packed algorithm, 4
vectors of 8 right-hand sides by 6 columns, and chunks of whole tiles. With
`op(A)` transposed the orders are those of `transposed`, for every count
from `columns`. With `op(A) = A` the right tile loads each element of
`op(A)` from a row of `A`; the orders are those of `plain` and `B` has at
most as many columns as rows.

The rule holds for the left `BySize` of the `:avx512` profile wherever it
solves (in the `Sided` of the profile, under `Fast` with the profile, in
`potrs!`, `getrs!` and the blocked factorizations), for a measured profile
that keeps the tile, and for an explicit `BySize` whose packed algorithm
states that tile. Every other algorithm and every algorithm on another
architecture keeps the tiles on the columns of `B` and the packed solve.
Each element receives its terms in the order of the reference, so the bits
do not change, and neither does the workspace query. On the Xeon W-2145
the solves of these shapes took less time on the rows of `B` with one and
with 8 callers, and those with `op(A) = A` and more columns, or of another
order, did not in every operand placement
(`bench/results/2026-12-24_xeon_caller_remedies`, section "trsm! row
form").
"""
const TRSM_PROFILE_ROWS = (plain=96:128, transposed=96:320, columns=32)
# Whether a left solve by a `BySize` with the packed algorithm `packed`
# takes the row form of `TRSM_PROFILE_ROWS` for the architecture `Arch`.
# The types decide all but the shape, so that the solves of another tile,
# element type or architecture compile no row form.
@inline profile_row_form(packed::Packed, ::Val{Arch}, flags::TrsmFlags, fa::OpFlag,
                         ::Type{T}, B::AbstractMatrix, m::Int, n::Int) where {Arch,T} =
    Arch === :x86_64 && T === Float64 && eltype(B) === T && first_avx512_tile(packed, T) &&
    is_left(flags) && n >= TRSM_PROFILE_ROWS.columns &&
    (fa isa NoTrans ? m in TRSM_PROFILE_ROWS.plain && n <= m :
     m in TRSM_PROFILE_ROWS.transposed)

# The right tile of the default algorithm: the tile of the row form unless
# `trsm_row_tile` gives another.
@inline default_row_tile(::Type{T}) where {T} =
    register_tile(trsm_side_algorithm(default_trsm(T), Val(false)).unpacked)

# The tile of the row form of a left solve by a `BySize` with the packed
# algorithm `packed`, for the architecture `Arch`: the register tile of
# `packed` where it is the tile with which the row form was timed on the
# Xeon W-2145, the first `:avx512` tile on x86-64, and the default right
# tile otherwise. The types decide, so one tile is compiled per algorithm.
@inline trsm_row_tile(packed::Packed{W,R,NR,KU}, ::Type{T},
                      ::Val{Arch}) where {W,R,NR,KU,T,Arch} =
    Arch === :x86_64 && first_avx512_tile(packed, T) ? RegisterTile{W,R,NR,KU}() :
    default_row_tile(T)
# Whether the row form of a left solve of m × n elements runs the tile of
# `trsm_row_tile`: the shapes of `TRSM_LEFT_ROWS.tile`.
@inline row_tile_shape(m::Int, n::Int) =
    m >= TRSM_LEFT_ROWS.tile.order ||
    (m >= TRSM_LEFT_ROWS.tile.least && n >= TRSM_LEFT_ROWS.tile.columns)
# Whether the row form of a left solve of m × n elements by a `BySize` with
# the packed algorithm `packed` runs the default right tile where
# `trsm_row_tile` gives another. The types decide for an algorithm whose
# tile is the default one, which compiles one call of the form.
@inline default_tile_rows(packed::Packed, ::Type{T}, arch::Val, m::Int, n::Int) where {T} =
    trsm_row_tile(packed, T, arch) !== default_row_tile(T) && !row_tile_shape(m, n)

# The row form with `tile` for a left solve of arrays of one element type
# with unit stride, after the checks of the unpacked driver.
@inline function trsm_rows!(tile::RegisterTile, flags::TrsmFlags, fa::OpFlag, α::Number,
                            A::AbstractMatrix{T}, B::AbstractMatrix{T}, m::Int,
                            n::Int) where {T}
    check_vectorized(:trsm!, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    GC.@preserve A B trsm_left_rows!(tile, flags, fa, α, first_address(A), stride(A, 2),
                                     first_address(B), stride(B, 2), m, n)
    return nothing
end

@inline function trsm_many_rhs(::Type{T}, fa::OpFlag, m::Int, n::Int) where {T}
    Sys.ARCH === :aarch64 && 32 <= n <= 2048 && (m == 8 || m == 16) || return false
    return T === ComplexF32 || (T === Float64 && (m == 8 || !(fa isa NoTrans)))
end

# The entire column fits in one or two vectors. Give the generated row
# solve its exact height so the transposes and substitutions need no masks.
@inline function trsm_left_rows!(flags::TrsmFlags, fa::OpFlag, α::Number, pa::Ptr{T},
                                 lda::Int, pb::Ptr{T}, ldb::Int, m::Int,
                                 n::Int) where {T<:Union{Float64,ComplexF32}}
    form = tile_product(T, fa, NoTrans(), Val(false))
    d = op_panel(fa, pa, lda, 1, 1, 1, 1)
    a = tile_scalar(T, α)
    full = n & -4
    trsm_full_rows!(m == 8 ? Val(1) : Val(2), flags.forward, flags.unit, form, a, d,
                    pb, ldb, full)
    full == n || trsm_left!(Val(8), Val(1), Val(1), Val(1), flags.forward, form,
                            flags.unit, fa, a, pa, lda, pb + full * ldb * sizeof(T), ldb,
                            m, n - full)
    return nothing
end

@noinline function trsm_full_rows!(::Val{R}, forward::Bool, unit::Bool, form::TileProduct,
                                   α, d::StridedPanel{T}, pb::Ptr{T}, ldb::Int,
                                   n::Int) where {R,T}
    for j in 0:4:(n - 1)
        c = ColumnPanel{T}(pb + j * ldb * sizeof(T), ldb)
        accs = trsm_tile_start(Val(8), Val(R), Val(4), α, c, 8R)
        trsm_solve_left!(Val(8), Val(R), Val(4), forward, form, unit, d, c, accs, 8R)
    end
    return nothing
end

@inline trsm_left_rows!(flags::TrsmFlags, fa::OpFlag, α::Number, pa::Ptr{T}, lda::Int,
                        pb::Ptr{T}, ldb::Int, m::Int, n::Int) where {T} =
    trsm_left_rows!(default_row_tile(T), flags, fa, α, pa, lda, pb, ldb, m, n)
# The right-hand sides that the chunks of the row form with `tile` count
# by: one vector with the default right tile, and the R vectors of W
# right-hand sides of the tile with another.
@inline row_chunk_step(tile::RegisterTile{W,R}, ::Type{T}) where {W,R,T} =
    tile === default_row_tile(T) ? DEFAULT_VECTOR_BYTES ÷ sizeof(T) : R * W

# The row form with the right tile `tile`, for the orders of the rules of
# the row form, at most 512, whose rows of one tile fit the third buffer.
@inline function trsm_left_rows!(tile::RegisterTile{W,R}, flags::TrsmFlags, fa::OpFlag,
                                 α::Number, pa::Ptr{T}, lda::Int, pb::Ptr{T}, ldb::Int,
                                 m::Int, n::Int) where {W,R,T}
    if m * n * sizeof(T) <= TRSM_LEFT_ROW_BYTES[1]
        trsm_left_rows!(Val(TRSM_LEFT_ROW_BYTES[1] >> 3), tile, flags, fa, α, pa, lda, pb,
                        ldb, m, n, n)
    else
        # Whole steps of right-hand sides in each chunk but the last, and
        # at least two vectors of them and the rows of the right tile.
        lanes = DEFAULT_VECTOR_BYTES ÷ sizeof(T)
        step = row_chunk_step(tile, T)
        chunk = (TRSM_LEFT_ROW_BYTES[2] ÷ (m * sizeof(T))) ÷ step * step
        if chunk >= max(2lanes, R * W)
            trsm_left_rows!(Val(TRSM_LEFT_ROW_BYTES[2] >> 3), tile, flags, fa, α, pa, lda,
                            pb, ldb, m, n, chunk)
        else
            chunk = (TRSM_LEFT_ROW_BYTES[3] ÷ (m * sizeof(T))) ÷ step * step
            trsm_left_rows!(Val(TRSM_LEFT_ROW_BYTES[3] >> 3), tile, flags, fa, α, pa, lda,
                            pb, ldb, m, n, chunk)
        end
    end
    return nothing
end
# The solve with a buffer of N words on the stack, `chunk` columns of `B` at
# a time.
@noinline function trsm_left_rows!(::Val{N}, ::RegisterTile{W,R,NR,KU}, flags::TrsmFlags,
                                   fa::OpFlag, α::Number, pa::Ptr{T}, lda::Int, pb::Ptr{T},
                                   ldb::Int, m::Int, n::Int,
                                   chunk::Int) where {N,W,R,NR,KU,T}
    buffer = Ref{NTuple{N + 8,UInt64}}()
    GC.@preserve buffer begin
        p = Ptr{UInt8}(pointer_from_objref(buffer))
        pt = Ptr{T}(p + aligned_offset(UInt(p), 64))
        # The transposed solve reads `A` transposed for `op(A) = A` and as it
        # is stored otherwise, conjugated for `op(A) = A'`. The products of
        # a complex type keep the order of the reference left solve, the
        # element of `op(A)` first (`TileProduct`).
        ft = fa isa NoTrans ? Trans() : NoTrans()
        form = tile_product(T, NoTrans(), fa isa ConjTrans ? fa : NoTrans(), Val(true))
        αt = tile_scalar(T, α)
        rows = ColumnAddress{T}(pt, 1, chunk)
        j = 0
        while j < n
            nc = min(chunk, n - j)
            columns = ColumnAddress{T}(pb + j * ldb * sizeof(T), 1, ldb)
            copy_transposed!(Val(false), rows, columns, nc, m)
            trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward, form, flags.unit,
                        ft, αt, pa, lda, pt, chunk, nc, m)
            copy_transposed!(Val(false), columns, rows, m, nc)
            j += nc
        end
    end
    return nothing
end

"""
    TRSM_BLOCK_ORDERS
    TRSM_BLOCK_KC = 64
    TRSM_BLOCK_MC = 96

Least order of `A` and least count of right-hand sides, the columns of `B`
on the left and its rows on the right, from which a stored solve without a
workspace runs by blocks in place, per element type and for the left side
with `op(A) = A`, the right side with `op(A) = A` and the right side with
`op(A)` transposed. The tiles over the whole order read, for every tile, the
solved part of `B` and the triangle of `A` up to its position, which leave
the caches from an `A` of about 2 MiB. The blocks follow the schedule of the
packed driver: `TRSM_BLOCK_KC` unknowns are solved by the tiles, and their
products are subtracted from the later elements by the update tiles,
`TRSM_BLOCK_MC` rows at a time, on the operands in place. Each element
receives its terms in the order of the reference, so the bits are the same.
On the left the update reads the columns of `A` by vectors, so a transposed
`op(A)` keeps the tiles, and the complex left solves keep their column form.
"""
const TRSM_BLOCK_ORDERS = (Float32=(left=(768, 16), right=(1024, 256), right_t=(512, 16)),
                           Float64=(left=(512, 16), right=(512, 256), right_t=(512, 16)),
                           ComplexF32=(left=nothing, right=(768, 256), right_t=(512, 64)),
                           ComplexF64=(left=nothing, right=(512, 256), right_t=(512, 256)))
const TRSM_BLOCK_KC = 64
const TRSM_BLOCK_MC = 96
@inline function block_orders(::Type{T}, left::Bool, fa::OpFlag) where {T}
    entry = type_entry(TRSM_BLOCK_ORDERS, T)
    return left ? entry.left : fa isa NoTrans ? entry.right : entry.right_t
end
@inline function in_place_blocks(flags::TrsmFlags, fa::OpFlag, ::Type{T}, m::Int,
                                 n::Int) where {T}
    left = is_left(flags)
    left && !(fa isa NoTrans) && return false
    bounds = block_orders(T, left, fa)
    bounds === nothing && return false
    order, count = left ? (m, n) : (n, m)
    return order >= bounds[1] && count >= bounds[2]
end

# The solve by blocks of `TRSM_BLOCK_KC` unknowns in the order of the
# substitution: the tiles solve a block, and the update tiles subtract its
# products from the elements after it, the first block with α and the later
# ones with one, as the packed driver does with packed copies.
@noinline function trsm_in_place_blocks!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, flags::TrsmFlags,
                               fa::OpFlag, α::Number, pa::Ptr{T}, lda::Int, pb::Ptr{T},
                               ldb::Int, m::Int, n::Int) where {W,R,NR,KU,T}
    tile = RegisterTile{W,R,NR,KU}()
    left = is_left(flags)
    fwd = flags.forward
    step = fwd ? 1 : -1
    count = left ? m : n
    form = left ? tile_product(T, fa, NoTrans(), Val(false)) :
           tile_product(T, NoTrans(), fa, Val(false))
    αfirst, αlater = tile_scalar(T, α), tile_scalar(T, one(real(T)))
    sz = sizeof(T)
    for t in 1:cld(count, TRSM_BLOCK_KC)
        ps, pe, _ = trsm_block(t, TRSM_BLOCK_KC, count, fwd)
        kb = pe - ps + 1
        αt = t == 1 ? αfirst : αlater
        pd = pa + ((ps - 1) + (ps - 1) * lda) * sz
        if left
            trsm_left!(Val(W), Val(R), Val(NR), Val(KU), fwd, form, flags.unit, fa, αt, pd,
                       lda, pb + (ps - 1) * sz, ldb, kb, n)
        elseif wide_right(Val(W), Val(R), Val(NR), T, flags.unit, kb)
            trsm_right!(Val(2W), Val(1), Val(NR), Val(KU), fwd, form, flags.unit, fa, αt, pd,
                        lda, pb + (ps - 1) * ldb * sz, ldb, m, kb)
        else
            trsm_right!(Val(W), Val(R), Val(NR), Val(KU), fwd, form, flags.unit, fa, αt, pd,
                        lda, pb + (ps - 1) * ldb * sz, ldb, m, kb)
        end
        # The unknowns after the block in the order of the substitution.
        qs, qe = fwd ? (pe + 1, count) : (1, ps - 1)
        qs > qe && continue
        first = fwd ? ps : pe
        if left
            # B[q, :] -= A[q, block] X[block, :] for the rows q.
            ic = qs
            while ic <= qe
                mb = min(TRSM_BLOCK_MC, qe - ic + 1)
                block_update!(tile, kb, αt, form, mb, n,
                              pa + ((ic - 1) + (first - 1) * lda) * sz, step * lda,
                              pb + (first - 1) * sz, step, ldb,
                              pb + (ic - 1) * sz, ldb)
                ic += mb
            end
        else
            # B[:, q] -= X[:, block] op(A)[block, q] for the columns q.
            ic = 1
            while ic <= m
                mb = min(TRSM_BLOCK_MC, m - ic + 1)
                block_update!(tile, kb, αt, form, mb, qe - qs + 1,
                              pb + ((ic - 1) + (first - 1) * ldb) * sz, step * ldb,
                              op_panel(fa, pa, lda, first, qs, step, 1),
                              pb + ((ic - 1) + (qs - 1) * ldb) * sz, ldb)
                ic += mb
            end
        end
    end
    return nothing
end

# `mb` rows and `cols` columns at `pc` minus the products of the `kb` columns
# at `pv`, `sv` elements apart, read by vectors, and the rows of the
# broadcast operand: the elements at `pr` with rows `sr` and columns `sc`
# elements apart, or the panel `rows`.
@inline function block_update!(tile::RegisterTile, kb::Int, α, form::TileProduct, mb::Int,
                               cols::Int, pv::Ptr{T}, sv::Int, pr::Ptr{T}, sr::Int, sc::Int,
                               pc::Ptr{T}, ldc::Int) where {T}
    return block_update!(tile, kb, α, form, mb, cols, pv, sv, StridedPanel{T}(pr, sr, sc), pc,
                         ldc)
end
@inline function block_update!(tile::RegisterTile{W,R,NR,KU}, kb::Int, α, form::TileProduct,
                               mb::Int, cols::Int, pv::Ptr{T}, sv::Int,
                               rows::StridedPanel{T}, pc::Ptr{T},
                               ldc::Int) where {W,R,NR,KU,T}
    MR = R * W
    sz = sizeof(T)
    column_groups(tile, 1, cols) do t, jr
        bp = panel_at(rows, 1, jr)
        ir = 1
        while ir <= mb
            trsm_tile_update!(t, kb, α, ColumnPanel{T}(pv + (ir - 1) * sz, sv), bp,
                              ColumnPanel{T}(pc + ((ir - 1) + (jr - 1) * ldc) * sz, ldc),
                              min(MR, mb - ir + 1), form)
            ir += MR
        end
    end
    return nothing
end

"""
    TRSM_ROW_ORDERS

Orders of `A` from which a stored right solve with `op(A)` transposed and 2,
3, ... rows of `B` runs the left tiles on the rows of `B`, per element type.
The right tile loads each element of `op(A)` from a row of `A`, a cache line
per element for a large `A`, whatever the number of rows; the left tiles
read `A` by its columns. More rows than the entries take the right tile.
The bits are those of the reference under either form.
"""
const TRSM_ROW_ORDERS = (Float32=(16, 16, 128, 128, 128, 256, 256, 512, 512),
                         Float64=(16, 16, 128, 128, 256, 512, 512),
                         ComplexF32=(64, 64, 256, 256, 512), ComplexF64=(64, 256))
@inline function right_row_order(::Type{T}, m::Int) where {T}
    orders = type_entry(TRSM_ROW_ORDERS, T)
    return 2 <= m <= length(orders) + 1 ? @inbounds(orders[m - 1]) : typemax(Int)
end
@inline right_row_form(flags::TrsmFlags, fa::OpFlag, ::Type{T}, m::Int, n::Int) where {T} =
    !is_left(flags) && !(fa isa NoTrans) && n >= right_row_order(T, m)

"""
    TRSM_RIGHT_WIDE_ORDER = 48

Order at which an unpacked complex right solve combines two 32-byte row
vectors into one 64-byte vector. This applies to arrays with unit stride and
tiles of at most three columns, including the default complex right tile.
The row count and arithmetic of each element stay unchanged. Unit-diagonal
solves use the wider vector at every order because no division is needed.
"""
const TRSM_RIGHT_WIDE_ORDER = 48
@inline wide_right(::Val{W}, ::Val{R}, ::Val{NR}, ::Type{T}, unit::Bool,
                   n::Int) where {W,R,NR,T} =
    T <: Complex && W * sizeof(real(T)) == 32 && R == 2 && NR <= 3 &&
    (unit || n >= TRSM_RIGHT_WIDE_ORDER)

# The solve of one right-hand side by the kernel of `trsv!`; returns whether
# `B` is one.
# `lay` is the layout of the columns of `B`.
@inline function trsm_vector!(flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix{T},
                              B::AbstractMatrix, m::Int, n::Int,
                              lay::Layout=UnitStride()) where {T}
    if is_left(flags)
        n == 1 || return false
        trsm_vector_solve!(TrsmFlags(Val(true), flags.forward, flags.unit), fa, α, A,
                           view(B, :, 1), m, lay)
    else
        m == 1 || return false
        # op(A)^T is lower triangular, a forward substitution, when op(A) is
        # upper triangular, as on the right side.
        f = TrsmFlags(Val(true), flags.forward, flags.unit)
        ft = fa isa NoTrans ? Trans() : NoTrans()
        x = view(B, 1, :)
        if stride(B, 2) == 1
            trsm_vector_solve!(f, ft, α, A, x, n, UnitStride(), Val(fa isa ConjTrans))
        else
            trsm_vector_solve!(f, ft, α, A, x, n, NonUnitStride(), Val(fa isa ConjTrans))
        end
    end
    return true
end
# `lay` is the layout of `x`; `A` has unit stride.
@noinline function trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number,
                                      A::AbstractMatrix{T}, x::AbstractVector, k::Int,
                                      lay::Layout) where {T}
    exact_one(α) || scal_kernel!(default_algorithm(scal!, x), lay, α, x, k)
    trsv_kernel!(default_triangular(T), lay, flags, fa, A, x, k)
    return nothing
end
# A row on the right: `op(A)^T y = x` with `fa` the flag of `op(A)^T`, which
# conjugates `A` with `Val(true)`, for `fa = NoTrans` only.
@inline trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix{<:Real},
                           x::AbstractVector, k::Int, lay::Layout, ::Val) =
    trsm_vector_solve!(flags, fa, α, A, x, k, lay)
@noinline function trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number,
                                      A::AbstractMatrix{T}, x::AbstractVector, k::Int,
                                      lay::Layout, ::Val{C}) where {T<:Complex,C}
    exact_one(α) || scal_kernel!(default_algorithm(scal!, x), lay, α, x, k)
    trsm_row_solve!(default_triangular(T), lay, flags, fa, TileProduct{C,false,true}(), A, x,
                    k)
    return nothing
end
@inline function trsm_row_solve!(::Vectorized{W,U}, lay::Layout, flags::TrsmFlags,
                                 fa::OpFlag, form::TileProduct, A::AbstractMatrix{T},
                                 x::AbstractVector, k::Int) where {W,U,T}
    GC.@preserve A x begin
        if fa isa NoTrans
            trsv_columns!(Val(W), Val(U), T, flags.forward, flags.unit, ColumnAddress(A),
                          vector_address(lay, x), k, T, form)
        else
            # Blocks of one vector, as `trsv!` with op(A) transposed.
            trsm_left!(Val(W), Val(TRANSPOSED_VECTORS), Val(1), Val(1), flags.forward,
                       form, flags.unit, fa,
                       tile_scalar(T, one(real(T))), first_address(A), stride(A, 2),
                       first_address(x), k, k, 1, Nothing, row_stride(lay, x))
        end
    end
    return nothing
end

"""
    TRSM_COLUMN_ORDERS

Type-specific order thresholds for unpacked stored-A left solves to use
the TRSV column form. Each `(two, three, four, more)` entry corresponds to
the number of right-hand sides: two to four are processed together; larger
counts use groups of four and an exact-width remainder. One remaining
column uses TRSV. Smaller orders or unsupported layouts use register tiles.

The column form shares each vector load of A across the group and preserves
the reference substitution order. The `wide` entries apply to complex
tiles with 64-byte vectors; real tiles use their type's entries at every
width. Five or more Float32 columns always use register tiles.
"""
const TRSM_COLUMN_ORDERS = (Float32=(1024, 2048, 2048, typemax(Int)),
                            Float64=(1, 320, 448, 2048), ComplexF32=(256, 128, 384, 512),
                            ComplexF64=(1, 1, 96, 256),
                            wide=(ComplexF32=(1536, 512, 768, 1536),
                                  ComplexF64=(1024, 256, 384, 1024)))

# The orders of `TRSM_COLUMN_ORDERS` for a tile of vectors of W elements of
# real(T).
@inline column_orders(::Type{T}, ::Val{W}) where {T,W} =
    T <: Complex && W * sizeof(real(T)) >= 64 ? type_entry(TRSM_COLUMN_ORDERS.wide, T) :
    type_entry(TRSM_COLUMN_ORDERS, T)

# Whether the unpacked driver with a tile of vectors of W elements of real(T)
# solves B of m × n elements of T on the left with op(A) of the flag `fa` by
# the column form (`TRSM_COLUMN_ORDERS`).
@inline column_form_applies(::Val{W}, fa::OpFlag, ::Type{T}, m::Integer,
                            n::Integer) where {W,T} =
    fa isa NoTrans && n >= 2 && m >= column_orders(T, Val(W))[min(n, 5) - 1]

# The solve by the column form; returns whether `B` is one.
@inline function trsm_column_form!(::Val{W}, flags::TrsmFlags, fa::OpFlag, α::Number,
                                   A::AbstractMatrix{T}, B::AbstractMatrix, m::Int,
                                   n::Int) where {W,T}
    (is_left(flags) && column_form_applies(Val(W), fa, T, m, n)) || return false
    trsm_columns_solve!(default_triangular(T), flags, α, A, B, m, n, 1)
    return true
end

# A stored left solve may finish its last n mod NR columns with the TRSV
# column form. TRSM_COLUMN_ORDERS selects multi-column groups; a single
# column normally uses TRSV directly. Small real or unit-diagonal cases keep
# the tile under TRSM_REMAINDER_ORDER to avoid column-form overhead.
const TRSM_REMAINDER_ORDER = 64
@inline function remainder_columns(::Val{W}, ::Val{NR}, flags::TrsmFlags, fa::OpFlag,
                                   ::Type{T}, m::Int, n::Int) where {W,NR,T}
    w = n % NR
    (is_left(flags) && fa isa NoTrans && n > NR && w > 0) || return 0
    m >= TRSM_REMAINDER_ORDER ||
        (T <: Complex ? (w == 1 || !flags.unit) : (w == 1 && !flags.unit)) || return 0
    return w == 1 || column_form_applies(Val(W), fa, T, m, w) ? w : 0
end

# The columns j0, ..., n of B by the column form.
@noinline function trsm_columns_solve!(::Vectorized{W,U}, flags::TrsmFlags, α::Number,
                                       A::AbstractMatrix{T}, B::AbstractMatrix, m::Int,
                                       n::Int, j0::Int) where {W,U,T}
    if !exact_one(α)
        for j in j0:n
            x = view(B, :, j)
            scal_kernel!(default_algorithm(scal!, x), UnitStride(), α, x, m)
        end
    end
    GC.@preserve A B begin
        a = ColumnAddress(A)
        j = j0
        while j <= n
            c = min(4, n - j + 1)
            if c == 4
                trsm_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              column_addresses(Val(4), B, j), m)
            elseif c == 3
                trsm_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              column_addresses(Val(3), B, j), m)
            elseif c == 2
                trsm_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              column_addresses(Val(2), B, j), m)
            else
                trsv_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              Contiguous(view(B, :, j)), m, T)
            end
            j += c
        end
    end
    return nothing
end

# The column form of trsv! for op(A) = A on the columns `xs` of B at once:
# groups of C columns of A in the order of the substitution, then single
# columns, as `trsv_columns!`.
@inline function trsm_columns!(::Val{W}, ::Val{C}, ::Type{S}, forward::Bool, unit::Bool,
                               a::ColumnAddress, xs::Tuple, n::Int) where {W,C,S}
    s = 1
    while s + C - 1 <= n
        trsm_columns_group!(Val(W), Val(C), S, forward, unit, a, xs, n, s)
        s += C
    end
    while s <= n
        trsm_columns_group!(Val(W), Val(1), S, forward, unit, a, xs, n, s)
        s += 1
    end
    return nothing
end

# The group at positions s, ..., s + C - 1 for each column of `xs`, with the
# operations of `trsv_columns_group!` on it; each vector of A loads once for
# all the columns in the update of the later elements.
@inline function trsm_columns_group!(::Val{W}, ::Val{C}, ::Type{S}, forward::Bool,
                                     unit::Bool, a::ColumnAddress, xs::NTuple{NR,Any},
                                     n::Int, s::Int) where {W,C,S,NR}
    F = real(S)
    cols = ntuple(@inline(q -> forward ? s + q - 1 : n - s - q + 2), Val(C))
    solved = ntuple(@inline(r -> trsm_columns_solved(Val(C), F, unit, a, xs[r], cols)),
                    Val(NR))
    first, last = forward ? (cols[C] + 1, n) : (1, cols[C] - 1)
    columns_update!(Val(W), a, solved, cols, xs, first, last)
    return nothing
end
# The unknowns of the group in the column x, solved and stored one after the
# other; returns them negated, the broadcasts of the update.
@inline function trsm_columns_solved(::Val{C}, ::Type{F}, unit::Bool, a::ColumnAddress, x,
                                     cols::NTuple{C,Int}) where {C,F}
    return ntuple(Val(C)) do q
        @inline
        c = cols[q]
        t = widen_to(F, @inbounds x[c])
        for r in 1:(q - 1)
            t = fma_dot(t, -widen_to(F, a[c, cols[r]]), @inbounds(x[cols[r]]))
        end
        v = unit ? t : divide(t, widen_to(F, a[c, c]))
        @inbounds x[c] = v
        return -v
    end
end

# `S` is the storage type to which a widened solve rounds its unknowns, or
# `Nothing` (`solve_panel`). `A` may have a narrower element type than `B`
# only with `op(A)` transposed, whose panels the tiles read converted to the
# element type of `B` (`read_as`), as the widened `trsv!` reads it. `rs` is
# the row stride of `B`, `nothing` for unit stride; the tiles solve a `B` of
# other strides by lanes (`lane_solve_panel`), for `S = Nothing`.
function trsm_left!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, fwd::Bool, form::TileProduct,
                    unit::Bool, fa::OpFlag, α, pa::Ptr, lda::Int, pb::Ptr{T}, ldb::Int,
                    m::Int, n::Int, ::Type{S}=Nothing,
                    rs::Union{Nothing,Int}=nothing) where {W,R,NR,KU,T,S}
    trsm_left_groups(RegisterTile{W,R,NR,KU}(), n) do tile, j
        t = trsm_left_tail(tile, Val(NR), T)
        trsm_left_columns!(t, Val(NR), fwd, form, unit, fa, α, pa, lda, pb, ldb, m, j, S,
                           rs)
    end
    return nothing
end

# A four-vector solve also compiles the tiles of one, two and three vectors
# for partial rows. For the last one to five columns of the wide real tile,
# keep only the one-vector solve. Each column retains its substitution order.
@inline function trsm_left_tail(tile::RegisterTile{W,R,N,KU}, ::Val{G},
                                ::Type{T}) where {W,R,N,KU,G,T}
    if T <: Union{Float32,Float64} && W * sizeof(T) == 64 &&
       R == 4 && G == 6 && KU == 2 && N < G
        return RegisterTile{W,1,N,KU}()
    end
    return tile
end

# The 16-column left tile would compile fifteen distinct remainder solves.
# Split the last nine to fifteen independent columns into two groups so
# that only widths one to eight and the full tile need native code.
@inline trsm_left_groups(f::F, tile, n) where {F} = column_groups(f, tile, 1, n)
@inline function trsm_left_groups(f::F, tile::RegisterTile{W,1,16,1}, n) where {F,W}
    j = 1
    while j + 15 <= n
        f(tile, j)
        j += 16
    end
    j <= n && column_groups(f, RegisterTile{W,1,8,1}(), j, n)
    return nothing
end

# Handle the remaining columns as one tile of their width. Independent columns
# provide arithmetic chains for the left solve; one-column passes would repeat
# panel reads and serialize the divisions.
@inline function column_groups(f::F, tile::RegisterTile{W,R,NR,KU}, j0::Int,
                               n::Int) where {F,W,R,NR,KU}
    j = j0
    while j + NR - 1 <= n
        f(tile, j)
        j += NR
    end
    NR > 1 && j <= n && last_group(f, RegisterTile{W,R,NR - 1,KU}(), j, n)
    return nothing
end
# The group of the columns j, ..., n, fewer than w + 1, by the tile of their
# width.
@inline function last_group(f::F, tile::RegisterTile{W,R,w,KU}, j::Int,
                            n::Int) where {F,W,R,w,KU}
    if n - j + 1 == w
        f(tile, j)
    else
        last_group(f, RegisterTile{W,R,w - 1,KU}(), j, n)
    end
    return nothing
end
@inline last_group(f::F, tile::RegisterTile{W,R,1,KU}, j::Int, n::Int) where {F,W,R,KU} =
    f(tile, j)

# The blocks of rows of the columns j0, ... of the tile, in the order of the
# substitution: block i0, ..., i1 subtracts the k rows solved before it, the
# rows above it (forward) or below it (backward), read from the nearest.
@inline function trsm_left_columns!(tile::RegisterTile{W,R}, group::Val, fwd::Bool,
                                    form::TileProduct, unit::Bool, fa::OpFlag, α,
                                    pa::Ptr, lda::Int, pb::Ptr{T}, ldb::Int, m::Int,
                                    j0::Int, ::Type{S}=Nothing,
                                    rs::Union{Nothing,Int}=nothing) where {W,R,T,S}
    RW = R * W
    blocks = cld(m, RW)
    u = something(rs, 1)
    for t in 1:blocks
        i0 = ((fwd ? t : blocks - t + 1) - 1) * RW + 1
        i1 = min(i0 + RW - 1, m)
        k = fwd ? i0 - 1 : m - i1
        first, step = fwd ? (1, 1) : (m, -1)
        a = read_as(T, op_vector_panel(fa, pa, lda, i0, first, step))
        b = StridedPanel{T}(pb + ((first - 1) * u + (j0 - 1) * ldb) * sizeof(T), step * u,
                            ldb)
        d = read_as(T, op_vector_panel(fa, pa, lda, i0, i0, 1))
        c = lane_solve_panel(S, pb + ((i0 - 1) * u + (j0 - 1) * ldb) * sizeof(T), rs, ldb)
        trsm_block_left!(tile, group, form, fwd, unit, k, α, a, b, d, c, i1 - i0 + 1)
    end
    return nothing
end

# A block of at most half the W rows of a tile of one vector takes the tile
# of half or a quarter of its width, at least 2, that holds them: the row
# solve of a tile transposes all its W lanes, whatever the rows. The rows
# take the same operations in every width, so the bits do not change. To
# limit the compiled tiles, only the groups of the full `group` columns of a
# `B` with unit-stride columns, solved in its own type, take the narrower
# tiles.
@inline function trsm_block_left!(tile::RegisterTile{W,R,NR,KU}, ::Val{G},
                                  form::TileProduct, fwd::Bool, unit::Bool, k::Int, α, a,
                                  b, d, c, rows::Int) where {W,R,NR,KU,G}
    if R == 1 && NR == G && NR > 1 && W >= 4 && c isa ColumnPanel && 2rows <= W
        if W >= 8 && 4rows <= W
            trsm_tile_left!(RegisterTile{W ÷ 4,1,NR,KU}(), form, fwd, unit, k, α, a, b, d,
                            c, rows)
        else
            trsm_tile_left!(RegisterTile{W ÷ 2,1,NR,KU}(), form, fwd, unit, k, α, a, b, d,
                            c, rows)
        end
    else
        trsm_tile_left!(tile, form, fwd, unit, k, α, a, b, d, c, rows)
    end
    return nothing
end

# `ra` is the row stride of `A`, whose elements the tiles of side 'R' read one
# at a time (`op_panel`).
function trsm_right!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, fwd::Bool, form::TileProduct,
                     unit::Bool, fa::OpFlag, α, pa::Ptr{T}, lda::Int, pb::Ptr{T}, ldb::Int,
                     m::Int, n::Int, ::Type{S}=Nothing, ra::Int=1) where {W,R,NR,KU,T,S}
    RW = R * W
    for i0 in 1:RW:m
        rows = min(RW, m - i0 + 1)
        if (T === Float32 && NR == 3) || (T <: Complex && NR > 3)
            s0 = 1
            while s0 + NR - 1 <= n
                trsm_right_tile!(RegisterTile{W,R,NR,KU}(), fwd, form, unit, fa, α,
                                 pa, lda, pb, ldb, n, i0, s0, rows, S, ra)
                s0 += NR
            end
            while s0 <= n
                trsm_right_tile!(RegisterTile{W,R,1,KU}(), fwd, form, unit, fa, α,
                                 pa, lda, pb, ldb, n, i0, s0, rows, S, ra)
                s0 += 1
            end
        else
            column_groups(RegisterTile{W,R,NR,KU}(), 1, n) do tile, j
                trsm_right_tile!(tile, fwd, form, unit, fa, α, pa, lda, pb,
                                 ldb, n, i0, j, rows, S, ra)
            end
        end
    end
    return nothing
end

# The tile of rows i0, ... and of the columns s0, ... in the order of the
# substitution, which are the columns s0, ... forward and n - s0 + 1, ...
# backward; it subtracts the k = s0 - 1 columns solved before them.
@inline function trsm_right_tile!(tile::RegisterTile, fwd::Bool, form::TileProduct,
                                  unit::Bool, fa::OpFlag, α, pa::Ptr{T}, lda::Int,
                                  pb::Ptr{T}, ldb::Int, n::Int, i0::Int, s0::Int,
                                  rows::Int, ::Type{S}=Nothing, ra::Int=1) where {T,S}
    step = fwd ? 1 : -1
    first = fwd ? 1 : n
    j0 = fwd ? s0 : n - s0 + 1
    a = ColumnPanel{T}(pb + ((i0 - 1) + (first - 1) * ldb) * sizeof(T), step * ldb)
    b = op_panel(fa, pa, lda, first, j0, step, step, ra)
    d = op_panel(fa, pa, lda, j0, j0, step, step, ra)
    c = solve_panel(S, pb + ((i0 - 1) + (j0 - 1) * ldb) * sizeof(T), step * ldb)
    trsm_tile_right!(tile, form, unit, s0 - 1, α, a, b, d, c, rows)
    return nothing
end

# The panel whose element (i, j) is op(A)[u0 + si (i - 1), v0 + sj (j - 1)],
# for A at `pa` with rows ra and columns lda elements apart.
@inline function op_panel(::NoTrans, pa::Ptr{T}, lda::Int, u0::Int, v0::Int, si::Int,
                          sj::Int, ra::Int=1) where {T}
    return StridedPanel{T}(pa + ((u0 - 1) * ra + (v0 - 1) * lda) * sizeof(T), si * ra,
                           sj * lda)
end
@inline function op_panel(::Union{Trans,ConjTrans}, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                          si::Int, sj::Int, ra::Int=1) where {T}
    return StridedPanel{T}(pa + ((v0 - 1) * ra + (u0 - 1) * lda) * sizeof(T), si * lda,
                           sj * ra)
end

# The panel whose element (i, p) is op(A)[u0 + i - 1, v0 + sv (p - 1)], read
# by vectors from the columns of A for op(A) = A.
@inline op_vector_panel(::NoTrans, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                        sv::Int) where {T} =
    ColumnPanel{T}(pa + ((u0 - 1) + (v0 - 1) * lda) * sizeof(T), sv * lda)
@inline op_vector_panel(::Union{Trans,ConjTrans}, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                        sv::Int) where {T} =
    TransposedPanel{T}(pa + ((v0 - 1) + (u0 - 1) * lda) * sizeof(T), lda, sv)
# A panel read in the compute type `T`: itself, or a transposed panel of
# another element type converted.
@inline read_as(::Type{T}, a::ColumnPanel{T}) where {T} = a
@inline read_as(::Type{T}, a::TransposedPanel{E}) where {T,E} =
    E === T ? a : ConvertedPanel{T}(a)

default_algorithm(::typeof(trsm!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_trsm(T)

rounding_depth(f::typeof(trsm!), ::Union{Unpacked,Packed,BySize,Sided}, ::Type{T},
               k::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, k)
underflow_weight(f::typeof(trsm!), ::Union{Unpacked,Packed,BySize,Sided}, ::Type{T},
                 α::Number, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, k)
