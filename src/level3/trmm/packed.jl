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

# Shorter vectors reduce masked steps on a lower diagonal. Each row still
# receives its terms in the reference order. Off-diagonal products keep the
# original tile, as do the copies of transposed blocks.
@inline function trmm_left_diagonal_tile(tile::RegisterTile, ::Type{T}, lower, fa,
                                         arch=Sys.ARCH) where {T}
    if arch === :aarch64 && T === Float32 && tile isa RegisterTile{16,1,6,1} &&
       lower && fa isa NoTrans
        return RegisterTile{4,2,6,1}()
    end
    return tile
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
            tile = trmm_left_diagonal_tile(RegisterTile{W,R,NR,KU}(), T, lower, fa)
            trmm_left_diagonal!(tile, lower, fa, unit, A, B, d, ps, kb, jc, nb)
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
