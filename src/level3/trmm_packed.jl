# The packed driver of `trmm!` (doc/design.md, section 12): blocks of `kc`
# steps of the triangle in the order of the terms of each element, the parts
# off the diagonal by the update tiles of `trsm!` on packed operands, and the
# diagonal blocks by the same driver with blocks of `TRMM_DIAGONAL_ORDER`
# steps, whose diagonal blocks the register tiles of `trmm!` multiply.
#
# Evaluation: each element of the product is a sum from zero, the diagonal
# term first and then the terms from the diagonal outward, the element of
# `op(A)` the first factor: the order of the reference kernel. The blocks of
# steps follow that order. Block `K` first adds its terms to the elements of
# the rows (side 'L') or columns (side 'R') before it in that order, which
# hold the sums of their own diagonal block and of the blocks between, and
# then multiplies its own diagonal block in place. Every element thus
# receives the operations of the reference kernel in its order: the bits are
# those of `Reference` for every block size and tile. The inputs of block `K`
# are read before block `K` is written, so the product runs in place. `α`
# scales each element after its last term.
#
# The update tiles of `trsm!` subtract their products with the vector operand
# negated; the packed broadcast operand is negated as well, so that each step
# adds the product of the reference with its factors in their order: a
# negation is exact, and two negations give the product itself, with the sign
# of a zero. Side 'L' takes the columns of `op(A)` of the block as the vector
# operand and the rows of `B` of the block as the broadcast operand; side 'R'
# the columns of `B` of the block as the vector operand and the rows of
# `op(A)` of the block as the broadcast operand, the first factor of the
# reference, which the form of the complex tile states. Side 'L' multiplies a
# diagonal block of `op(A)` transposed on a copy of its triangle in the
# workspace, which the tiles read by columns; side 'R' multiplies the
# diagonal blocks by the column form of the vectorized algorithm, whose bits
# are those of the reference.

"""
    TRMM_DIAGONAL_ORDER

The order of the diagonal blocks of the packed `trmm!` that the register
tiles multiply, 64; the driver takes the blocks of `kc` steps in blocks of
this order. It changes the speed and not the bits.
"""
const TRMM_DIAGONAL_ORDER = 64

# The elements of the copy of a diagonal block of op(A) for side 'L', with
# the padded leading dimension of the copies of `trsm!`.
const TRMM_DIAGONAL_LD = cld(TRMM_DIAGONAL_ORDER, 8) * 8 + 8
trmm_diagonal_length(left::Bool) = left ? TRMM_DIAGONAL_LD * TRMM_DIAGONAL_ORDER : 0

"""
    TransposedA(a, fa)

`op(A)` transposed, read from `A` in place at the address `a` of its
columns with unit stride: element `(i, p)` of `op(A)` is `A[p, i]`, conjugated
for `fa = ConjTrans()`.
"""
struct TransposedA{T,F<:OpFlag}
    a::ColumnAddress{T}
    fa::F
end
# The operand of the tiles of the left side: A for op(A) = A, or op(A)
# transposed.
const TrmmOperand{T} = Union{ColumnAddress{T},TransposedA{T}}
# The address of the diagonal block from row and column ps.
@inline diagonal_block(a::ColumnAddress{T}, ps::Int) where {T} =
    ColumnAddress{T}(pointer(a, ps, ps), 1, a.cs)
@inline diagonal_block(a::TransposedA{T}, ps::Int) where {T} =
    TransposedA(ColumnAddress{T}(pointer(a.a, ps, ps), 1, a.a.cs), a.fa)

# The bytes of the workspace of the packed driver: the packed blocks of
# op(A) and B and, for side 'L', the copy of a diagonal block, each at a
# 64-byte boundary; `typemax(Int128)` when the count overflows (`sat_mul`).
function trmm_packed_bytes(::Type{T}, alg::Packed, left::Bool, m::Integer,
                           n::Integer) where {T}
    la, lb = packed_lengths(alg, m, n, left ? m : n)
    elements = sat_add(sat_add(la, lb), trmm_diagonal_length(left))
    return sat_add(sat_mul(elements, sizeof(T)), 3 * 63)
end

@noinline function trmm_packed!(alg::Packed{W,R,NR,KU}, inner::Vectorized, left::Bool,
                                upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                                A::AbstractMatrix{T}, B::AbstractMatrix{T}, m::Int, n::Int,
                                ws::Workspace) where {W,R,NR,KU,T}
    la, lb = packed_lengths(alg, m, n, left ? m : n)
    GC.@preserve A B ws begin
        a, b, d = map(Ptr{T}, workspace_buffers(ws, Int(la) * sizeof(T), Int(lb) * sizeof(T)))
        if left
            lower = op_lower(upper, fa)
            jc = 1
            while jc <= n
                nb = min(alg.nc, n - jc + 1)
                trmm_left_blocks!(alg, lower, fa, unit, A, B, a, b, d, 1, m, jc, nb, alg.kc)
                jc += nb
            end
        else
            trmm_right_blocks!(alg, inner, upper, fa, unit, A, B, a, b, m, 1, n, alg.kc)
        end
    end
    exact_one(α) || scale_columns!(inner, B, α, m, n)
    return nothing
end

# Rows r0, ..., r1 of the columns jc, ..., jc + nb - 1 of B times the
# diagonal block of op(A) on these rows, by blocks of kc steps.
function trmm_left_blocks!(alg::Packed{W,R,NR,KU}, lower::Bool, fa::OpFlag, unit::Bool,
                           A::AbstractMatrix{T}, B::AbstractMatrix{T}, a::Ptr{T}, b::Ptr{T},
                           d::Ptr{T}, r0::Int, r1::Int, jc::Int, nb::Int,
                           kc::Int) where {W,R,NR,KU,T}
    MR = R * W
    pb, ldb = first_address(B), stride(B, 2)
    count = r1 - r0 + 1
    for t in 1:cld(count, kc)
        ps, pe, _ = trsm_block(t, kc, count, !lower)
        ps, pe = ps + r0 - 1, pe + r0 - 1
        kb = pe - ps + 1
        # The rows before the block in the order of the terms.
        qs, qe = lower ? (pe + 1, r1) : (r0, ps - 1)
        if qs <= qe
            steps = lower ? (pe:-1:ps) : (ps:1:pe)
            if lower
                pack_b_reversed!(Val(NR), B, b, ps, pe, jc, nb)
            else
                pack_b!(Val(NR), NoTrans(), kernel_view(B, steps, jc:(jc + nb - 1)), b, 1, 1,
                        kb, nb)
            end
            negate_packed!(b, block_elements(BRows(), nb, NR, kb))
            opA = fa isa NoTrans ? kernel_view(A, :, steps) : kernel_view(A, steps, :)
            ic = qs
            while ic <= qe
                mb = min(alg.mc, qe - ic + 1)
                pack_a!(Val(MR), fa, opA, a, ic, 1, mb, kb)
                trmm_update_macro!(Val(W), Val(R), Val(NR), Val(KU),
                                   TileProduct{false,false,false}(), kb, a, b,
                                   ColumnPanel{T}(pb + ((ic - 1) + (jc - 1) * ldb) *
                                                       sizeof(T), ldb), mb, nb)
                ic += mb
            end
        end
        if kb > TRMM_DIAGONAL_ORDER
            trmm_left_blocks!(alg, lower, fa, unit, A, B, a, b, d, ps, pe, jc, nb,
                              TRMM_DIAGONAL_ORDER)
        else
            trmm_left_diagonal!(RegisterTile{W,R,NR,KU}(), lower, fa, unit, A, B, d, ps, kb,
                                jc, nb)
        end
    end
    return nothing
end

function trmm_right_blocks!(alg::Packed{W,R,NR,KU}, inner::Vectorized, upper::Bool,
                            fa::OpFlag, unit::Bool, A::AbstractMatrix{T},
                            B::AbstractMatrix{T}, a::Ptr{T}, b::Ptr{T}, m::Int, c0::Int,
                            c1::Int, kc::Int) where {W,R,NR,KU,T}
    MR = R * W
    pb, ldb = first_address(B), stride(B, 2)
    opupper = !op_lower(upper, fa)
    form = T <: Complex ? TileProduct{false,false,true}() : TileProduct{false,false,false}()
    count = c1 - c0 + 1
    for t in 1:cld(count, kc)
        ps, pe, _ = trsm_block(t, kc, count, !opupper)
        ps, pe = ps + c0 - 1, pe + c0 - 1
        kb = pe - ps + 1
        # The columns before the block in the order of the terms.
        qs, qe = opupper ? (pe + 1, c1) : (c0, ps - 1)
        if qs <= qe
            steps = opupper ? (pe:-1:ps) : (ps:1:pe)
            opA = fa isa NoTrans ? kernel_view(A, steps, :) : kernel_view(A, :, steps)
            X = kernel_view(B, :, steps)
            jc = qs
            while jc <= qe
                nb = min(alg.nc, qe - jc + 1)
                pack_b!(Val(NR), fa, opA, b, 1, jc, kb, nb)
                negate_packed!(b, block_elements(BRows(), nb, NR, kb))
                ic = 1
                while ic <= m
                    mb = min(alg.mc, m - ic + 1)
                    pack_a!(Val(MR), NoTrans(), X, a, ic, 1, mb, kb)
                    trmm_update_macro!(Val(W), Val(R), Val(NR), Val(KU), form, kb, a, b,
                                       ColumnPanel{T}(pb + ((ic - 1) + (jc - 1) * ldb) *
                                                           sizeof(T), ldb), mb, nb)
                    ic += mb
                end
                jc += nb
            end
        end
        if kb > TRMM_DIAGONAL_ORDER
            trmm_right_blocks!(alg, inner, upper, fa, unit, A, B, a, b, m, ps, pe,
                               TRMM_DIAGONAL_ORDER)
        else
            trmm_right!(inner, upper, fa, unit, one(real(T)), kernel_view(A, ps:pe, ps:pe),
                        kernel_view(B, :, ps:pe), m, kb)
        end
    end
    return nothing
end

# The rows pe, pe - 1, ..., ps of the columns jc, ..., jc + nb - 1 of B into
# the micro-panels of `pack_b!`, the rows in that order: for a B of the
# element type with columns with unit stride, by the transposes of `pack_b!` of
# PW rows read in increasing order, whose rows are stored from the last, and
# the steps after the last full transpose and a partial last micro-panel one
# element at a time; otherwise by `pack_b!` on the view of the rows in that
# order, which packs it element by element.
function pack_b_reversed!(::Val{NR}, B::AbstractMatrix, b::Ptr{T}, ps::Int, pe::Int, jc::Int,
                          nb::Int) where {NR,T}
    kb = pe - ps + 1
    if !(eltype(B) === T && layout(B) isa UnitStride)
        pack_b!(Val(NR), NoTrans(), kernel_view(B, pe:-1:ps, jc:(jc + nb - 1)), b, 1, 1, kb,
                nb)
        return nothing
    end
    PW = pack_lanes(real(T))
    s, q = stride(B, 2), first_address(B)
    kv = kb - kb % PW
    jr = 0
    @inbounds while jr < nb
        nr = min(NR, nb - jr)
        base = b + jr * kb * sizeof(T)
        p = 0
        if nr == NR
            # Packed rows p, ..., p + PW - 1 hold the rows pe - p, ..., pe - p - PW + 1.
            while p < kv
                src = q + ((pe - p - PW) + (jc + jr - 1) * s) * sizeof(T)
                transpose_columns!(Val(PW), Val(NR), src, s,
                                   base + (p + PW - 1) * NR * sizeof(T), -NR)
                p += PW
            end
        end
        for j in 0:(nr - 1), r in p:(kb - 1)
            unsafe_store!(base, B[pe - r, jc + jr + j], r * NR + j + 1)
        end
        nr < NR && pad_b!(Val(NR), base, nr, kb)
        jr += NR
    end
    return nothing
end

# Negate the `count` elements of a packed block in place.
@inline function negate_packed!(p::Ptr{T}, count::Integer) where {T}
    q = Ptr{real(T)}(p)
    @inbounds @simd for i in 1:(Int(count) * (T <: Complex ? 2 : 1))
        unsafe_store!(q, -unsafe_load(q, i), i)
    end
    return nothing
end

# The micro-panels of a packed block, as `trsm_update_macro!`, with the form
# of the products; the packed `op(B)` as a `RowPanel`, whose unit column
# stride gives the broadcasts of a step constant offsets.
@inline function trmm_update_macro!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                    form::TileProduct, kb::Int, a::Ptr{T}, b::Ptr{T},
                                    c::ColumnPanel{T}, mb::Int, nb::Int) where {W,R,NR,KU,T}
    MR = R * W
    α = tile_scalar(T, one(real(T)))
    column_groups(RegisterTile{W,R,NR,KU}(), 1, nb) do tile, jr
        bp = RowPanel{T}(micro_panel_pointer(BRows(), b, jr, kb), NR)
        ir = 1
        while ir <= mb
            ap = micro_panel(a_layout(T), a, ir, MR, kb)
            rows = min(MR, mb - ir + 1)
            trsm_tile_update!(tile, kb, α, ap, bp, panel_at(c, ir, jr), rows, form)
            ir += MR
        end
    end
    return nothing
end

# Rows ps, ..., ps + kb - 1 of the columns jc, ..., jc + nb - 1 of B times
# the diagonal block of op(A) on these rows, by the tiles in the order of the
# terms: on A itself for op(A) = A, and on the copy of the triangle of op(A)
# in `d` otherwise.
function trmm_left_diagonal!(tile::RegisterTile, lower::Bool, fa::OpFlag, unit::Bool,
                             A::AbstractMatrix{T}, B::AbstractMatrix{T}, d::Ptr{T}, ps::Int,
                             kb::Int, jc::Int, nb::Int) where {T}
    b = ColumnAddress{T}(first_address(B) + ((ps - 1) + (jc - 1) * stride(B, 2)) * sizeof(T),
                         1, stride(B, 2))
    fa isa NoTrans || copy_op_triangle!(d, TRMM_DIAGONAL_LD, fa, lower, unit, A, ps, kb)
    trmm_diagonal_groups!(tile, lower, unit, diagonal_address(fa, A, d, ps), b, kb, nb)
    return nothing
end
# The address of the diagonal block of op(A) from row and column ps: in A
# for op(A) = A, and in its copy otherwise.
@inline function diagonal_address(::NoTrans, A::AbstractMatrix{T}, d::Ptr{T},
                                  ps::Int) where {T}
    lda = stride(A, 2)
    return ColumnAddress{T}(first_address(A) + ((ps - 1) + (ps - 1) * lda) * sizeof(T), 1, lda)
end
@inline diagonal_address(::OpFlag, A::AbstractMatrix{T}, d::Ptr{T}, ps::Int) where {T} =
    ColumnAddress{T}(d, 1, TRMM_DIAGONAL_LD)
# The tiles of the diagonal block for the column groups of nb columns.
function trmm_diagonal_groups!(tile::RegisterTile, lower::Bool, unit::Bool,
                               a::TrmmOperand, b::ColumnAddress, kb::Int, nb::Int)
    column_groups(tile, 1, nb) do t, j0
        trmm_diagonal_tiles!(t, lower, unit, a, b, kb, j0)
    end
    return nothing
end

# The triangle of op(A) on rows and columns ps, ..., ps + kb - 1 into the
# columns of `d`, ldd elements apart: the elements on and below the diagonal
# of a lower op(A), and on and above it otherwise, without a unit diagonal,
# which is not read. The other elements of `d` are not written.
function copy_op_triangle!(d::Ptr{T}, ldd::Int, fa::OpFlag, lower::Bool, unit::Bool,
                           A::AbstractMatrix{T}, ps::Int, kb::Int) where {T}
    @inbounds for j in 1:kb
        for i in (lower ? ((j + unit):kb) : (1:(j - unit)))
            unsafe_store!(d, op_getindex(fa, A, ps + i - 1, ps + j - 1), i + (j - 1) * ldd)
        end
    end
    return nothing
end

# The tiles of the rows 1, ..., kb of the columns j0, ... of the tile, in the
# order of the terms: from the first row for an upper and from the last for a
# lower triangle, a partial tile last.
function trmm_diagonal_tiles!(tile::RegisterTile{W,R}, lower::Bool, unit::Bool,
                              a::TrmmOperand, b::ColumnAddress, kb::Int,
                              j0::Int) where {W,R}
    MR = R * W
    if lower
        i1 = kb
        while i1 >= 1
            i0 = max(1, i1 - MR + 1)
            trmm_tile!(tile, true, true, unit, a, b, i0, i1 - i0 + 1, j0, i1, 1)
            i1 = i0 - 1
        end
    else
        i0 = 1
        while i0 <= kb
            rows = min(MR, kb - i0 + 1)
            trmm_tile!(tile, true, false, unit, a, b, i0, rows, j0, i0, kb)
            i0 += MR
        end
    end
    return nothing
end

# The register tile of `trmm!` with `op(A) = A` on the left: rows i0, ...,
# i0 + R W - 1 of the columns j0, ..., j0 + NR - 1 of B, of which the first
# `rows` exist, with the terms of the steps p from `first` to `last` in the
# order of the terms (decreasing for a lower triangle), A loaded by vectors
# of its columns and B broadcast by elements. With `diagonal`, each element
# starts from zero and the first `rows` steps are the triangle of the tile:
# each lane takes the steps from its own row on, its diagonal term first,
# which a mask selects, so that lanes before their row neither read A nor
# change; the elements are then stored over their rows of B, which the later
# steps do not read. Without it, the tile continues the sums that B holds.
# Every element thus receives the terms of the column form in its order.
@noinline function trmm_tile!(::RegisterTile{W,R,NR,KU}, diagonal::Bool, lower::Bool,
                              unit::Bool, a::ColumnAddress{T}, b::ColumnAddress{T}, i0::Int,
                              rows::Int, j0::Int, p0::Int, p1::Int) where {W,R,NR,KU,T}
    if R > 1 && rows <= (R - 1) * W
        trmm_tile!(RegisterTile{W,R - 1,NR,KU}(), diagonal, lower, unit, a, b, i0, rows, j0,
                   p0, p1)
        return nothing
    end
    c = ColumnPanel{T}(pointer(b, i0, j0), b.cs)
    full = rows >= R * W ? nothing : rows
    step = lower ? -1 : 1
    if diagonal
        accs = trmm_triangle(Val(W), Val(R), Val(NR), lower, unit, a, b, i0, rows, j0, p0)
        p = p0 + rows * step
    else
        accs = trsm_tile_start(Val(W), Val(R), Val(NR), tile_scalar(T, one(real(T))), c,
                               full)
        p = p0
    end
    while lower ? p >= p1 : p <= p1
        accs = trmm_tile_step(Val(W), Val(R), Val(NR), accs, a, b, i0, j0, p, full)
        p += step
    end
    trsm_tile_store!(Val(W), Val(R), Val(NR), c, accs, rows)
    return nothing
end

# The steps of the triangle of a tile from zero, `rows` steps from `p0` in
# the order of the terms.
@inline function trmm_triangle(::Val{W}, ::Val{R}, ::Val{NR}, lower::Bool, unit::Bool,
                               a::TrmmOperand{T}, b::ColumnAddress{T}, i0::Int, rows::Int,
                               j0::Int, p0::Int) where {W,R,NR,T}
    accs = trmm_tile_zero(Val(W), Val(R), Val(NR), T)
    step = lower ? -1 : 1
    for t in 0:(rows - 1)
        accs = trmm_triangle_step(Val(W), Val(R), Val(NR), accs, lower, unit, a, b, i0,
                                  i0 + rows - 1, j0, p0 + t * step)
    end
    return accs
end
# With op(A) = A, by the vectors of the tile: the steps on
# the rows of vector `Q` change the lanes of that vector from the row of the
# step on (lower) or up to it (upper), all lanes of the vectors after it
# (lower) or before it (upper) that exist, and no lane of the others, which
# these steps skip. Each lane thus takes the steps of `trmm_triangle_step`
# that change it, in the same order.
@inline function trmm_triangle(::Val{W}, ::Val{R}, ::Val{NR}, lower::Bool, unit::Bool,
                               a::ColumnAddress{T}, b::ColumnAddress{T}, i0::Int, rows::Int,
                               j0::Int, p0::Int) where {W,R,NR,T}
    accs = trmm_tile_zero(Val(W), Val(R), Val(NR), T)
    i1 = i0 + rows - 1
    if lower
        rows == R * W && return trmm_triangle_phases(Val(W), Val(R), Val(NR), Val(true),
                                                     Val(true), accs, unit, a, b, i0, i1, j0)
        return trmm_triangle_phases(Val(W), Val(R), Val(NR), Val(true), Val(false), accs,
                                    unit, a, b, i0, i1, j0)
    end
    return trmm_triangle_phases(Val(W), Val(R), Val(NR), Val(false), Val(true), accs, unit,
                                a, b, i0, i1, j0)
end
# The steps of the vectors Q in the order of the terms, from the last vector
# for a lower triangle (`L`) and from the first otherwise, unrolled.
@generated function trmm_triangle_phases(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{L}, ::Val{F},
                                         accs::Tuple, unit::Bool, a::ColumnAddress{T},
                                         b::ColumnAddress{T}, i0::Int, i1::Int,
                                         j0::Int) where {W,R,NR,L,F,T}
    phases = map(L ? (R:-1:1) : (1:R)) do Q
        range = L ? :(min(lo + $(W - 1), i1):-1:lo) : :(lo:min(lo + $(W - 1), i1))
        quote
            lo = i0 + $((Q - 1) * W)
            for p in $range
                accs = trmm_phase_step(Val($W), Val($R), Val($NR), Val($Q), Val($L), Val($F),
                                       accs, unit, a, b, i0, i1, j0, p)
            end
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(phases...)
        return accs
    end
end
# Step p on the rows of vector Q; `F` states that every row of the tile
# exists.
@inline function trmm_phase_step(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{Q}, ::Val{L}, ::Val{F},
                                 accs::Tuple, unit::Bool, a::ColumnAddress{T},
                                 b::ColumnAddress{T}, i0::Int, i1::Int, j0::Int,
                                 p::Int) where {W,R,NR,Q,L,F,T}
    V = Vec{W,T}
    as = ntuple(Val(R)) do r
        @inline
        i = i0 + (r - 1) * W
        if r == Q
            rs = tile_rows(Val(W), i)
            active = triangle_lanes(L, rs, p, i1)
            v = vload(V, pointer(a, i, p), unit ? active & (rs != p) : active)
            return (unit ? vifelse(rs == p, one(V), v) : v, active)
        elseif (r > Q) == L
            if F
                return (vload(V, pointer(a, i, p)), Vec{W,Bool}(true))
            end
            active = tile_rows(Val(W), i) <= i1
            return (vload(V, pointer(a, i, p), active), active)
        end
        return (zero(V), Vec{W,Bool}(false))
    end
    return ntuple(Val(NR)) do j
        @inline
        u = V(unsafe_load(pointer(b, p, j0 + j - 1)))
        return ntuple(Val(R)) do r
            @inline
            r == Q && return vifelse(as[r][2], fma(as[r][1], u, accs[j][r]), accs[j][r])
            (r > Q) == L || return accs[j][r]
            F && return fma(as[r][1], u, accs[j][r])
            return vifelse(as[r][2], fma(as[r][1], u, accs[j][r]), accs[j][r])
        end
    end
end

# The same for a complex type, with the parts of `A` loaded as in
# `trmm_triangle_step`.
@inline function trmm_phase_step(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{Q}, ::Val{L}, ::Val{F},
                                 accs::Tuple, unit::Bool, a::ColumnAddress{Complex{X}},
                                 b::ColumnAddress{Complex{X}}, i0::Int, i1::Int, j0::Int,
                                 p::Int) where {W,R,NR,Q,L,F,X}
    V = Vec{W,X}
    res, ims = accs
    none = Vec{W,Bool}(false)
    as = ntuple(Val(R)) do r
        @inline
        i = i0 + (r - 1) * W
        rs2 = Vec{2W,Int}(ntuple(@inline(k -> i + (k - 1) >> 1), Val(2W)))
        if r == Q
            rs = tile_rows(Val(W), i)
            active2 = triangle_lanes(L, rs2, p, i1)
            raw = vload(Vec{2W,X}, Ptr{X}(pointer(a, i, p)),
                        unit ? active2 & (rs2 != p) : active2)
            ar, ai = deinterleave(raw)
            return (ar, ai, triangle_lanes(L, rs, p, i1), rs == p)
        elseif (r > Q) == L
            if F
                ar, ai = deinterleave(vload(Vec{2W,X}, Ptr{X}(pointer(a, i, p))))
                return (ar, ai, Vec{W,Bool}(true), none)
            end
            ar, ai = deinterleave(vload(Vec{2W,X}, Ptr{X}(pointer(a, i, p)), rs2 <= i1))
            return (ar, ai, tile_rows(Val(W), i) <= i1, none)
        end
        return (zero(V), zero(V), none, none)
    end
    cols = ntuple(Val(NR)) do j
        @inline
        u = unsafe_load(pointer(b, p, j0 + j - 1))
        ur, ui = V(real(u)), V(imag(u))
        parts = ntuple(Val(R)) do r
            @inline
            ar, ai, active, diag = as[r]
            sr, si = res[j][r], ims[j][r]
            (r == Q || (r > Q) == L) || return (sr, si)
            nr, ni = split_fma(Val(false), sr, si, ar, ai, ur, ui)
            if r == Q && unit
                # The unit diagonal is the real 1 of the reference.
                nr = vifelse(diag, fma(one(V), ur, sr), nr)
                ni = vifelse(diag, fma(one(V), ui, si), ni)
            end
            (r != Q && F) && return (nr, ni)
            return (vifelse(active, nr, sr), vifelse(active, ni, si))
        end
        return (map(first, parts), map(last, parts))
    end
    return (map(first, cols), map(last, cols))
end

# The tile of `trmm_tile!` with op(A) transposed. The triangle of a full
# complex tile reads op(A) by blocks of its rows transposed in registers, and
# that of a partial tile one element per lane. The other steps run as those
# of the tiles of `trsm!` (`trsm_tile_accumulate`), which read op(A) by
# transposed blocks over whole blocks of rows and subtract each product with
# its vector operand negated. The broadcast operand is read negated
# (`NegatedPanel`), so that each step is `fma(-a, -b, s)`, the `fma(a, b, s)`
# of the column form bit for bit, the sign of an exact zero included, and
# each element receives the terms of the column form in its order.
@noinline function trmm_tile!(::RegisterTile{W,R,NR,KU}, diagonal::Bool, lower::Bool,
                              unit::Bool, a::TransposedA{T}, b::ColumnAddress{T}, i0::Int,
                              rows::Int, j0::Int, p0::Int, p1::Int) where {W,R,NR,KU,T}
    if R > 1 && rows <= (R - 1) * W
        trmm_tile!(RegisterTile{W,R - 1,NR,KU}(), diagonal, lower, unit, a, b, i0, rows, j0,
                   p0, p1)
        return nothing
    end
    c = ColumnPanel{T}(pointer(b, i0, j0), b.cs)
    full = rows >= R * W ? nothing : rows
    step = lower ? -1 : 1
    if diagonal
        accs = trmm_tile_zero(Val(W), Val(R), Val(NR), T)
        if T <: Complex && full === nothing
            for s in 1:R
                accs = trmm_triangle_block(Val(W), Val(R), Val(NR), accs, unit, a, b, i0, j0,
                                           p0, step, s)
            end
        else
            for t in 0:(rows - 1)
                accs = trmm_triangle_step(Val(W), Val(R), Val(NR), accs, lower, unit, a, b,
                                          i0, i0 + rows - 1, j0, p0 + t * step)
            end
        end
        p = p0 + rows * step
    else
        accs = trsm_tile_start(Val(W), Val(R), Val(NR), tile_scalar(T, one(real(T))), c,
                               full)
        p = p0
    end
    k = lower ? p - p1 + 1 : p1 - p + 1
    if k > 0
        ap = TransposedPanel{T}(pointer(a.a, p, i0), a.a.cs, step)
        bp = NegatedPanel(StridedPanel{T}(pointer(b, p, j0), step, b.cs))
        accs = trsm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU),
                                    tile_product(T, a.fa, NoTrans(), Val(false)), k, ap, bp,
                                    accs, full)
    end
    trsm_tile_store!(Val(W), Val(R), Val(NR), c, accs, rows)
    return nothing
end
# A panel read with the sign of every element changed: the broadcast operand
# of a tile that subtracts its products, for a tile that adds them.
struct NegatedPanel{P}
    panel::P
end
@inline Base.getindex(a::NegatedPanel, i::Integer, j::Integer) = -a.panel[i, j]

# The lanes of step p of the triangle of a tile from row i of op(A)
# transposed: A[p, i + l - 1] for the active lanes, conjugated for 'C',
# without reading a unit diagonal, and zero in the others.
@inline function transposed_lanes(::Type{Vec{W,F}}, a::TransposedA{T}, i::Int, p::Int,
                                  lower::Bool, unit::Bool, i1::Int) where {W,F,T}
    z = ntuple(Val(W)) do l
        @inline
        row = i + l - 1
        active = lower ? (row >= p) & (row <= i1) : row <= p
        active && !(unit && row == p) ? op_conj(a.fa, unsafe_load(pointer(a.a, p, row))) :
        zero(T)
    end
    return T <: Complex ? (Vec{W,F}(map(real, z)), Vec{W,F}(map(imag, z))) : Vec{W,F}(z)
end

@inline function trmm_triangle_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple, lower::Bool,
                                    unit::Bool, a::TransposedA{T}, b::ColumnAddress{T},
                                    i0::Int, i1::Int, j0::Int,
                                    p::Int) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    as = ntuple(Val(R)) do r
        @inline
        i = i0 + (r - 1) * W
        rs = tile_rows(Val(W), i)
        v = transposed_lanes(V, a, i, p, lower, unit, i1)
        return (unit ? vifelse(rs == p, one(V), v) : v, triangle_lanes(lower, rs, p, i1))
    end
    return ntuple(Val(NR)) do j
        @inline
        u = V(unsafe_load(pointer(b, p, j0 + j - 1)))
        return ntuple(@inline(r -> vifelse(as[r][2], fma(as[r][1], u, accs[j][r]),
                                           accs[j][r])), Val(R))
    end
end
@inline function trmm_triangle_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple, lower::Bool,
                                    unit::Bool, a::TransposedA{Complex{F}},
                                    b::ColumnAddress{Complex{F}}, i0::Int, i1::Int,
                                    j0::Int, p::Int) where {W,R,NR,F}
    V = Vec{W,F}
    lanes = ntuple(@inline(r -> transposed_lanes(V, a, i0 + (r - 1) * W, p, lower, unit, i1)),
                   Val(R))
    return trmm_triangle_parts(Val(W), Val(R), Val(NR), accs, lower, unit, lanes, b, i0, i1,
                               j0, p)
end

# Block s of W steps of the triangle of a full complex tile: for each row of
# a vector, the W elements of A along the steps at increasing addresses, by a
# load masked to the elements of the triangle without a unit diagonal, which
# reads only the stored triangle and gives zeros in the other lanes, as
# `transposed_lanes`; then transposed in registers into the steps, in their
# order, and conjugated for 'C'.
@inline function trmm_triangle_block(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple,
                                     unit::Bool, a::TransposedA{Complex{F}},
                                     b::ColumnAddress{Complex{F}}, i0::Int, j0::Int, p0::Int,
                                     step::Int, s::Int) where {W,R,NR,F}
    q0 = (s - 1) * W + 1
    lower = step < 0
    base = lower ? p0 - q0 - W + 2 : p0 + q0 - 1
    ps = Vec{2W,Int}(ntuple(@inline(k -> base + (k - 1) >> 1), Val(2W)))
    blocks = ntuple(Val(R)) do r
        @inline
        cols = ntuple(Val(W)) do c
            @inline
            row = i0 + (r - 1) * W + c - 1
            mask = lower ? ps <= row : ps >= row
            mask = unit ? mask & (ps != row) : mask
            return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a.a, base, row)), mask))
        end
        re = transpose_square(Val(W), tuple_map(first, cols))
        im = transpose_square(Val(W), tuple_map(last, cols))
        re, im = lower ? (reverse(re), reverse(im)) : (re, im)
        return (re, a.fa isa ConjTrans ? map(-, im) : im)
    end
    return trmm_block_steps(Val(W), Val(R), Val(NR), accs, lower, unit, blocks, b, i0,
                            i0 + R * W - 1, j0, p0 + (q0 - 1) * step, step)
end
@generated function trmm_block_steps(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple,
                                     lower::Bool, unit::Bool, blocks::Tuple, b, i0::Int,
                                     i1::Int, j0::Int, p::Int, step::Int) where {W,R,NR}
    body = Expr[]
    for q in 1:W
        lanes = Expr(:tuple, (:((blocks[$r][1][$q], blocks[$r][2][$q])) for r in 1:R)...)
        push!(body,
              :(accs = trmm_triangle_parts(Val(W), Val(R), Val(NR), accs, lower, unit,
                                           $lanes, b, i0, i1, j0, p + $(q - 1) * step)))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return accs
    end
end

# Step p of the triangle from the parts of op(A) of each vector, of which the
# masks use the lanes of the triangle, without its unit diagonal.
@inline function trmm_triangle_parts(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple, lower::Bool,
                                     unit::Bool, lanes::Tuple, b::ColumnAddress{Complex{F}},
                                     i0::Int, i1::Int, j0::Int, p::Int) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    as = ntuple(Val(R)) do r
        @inline
        rs = tile_rows(Val(W), i0 + (r - 1) * W)
        ar, ai = lanes[r]
        return (ar, ai, triangle_lanes(lower, rs, p, i1), rs == p)
    end
    cols = ntuple(Val(NR)) do j
        @inline
        u = unsafe_load(pointer(b, p, j0 + j - 1))
        ur, ui = V(real(u)), V(imag(u))
        parts = ntuple(Val(R)) do r
            @inline
            ar, ai, active, diag = as[r]
            sr, si = res[j][r], ims[j][r]
            nr, ni = split_fma(Val(false), sr, si, ar, ai, ur, ui)
            if unit
                # The unit diagonal is the real 1 of the reference.
                nr = vifelse(diag, fma(one(V), ur, sr), nr)
                ni = vifelse(diag, fma(one(V), ui, si), ni)
            end
            return (vifelse(active, nr, sr), vifelse(active, ni, si))
        end
        return (map(first, parts), map(last, parts))
    end
    return (map(first, cols), map(last, cols))
end

@inline trmm_tile_zero(::Val{W}, ::Val{R}, ::Val{NR}, ::Type{T}) where {W,R,NR,T<:Real} =
    ntuple(@inline(_ -> ntuple(@inline(_ -> zero(Vec{W,T})), Val(R))), Val(NR))
@inline function trmm_tile_zero(::Val{W}, ::Val{R}, ::Val{NR},
                                ::Type{Complex{F}}) where {W,R,NR,F}
    z = ntuple(@inline(_ -> ntuple(@inline(_ -> zero(Vec{W,F})), Val(R))), Val(NR))
    return (z, z)
end

# The rows of the vectors of a tile, and the lanes of step p of its
# triangle: rows from p on for a lower triangle, up to the last row, and
# rows up to p for an upper one.
@inline tile_rows(::Val{W}, i::Int) where {W} = Vec{W,Int}(ntuple(@inline(l -> i + l - 1), Val(W)))
@inline triangle_lanes(lower::Bool, rows::Vec, p::Int, i1::Int) =
    lower ? (rows >= p) & (rows <= i1) : rows <= p

@inline function trmm_triangle_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple, lower::Bool,
                                    unit::Bool, a::ColumnAddress{T}, b::ColumnAddress{T},
                                    i0::Int, i1::Int, j0::Int,
                                    p::Int) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    as = ntuple(Val(R)) do r
        @inline
        i = i0 + (r - 1) * W
        rs = tile_rows(Val(W), i)
        active = triangle_lanes(lower, rs, p, i1)
        v = vload(V, pointer(a, i, p), unit ? active & (rs != p) : active)
        return (unit ? vifelse(rs == p, one(V), v) : v, active)
    end
    return ntuple(Val(NR)) do j
        @inline
        u = V(unsafe_load(pointer(b, p, j0 + j - 1)))
        return ntuple(@inline(r -> vifelse(as[r][2], fma(as[r][1], u, accs[j][r]),
                                           accs[j][r])), Val(R))
    end
end
@inline function trmm_triangle_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple, lower::Bool,
                                    unit::Bool, a::ColumnAddress{Complex{F}},
                                    b::ColumnAddress{Complex{F}}, i0::Int, i1::Int,
                                    j0::Int, p::Int) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    as = ntuple(Val(R)) do r
        @inline
        i = i0 + (r - 1) * W
        rs = tile_rows(Val(W), i)
        rs2 = Vec{2W,Int}(ntuple(@inline(k -> i + (k - 1) >> 1), Val(2W)))
        active2 = triangle_lanes(lower, rs2, p, i1)
        raw = vload(Vec{2W,F}, Ptr{F}(pointer(a, i, p)), unit ? active2 & (rs2 != p) : active2)
        ar, ai = deinterleave(raw)
        return (ar, ai, triangle_lanes(lower, rs, p, i1), rs == p)
    end
    cols = ntuple(Val(NR)) do j
        @inline
        u = unsafe_load(pointer(b, p, j0 + j - 1))
        ur, ui = V(real(u)), V(imag(u))
        parts = ntuple(Val(R)) do r
            @inline
            ar, ai, active, diag = as[r]
            sr, si = res[j][r], ims[j][r]
            nr, ni = split_fma(Val(false), sr, si, ar, ai, ur, ui)
            if unit
                # The unit diagonal is the real 1 of the reference.
                nr = vifelse(diag, fma(one(V), ur, sr), nr)
                ni = vifelse(diag, fma(one(V), ui, si), ni)
            end
            return (vifelse(active, nr, sr), vifelse(active, ni, si))
        end
        return (map(first, parts), map(last, parts))
    end
    return (map(first, cols), map(last, cols))
end

# Step p of the rows of the tile: the vectors of column p of A, all rows or
# the first `rows`, times the broadcast elements of row p of B.
@inline function trmm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple,
                                a::ColumnAddress{T}, b::ColumnAddress{T}, i0::Int, j0::Int,
                                p::Int, rows) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    c = ColumnPanel{T}(pointer(a, i0, p), a.cs)
    as = ntuple(@inline(r -> trsm_column(V, c, (r - 1) * W + 1, 1,
                                         vector_rows(rows, Val(R), r, W))), Val(R))
    return ntuple(@inline(j -> gemm_tile_column(accs[j], as,
                                                V(unsafe_load(pointer(b, p, j0 + j - 1))))),
                  Val(NR))
end
@inline function trmm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple,
                                a::ColumnAddress{Complex{F}}, b::ColumnAddress{Complex{F}},
                                i0::Int, j0::Int, p::Int, rows) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    c = ColumnPanel{Complex{F}}(pointer(a, i0, p), a.cs)
    as = ntuple(@inline(r -> trsm_parts(V, c, (r - 1) * W + 1, 1,
                                        vector_rows(rows, Val(R), r, W))), Val(R))
    cols = ntuple(@inline(j -> begin
                              u = unsafe_load(pointer(b, p, j0 + j - 1))
                              gemm_tile_column(TileProduct{false,false,false}(), res[j],
                                               ims[j], as, V(real(u)), V(imag(u)))
                          end), Val(NR))
    return (map(first, cols), map(last, cols))
end


# Use the packed driver only where it preserves the Vectorized arithmetic:
# right products and left products with stored A. The size thresholds
# amortize packing over enough rows and inner steps. A real left product with
# stored A packs above order 64, and a complex one from order
# `TRMM_LEFT_PACK_ORDER`, below which the unpacked tiles of 64-byte vectors
# take less time. A complex left product with op(A) transposed does not pack:
# its unpacked groups took at most 1.03 times the packed time at every
# measured order up to 2048. A real one does not pack either, since the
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
