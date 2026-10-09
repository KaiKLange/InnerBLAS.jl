# The blocked driver of `gemm!` with packing (implementation plan, sections
# 3.8 and 3.9): the five loops of Goto and van de Geijn over blocks of `C` and
# of the inner dimension, with the operands copied into micro-panels in the
# order in which the register tiles read them.
#
# Evaluation: for each block of `kc` steps, each element of `C` receives the
# tile's inner product over the steps of the block, from zero in the order of
# `p`, and the store of `gemv!`, `fma(α, s, β*C)`, with `β` for the first
# block and `β = 1` for the later ones, for which `1*C` is exact. These are the
# operations of the reference kernel applied to the blocks one after the
# other, so the results are its bits for every tile, `mc` and `nc`, and depend
# on `kc`. With `kc >= k` they are the bits of the reference kernel.
#
# Loops: blocks of `nc` columns of `C`; in each, blocks of `kc` steps, with
# the block of `op(B)` packed into micro-panels of `NR` columns, `kc × NR`
# stored by rows (a `RowPanel` with `rs = NR`); in each, blocks of `mc` rows,
# with the block of `op(A)` packed into micro-panels of `MR = R W` rows,
# `MR × kc` stored by columns (a `ColumnPanel` with `cs = MR`); in each, the
# micro-panels of `B`, and in each the micro-panels of `A`, the pair handed to
# the traversal of the unpacked driver (`gemm_unpacked!`), which covers a
# partial micro-panel with the tiles of its edges. The tiles of the edges read
# only the rows and columns that exist; the rows and columns after them in a
# partial micro-panel hold zeros (`pad_a!`, `pad_b!`), for the tiles of
# `syrk!` across the diagonal, which read whole micro-panels: whatever bytes a
# workspace held there, subnormal ones made those tiles 10 times as slow.
#
# Packing copies values only, so its order changes the speed and not the bits.
# For an operand with unit-stride columns, the whole micro-panels are copied by
# vectors: where the panel and the stored matrix have the same order, a part
# of a column is one vector; where they differ, blocks of `pack_lanes` steps
# are loaded down that many columns of the stored matrix and transposed in
# registers, because reading across its columns, one element per column,
# misses the cache at every column. The micro-panels of a transposed `B` are
# copied `PACK_GROUP` at a time from each column of `B`, so that each column
# is read in a piece of several cache lines. Other layouts, the last partial
# micro-panel and the steps after the last block are read by indexing, one
# element at a time. On a Xeon W-2145, packing took 4.1% of the time of a
# 1024 × 1024 product as stored and 5.3% with both operands transposed, against
# 5.7% and 10% one element at a time.
#
# Complex types: packing conjugates the operands of the flag `'C'`, so every
# pair of flags takes the one form of the tile's products, and packs `op(A)`
# into micro-panels of separate parts (`SplitPanel`): each step holds the real
# parts of the `MR` rows and then their imaginary parts, which the tile loads
# as vectors without shuffles. The tile of 2 vectors of 64-byte parts by 6
# columns reached 0.81 to 0.87 of the FMA peak on such panels on a Xeon
# W-2145, and 0.72 to 0.78 on interleaved ones. `op(B)` keeps its elements
# interleaved, since the tile broadcasts each part. Unit-stride operands are
# packed by vectors as for a real type: the parts of a column of `A` are
# separated by shuffles, and the blocks of `pack_lanes` steps are transposed
# by parts, the real and the imaginary parts separately. Packing took 2.4% to
# 3.5% of the time of a 1024 × 1024 product as stored and with both operands
# conjugated and transposed.
#
# A `C` without unit-stride columns runs the loops of the reference kernel on
# the same blocks of `kc` steps, with the same bits.

@noinline function gemm_kernel!(alg::Packed{W,R,NR,KU}, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::DriverScalar, A::AbstractMatrix{T}, B::AbstractMatrix,
                                β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Workspace) where {W,R,NR,KU,T}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    if T <: BlasFloat && layout(C) isa UnitStride
        GC.@preserve A B C ws begin
            a, b = packed_buffers(T, alg, ws, m, n, k)
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            gemm_packed!(alg, fa, fb, tile_scalar(T, α), A, B, tile_scalar(T, β), c, a, b,
                         m, n, k)
        end
    else
        reference_blocks!(alg.kc, lay, fa, fb, α, A, B, β, C, m, n, k)
    end
    return nothing
end

# The addresses of the packed blocks of op(A) and op(B) in the workspace, each
# at a 64-byte boundary (`gemm_workspace_size`).
@inline function packed_buffers(::Type{T}, alg::Packed, ws::Workspace, m::Int, n::Int,
                                k::Int) where {T}
    la, _ = packed_lengths(alg, m, n, k)
    p = pointer(ws, 1)
    a = p + aligned_offset(UInt(p), 64)
    q = a + Int(la) * sizeof(T)
    b = q + aligned_offset(UInt(q), 64)
    return (Ptr{T}(a), Ptr{T}(b))
end

function gemm_packed!(alg::Packed{W,R,NR,KU}, fa::OpFlag, fb::OpFlag, α,
                      A::AbstractMatrix{T}, B::AbstractMatrix{T}, β, c::ColumnPanel{T},
                      a::Ptr{T}, b::Ptr{T}, m::Int, n::Int, k::Int) where {W,R,NR,KU,T}
    MR = R * W
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        pc = 1
        while pc <= k
            kb = min(alg.kc, k - pc + 1)
            # β applies to the first block only; a real 1*C is exact.
            βp = pc == 1 ? β : tile_scalar(T, one(real(T)))
            pack_b!(Val(NR), fb, B, b, pc, jc, kb, nb)
            ic = 1
            while ic <= m
                mb = min(alg.mc, m - ic + 1)
                pack_a!(Val(MR), fa, A, a, ic, pc, mb, kb)
                gemm_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, α, a, b, βp, c, ic, jc,
                            mb, nb)
                ic += mb
            end
            pc += kb
        end
        jc += nb
    end
    return nothing
end

# The micro-panels of a packed block of `mb` rows of op(A) and `nb` columns of
# op(B) with `kb` steps, onto the tile of C at (ic, jc). The micro-panel of A
# with rows `ir, ...` starts `(ir - 1) kb` elements into the block, the
# micro-panel of B with columns `jr, ...` `(jr - 1) kb` elements.
@inline function gemm_macro!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, kb::Int, α,
                             a::Ptr{T}, b::Ptr{T}, β, c::ColumnPanel{T}, ic::Int, jc::Int,
                             mb::Int, nb::Int) where {W,R,NR,KU,T}
    MR = R * W
    jr = 1
    while jr <= nb
        bp = RowPanel{T}(b + (jr - 1) * kb * sizeof(T), NR)
        ir = 1
        while ir <= mb
            ap = packed_panel(a + (ir - 1) * kb * sizeof(T), MR)
            gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU),
                           TileProduct{false,false,false}(), kb, α, ap, bp, β,
                           panel_at(c, ic + ir - 1, jc + jr - 1), min(MR, mb - ir + 1),
                           min(NR, nb - jr + 1), true)
            ir += MR
        end
        jr += NR
    end
    return nothing
end

# The micro-panel of op(A) at `p`: stored by columns, and for a complex type
# by columns of separate parts.
@inline packed_panel(p::Ptr{T}, MR::Int) where {T<:Real} = ColumnPanel{T}(p, MR)
@inline packed_panel(p::Ptr{Complex{F}}, MR::Int) where {F} = SplitPanel{F}(Ptr{F}(p), MR)

# Pack rows ic, ..., ic + mb - 1 and steps pc, ..., pc + kb - 1 of op(A) into
# micro-panels of MR rows stored by columns. A partial last micro-panel has the
# layout of a full one, with zeros in its missing rows.
function pack_a!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{T}, a::Ptr{T}, ic::Int, pc::Int,
                 mb::Int, kb::Int) where {MR,T<:Real}
    full = layout(A) isa UnitStride ? mb - mb % MR : 0
    full > 0 && pack_a_vectors!(Val(MR), fa, A, a, ic, pc, full, kb)
    ir = full
    while ir < mb
        mr = min(MR, mb - ir)
        pack_a_scalar!(Val(MR), fa, A, a + ir * kb * sizeof(T), ic + ir, pc, mr, 0, kb - 1)
        pad_a!(Val(MR), a + ir * kb * sizeof(T), MR, mr, kb)
        ir += MR
    end
    return nothing
end

# A complex op(A), into micro-panels of separate parts (`SplitPanel`),
# conjugated for `ConjTrans`. A partial last micro-panel keeps the layout of a
# full one, with the imaginary parts of a step `MR` elements after its real
# parts, and zeros in its missing rows.
function pack_a!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{T}, a::Ptr{T}, ic::Int, pc::Int,
                 mb::Int, kb::Int) where {MR,T<:Complex}
    full = layout(A) isa UnitStride ? mb - mb % MR : 0
    full > 0 && pack_a_split_vectors!(Val(MR), fa, A, Ptr{real(T)}(a), ic, pc, full, kb)
    ir = full
    while ir < mb
        mr = min(MR, mb - ir)
        base = Ptr{real(T)}(a + ir * kb * sizeof(T))
        pack_a_split!(Val(MR), fa, A, base, ic + ir, pc, mr, 0, kb - 1)
        pad_a!(Val(MR), base, 2MR, mr, kb)
        pad_a!(Val(MR), base + MR * sizeof(real(T)), 2MR, mr, kb)
        ir += MR
    end
    return nothing
end

# Zeros in the rows mr, ..., MR - 1 (from 0) of a partial micro-panel of kb
# steps whose steps are `step` elements apart: `MR` for a real micro-panel, and
# `2 MR` for a split one, called for its real parts and for its imaginary
# parts, `MR` elements after them.
@inline function pad_a!(::Val{MR}, base::Ptr{F}, step::Int, mr::Int, kb::Int) where {MR,F}
    for p in 0:(kb - 1), i in mr:(MR - 1)
        unsafe_store!(base, zero(F), p * step + i + 1)
    end
    return nothing
end

# Steps p0, ..., p1 of the rows row, ..., row + mr - 1 of a complex op(A) into
# the split micro-panel at `base`, one element at a time. The steps of a
# transposed A are read down its columns, along the inner loop.
@inline function pack_a_split!(::Val{MR}, fa::OpFlag, A::AbstractMatrix, base::Ptr{F},
                               row::Int, pc::Int, mr::Int, p0::Int,
                               p1::Int) where {MR,F}
    if fa isa NoTrans
        @inbounds for p in p0:p1, i in 0:(mr - 1)
            store_parts!(base, A[row + i, pc + p], 2MR * p + i + 1, MR)
        end
    else
        @inbounds for i in 0:(mr - 1), p in p0:p1
            store_parts!(base, op_conj(fa, A[pc + p, row + i]), 2MR * p + i + 1, MR)
        end
    end
    return nothing
end
@inline function store_parts!(base::Ptr{F}, v::Complex, i::Int, MR::Int) where {F}
    unsafe_store!(base, real(v), i)
    unsafe_store!(base, imag(v), i + MR)
    return nothing
end

# The `full` rows of whole split micro-panels, from a complex `A` with
# unit-stride columns: a column of a micro-panel is a part of a column of `A`
# (NoTrans), whose parts are separated by shuffles, or of a row of `A`, read in
# blocks of `PW` steps down `PW` columns of `A`, whose real and imaginary parts
# are transposed in registers (`transpose_parts!`).
function pack_a_split_vectors!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{Complex{F}},
                               a::Ptr{F}, ic::Int, pc::Int, full::Int,
                               kb::Int) where {MR,F}
    T = Complex{F}
    PW = pack_lanes(F)
    s = stride(A, 2)
    q = Ptr{F}(first_address(A))
    kv = kb - kb % PW
    ir = 0
    while ir < full
        base = a + ir * kb * sizeof(T)
        if fa isa NoTrans
            src = q + ((ic + ir - 1) + (pc - 1) * s) * sizeof(T)
            for p in 0:(kb - 1)
                re, im = deinterleave(vload(Vec{2MR,F}, src + p * s * sizeof(T)))
                vstore(re, base + 2p * MR * sizeof(F))
                vstore(im, base + (2p + 1) * MR * sizeof(F))
            end
        else
            src = q + ((pc - 1) + (ic + ir - 1) * s) * sizeof(T)
            for p in 0:PW:(kv - 1)
                transpose_parts!(Val(PW), Val(MR), Val(fa isa ConjTrans),
                                 src + p * sizeof(T), s, base + 2p * MR * sizeof(F), 2MR,
                                 MR)
            end
            pack_a_split!(Val(MR), fa, A, base, ic + ir, pc, MR, kv, kb - 1)
        end
        ir += MR
    end
    return nothing
end

# Steps p0, ..., p1 of the rows row, ..., row + mr - 1 of op(A) into the
# micro-panel at `base`, one element at a time.
@inline function pack_a_scalar!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{T}, base::Ptr{T},
                                row::Int, pc::Int, mr::Int, p0::Int, p1::Int) where {MR,T}
    if fa isa NoTrans
        @inbounds for p in p0:p1, i in 0:(mr - 1)
            unsafe_store!(base, A[row + i, pc + p], p * MR + i + 1)
        end
    else
        @inbounds for p in p0:p1, i in 0:(mr - 1)
            unsafe_store!(base, A[pc + p, row + i], p * MR + i + 1)
        end
    end
    return nothing
end

# The `full` rows of whole micro-panels, from an `A` with unit-stride columns:
# a column of a micro-panel is a part of a column of `A` (NoTrans) or of a row
# of `A`, which is read in blocks of `PW` steps down `PW` columns of `A` and
# transposed in registers.
function pack_a_vectors!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{T}, a::Ptr{T}, ic::Int,
                         pc::Int, full::Int, kb::Int) where {MR,T}
    PW = pack_lanes(T)
    s = stride(A, 2)
    q = first_address(A)
    kv = kb - kb % PW
    ir = 0
    while ir < full
        base = a + ir * kb * sizeof(T)
        if fa isa NoTrans
            src = q + ((ic + ir - 1) + (pc - 1) * s) * sizeof(T)
            for p in 0:(kb - 1)
                vstore(vload(Vec{MR,T}, src + p * s * sizeof(T)), base + p * MR * sizeof(T))
            end
        else
            src = q + ((pc - 1) + (ic + ir - 1) * s) * sizeof(T)
            for p in 0:PW:(kv - 1)
                transpose_columns!(Val(PW), Val(MR), src + p * sizeof(T), s,
                                   base + p * MR * sizeof(T), MR)
            end
            pack_a_scalar!(Val(MR), fa, A, base, ic + ir, pc, MR, kv, kb - 1)
        end
        ir += MR
    end
    return nothing
end

# Pack steps pc, ..., pc + kb - 1 and columns jc, ..., jc + nb - 1 of op(B)
# into micro-panels of NR columns stored by rows. A partial last micro-panel has
# the layout of a full one, with zeros in its missing columns.
function pack_b!(::Val{NR}, fb::OpFlag, B::AbstractMatrix{T}, b::Ptr{T}, pc::Int, jc::Int,
                 kb::Int, nb::Int) where {NR,T}
    full = layout(B) isa UnitStride ? nb - nb % NR : 0
    full > 0 && pack_b_vectors!(Val(NR), fb, B, b, pc, jc, kb, full)
    jr = full
    while jr < nb
        nr = min(NR, nb - jr)
        pack_b_scalar!(Val(NR), fb, B, b + jr * kb * sizeof(T), pc, jc + jr, nr, 0, kb - 1)
        pad_b!(Val(NR), b + jr * kb * sizeof(T), nr, kb)
        jr += NR
    end
    return nothing
end

# Zeros in the columns nr, ..., NR - 1 (from 0) of a partial micro-panel of kb
# steps stored by rows.
@inline function pad_b!(::Val{NR}, base::Ptr{T}, nr::Int, kb::Int) where {NR,T}
    for p in 0:(kb - 1), j in nr:(NR - 1)
        unsafe_store!(base, zero(T), p * NR + j + 1)
    end
    return nothing
end

# Steps p0, ..., p1 of the columns col, ..., col + nr - 1 of op(B) into the
# micro-panel at `base`, one element at a time, conjugated for `ConjTrans`.
@inline function pack_b_scalar!(::Val{NR}, fb::OpFlag, B::AbstractMatrix{T}, base::Ptr{T},
                                pc::Int, col::Int, nr::Int, p0::Int, p1::Int) where {NR,T}
    if fb isa NoTrans
        @inbounds for j in 0:(nr - 1), p in p0:p1
            unsafe_store!(base, B[pc + p, col + j], p * NR + j + 1)
        end
    else
        @inbounds for p in p0:p1, j in 0:(nr - 1)
            unsafe_store!(base, op_conj(fb, B[col + j, pc + p]), p * NR + j + 1)
        end
    end
    return nothing
end

# The `full` columns of whole micro-panels, from a `B` with unit-stride
# columns: a row of a micro-panel is a part of a column of `B` (Trans), copied
# for `PACK_GROUP` micro-panels from each column of `B` in turn, or of a row of
# `B`, which is read in blocks of `PW` steps down the columns of `B` and
# transposed in registers.
function pack_b_vectors!(::Val{NR}, fb::OpFlag, B::AbstractMatrix{T}, b::Ptr{T}, pc::Int,
                         jc::Int, kb::Int, full::Int) where {NR,T}
    PW = pack_lanes(real(T))
    s = stride(B, 2)
    q = first_address(B)
    if fb isa NoTrans
        kv = kb - kb % PW
        jr = 0
        while jr < full
            base = b + jr * kb * sizeof(T)
            src = q + ((pc - 1) + (jc + jr - 1) * s) * sizeof(T)
            for p in 0:PW:(kv - 1)
                transpose_columns!(Val(PW), Val(NR), src + p * sizeof(T), s,
                                   base + p * NR * sizeof(T), NR)
            end
            pack_b_scalar!(Val(NR), fb, B, base, pc, jc + jr, NR, kv, kb - 1)
            jr += NR
        end
    else
        jr = 0
        while jr < full
            g = min(PACK_GROUP, (full - jr) ÷ NR)
            src = q + ((jc + jr - 1) + (pc - 1) * s) * sizeof(T)
            base = b + jr * kb * sizeof(T)
            for p in 0:(kb - 1), h in 0:(g - 1)
                copy_row!(Val(NR), fb, src + (p * s + h * NR) * sizeof(T),
                          base + (h * kb + p) * NR * sizeof(T))
            end
            jr += g * NR
        end
    end
    return nothing
end

# NR elements from `src` to `dst` as one vector: for a complex type the
# vector of their parts, with the imaginary parts negated for `ConjTrans`.
@inline copy_row!(::Val{NR}, ::OpFlag, src::Ptr{T}, dst::Ptr{T}) where {NR,T<:Real} =
    vstore(vload(Vec{NR,T}, src), dst)
@inline function copy_row!(::Val{NR}, fb::OpFlag, src::Ptr{Complex{F}},
                           dst::Ptr{Complex{F}}) where {NR,F}
    v = vload(Vec{2NR,F}, Ptr{F}(src))
    vstore(fb isa ConjTrans ? conj_parts(v) : v, Ptr{F}(dst))
    return nothing
end

# The interleaved parts `v` of complex numbers with their imaginary parts
# negated: the conjugates, as `conj` gives them.
@generated function conj_parts(v::Vec{N,F}) where {N,F}
    order = Tuple(isodd(l) ? l - 1 : N + l - 1 for l in 1:N)
    return :($(Expr(:meta, :inline)); shufflevector(v, -v, Val($order)))
end

# The micro-panels of op(B) copied from each column of a transposed B in turn.
const PACK_GROUP = 4

# The lanes of the blocks that packing transposes: 64 bytes. The lanes change
# the speed of packing only.
pack_lanes(::Type{T}) where {T} = DEFAULT_VECTOR_BYTES ÷ sizeof(T)

# Transpose the PW × N block whose column j is at `src + j s` into PW rows of
# N elements, row q at `dst + q d` (strides in elements), in blocks of PW
# columns: the rows of the last block, of N % PW columns, are stored under a
# mask, so nothing after the N elements of a row is written.
@inline function transpose_columns!(::Val{PW}, ::Val{N}, src::Ptr{T}, s::Int, dst::Ptr{T},
                                    d::Int) where {PW,N,T}
    c = 0
    while c + PW <= N
        transpose_block!(Val(PW), Val(PW), src + c * s * sizeof(T), s, dst + c * sizeof(T),
                         d)
        c += PW
    end
    N % PW == 0 || transpose_block!(Val(PW), Val(N % PW), src + c * s * sizeof(T), s,
                                    dst + c * sizeof(T), d)
    return nothing
end

@inline function transpose_block!(::Val{PW}, ::Val{NC}, src::Ptr{T}, s::Int, dst::Ptr{T},
                                  d::Int) where {PW,NC,T<:Real}
    V = Vec{PW,T}
    cols = ntuple(j -> j <= NC ? vload(V, src + (j - 1) * s * sizeof(T)) : zero(V), Val(PW))
    rows = transpose_square(Val(PW), cols)
    mask = Vec{PW,Bool}(ntuple(l -> l <= NC, Val(PW)))
    ntuple(Val(PW)) do r
        NC == PW ? vstore(rows[r], dst + (r - 1) * d * sizeof(T)) :
        vstore(rows[r], dst + (r - 1) * d * sizeof(T), mask)
        return nothing
    end
    return nothing
end

# A complex block: the real and the imaginary parts of each column of PW
# elements, transposed separately, and the rows stored with their parts
# interleaved again, under a mask of 2 NC lanes for NC < PW columns.
@inline function transpose_block!(::Val{PW}, ::Val{NC}, src::Ptr{Complex{F}}, s::Int,
                                  dst::Ptr{Complex{F}}, d::Int) where {PW,NC,F}
    res, ims = transposed_parts(Val(PW), Val(NC), Val(false), Ptr{F}(src), s)
    mask = Vec{2PW,Bool}(ntuple(l -> l <= 2NC, Val(2PW)))
    ntuple(Val(PW)) do r
        v = interleave(res[r], ims[r])
        q = Ptr{F}(dst + (r - 1) * d * sizeof(Complex{F}))
        NC == PW ? vstore(v, q) : vstore(v, q, mask)
        return nothing
    end
    return nothing
end

# The PW × N block of complex elements whose column j is at `src + j s`
# (strides in elements) into the split rows of a micro-panel: the real parts
# of row q at `dst + q d` and the imaginary parts `off` after them (strides in
# parts), conjugated with `Val(true)`, in blocks of PW columns, the last one
# stored under a mask.
@inline function transpose_parts!(::Val{PW}, ::Val{N}, ::Val{C}, src::Ptr{F}, s::Int,
                                  dst::Ptr{F}, d::Int, off::Int) where {PW,N,C,F}
    c = 0
    while c + PW <= N
        transpose_parts_block!(Val(PW), Val(PW), Val(C), src + 2c * s * sizeof(F), s,
                               dst + c * sizeof(F), d, off)
        c += PW
    end
    N % PW == 0 ||
        transpose_parts_block!(Val(PW), Val(N % PW), Val(C), src + 2c * s * sizeof(F), s,
                               dst + c * sizeof(F), d, off)
    return nothing
end

@inline function transpose_parts_block!(::Val{PW}, ::Val{NC}, ::Val{C}, src::Ptr{F}, s::Int,
                                        dst::Ptr{F}, d::Int, off::Int) where {PW,NC,C,F}
    res, ims = transposed_parts(Val(PW), Val(NC), Val(C), src, s)
    mask = Vec{PW,Bool}(ntuple(l -> l <= NC, Val(PW)))
    ntuple(Val(PW)) do r
        q = dst + (r - 1) * d * sizeof(F)
        if NC == PW
            vstore(res[r], q)
            vstore(ims[r], q + off * sizeof(F))
        else
            vstore(res[r], q, mask)
            vstore(ims[r], q + off * sizeof(F), mask)
        end
        return nothing
    end
    return nothing
end

# The rows of the real and of the imaginary parts of the PW × PW block of
# complex elements whose column j, for j <= NC, is at `src + j s` (in
# elements), and zero otherwise; the imaginary parts negated with `Val(true)`.
@inline function transposed_parts(::Val{PW}, ::Val{NC}, ::Val{C}, src::Ptr{F},
                                  s::Int) where {PW,NC,C,F}
    V = Vec{PW,F}
    cols = ntuple(Val(PW)) do j
        j <= NC || return (zero(V), zero(V))
        re, im = deinterleave(vload(Vec{2PW,F}, src + 2(j - 1) * s * sizeof(F)))
        return C ? (re, -im) : (re, im)
    end
    return (transpose_square(Val(PW), map(first, cols)),
            transpose_square(Val(PW), map(last, cols)))
end

# The transpose of the PW × PW matrix whose columns are `v`: log2(PW) stages,
# each of which exchanges the off-diagonal h × h blocks of the 2h × 2h blocks
# on the diagonal, for h = PW/2, ..., 1. With `Val(E)`, an element is E
# adjacent lanes, such as the interleaved parts of a complex number.
@inline transpose_square(::Val{PW}, v::Tuple) where {PW} = transpose_square(Val(PW), Val(1), v)
@generated function transpose_square(::Val{PW}, ::Val{E}, v::Tuple) where {PW,E}
    names = [:(v[$j]) for j in 1:PW]
    body = Expr[]
    h = PW ÷ 2
    stage = 0
    lane(l, e, second) = l * E + e + (second ? PW * E : 0)
    while h >= 1
        stage += 1
        next = Vector{Symbol}(undef, PW)
        for j in 0:(PW - 1)
            j & h == 0 || continue
            lo = Tuple(l & h == 0 ? lane(l, e, false) : lane(l - h, e, true)
                       for l in 0:(PW - 1) for e in 0:(E - 1))
            hi = Tuple(l & h == 0 ? lane(l + h, e, false) : lane(l, e, true)
                       for l in 0:(PW - 1) for e in 0:(E - 1))
            next[j + 1] = Symbol(:t, stage, :_, j)
            next[j + h + 1] = Symbol(:t, stage, :_, j + h)
            a, b = names[j + 1], names[j + h + 1]
            push!(body, :($(next[j + 1]) = shufflevector($a, $b, Val($lo))))
            push!(body, :($(next[j + h + 1]) = shufflevector($a, $b, Val($hi))))
        end
        names = next
        h ÷= 2
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(names...),)
    end
end

# The loops of the reference kernel on blocks of kc steps: the first block
# with β, the later ones with a real 1, whose product with C is exact.
function gemm_blocks_reference!(kc::Int, lay::Layout, fa::OpFlag, fb::OpFlag, α::Number,
                                A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                C::AbstractMatrix, m::Int, n::Int, k::Int)
    kb = min(kc, k)
    gemm_kernel!(Reference(), lay, fa, fb, α, k_block(fa, A, 1, kb, true),
                 k_block(fb, B, 1, kb, false), β, C, m, n, kb)
    pc = 1 + kb
    while pc <= k
        kb = min(kc, k - pc + 1)
        gemm_kernel!(Reference(), lay, fa, fb, α, k_block(fa, A, pc, kb, true),
                     k_block(fb, B, pc, kb, false), one(real(β)), C, m, n, kb)
        pc += kb
    end
    return nothing
end

# The steps pc, ..., pc + kb - 1 of the inner dimension of the stored matrix:
# columns of op(A) and rows of op(B).
@inline function k_block(flag::OpFlag, M::AbstractMatrix, pc::Int, kb::Int, isA::Bool)
    along_columns = (flag isa NoTrans) == isA
    return along_columns ? view(M, :, pc:(pc + kb - 1)) : view(M, pc:(pc + kb - 1), :)
end

# The depth of the blocks: the inner product of the first block and one
# store per block, `min(kc, k) + ceil(k / kc)` for a real type and twice that
# for a complex one (theory, chapter on matrix multiplication). Underflow:
# the products of all k steps are multiplied by α, and each block adds the
# roundings of its store, 1 for a real type and 2 per component for a complex
# one, beside the product with β of the first block.
function rounding_depth(f::typeof(gemm!), alg::Packed, ::Type{T}, m::Integer, n::Integer,
                        k::Integer) where {T<:Number}
    check_dims(m, n, k)
    (m == 0 || n == 0 || k == 0) && return rounding_depth(f, Reference(), T, m, n, k)
    d = min(alg.kc, Int(k)) + cld(Int(k), alg.kc)
    return T <: Complex ? 2d : d
end

function underflow_weight(f::typeof(gemm!), alg::Packed, ::Type{T}, α::Number, m::Integer,
                          n::Integer, k::Integer) where {T<:Number}
    check_dims(m, n, k)
    αT = convert_scalar(:gemm!, :α, T, α)
    blocks = k == 0 ? 1 : cld(Int(k), alg.kc)
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        stores = add_up(up(2 * blocks), 2.0)
        return mul_up(SQRT2_UP, add_up(mul_up(up(2k), a), stores))
    end
    return add_up(mul_up(up(abs(αT)), up(k)), up(blocks + 1))
end
