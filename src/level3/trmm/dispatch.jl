# Use the packed driver only where it preserves the Vectorized arithmetic:
# right products and left products with stored A. The size thresholds
# amortize packing over enough rows and inner steps. A real left product with
# stored A packs above order 64, and a complex one from order
# `TRMM_LEFT_PACK_ORDER`, below which the unpacked tiles of 64-byte vectors
# take less time. A complex left product with op(A) transposed does not pack
# by this rule: with the default packed tile its unpacked groups took at
# most 1.03 times the packed time at every measured order up to 2048. With
# the first packed tile of `:avx512` a complex left product packs from
# smaller orders on x86-64 (`trmm_tile_packs`), with the same bits, those of
# the reference order. A real one does not pack either, since the
# packed driver does not give the lane sums of its default arithmetic. A
# right product packs from the order, the rows and the bytes of B of
# `TRMM_RIGHT_PACK` for its type and its flag of op(A). It also packs from
# smaller sizes at the layouts at which the unpacked groups take longer:
# a `B` with columns `bytes` apart that are nearly a multiple of 4 KiB
# (`near_page_stride`), from the sizes of `trmm_near_packs`; a `B` with
# columns a multiple of 4 KiB apart, from those of `trmm_page_packs`; with
# op(A) transposed, an `A` with columns `abytes` apart that are a multiple of
# 4 KiB, from those of `trmm_a_page_packs`; and a `B` whose columns do not
# all start at a multiple of 64 bytes (`aligned` false), from those of
# `trmm_unaligned_packs`. A stride of 0 stands for an unknown one.
@inline function trmm_packs(::Type{T}, left::Bool, fa::OpFlag, m::Integer,
                            n::Integer, bytes::Integer=0, abytes::Integer=0,
                            aligned::Bool=true) where {T}
    T <: BlasFloat || return false
    if left
        fa isa NoTrans || return false
        return m > (T <: Complex ? TRMM_LEFT_PACK_ORDER - 1 : TRMM_DIAGONAL_ORDER)
    end
    trmm_near_packs(T, m, n) && near_page_stride(bytes) && return true
    trmm_page_packs(T, m, n) && page_stride(bytes) && return true
    stored = fa isa NoTrans
    !stored && trmm_a_page_packs(T, m, n) && page_stride(abytes) && return true
    !aligned && trmm_unaligned_packs(T, stored, m, n) && return true
    th = trmm_right_pack(T)
    # Dimensions clamped to 2^40 compare as they are and take no wider type.
    bytes = Int128(min(m, 1 << 40)) * Int128(min(n, 1 << 40)) * sizeof(T)
    return n >= (stored ? th.order : th.transposed_order) &&
           m >= (stored ? th.rows : th.transposed_rows) &&
           bytes >= (stored ? th.bytes : th.transposed_bytes)
end
# Whether it does for some flag of op(A) and some layout of A and B: the
# calls that need a workspace.
@inline trmm_packs_some(::Type{T}, left::Bool, m::Integer, n::Integer) where {T} =
    trmm_packs(T, left, NoTrans(), m, n) || trmm_packs(T, left, Trans(), m, n) ||
    (!left && T <: BlasFloat && (trmm_near_packs(T, m, n) || trmm_page_packs(T, m, n) ||
                                 trmm_a_page_packs(T, m, n) ||
                                 trmm_unaligned_packs(T, false, m, n)))
# The same rules for the packed algorithm `p` of the call: those of the
# element type, and on the architecture `arch` those of the tile of `p`
# (`trmm_tile_packs`).
@inline trmm_packs(p::Packed, ::Type{T}, left::Bool, fa::OpFlag, m::Integer, n::Integer,
                   bytes::Integer=0, abytes::Integer=0, aligned::Bool=true,
                   arch::Symbol=Sys.ARCH) where {T} =
    trmm_packs(T, left, fa, m, n, bytes, abytes, aligned) ||
    trmm_tile_packs(p, T, left, fa, m, n, arch)
@inline trmm_packs_some(p::Packed, ::Type{T}, left::Bool, m::Integer, n::Integer,
                        arch::Symbol=Sys.ARCH) where {T} =
    trmm_packs_some(T, left, m, n) || trmm_tile_packs(p, T, left, NoTrans(), m, n, arch) ||
    trmm_tile_packs(p, T, left, Trans(), m, n, arch)

"""
    TRMM_LEFT_TILE_PACK

The orders from which a complex left `trmm!` with a workspace takes the
packed driver on x86-64 when the packed tile of its algorithm is the first
tile of the register file `:avx512` (`first_avx512_tile`), as that of
`gemm_profile(T, :avx512)` and of a measured profile that keeps the tile.
With `m` rows and `n` columns of `B`, a product with `op(A) = A` packs when
`m >= stored` and `4n >= m`. A product with a transposed or conjugated
`op(A)` packs when `m >= thin` and `4n >= m`, and when
`transposed <= m < thin` and `n >= m`.

On the Xeon W-2145, at the measured shapes that the rule packs, the packed
driver took 0.43 to 0.91 of the time of the unpacked groups with 8 callers
and 0.48 to 0.82 with one for a transposed ComplexF64 product, and 0.59 to
0.90 and 0.54 to 0.88 for ComplexF32; with `op(A) = A` at orders 960 to
1536 it took 0.59 to 0.86 and 0.63 to 0.78 of the time of the default tile
for ComplexF64, and 0.75 to 0.82 and 0.69 to 0.81 for ComplexF32
(bench/results/2026-12-24_xeon_caller_remedies, section "Left `trmm!` under
the `:avx512` profile").
Every order of the table is a measured one. Of the measured ComplexF64
shapes that the rule leaves, the conjugated upper products of 320 × 320,
320 × 80, 480 × 120, 500 × 125 and 192 × 48 lost or gained less than 2%
with 8 callers, and the product with `op(A) = A` of order 768 gained 3 to
9%; no ComplexF32 product was measured below order 192, with fewer columns
than a quarter of the rows, or with `op(A) = A` and thin below order 960.
With another packed tile these products pack from order
`TRMM_LEFT_PACK_ORDER` with `op(A) = A` only (`trmm_packs`). The orders
change the speed and not the bits.
"""
const TRMM_LEFT_TILE_PACK = (ComplexF32=(stored=960, transposed=192, thin=192),
                             ComplexF64=(stored=960, transposed=480, thin=512))

# Whether a left product packs by the tile of the packed algorithm `p`
# (`TRMM_LEFT_TILE_PACK`). The rule is one of the Xeon W-2145, so it holds
# on x86-64 only; `arch` lets a test take either branch on any host.
@inline function trmm_tile_packs(p::Packed, ::Type{T}, left::Bool, fa::OpFlag, m::Integer,
                                 n::Integer, arch::Symbol=Sys.ARCH) where {T}
    (arch === :x86_64 && left && T <: Union{ComplexF32,ComplexF64} &&
     first_avx512_tile(p, T)) || return false
    th = type_entry(TRMM_LEFT_TILE_PACK, T)
    fa isa NoTrans && return m >= th.stored && n >= cld(m, 4)
    return m >= th.transposed && n >= (m >= th.thin ? cld(m, 4) : m)
end

# Whether columns `bytes` apart are a multiple of 4 KiB apart.
@inline page_stride(bytes::Integer) = bytes > 0 && bytes % 4096 == 0
# The sizes from which a right product packs a `B` whose columns are nearly a
# multiple of 4 KiB apart: at least 192 rows and order 192 for Float64 or 320
# for Float32. On a Xeon W-2145 the unpacked groups of such a `B` take 1.2 to
# 1.6 times their time at other strides, and the packed driver took 0.77 to
# 0.97 of the unpacked time from these sizes up to order 384, and 1.0 to 1.2
# times below them. The complex products did not gain below order 384.
@inline trmm_near_packs(::Type{T}, m::Integer, n::Integer) where {T} = false
@inline trmm_near_packs(::Type{Float64}, m::Integer, n::Integer) = m >= 192 && n >= 192
@inline trmm_near_packs(::Type{Float32}, m::Integer, n::Integer) = m >= 192 && n >= 320
# The sizes from which a right product packs a `B` whose columns are a
# multiple of 4 KiB apart, as a matrix of Float64 with 512 rows: order 320
# with 64 rows for a real type, also order 250 with 128 rows for Float64, and
# order 400 with 128 rows for a complex type. On a Xeon W-2145 the unpacked
# groups of such a `B` take 1.5 to 2.5 times their time at other strides from
# these orders, and the packed driver took 0.60 to 0.92 of the unpacked time
# for a real type and 0.87 to 1.04 for a complex type at these sizes up to
# order 400, and less at larger orders.
@inline trmm_page_packs(::Type{T}, m::Integer, n::Integer) where {T} =
    T <: Complex ? (m >= 128 && n >= 400) : (m >= 64 && n >= 320)
@inline trmm_page_packs(::Type{Float64}, m::Integer, n::Integer) =
    (m >= 64 && n >= 320) || (m >= 128 && n >= 250)
# The sizes from which a right product with op(A) transposed packs when the
# columns of `A` are a multiple of 4 KiB apart: order 320 with 64 rows for a
# real type and order 640 with 96 rows for ComplexF64. The unpacked groups,
# which load across the rows of `A`, then take 1.4 to 1.6 times their time at
# other strides; on a Xeon W-2145 the packed driver took 0.58 to 0.94 of the
# unpacked time at these sizes up to order 1024. ComplexF32 gained at most
# 0.93 below the sizes of `TRMM_RIGHT_PACK`.
@inline trmm_a_page_packs(::Type{T}, m::Integer, n::Integer) where {T} = false
@inline trmm_a_page_packs(::Type{<:Union{Float32,Float64}}, m::Integer, n::Integer) =
    m >= 64 && n >= 320
@inline trmm_a_page_packs(::Type{ComplexF64}, m::Integer, n::Integer) = m >= 96 && n >= 640
# The sizes from which a real right product packs a `B` whose columns do not
# all start at a multiple of 64 bytes: order 200 with 300 rows or order 320
# with 200 rows with op(A) transposed (`stored` false), and order 320 with
# 520 rows with op(A) = A. The
# unpacked groups then load and store vectors across cache lines; on a Xeon
# W-2145 the packed driver took 0.6 to 0.97 of the unpacked time at these
# sizes up to order 1032 and 1000 rows, and up to 1.2 times it below them. An
# unaligned `A` did not change the times, and the complex products gained
# only at the sizes of `TRMM_RIGHT_PACK`.
@inline trmm_unaligned_packs(::Type{T}, stored::Bool, m::Integer, n::Integer) where {T} =
    T <: Union{Float32,Float64} && (stored ? m >= 520 && n >= 320 :
              (m >= 300 && n >= 200) || (m >= 200 && n >= 320))

"""
    TRMM_LEFT_PACK_ORDER

The order from which a complex left `trmm!` with `op(A) = A` and a workspace
takes the packed driver, 2048. Below it the unpacked tiles of 64-byte vectors
(`trmm_left_tile`) took 0.52-0.72 of the packed time on the Xeon W-2145 at
orders 65-768 and 0.67-1.1 at 1024-1536, while at order 2048, with a column
stride of `A` of 32 KiB, they took up to 1.5 times the packed time. It
changes the speed and not the bits.
"""
const TRMM_LEFT_PACK_ORDER = 2048

"""
    TRMM_RIGHT_PACK

The sizes from which a right `trmm!` with a workspace takes the packed
driver, for each BLAS type: the order of `A` (`order`), the rows of `B`
(`rows`) and the bytes of `B` (`bytes`) with `op(A) = A`, and
`transposed_order`, `transposed_rows` and `transposed_bytes` with `op(A)`
transposed. Below them the unpacked groups of output columns, which
accumulate a block of rows of B in registers with a wider tile than the
portable packed one, take less time; the packed driver gains once the rows
of B that the groups share no longer stay in the 1 MiB L2 cache. Measured
on the Xeon W-2145 at orders 96-1024 with 16-1000 rows, with columns of `B`
that start at multiples of 64 bytes and columns of `A` and of `B` that are
not a multiple of 4 KiB apart; at these sizes the packed driver took 0.6 to
1.05 of the unpacked time, and up to 1.3 times it at the orders and rows
below them. They change the speed and not the bits.
"""
const TRMM_RIGHT_PACK = (Float64=(order=512, rows=192, bytes=2^20, transposed_order=384,
                                  transposed_rows=192, transposed_bytes=5 * 2^17),
                         Float32=(order=1024, rows=256, bytes=3 * 2^19, transposed_order=384,
                                  transposed_rows=128, transposed_bytes=2^19),
                         ComplexF64=(order=448, rows=128, bytes=7 * 2^18,
                                     transposed_order=384, transposed_rows=128,
                                     transposed_bytes=3 * 2^19),
                         ComplexF32=(order=768, rows=256, bytes=2^21,
                                     transposed_order=640, transposed_rows=192,
                                     transposed_bytes=3 * 2^19))
@inline trmm_right_pack(::Type{Float64}) = TRMM_RIGHT_PACK.Float64
@inline trmm_right_pack(::Type{Float32}) = TRMM_RIGHT_PACK.Float32
@inline trmm_right_pack(::Type{ComplexF64}) = TRMM_RIGHT_PACK.ComplexF64
@inline trmm_right_pack(::Type{ComplexF32}) = TRMM_RIGHT_PACK.ComplexF32

# Side 'L' with op(A) = A without a workspace: the blocks of the packed
# driver, with the tiles reading A and B in place. Block `K` adds its terms to
# the rows before it in blocks of `TRMM_TILE_ROWS` rows and all the columns,
# so that the block of A stays in cache across the columns; the rows of B of
# block `K` are read before the diagonal block writes them. The tile is that
# of `trmm_left_tile`, of the unpacked algorithm of `BySize` or of the
# unpacked default `gemm!`.
function trmm_left_tiles!(tile::RegisterTile{W,R,NR,KU}, lower::Bool, unit::Bool,
                          a::TrmmOperand{T}, b::ColumnAddress{T}, r0::Int, r1::Int, n::Int,
                          kc::Int) where {W,R,NR,KU,T}
    count = r1 - r0 + 1
    for t in 1:cld(count, kc)
        ps, pe, _ = trsm_block(t, kc, count, !lower)
        ps, pe = ps + r0 - 1, pe + r0 - 1
        qs, qe = lower ? (pe + 1, r1) : (r0, ps - 1)
        p0, p1 = lower ? (pe, ps) : (ps, pe)
        for ic in qs:TRMM_TILE_ROWS:qe
            trmm_update_groups!(tile, a, b, ic, min(ic + TRMM_TILE_ROWS - 1, qe), n, p0, p1)
        end
        if pe - ps + 1 > TRMM_DIAGONAL_ORDER
            trmm_left_tiles!(tile, lower, unit, a, b, ps, pe, n, TRMM_DIAGONAL_ORDER)
        else
            trmm_diagonal_groups!(tile, lower, unit, diagonal_block(a, ps),
                                  ColumnAddress{T}(pointer(b, ps, 1), 1, b.cs), pe - ps + 1,
                                  n)
        end
    end
    return nothing
end
# Side 'L' with op(A) transposed and a complex type without the packed
# driver: the groups of the rows of the tile, in the order of the terms (from
# the first rows for an upper and from the last for a lower op(A)), each with
# all its steps from its diagonal on (`trmm_tile!` on the diagonal), for
# every column group before the next rows, so that the rows of op(A) of a
# group stay in cache across the columns. The rows of B that a group reads
# are written only by the groups after it, so the product runs in place.
function trmm_left_groups!(tile::RegisterTile{W,R}, lower::Bool, unit::Bool, a::TrmmOperand,
                           b::ColumnAddress, m::Int, n::Int) where {W,R}
    MR = R * W
    if lower
        i1 = m
        while i1 >= 1
            i0 = max(1, i1 - MR + 1)
            trmm_group_rows!(tile, true, unit, a, b, i0, i1 - i0 + 1, n, i1, 1)
            i1 = i0 - 1
        end
    else
        i0 = 1
        while i0 <= m
            rows = min(MR, m - i0 + 1)
            trmm_group_rows!(tile, false, unit, a, b, i0, rows, n, i0, m)
            i0 += MR
        end
    end
    return nothing
end
# The rows i0, ..., i0 + rows - 1 of every column group, with the steps from
# p0 to p1; a function of its own, since a closure over the loop's rows would
# box them.
function trmm_group_rows!(tile::RegisterTile, lower::Bool, unit::Bool, a::TrmmOperand,
                          b::ColumnAddress, i0::Int, rows::Int, n::Int, p0::Int, p1::Int)
    column_groups(tile, 1, n) do t, j0
        trmm_tile!(t, true, lower, unit, a, b, i0, rows, j0, p0, p1)
    end
    return nothing
end

# Rows ic, ..., ie of every column group; a function of its own, since a
# closure over the loop's row would box it.
function trmm_update_groups!(tile::RegisterTile, a::TrmmOperand, b::ColumnAddress, ic::Int,
                             ie::Int, n::Int, p0::Int, p1::Int)
    column_groups(tile, 1, n) do t, j0
        trmm_update_tiles!(t, a, b, ic, ie, j0, p0, p1)
    end
    return nothing
end
function trmm_update_tiles!(tile::RegisterTile{W,R}, a::TrmmOperand, b::ColumnAddress,
                            ic::Int, ie::Int, j0::Int, p0::Int, p1::Int) where {W,R}
    i0 = ic
    while i0 <= ie
        rows = min(R * W, ie - i0 + 1)
        trmm_tile!(tile, false, p0 > p1, false, a, b, i0, rows, j0, p0, p1)
        i0 += R * W
    end
    return nothing
end
const TRMM_TILE_ROWS = 256

# Limit the columns of A visited by an unpacked row block to approximately
# `TRMM_TILE_SPAN` bytes. Round the inner-step count to a multiple of 16,
# bounded by 16 and `TRMM_DIAGONAL_ORDER`, to limit cache conflicts.
trmm_tile_steps(A::AbstractMatrix{T}) where {T} =
    clamp(fld(TRMM_TILE_SPAN ÷ max(1, stride(A, 2) * sizeof(T)), 16) * 16, 16,
          TRMM_DIAGONAL_ORDER)
const TRMM_TILE_SPAN = 768 * 1024
register_tile(::Union{Unpacked{W,R,NR,KU},Packed{W,R,NR,KU}}) where {W,R,NR,KU} =
    RegisterTile{W,R,NR,KU}()
