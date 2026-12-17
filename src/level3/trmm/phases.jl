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
