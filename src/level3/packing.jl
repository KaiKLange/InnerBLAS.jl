# Packing of the operands of the packed drivers of `gemm!`, `syrk!`, `herk!`
# and `trsm!` into micro-panels in the workspace: the addresses of the packed
# blocks, the micro-panel of `op(A)` as a panel of the tiles, the packers of
# `op(A)` by columns of `MR` rows, of separate parts for a complex type, and
# of `op(B)` by rows of `NR` columns, with zeros in the missing rows and
# columns of a partial micro-panel, and the register transposes that the
# vector packers use.

"""
    AColumns(), ASplit(), BRows()

The micro-panel layouts of the packed operands: `op(A)` by columns of `MR`
rows of elements, `op(A)` by columns of `MR` rows of separate real and
imaginary parts, which a complex type takes (`a_layout`), and `op(B)` by rows
of `NR` columns. A micro-panel of `kb` steps holds `MR kb` or `NR kb`
elements (`panel_elements`), as `components(layout)` components of real elements, `MR`
apart for the separate parts; the micro-panels of a packed block of `mb` rows
or `nb` columns follow each other, the last one padded to a whole one
(`block_elements`), so the micro-panel that starts at row `ir` or column `jr`
begins `(ir - 1) kb` elements into the block (`micro_panel_pointer`), and
`micro_panel` is that micro-panel as the panel of the tiles.
"""
struct AColumns end
struct ASplit end
struct BRows end
const PanelLayout = Union{AColumns,ASplit,BRows}
a_layout(::Type{T}) where {T<:Real} = AColumns()
a_layout(::Type{T}) where {T<:Complex} = ASplit()
components(::Union{AColumns,BRows}) = 1
components(::ASplit) = 2
@inline panel_elements(::PanelLayout, R::Integer, kb::Integer) = R * kb
@inline block_elements(l::PanelLayout, count::Integer, R::Integer, kb::Integer) =
    panel_elements(l, cld(count, R) * R, kb)
@inline micro_panel_pointer(::PanelLayout, p::Ptr{T}, first::Int, kb::Int) where {T} =
    p + (first - 1) * kb * sizeof(T)
@inline micro_panel(l::AColumns, p::Ptr{T}, ir::Int, MR::Int, kb::Int) where {T} =
    ColumnPanel{T}(micro_panel_pointer(l, p, ir, kb), MR)
@inline micro_panel(l::ASplit, p::Ptr{Complex{F}}, ir::Int, MR::Int, kb::Int) where {F} =
    SplitPanel{F}(Ptr{F}(micro_panel_pointer(l, p, ir, kb)), MR)
@inline micro_panel(l::BRows, p::Ptr{T}, jr::Int, NR::Int, kb::Int) where {T} =
    RowPanel{T}(micro_panel_pointer(l, p, jr, kb), NR)

"""
    sat_mul(a, b) -> Int128
    sat_add(a, b) -> Int128

The product and the sum of nonnegative integers in `Int128`, or
`typemax(Int128)` when they overflow it: the size queries of the packed
operands compare such a result with `typemax(Int)`, so a size that
overflows any intermediate value raises their `ArgumentError`.
"""
@inline function sat_mul(a::Integer, b::Integer)
    r, overflow = mul_with_overflow_128(Int128(a), Int128(b))
    return overflow ? typemax(Int128) : r
end
@inline function sat_add(a::Integer, b::Integer)
    r, overflow = Base.Checked.add_with_overflow(Int128(a), Int128(b))
    return overflow ? typemax(Int128) : r
end

"""
    workspace_buffers(ws, bytes...) -> NTuple{N + 1,Ptr{UInt8}}

The addresses of `N + 1` buffers in the workspace `ws`, the first `N` of
`bytes` bytes, each at the next 64-byte boundary after the previous one; the
size of the last buffer sets no address. The caller has checked that `ws`
holds them (`check_workspace`).
"""
@inline function workspace_buffers(ws::Workspace, bytes::Vararg{Int,N}) where {N}
    return aligned_buffers(pointer(ws, firstindex(ws)), bytes)
end
@inline function aligned_buffers(p::Ptr{UInt8}, bytes::Tuple)
    q = p + aligned_offset(UInt(p), 64)
    isempty(bytes) && return (q,)
    return (q, aligned_buffers(q + bytes[1], Base.tail(bytes))...)
end

# The addresses of the packed blocks of op(A) and op(B) in the workspace
# (`gemm_workspace_size`).
@inline function packed_buffers(::Type{T}, alg::Packed, ws::Workspace, m::Int, n::Int,
                                k::Int) where {T}
    la, _ = packed_lengths(alg, m, n, k)
    a, b = workspace_buffers(ws, Int(la) * sizeof(T))
    return (Ptr{T}(a), Ptr{T}(b))
end

# The packed algorithm that a `BySize` runs for a product of the family of
# the rule `r` (`PackedBlocks`): `p` itself unless the rule applies, which it
# does when the least dimension that its orders bound, `lo`, and the largest,
# `hi`, lie in them. `n` is the number of columns of the output. The result
# has the type, the tile and the `kc` of `p` and no larger block, so that the
# driver compiled for `p` runs it with the bits of `p` in the workspace of
# `p`. A block of columns of the rule is a whole number of tiles, compared
# with `nc` in tiles, so that no value of the rule or of `n` overflows.
@inline function block_packed(p::Packed{W,R,NR,KU}, r::PackedBlocks, ::Type{T}, n::Int,
                              lo::Int, hi::Int) where {W,R,NR,KU,T}
    (isbitstype(T) && first(r.orders) <= lo && hi <= last(r.orders)) || return p
    mc, nc = p.mc, p.nc
    if r.a_bytes > 0
        MR = R * W
        mc = min(mc, MR * max(1, r.a_bytes ÷ sizeof(T) ÷ MR ÷ p.kc))
    end
    if r.columns > 0
        blocks = max(r.least, cld(n, r.columns))
        tiles = max(1, cld(cld(n, blocks), NR))
        tiles < cld(nc, NR) && (nc = NR * tiles)
    end
    return reblocked(p, mc, p.kc, nc)
end

# The addresses of the packed blocks of op(A) and op(B) of `gemm!`, with the
# block of op(B) first, and the elements of op(A) that the rest of the
# workspace holds: at least the block of `packed_lengths`, which the call
# checks (`gemm_minimum_workspace`), and up to that of `gemm_packed_lengths`.
@inline function gemm_packed_buffers(::Type{T}, alg::Packed, ws::Workspace, m::Int, n::Int,
                                     k::Int) where {T}
    _, lb = packed_lengths(alg, m, n, k)
    b, a = workspace_buffers(ws, Int(lb) * sizeof(T))
    last = pointer(ws, firstindex(ws)) + length(ws)
    return (Ptr{T}(a), Ptr{T}(b), Int(last - a) ÷ sizeof(T))
end

# Pack rows ic, ..., ic + mb - 1 and steps pc, ..., pc + kb - 1 of op(A) into
# micro-panels of MR rows stored by columns. A partial last micro-panel has the
# layout of a full one, with zeros in its missing rows. An `A` whose element
# type is not the type `T` of the micro-panels, the storage of a widened
# product, is converted one element at a time, exactly (`Widened`).
function pack_a!(::Val{MR}, fa::OpFlag, A::AbstractMatrix, a::Ptr{T}, ic::Int, pc::Int,
                 mb::Int, kb::Int) where {MR,T<:Real}
    full = eltype(A) === T && layout(A) isa UnitStride ? mb - mb % MR : 0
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
function pack_a!(::Val{MR}, fa::OpFlag, A::AbstractMatrix, a::Ptr{T}, ic::Int, pc::Int,
                 mb::Int, kb::Int) where {MR,T<:Complex}
    full = eltype(A) === T && layout(A) isa UnitStride ? mb - mb % MR : 0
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

"""
    PACK_A_COLUMN_BYTES

The least size in bytes of an untransposed `A` with unit stride whose whole
micro-panels are packed one column of `A` after the other, which reads `A`
in address order; a smaller `A` is packed one micro-panel after the other,
which writes the packed block in address order. The packed bytes are the
same under either order. On the Xeon the column order ran products with 16
to 64 columns of `C` 1.2 to 1.4 times faster for an `A` from 19 MB, and
0.91 to 0.94 times as fast for an `A` of 4 to 9 MB.
"""
const PACK_A_COLUMN_BYTES = 16 * 1024 * 1024
@inline pack_a_by_columns(A::AbstractMatrix) =
    length(A) * sizeof(eltype(A)) >= PACK_A_COLUMN_BYTES

# The `full` rows of whole split micro-panels, from a complex `A` with
# columns with unit stride: a column of a micro-panel is a part of a column of `A`
# (NoTrans), whose parts are separated by shuffles, read one micro-panel or,
# for a large `A` (`PACK_A_COLUMN_BYTES`), one column of `A` after the other,
# or of a row of `A`, read in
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
    if fa isa NoTrans && pack_a_by_columns(A)
        for p in 0:(kb - 1)
            src = q + ((ic - 1) + (pc - 1 + p) * s) * sizeof(T)
            dst = a + 2p * MR * sizeof(F)
            ir = 0
            while ir < full
                re, im = deinterleave(vload(Vec{2MR,F}, src + ir * sizeof(T)))
                vstore(re, dst + ir * kb * sizeof(T))
                vstore(im, dst + ir * kb * sizeof(T) + MR * sizeof(F))
                ir += MR
            end
        end
        return nothing
    end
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
@inline function pack_a_scalar!(::Val{MR}, fa::OpFlag, A::AbstractMatrix, base::Ptr{T},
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

# The `full` rows of whole micro-panels, from an `A` with columns with unit stride:
# a column of a micro-panel is a part of a column of `A` (NoTrans), read one
# micro-panel or, for a large `A` (`PACK_A_COLUMN_BYTES`), one column of `A`
# after the other, or of a row of `A`, which is read in blocks of `PW` steps
# down `PW` columns of `A` and
# transposed in registers.
function pack_a_vectors!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{T}, a::Ptr{T}, ic::Int,
                         pc::Int, full::Int, kb::Int) where {MR,T}
    PW = pack_lanes(T)
    s = stride(A, 2)
    q = first_address(A)
    kv = kb - kb % PW
    if fa isa NoTrans && pack_a_by_columns(A)
        for p in 0:(kb - 1)
            src = q + ((ic - 1) + (pc - 1 + p) * s) * sizeof(T)
            dst = a + p * MR * sizeof(T)
            ir = 0
            while ir < full
                vstore(vload(Vec{MR,T}, src + ir * sizeof(T)), dst + ir * kb * sizeof(T))
                ir += MR
            end
        end
        return nothing
    end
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
# the layout of a full one, with zeros in its missing columns. A `B` of
# another element type is converted one element at a time, as in `pack_a!`.
function pack_b!(::Val{NR}, fb::OpFlag, B::AbstractMatrix, b::Ptr{T}, pc::Int, jc::Int,
                 kb::Int, nb::Int) where {NR,T}
    full = eltype(B) === T && layout(B) isa UnitStride ? nb - nb % NR : 0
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
@inline function pack_b_scalar!(::Val{NR}, fb::OpFlag, B::AbstractMatrix, base::Ptr{T},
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
            T <: Real || pack_b_scalar!(Val(NR), fb, B, base, pc, jc + jr, NR, kv, kb - 1)
            jr += NR
        end
        T <: Real && kv < kb &&
            pack_b_tails!(Val(NR), q + ((pc - 1) + (jc - 1) * s) * sizeof(T), s, b, kv, kb,
                          full)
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

# Pack the remaining inner steps of real B one element at a time.
# Unordered scalar loads prevent LLVM from replacing the independent column
# loads with a hardware gather. Keep this remainder loop out of line so it
# does not increase register pressure in the transpose loop. Complex B uses
# `pack_b_scalar!`.
@noinline function pack_b_tails!(::Val{NR}, src::Ptr{T}, s::Int, b::Ptr{T}, kv::Int, kb::Int,
                                 full::Int) where {NR,T<:Real}
    for jr in 0:NR:(full - 1)
        base = b + jr * kb * sizeof(T)
        for j in 0:(NR - 1), p in kv:(kb - 1)
            v = unsafe_load(src + (p + (jr + j) * s) * sizeof(T), :unordered)
            unsafe_store!(base, v, p * NR + j + 1)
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
