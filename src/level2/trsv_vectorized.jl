# The Vectorized `trsv!` and `trmv!` (implementation plan, section 3.5).
#
# For `op(A) = A`, the column forms at every size: groups of `U` columns in
# the order of the terms. `trsv!` solves the elements of the group, one after
# the other, and subtracts their columns from the later elements of `x`, each
# vector of `x` by the `U` columns in order; `trmv!` adds the columns of the
# group to the elements before it (upper) or after it (lower), each vector by
# the columns in order, and then computes the elements of the group from the
# values of `x` that they read. Each element receives its terms in the order of
# the reference kernel. The columns are read as streams, which the hardware
# prefetcher follows: on a Xeon W-2145, blocks of rows that read `U W` elements
# of every column took 2.0 to 2.2 times the time of OpenBLAS and MKL at 4096,
# and 1.2 to 2 times the time of the column forms below 256 in Float64.
#
# For `op(A)` transposed, blocks of one vector of `W` elements
# (`TRANSPOSED_VECTORS`), with the tiles of `trsm!` for one column. `trsv!`
# is the unpacked driver of `trsm!` on the left for one column
# (`trsm_left!`): the operations of each element are those of the reference
# kernel, and so are its bits.
#
# `trmv!`: the blocks run from the first for an upper triangular `op(A)` and
# from the last for a lower one, so that a block reads the elements of `x`
# before any block writes them. A block starts its accumulators from zero and
# adds the terms of the columns from the diagonal outward: for an upper
# triangular `op(A)` the columns of the block in increasing order, then those
# after it; for a lower one the columns of the block in decreasing order, then
# those before it, from the last. A column of the block
# adds its term to the lanes of the rows whose row of the triangle holds it,
# and leaves the others as they are by a select, so that a product with an
# element of `x` that is not finite cannot reach them; the lane of the
# diagonal takes `1` for a unit diagonal, which is not read. The columns
# outside the block run the steps of the `trsm!` tiles, which subtract their
# products, with the elements of `x` negated: `fma(-a, -x, s)` is
# `fma(a, x, s)`, since negation is exact. Every element thus receives the
# operations of the reference kernel in its order.

function trsv_kernel!(::Vectorized{W,U}, lay::Layout, flags::TrsmFlags, fa::OpFlag,
                      A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,U,T}
    check_vectorized(:trsv!, A, x)
    check_vectorized_length(:trsv!, n)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A x begin
            if fa isa NoTrans
                trsv_columns!(Val(W), Val(U), flags.forward, flags.unit, matrix_address(lay, A),
                              address(lay, x), n)
            else
                # Blocks of one vector: see `TRANSPOSED_VECTORS`.
                trsm_left!(Val(W), Val(TRANSPOSED_VECTORS), Val(1), Val(1), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, one(real(T))), first_address(A), stride(A, 2),
                           first_address(x), n, n, 1)
            end
        end
    else
        trsv_kernel!(Reference(), lay, flags, fa, A, x, n)
    end
    return nothing
end

function trmv_kernel!(::Vectorized{W,U}, lay::Layout, lower::Bool, unit::Bool, fa::OpFlag,
                      A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,U,T}
    check_vectorized(:trmv!, A, x)
    check_vectorized_length(:trmv!, n)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A x begin
            if fa isa NoTrans
                trmv_columns!(Val(W), Val(U), lower, unit, matrix_address(lay, A),
                              address(lay, x), n)
            else
                trmv_blocks!(RegisterTile{W,TRANSPOSED_VECTORS,1,1}(), lower, unit, fa, A, x,
                             n)
            end
        end
    else
        trmv_kernel!(Reference(), lay, lower, unit, fa, A, x, n)
    end
    return nothing
end

# The blocks of trmv!, of R vectors, from the first for an upper and from the
# last for a lower triangular op(A).
@inline function trmv_blocks!(tile::RegisterTile{W,R}, lower::Bool, unit::Bool, fa::OpFlag,
                              A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,R,T}
    pa, lda, px = first_address(A), stride(A, 2), first_address(x)
    form = tile_product(T, fa, NoTrans(), Val(false))
    RW = R * W
    blocks = cld(n, RW)
    for t in 1:blocks
        i0 = ((lower ? blocks - t + 1 : t) - 1) * RW + 1
        trmv_block!(tile, form, lower, unit, fa, pa, lda, px, n, i0, min(RW, n - i0 + 1))
    end
    return nothing
end

"""
    TRANSPOSED_VECTORS = 1

The vectors per block of `trsv!` and `trmv!` with `op(A)` transposed, for every
`Vectorized{W,U}`: a block reads `W` steps of each of its rows of `op(A)`, of
its columns of `A`, as one stream per column, and with more vectors per block
the hardware prefetcher of a Xeon W-2145 followed the streams of a matrix
from memory more slowly. Float64 `trsv!` of order 4096 took 5.0 ms with one
vector, 5.3 with two and 6.0 with four, and of order 256 7.1, 7.7 and 10.9
µs. The blocks change the speed only.
"""
const TRANSPOSED_VECTORS = 1

"""
    NegatedColumn{T}(p, step)

The broadcast operand of the steps of `trmv!` outside a block: element
`(i, 1)` is the negated element `step (i - 1)` after the one at `p`, so that
the steps of the `trsm!` tiles, which subtract their products, add them, in
increasing or decreasing order of the elements.
"""
struct NegatedColumn{T}
    p::Ptr{T}
    step::Int
end
@inline Base.getindex(b::NegatedColumn{T}, i::Integer, ::Integer) where {T} =
    -unsafe_load(b.p + (i - 1) * b.step * sizeof(T))

# The block of rows i0, ..., i0 + rows - 1 of trmv!.
@noinline function trmv_block!(::RegisterTile{W,R,1,KU}, form::TileProduct, lower::Bool,
                               unit::Bool, fa::OpFlag, pa::Ptr{T}, lda::Int, px::Ptr{T},
                               n::Int, i0::Int, rows::Int) where {W,R,KU,T}
    i1 = i0 + rows - 1
    accs = trmv_zeros(Val(W), Val(R), T)
    # The diagonal block, op(A)[i0:i1, i0:i1], columns from the first.
    d = op_vector_panel(fa, pa, lda, i0, i0, 1)
    accs = trmv_inner(Val(W), Val(R), form, accs, d, px + (i0 - 1) * sizeof(T), lower,
                      unit, rows)
    if lower
        accs = trmv_outer(Val(W), Val(R), Val(KU), form, accs, fa, pa, lda, px, i0, i0 - 1,
                          -1, i0 - 1, rows)
    else
        accs = trmv_outer(Val(W), Val(R), Val(KU), form, accs, fa, pa, lda, px, i0, i1 + 1,
                          1, n - i1, rows)
    end
    trsm_tile_store!(Val(W), Val(R), Val(1), ColumnPanel{T}(px + (i0 - 1) * sizeof(T), n),
                     accs, rows)
    return nothing
end

# The accumulators of one column of a tile, at zero.
@inline trmv_zeros(::Val{W}, ::Val{R}, ::Type{T}) where {W,R,T<:Real} =
    (ntuple(_ -> zero(Vec{W,T}), Val(R)),)
@inline function trmv_zeros(::Val{W}, ::Val{R}, ::Type{Complex{F}}) where {W,R,F}
    z = ntuple(_ -> zero(Vec{W,F}), Val(R))
    return ((z,), (z,))
end

# The k columns p0, p0 + step, ... of op(A) outside the block, step 1 or -1,
# by the steps of the trsm! tiles with x negated.
@inline function trmv_outer(::Val{W}, ::Val{R}, ::Val{KU}, form::TileProduct, accs, fa::OpFlag,
                            pa::Ptr{T}, lda::Int, px::Ptr{T}, i0::Int, p0::Int, step::Int,
                            k::Int, rows::Int) where {W,R,KU,T}
    k == 0 && return accs
    a = op_vector_panel(fa, pa, lda, i0, p0, step)
    b = NegatedColumn{T}(px + (p0 - 1) * sizeof(T), step)
    if rows >= R * W
        return trsm_tile_accumulate(Val(W), Val(R), Val(1), Val(KU), form, k, a, b, accs,
                                    nothing)
    else
        return trsm_tile_accumulate(Val(W), Val(R), Val(1), Val(KU), form, k, a, b, accs,
                                    rows)
    end
end

# The columns of the diagonal block d from the diagonal outward, increasing
# for an upper and decreasing for a lower triangular op(A), each added to the
# lanes of the rows whose row of the triangle holds it.
@inline function trmv_inner(::Val{W}, ::Val{R}, form::TileProduct, accs, d, xb::Ptr{T},
                            lower::Bool, unit::Bool, rows::Int) where {W,R,T}
    for t in 1:rows
        g = lower ? rows - t + 1 : t
        accs = trmv_column(Val(W), Val(R), form, accs, d, unsafe_load(xb, g), g, lower,
                           unit, rows)
    end
    return accs
end

# The lanes of vector s that take the term of column g: the rows up to g for
# an upper triangular op(A), from g for a lower one, within the rows; and the
# lanes read from A: these without the diagonal for a unit diagonal.
@inline function trmv_lanes(::Val{W}, s::Int, g::Int, lower::Bool, unit::Bool,
                            rows::Int) where {W}
    i = (s - 1) * W
    last = min(W, rows - i)
    first_t, last_t = lower ? (max(1, g - i), last) : (1, min(last, g - i))
    first_r, last_r = unit ? (lower ? (max(1, g - i + 1), last) : (1, min(last, g - i - 1))) :
                      (first_t, last_t)
    return (first_t, last_t), (first_r, last_r)
end

@inline function trmv_column(::Val{W}, ::Val{R}, form::TileProduct, accs, d::TrsmPanel{T},
                             xg::T, g::Int, lower::Bool, unit::Bool,
                             rows::Int) where {W,R,T<:Real}
    V = Vec{W,T}
    xv = V(xg)
    cols = ntuple(Val(R)) do s
        @inline
        (ft, lt), (fr, lr) = trmv_lanes(Val(W), s, g, lower, unit, rows)
        a = range_lanes(V, d, s, g, fr, lr)
        diag = lane_range(Val(W), g - (s - 1) * W, g - (s - 1) * W)
        a = unit ? SIMD.vifelse(diag, one(V), a) : a
        acc = accs[1][s]
        return SIMD.vifelse(lane_range(Val(W), ft, lt), fma(a, xv, acc), acc)
    end
    return (cols,)
end
@inline function trmv_column(::Val{W}, ::Val{R}, form::TileProduct, accs,
                             d::TrsmPanel{Complex{F}}, xg::Complex{F}, g::Int, lower::Bool,
                             unit::Bool, rows::Int) where {W,R,F}
    V = Vec{W,F}
    ur, ui = V(real(xg)), V(imag(xg))
    res, ims = accs
    cols = ntuple(Val(R)) do s
        @inline
        (ft, lt), (fr, lr) = trmv_lanes(Val(W), s, g, lower, unit, rows)
        ar, ai = range_parts(V, d, s, g, fr, lr)
        sr, si = res[1][s], ims[1][s]
        nr, ni = tile_fma(form, sr, si, ar, ai, ur, ui)
        if unit
            # The term of a unit diagonal is the real 1 times x[g], one fma
            # per component, as in the reference kernel.
            diag = lane_range(Val(W), g - (s - 1) * W, g - (s - 1) * W)
            nr = SIMD.vifelse(diag, fma(one(V), ur, sr), nr)
            ni = SIMD.vifelse(diag, fma(one(V), ui, si), ni)
        end
        mask = lane_range(Val(W), ft, lt)
        return (SIMD.vifelse(mask, nr, sr), SIMD.vifelse(mask, ni, si))
    end
    return ((map(first, cols),), (map(last, cols),))
end

# The lanes first, ..., last of column g of the panel d in vector s, and zeros
# in the others: by a masked load from a column panel, one element at a time
# otherwise.
@inline function range_lanes(::Type{Vec{W,T}}, d::ColumnPanel{T}, s::Int, g::Int, first::Int,
                             last::Int) where {W,T}
    return vload(Vec{W,T}, pointer(d, (s - 1) * W + 1, g), lane_range(Val(W), first, last))
end
@inline function range_lanes(::Type{Vec{W,T}}, d::ElementPanel{T}, s::Int, g::Int,
                             first::Int, last::Int) where {W,T}
    i = (s - 1) * W
    return Vec{W,T}(ntuple(@inline(l -> first <= l <= last ?
                                        unsafe_load(pointer(d, i + l, g)) : zero(T)), Val(W)))
end
@inline function range_parts(::Type{Vec{W,F}}, d::ColumnPanel{Complex{F}}, s::Int, g::Int,
                             first::Int, last::Int) where {W,F}
    v = vload(Vec{2W,F}, Ptr{F}(pointer(d, (s - 1) * W + 1, g)),
              lane_range(Val(2W), 2first - 1, 2last))
    return deinterleave(v)
end
@inline function range_parts(::Type{Vec{W,F}}, d::ElementPanel{Complex{F}}, s::Int, g::Int,
                             first::Int, last::Int) where {W,F}
    i = (s - 1) * W
    z = ntuple(@inline(l -> first <= l <= last ? unsafe_load(pointer(d, i + l, g)) :
                            zero(Complex{F})), Val(W))
    return (Vec{W,F}(map(real, z)), Vec{W,F}(map(imag, z)))
end

# The column form of trsv! for op(A) = A: groups of C columns in the order of
# the substitution, then single columns.
@inline function trsv_columns!(::Val{W}, ::Val{C}, forward::Bool, unit::Bool,
                               a::ColumnAddress{T}, x, n::Int) where {W,C,T}
    s = 1
    while s + C - 1 <= n
        trsv_columns_group!(Val(W), Val(C), forward, unit, a, x, n, s)
        s += C
    end
    while s <= n
        trsv_columns_group!(Val(W), Val(1), forward, unit, a, x, n, s)
        s += 1
    end
    return nothing
end

# The group of the C columns at positions s, ..., s + C - 1 of the order of the
# substitution: its elements solved one after the other, each with the terms
# of the elements of the group before it, then its columns subtracted from the
# elements after it, by vectors.
@inline function trsv_columns_group!(::Val{W}, ::Val{C}, forward::Bool, unit::Bool,
                                     a::ColumnAddress{T}, x, n::Int, s::Int) where {W,C,T}
    cols = ntuple(@inline(q -> forward ? s + q - 1 : n - s - q + 2), Val(C))
    R = real(T)
    solved = ntuple(Val(C)) do q
        @inline
        c = cols[q]
        t = @inbounds x[c]
        for r in 1:(q - 1)
            t = fma_dot(t, -a[c, cols[r]], @inbounds(x[cols[r]]))
        end
        v = unit ? t : divide(t, a[c, c])
        @inbounds x[c] = v
        return v
    end
    # The elements after the group: those below it, or above it backward. The
    # products of the negated elements of the group are those of the
    # negated columns.
    first, last = forward ? (cols[C] + 1, n) : (1, cols[C] - 1)
    columns_update!(Val(W), a, map(-, solved), cols, x, first, last)
    return nothing
end

# The column form of trmv! for op(A) = A: groups of C columns, increasing for
# an upper and decreasing for a lower triangle, then single columns.
@inline function trmv_columns!(::Val{W}, ::Val{C}, lower::Bool, unit::Bool,
                               a::ColumnAddress{T}, x, n::Int) where {W,C,T}
    s = 1
    while s + C - 1 <= n
        trmv_columns_group!(Val(W), Val(C), lower, unit, a, x, n, s)
        s += C
    end
    while s <= n
        trmv_columns_group!(Val(W), Val(1), lower, unit, a, x, n, s)
        s += 1
    end
    return nothing
end

# The group at positions s, ..., s + C - 1: its columns added, from the
# diagonal outward, to the elements before it (upper) or after it (lower),
# which have their terms from the diagonal up to it; then the elements of the
# group from the values of x they read, from zero.
@inline function trmv_columns_group!(::Val{W}, ::Val{C}, lower::Bool, unit::Bool,
                                     a::ColumnAddress{T}, x, n::Int, s::Int) where {W,C,T}
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    xs = ntuple(@inline(q -> @inbounds(x[cols[q]])), Val(C))
    first, last = lower ? (cols[1] + 1, n) : (1, cols[1] - 1)
    columns_update!(Val(W), a, xs, cols, x, first, last)
    R = real(T)
    ys = ntuple(Val(C)) do q
        @inline
        c = cols[q]
        t = fma_dot(zero(T), unit ? one(R) : a[c, c], xs[q])
        for r in (q + 1):C
            t = fma_dot(t, a[c, cols[r]], xs[r])
        end
        return t
    end
    for q in 1:C
        @inbounds x[cols[q]] = ys[q]
    end
    return nothing
end

# Rows first, ..., last of x plus the columns cols of A times xs, each element
# by the columns in their order, by vectors of W elements, then the elements
# left one at a time.
@inline function columns_update!(::Val{W}, a::ColumnAddress{T}, xs::NTuple{C,T},
                                 cols::NTuple{C,Int}, x, first::Int,
                                 last::Int) where {W,C,T<:Real}
    V = Vec{W,T}
    lay = UnitStride()
    bs = map(V, xs)
    i = first
    @inbounds while i + W - 1 <= last
        yput!(lay, x, i, columns_step(lay, a, i, cols, bs, vget(lay, V, x, i)))
        i += W
    end
    @inbounds while i <= last
        t = x[i]
        for q in 1:C
            t = fma_dot(t, a[i, cols[q]], xs[q])
        end
        x[i] = t
        i += 1
    end
    return nothing
end
@inline function columns_update!(::Val{W}, a::ColumnAddress{Complex{R}},
                                 xs::NTuple{C,Complex{R}}, cols::NTuple{C,Int}, x,
                                 first::Int, last::Int) where {W,C,R}
    V = Vec{W,R}
    lay = UnitStride()
    brs = map(z -> V(real(z)), xs)
    bis = map(z -> V(imag(z)), xs)
    i = first
    @inbounds while i + W - 1 <= last
        ysput!(lay, x, i, columns_step(lay, a, i, cols, brs, bis, sget(lay, V, x, i)...)...)
        i += W
    end
    @inbounds while i <= last
        t = x[i]
        for q in 1:C
            t = fma_dot(t, a[i, cols[q]], xs[q])
        end
        x[i] = t
        i += 1
    end
    return nothing
end

# A vector of x at row i plus the columns cols of A at row i times the
# broadcasts bs, by the columns in their order, as straight-line code: with a
# loop over the columns the column indices and broadcasts stay in memory and
# the vector is stored after each column.
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, bs::NTuple{C,V}, v::V) where {C,V<:Vec}
    body = [:(v = fma(aget(lay, V, a, i, cols[$q]), bs[$q], v)) for q in 1:C]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return v
    end
end
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, brs::NTuple{C,V}, bis::NTuple{C,V},
                                 vr::V, vi::V) where {C,V<:Vec}
    body = [:((ar, ai) = asget(lay, V, a, i, cols[$q]);
              (vr, vi) = split_fma(Val(false), vr, vi, ar, ai, brs[$q], bis[$q]))
            for q in 1:C]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return (vr, vi)
    end
end
