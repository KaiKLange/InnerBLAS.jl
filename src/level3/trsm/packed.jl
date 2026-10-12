# The packed driver of `trsm!` (implementation plan, section 3.12): blocks of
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

# Whether `BySize` takes its packed algorithm for `B` of m × n with columns
# `bytes` apart, `aligned` when they all start at a multiple of 64 bytes, and
# op(A) of the flags `left` and `transposed`, in a call with a workspace: for
# an order of A above kc, which the unpacked tiles read from beyond L2 (up to
# 9.6 times MKL's time at 2048 in Float64 on a Xeon W-2145, 1.9 times
# packed), and for `B` that reaches the `TrsmThreshold` of `alg` for the flag
# of op(A) (`TRSM_THRESHOLDS`). `bytes = 0` stands for a stride that every
# power of two divides.
@inline function trsm_packs(alg::BySize, left::Bool, transposed::Bool, m::Integer,
                            n::Integer, bytes::Integer, aligned::Bool)
    (m == 0 || n == 0) && return false
    k = left ? m : n
    t = transposed ? alg.trsm_transposed : alg.trsm
    return k > alg.packed.kc || packs(t.size, m, n, k) ||
           (packs(t.aliased, m, n, k) && spans(k, bytes, t.span)) ||
           (!aligned && packs(t.unaligned, m, n, k))
end
# Whether k times the largest power of two that divides `bytes` is at least
# `span`.
@inline function spans(k::Integer, bytes::Integer, span::Int)
    z = trailing_zeros(Int(bytes))
    return k > 0 && (z >= 62 || k >= cld(span, 1 << z))
end
# Whether it does with some flag of op(A) and some layout of B: the calls that
# need a workspace.
@inline function trsm_packs_some(alg::BySize, left::Bool, m::Integer, n::Integer)
    return trsm_packs(alg, left, false, m, n, 0, false) ||
           trsm_packs(alg, left, true, m, n, 0, false)
end

# The bytes between the columns of `B` for the layout `lay` of the call, and
# whether its columns all start at a multiple of 64 bytes; other layouts than
# `UnitStride` run `Reference` with either algorithm.
@inline column_bytes(::UnitStride, B::AbstractMatrix) = stride(B, 2) * sizeof(eltype(B))
@inline column_bytes(::Layout, B::AbstractMatrix) = 1
@inline columns_aligned(lay::UnitStride, B::AbstractMatrix) =
    UInt(first_address(B)) % 64 == 0 && column_bytes(lay, B) % 64 == 0
@inline columns_aligned(::Layout, B::AbstractMatrix) = true

@noinline function trsm_kernel!(alg::BySize, lay::Layout, flags::TrsmFlags, fa::OpFlag,
                                α::Number, A::AbstractMatrix{T}, B::AbstractMatrix, m::Int,
                                n::Int, ws::Union{Workspace,Nothing}) where {T}
    if ws !== nothing &&
       trsm_packs(alg, is_left(flags), !(fa isa NoTrans), m, n, column_bytes(lay, B),
                  columns_aligned(lay, B))
        trsm_kernel!(alg.packed, lay, flags, fa, α, A, B, m, n, ws)
    else
        trsm_kernel!(alg.unpacked, lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end

@noinline function trsm_kernel!(alg::Packed{W,R,NR,KU}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix{T},
                                B::AbstractMatrix, m::Int, n::Int,
                                ws::Workspace) where {W,R,NR,KU,T}
    check_vectorized(:trsm!, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A B ws begin
            k = is_left(flags) ? m : n
            a, b = packed_buffers(T, alg, ws, m, n, k)
            _, lb = packed_lengths(alg, m, n, k)
            q = b + Int(lb) * sizeof(T)
            d = q + aligned_offset(UInt(q), 64)
            if is_left(flags)
                trsm_packed_left!(alg, flags, fa, α, A, B, a, b, d, m, n)
            else
                trsm_packed_right!(alg, flags, fa, α, A, B, a, b, d, m, n)
            end
        end
    else
        trsm_kernel!(Reference(), lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end

# The leading dimension of the copy of a diagonal block of `rows` rows: a
# multiple of 8 elements plus 8. This breaks the power-of-two stride for
# power-of-two row counts of at least 16; other counts can still produce one.
@inline trsm_diagonal_ld(rows::Integer) = cld(rows, 8) * 8 + 8

# The number of elements of the copy of the diagonal blocks: the triangle of
# op(A) of a block of kc rows for side 'L', a block of mc rows and kc columns
# of B for side 'R'.
function trsm_diagonal_length(alg::Packed, left::Bool, m::Integer, n::Integer)
    k = left ? m : n
    kb = Int128(min(alg.kc, k))
    rows = left ? kb : Int128(min(alg.mc, m))
    return trsm_diagonal_ld(rows) * kb
end

# The first and last index of block t of `kc` among `count` indices, in the
# order of the substitution, and the indices of the block in that order.
@inline function trsm_block(t::Int, kc::Int, count::Int, forward::Bool)
    blocks = cld(count, kc)
    first = ((forward ? t : blocks - t + 1) - 1) * kc + 1
    last = min(first + kc - 1, count)
    return first, last, forward ? (first:1:last) : (last:-1:first)
end

function trsm_packed_left!(alg::Packed{W,R,NR,KU}, flags::TrsmFlags, fa::OpFlag, α,
                           A::AbstractMatrix{T}, B::AbstractMatrix{T}, a::Ptr{T}, b::Ptr{T},
                           d::Ptr{T}, m::Int, n::Int) where {W,R,NR,KU,T}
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
            trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward, form, flags.unit,
                       NoTrans(), αt, d, ldd, pb + ((ps - 1) + (jc - 1) * ldb) * sizeof(T),
                       ldb, kb, nb)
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
                            b::Ptr{T}, d::Ptr{T}, m::Int, n::Int) where {W,R,NR,KU,T}
    MR = R * W
    pa, lda = first_address(A), stride(A, 2)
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
                        αt, pa + ((ps - 1) + (ps - 1) * lda) * sizeof(T), lda, d, ldd, mb, kb)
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

# The micro-panels of a packed block of `mb` rows and `nb` columns with `kb`
# steps, onto the tile of B at `c`: tiles of NR columns, and for the columns
# of a partial micro-panel of the broadcast operand, tiles of one column; the
# rows of a partial micro-panel of the vector operand are stored by masks.
@inline function trsm_update_macro!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, kb::Int, α,
                                    a::Ptr{T}, b::Ptr{T}, c::ColumnPanel{T}, mb::Int,
                                    nb::Int) where {W,R,NR,KU,T}
    MR = R * W
    jr = 1
    while jr <= nb
        bp = b + (jr - 1) * kb * sizeof(T)
        nr = min(NR, nb - jr + 1)
        ir = 1
        while ir <= mb
            ap = packed_panel(a + (ir - 1) * kb * sizeof(T), MR)
            rows = min(MR, mb - ir + 1)
            if nr == NR
                trsm_tile_update!(RegisterTile{W,R,NR,KU}(), kb, α, ap,
                                  StridedPanel{T}(bp, NR, 1), panel_at(c, ir, jr), rows)
            else
                for j in 1:nr
                    trsm_tile_update!(RegisterTile{W,R,1,KU}(), kb, α, ap,
                                      StridedPanel{T}(bp + (j - 1) * sizeof(T), NR, 1),
                                      panel_at(c, ir, jr + j - 1), rows)
                end
            end
            ir += MR
        end
        jr += NR
    end
    return nothing
end
