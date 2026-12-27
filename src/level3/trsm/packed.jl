# The packed driver of `trsm!` (doc/design.md, section 12): blocks of
# `kc` unknowns solved with the unpacked tiles, each subtracted from the rest of
# `B` with the tiles of `gemm!` on packed operands.
#
# Evaluation: the blocks follow the order of the substitution. The solve of a
# block continues the elements of its rows (side 'L') or columns (side 'R')
# from where the earlier blocks left them in `B`, and the update subtracts its
# terms from every later element of `B` one at a time, in the order of the
# substitution, starting from that element (`trsm_tile_update!`). Every element
# thus receives the operations of the reference kernel in its order: the bits
# are those of `Reference` for every `mc`, `kc`, `nc` and tile. `α` multiplies
# each element where it is first read, by the first block: its solve and its
# update; the later blocks read elements that it scaled.
#
# The diagonal blocks are solved on copies with a leading dimension that is
# padded by 8 to 15 elements (`trsm_diagonal_ld`): side 'L' copies the triangle of
# `op(A)` of the block, conjugated and transposed as `op` states, so that the
# tiles read it as vectors for every flag; side 'R' copies the block of `kc`
# columns of `B` of each block of `mc` rows, solves it there and copies it
# back. These leading dimensions reduce cache-set conflicts when the original
# columns are a large power of two apart. Copies preserve values and bits.
#
# Packing copies the operands in the order of the substitution: for a
# backward substitution through views with decreasing ranges, which `pack_a!`
# and `pack_b!` read one element at a time where the decreasing index is the
# one along the rows of a column. Packing conjugates for `'C'`, so the update
# tiles have the plain form of the products.
#
# Side 'L': for each block of `nc` columns of `B`, the blocks of `kc` rows in
# the order of the substitution; each is solved, its rows of `X` are packed as
# the broadcast operand, and the later rows of `B` take the update in blocks
# of `mc` rows, with the columns of `op(A)` of the block packed as the vector
# operand. Side 'R': the blocks of `kc` columns in the order of the
# substitution; each is solved for all rows of `B`, and the later columns
# take the update in blocks of `nc` columns, with the rows of `op(A)` of the
# block packed as the broadcast operand and, in blocks of `mc` rows, the
# columns of `X` as the vector operand.

# Whether `BySize` takes its packed algorithm for `B` of m × n elements of
# `T` with columns `bytes` apart, `aligned` when they all start at a multiple
# of 64 bytes, and op(A) of the flags `left` and `transposed`, in a call with a
# workspace: for `B` that reaches the `TrsmThreshold` of `alg` for the flag of
# op(A) (`TRSM_THRESHOLDS`), and on the right for an order of A above kc with
# reuse of the packed blocks (`trsm_large_order`). `bytes = 0` stands for a
# stride that every power of two divides.
@inline function trsm_packs(alg::BySize, ::Type{T}, left::Bool, transposed::Bool,
                            m::Integer, n::Integer, bytes::Integer,
                            aligned::Bool) where {T}
    (m == 0 || n == 0) && return false
    k = left ? m : n
    t = transposed ? alg.trsm_transposed : alg.trsm
    m <= TRSM_SMALL_DIM && n <= TRSM_SMALL_DIM && k <= alg.packed.kc &&
        !t.packs_small && return false
    return trsm_large_order(alg.packed, t, T, left, m, n) ||
           packs(t.size, m, n, k) ||
           (packs(t.aliased, m, n, k) && spans(k, bytes, t.span)) ||
           (!aligned && packs(t.unaligned, m, n, k)) ||
           (packs(t.near, m, n, k) && near_page_stride(bytes))
end
# Whether one to six times `bytes`, the distance of the columns of `B`, is
# within 16 bytes of a multiple of 4 KiB without being one. The unpacked
# tiles then load from one column what looks, in the low 12 bits of the
# address, like the element just stored to another, and wait for the store.
# On a Xeon W-2145 the unpacked right solve of such a `B` takes 1.15 to 1.45
# times the packed time from order 96 (255, 257, 341 or 1023 rows of
# Float64; 255, 341, 511 or 1025 rows of Float32).
@inline function near_page_stride(bytes::Integer)
    bytes >= 512 || return false
    b = Int(bytes) & 4095
    for j in 1:6
        r = (j * b) & 4095
        0 < min(r, 4096 - r) <= 16 && return true
    end
    return false
end
# For orders above kc, pack a left solve once B reaches the `large`
# threshold. A right solve also requires the order and the rows of
# `trsm_right_order` and TRSM_RIGHT_ORDER_ELEMENTS elements. Explicit
# thresholds can select other crossovers; stride thresholds handle large
# power-of-two column spacing.
@inline function trsm_large_order(alg::Packed, t::TrsmThreshold, ::Type{T}, left::Bool,
                                  m::Integer, n::Integer) where {T}
    left && return T <: BlasFloat && m > alg.kc && packs(t.large, m, n, m)
    r = trsm_right_order(T)
    return n > alg.kc && n >= r.order && m >= r.rows &&
           m >= cld(TRSM_RIGHT_ORDER_ELEMENTS(T), n)
end

# The least order of `A` and the fewest rows of `B` with which a right solve
# of an order above kc packs. On a Xeon W-2145, with the default tiles and
# those of the `:avx512` profile, the packed solve of a `B` with aligned
# columns took 1.03 to 1.26 times the unpacked time below these orders and
# 0.50 to 1.07 of it from them, and a real `B` of 40 or 72 rows 1.0 to 2.0
# times at every order up to 2048.
@inline trsm_right_order(::Type{T}) where {T} = (order=1, rows=32)
@inline trsm_right_order(::Type{Float64}) = (order=448, rows=128)
@inline trsm_right_order(::Type{Float32}) = (order=384, rows=128)
@inline trsm_right_order(::Type{ComplexF64}) = (order=320, rows=32)
@inline trsm_right_order(::Type{ComplexF32}) = (order=384, rows=32)

"""
    TRSM_RIGHT_ORDER_ELEMENTS(T) -> Int

The number of elements of `B` from which the [`BySize`](@ref) algorithm of
`trsm!` packs a right solve with an order of `A` above `kc`: 1 MiB of
`Float64`, 512 KiB of `Float32` and 256 KiB of a complex BLAS type, whose
solves take more operations per element, and 1 MiB of another type. A BLAS
type also needs an order of `A` of at least 448 for `Float64`, 384 for
`Float32` and `ComplexF32` and 320 for `ComplexF64`, and a `B` of at least
128 rows of a real type or 32 rows of a complex type; another type needs 32
rows. It changes the speed only.
"""
TRSM_RIGHT_ORDER_ELEMENTS(::Type{T}) where {T} = max(1, 2^20 ÷ sizeof(T))
TRSM_RIGHT_ORDER_ELEMENTS(::Type{Float32}) = 131072
TRSM_RIGHT_ORDER_ELEMENTS(::Type{ComplexF64}) = 16384
TRSM_RIGHT_ORDER_ELEMENTS(::Type{ComplexF32}) = 32768

# Whether k times the largest power of two that divides `bytes` is at least
# `span`.
@inline function spans(k::Integer, bytes::Integer, span::Int)
    z = trailing_zeros(Int(bytes))
    return k > 0 && (z >= 62 || k >= cld(span, 1 << z))
end
# Whether it does with some flag of op(A) and some layout of B: the calls that
# need a workspace.
@inline function trsm_packs_some(alg::BySize, ::Type{T}, left::Bool, m::Integer,
                                 n::Integer) where {T}
    m <= TRSM_SMALL_DIM && n <= TRSM_SMALL_DIM && (left ? m : n) <= alg.packed.kc &&
        !alg.trsm.packs_small && !alg.trsm_transposed.packs_small && return false
    return trsm_packs(alg, T, left, false, m, n, 0, false) ||
           trsm_packs(alg, T, left, true, m, n, 0, false) ||
           (m > 0 && n > 0 && (packs(alg.trsm.near, m, n, left ? m : n) ||
                               packs(alg.trsm_transposed.near, m, n, left ? m : n)))
end

# The bytes between the columns of `B` for its layout `lay`, and whether its
# columns all start at a multiple of 64 bytes; for a `B` without unit-stride
# columns, which `Packed` solves unpacked, 1 and `true`.
@inline column_bytes(::UnitStride, B::AbstractMatrix) = stride(B, 2) * sizeof(eltype(B))
@inline column_bytes(::Layout, B::AbstractMatrix) = 1
@inline columns_aligned(lay::UnitStride, B::AbstractMatrix) =
    UInt(first_address(B)) % 64 == 0 && column_bytes(lay, B) % 64 == 0
@inline columns_aligned(::Layout, B::AbstractMatrix) = true

@noinline function trsm_kernel!(alg::BySize, lay::Layout, flags::TrsmFlags, fa::OpFlag,
                                α::Number, A::AbstractMatrix{T}, B::AbstractMatrix, m::Int,
                                n::Int, ws::Union{Workspace,Nothing}) where {T}
    # The row form of a Float32 left solve (`TRSM_LEFT_ROWS`) is faster
    # than the packed solve for every shape that takes it. It runs the tile
    # of `trsm_row_tile`, which the packed algorithm states on x86-64, for
    # the shapes of `TRSM_LEFT_ROWS.tile` and the default right tile for
    # the others.
    # There the first `:avx512` tile also runs the Float64 shapes of
    # `TRSM_PROFILE_ROWS` on the rows of `B`.
    rows = lay isa UnitStride && left_row_form(flags, T, B, m, n)
    if rows && default_tile_rows(alg.packed, T, Val(Sys.ARCH), m, n)
        trsm_rows!(default_row_tile(T), flags, fa, α, A, B, m, n)
    elseif rows
        trsm_rows!(trsm_row_tile(alg.packed, T, Val(Sys.ARCH)), flags, fa, α, A, B, m, n)
    elseif lay isa UnitStride &&
           profile_row_form(alg.packed, Val(Sys.ARCH), flags, fa, T, B, m, n)
        trsm_rows!(register_tile(alg.packed), flags, fa, α, A, B, m, n)
    elseif ws !== nothing &&
           (trsm_packs(alg, T, is_left(flags), !(fa isa NoTrans), m, n,
                       column_bytes(layout(B), B), columns_aligned(layout(B), B)) ||
            trsm_packs_strided(alg, T, flags, lay, A, B, m, n, ws))
        trsm_kernel!(alg.packed, lay, flags, fa, α, A, B, m, n, ws,
                     trsm_diagonal_tile(alg, T))
    else
        trsm_kernel!(alg.unpacked, lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end
# For packed left solves, use the unpacked tile on complex diagonal
# blocks to limit dependent division chains. Real blocks use the packed
# tile. Both preserve the reference substitution order.
@inline trsm_diagonal_tile(alg::BySize, ::Type{T}) where {T} =
    register_tile(T <: Complex ? alg.unpacked : alg.packed)

@noinline function trsm_kernel!(alg::Packed{W,R,NR,KU}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix{T},
                                B::AbstractMatrix, m::Int, n::Int, ws::Workspace,
                                diagonal::RegisterTile=RegisterTile{W,R,NR,KU}()
                                ) where {W,R,NR,KU,T}
    check_vectorized(:trsm!, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    if T <: BlasFloat && packed_layout(lay, flags, A, B)
        GC.@preserve A B ws begin
            k = is_left(flags) ? m : n
            la, lb = packed_lengths(alg, m, n, k)
            a, b, d = map(Ptr{T}, workspace_buffers(ws, Int(la) * sizeof(T), Int(lb) * sizeof(T)))
            if is_left(flags)
                trsm_packed_left!(alg, flags, fa, α, A, B, a, b, d, m, n, Nothing, diagonal)
            else
                trsm_packed_right!(alg, flags, fa, α, A, B, a, b, d, m, n)
            end
        end
    elseif T <: BlasFloat && strided_rows(A, B)
        trsm_unpacked!(RegisterTile{W,R,NR,KU}(), lay, flags, fa, α, A, B, m, n)
    else
        trsm_kernel!(Reference(), lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end

# Whether the packed driver runs on the layout: columns with unit stride of A and
# B; on the left, of B alone, since the left driver reads A through the
# copies of its diagonal blocks and the packing, which take any layout, and
# solves and updates B in place; on the right, of B with a strided A, whose
# elements the tiles read one at a time (`strided_right`).
@inline packed_layout(lay::Layout, flags::TrsmFlags, A::AbstractMatrix, B::AbstractMatrix) =
    lay isa UnitStride || (is_left(flags) && layout(B) isa UnitStride) ||
    strided_right(flags, A, B)
# Whether `A` has columns with unit stride and `B` is strided without them: the
# tiles of side 'L' solve the columns of `B` on the left, and its rows on the
# right as the columns of `B^T`, loading and storing the unknowns one element
# at a time.
@inline strided_rows(A::AbstractMatrix, B::AbstractMatrix) =
    layout(A) isa UnitStride && layout(B) isa NonUnitStride
# Whether a solve on the right has a strided A without unit stride and B with
# columns with unit stride: the tiles of side 'R' read A by its strides.
@inline strided_right(flags::TrsmFlags, A::AbstractMatrix, B::AbstractMatrix) =
    !is_left(flags) && layout(A) isa NonUnitStride && layout(B) isa UnitStride
# Whether `BySize` packs a left solve with an `A` without unit-stride
# columns, whose unpacked solve runs the reference loops: when the workspace
# holds the packed blocks, as `gemm!` packs such operands (`packs_strided`).
# A strided `A` on the right takes the tiles unpacked, and packs as an `A`
# of unit stride does.
@inline function trsm_packs_strided(alg::BySize, ::Type{T}, flags::TrsmFlags, lay::Layout,
                                    A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int,
                                    ws::Workspace) where {T}
    (lay isa UnitStride || !is_left(flags) || !packed_layout(lay, flags, A, B)) &&
        return false
    return length(ws) >= trsm_workspace_size(T, 'L', m, n, alg.packed)
end

# The leading dimension of the copy of a diagonal block of `rows` rows: a
# multiple of 8 elements plus 8. This breaks the power-of-two stride for
# power-of-two row counts of at least 16; other counts can still produce one.
@inline trsm_diagonal_ld(rows::Integer) = cld(rows, 8) * 8 + 8

# The number of elements of the copy of the diagonal blocks: the triangle of
# op(A) of a block of kc rows for side 'L', a block of mc rows and kc columns
# of B for side 'R'; and its bytes, the third buffer of the workspace.
function trsm_diagonal_length(alg::Packed, left::Bool, m::Integer, n::Integer)
    k = left ? m : n
    kb = Int128(min(alg.kc, k))
    rows = left ? kb : Int128(min(alg.mc, m))
    return trsm_diagonal_ld(rows) * kb
end
trsm_diagonal_bytes(::Type{T}, alg::Packed, left::Bool, m::Integer, n::Integer) where {T} =
    Int128(trsm_diagonal_length(alg, left, m, n)) * sizeof(T)

# The first and last index of block t of `kc` among `count` indices, in the
# order of the substitution, and the indices of the block in that order.
@inline function trsm_block(t::Int, kc::Int, count::Int, forward::Bool)
    blocks = cld(count, kc)
    first = ((forward ? t : blocks - t + 1) - 1) * kc + 1
    last = min(first + kc - 1, count)
    return first, last, forward ? (first:1:last) : (last:-1:first)
end

# The last argument is the tile of the solves of the diagonal blocks.
function trsm_packed_left!(alg::Packed{W,R,NR,KU}, flags::TrsmFlags, fa::OpFlag, α,
                           A::AbstractMatrix{T}, B::AbstractMatrix{T}, a::Ptr{T}, b::Ptr{T},
                           d::Ptr{T}, m::Int, n::Int, ::Type{S}=Nothing,
                           ::RegisterTile{DW,DR,DNR,DKU}=RegisterTile{W,R,NR,KU}()
                           ) where {W,R,NR,KU,T,S,DW,DR,DNR,DKU}
    MR = R * W
    pb, ldb = first_address(B), stride(B, 2)
    # The copy of the diagonal block holds op(A) itself.
    form = tile_product(T, NoTrans(), NoTrans(), Val(false))
    αfirst, αlater = tile_scalar(T, α), tile_scalar(T, one(real(T)))
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        for t in 1:cld(m, alg.kc)
            ps, pe, steps = trsm_block(t, alg.kc, m, flags.forward)
            kb = pe - ps + 1
            αt = t == 1 ? αfirst : αlater
            ldd = trsm_diagonal_ld(kb)
            copy_triangle!(d, ldd, fa, flags, A, ps, kb)
            trsm_left!(Val(DW), Val(DR), Val(DNR), Val(DKU), flags.forward, form, flags.unit,
                       NoTrans(), αt, d, ldd, pb + ((ps - 1) + (jc - 1) * ldb) * sizeof(T),
                       ldb, kb, nb, S)
            # The rows after the block in the order of the substitution.
            qs, qe = flags.forward ? (pe + 1, m) : (1, ps - 1)
            qs > qe && continue
            pack_b!(Val(NR), NoTrans(), kernel_view(B, steps, jc:(jc + nb - 1)), b, 1, 1, kb, nb)
            opA = fa isa NoTrans ? kernel_view(A, :, steps) : kernel_view(A, steps, :)
            ic = qs
            while ic <= qe
                mb = min(alg.mc, qe - ic + 1)
                pack_a!(Val(MR), fa, opA, a, ic, 1, mb, kb)
                trsm_update_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, αt, a, b,
                                   ColumnPanel{T}(pb + ((ic - 1) + (jc - 1) * ldb) *
                                                       sizeof(T), ldb), mb, nb)
                ic += mb
            end
        end
        jc += nb
    end
    return nothing
end

function trsm_packed_right!(alg::Packed{W,R,NR,KU}, flags::TrsmFlags, fa::OpFlag, α,
                            A::AbstractMatrix{T}, B::AbstractMatrix{T}, a::Ptr{T},
                            b::Ptr{T}, d::Ptr{T}, m::Int, n::Int,
                            ::Type{S}=Nothing) where {W,R,NR,KU,T,S}
    MR = R * W
    pa, ra, lda = first_address(A), stride(A, 1), stride(A, 2)
    pb, ldb = first_address(B), stride(B, 2)
    form = tile_product(T, NoTrans(), fa, Val(false))
    αfirst, αlater = tile_scalar(T, α), tile_scalar(T, one(real(T)))
    for t in 1:cld(n, alg.kc)
        ps, pe, steps = trsm_block(t, alg.kc, n, flags.forward)
        kb = pe - ps + 1
        αt = t == 1 ? αfirst : αlater
        ic = 1
        while ic <= m
            mb = min(alg.mc, m - ic + 1)
            ldd = trsm_diagonal_ld(mb)
            copy_block!(d, ldd, pb + ((ic - 1) + (ps - 1) * ldb) * sizeof(T), ldb, mb, kb)
            trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward, form, flags.unit, fa,
                        αt, pa + ((ps - 1) * ra + (ps - 1) * lda) * sizeof(T), lda, d, ldd,
                        mb, kb, S, ra)
            copy_block!(pb + ((ic - 1) + (ps - 1) * ldb) * sizeof(T), ldb, d, ldd, mb, kb)
            ic += mb
        end
        # The columns after the block in the order of the substitution.
        qs, qe = flags.forward ? (pe + 1, n) : (1, ps - 1)
        qs > qe && continue
        opA = fa isa NoTrans ? kernel_view(A, steps, :) : kernel_view(A, :, steps)
        X = kernel_view(B, :, steps)
        jc = qs
        while jc <= qe
            nb = min(alg.nc, qe - jc + 1)
            pack_b!(Val(NR), fa, opA, b, 1, jc, kb, nb)
            ic = 1
            while ic <= m
                mb = min(alg.mc, m - ic + 1)
                pack_a!(Val(MR), NoTrans(), X, a, ic, 1, mb, kb)
                trsm_update_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, αt, a, b,
                                   ColumnPanel{T}(pb + ((ic - 1) + (jc - 1) * ldb) *
                                                       sizeof(T), ldb), mb, nb)
                ic += mb
            end
            jc += nb
        end
    end
    return nothing
end

# The triangle of op(A) of the diagonal block of rows and columns ps, ...,
# ps + kb - 1 into the columns of `d`, ldd elements apart: the elements below
# the diagonal for a forward substitution and above it otherwise, and the
# diagonal unless it is a unit one, which is not read. The other elements of
# `d` are not written, and the tiles do not read them.
function copy_triangle!(d::Ptr{T}, ldd::Int, fa::OpFlag, flags::TrsmFlags,
                        A::AbstractMatrix{T}, ps::Int, kb::Int) where {T}
    @inbounds for j in 1:kb
        rows = flags.forward ? ((j + flags.unit):kb) : (1:(j - flags.unit))
        for i in rows
            unsafe_store!(d, op_getindex(fa, A, ps + i - 1, ps + j - 1),
                          i + (j - 1) * ldd)
        end
    end
    return nothing
end

# Copy the rows × cols block at `src`, columns ls elements apart, to `dst`,
# columns ld elements apart.
function copy_block!(dst::Ptr{T}, ld::Int, src::Ptr{T}, ls::Int, rows::Int,
                     cols::Int) where {T}
    for j in 0:(cols - 1)
        Base.unsafe_copyto!(dst + j * ld * sizeof(T), src + j * ls * sizeof(T), rows)
    end
    return nothing
end

# The packed rows of `op(B)` as the broadcast operand of an update tile. A
# tile of one vector takes a `RowPanel`, whose column offsets are constants,
# so that each broadcast folds into its `fma` with a fixed displacement: the
# packed left solves of the real types ran 1.10 to 1.20 times faster with it
# than with the run-time strides of a `StridedPanel` (Xeon W-2145). A tile of
# several vectors loads each broadcast once and ran faster with the strides.
@inline update_rows(::Val{1}, ::Type{T}, p::Ptr{T}, NR::Int) where {T} = RowPanel{T}(p, NR)
@inline update_rows(::Val, ::Type{T}, p::Ptr{T}, NR::Int) where {T} =
    StridedPanel{T}(p, NR, 1)

# The micro-panels of a packed block: one exact-width tile per column group,
# with the original NR-element packed stride even in the final group. Partial
# row panels retain masked stores.
@inline function trsm_update_macro!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, kb::Int, α,
                                    a::Ptr{T}, b::Ptr{T}, c::ColumnPanel{T}, mb::Int,
                                    nb::Int) where {W,R,NR,KU,T}
    MR = R * W
    column_groups(RegisterTile{W,R,NR,KU}(), 1, nb) do tile, jr
        bp = update_rows(Val(R), T, micro_panel_pointer(BRows(), b, jr, kb), NR)
        ir = 1
        while ir <= mb
            ap = micro_panel(a_layout(T), a, ir, MR, kb)
            rows = min(MR, mb - ir + 1)
            trsm_tile_update!(tile, kb, α, ap, bp, panel_at(c, ir, jr), rows)
            ir += MR
        end
    end
    return nothing
end
