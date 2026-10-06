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
# `trmv!` with `op(A)` transposed: each element is the inner product of the
# off-diagonal part of its column of `A`, conjugated for 'C', with the part of
# `x` that it meets, by `W` lanes from the first row of the part, the lanes
# summed by the tree of `hsum` and the elements after the last full vector
# added one at a time from zero to that sum, as the vectorized `gemv!` computes
# an element of its 'T' form; the term of the diagonal is then added by
# `fma_dot`. These are not the operations of the reference kernel, which adds
# the terms one at a time: elements one after the other in this order run as
# independent dot products along the contiguous columns of `A`, where the
# order of the reference kernel needs the columns transposed in registers,
# which took up to 2.2 times the time of MKL in the caches on a Xeon W-2145.
# Groups of `U` elements share nothing but the loop; each group computes all
# its elements before it stores them, so every element reads `x` as it was,
# from the first group for an upper and from the last for a lower triangular
# `op(A)`.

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
    if fa isa NoTrans
        if lay isa UnitStride
            GC.@preserve A x trmv_columns!(Val(W), Val(U), lower, unit, matrix_address(lay, A),
                                           address(lay, x), n)
        else
            trmv_kernel!(Reference(), lay, lower, unit, fa, A, x, n)
        end
    else
        # Every layout: the inner products load other layouts one element at a
        # time into the same vectors, as gemv! does.
        GC.@preserve A x trmv_dots!(Val(W), Val(U), lay, lower, unit, fa,
                                    matrix_address(lay, A), address(lay, x), n)
    end
    return nothing
end

"""
    TRANSPOSED_VECTORS = 1

The vectors per block of `trsv!` with `op(A)` transposed, for every
`Vectorized{W,U}`: a block reads `W` steps of each of its rows of `op(A)`, of
its columns of `A`, as one stream per column, and with more vectors per block
the hardware prefetcher of a Xeon W-2145 followed the streams of a matrix
from memory more slowly. Float64 `trsv!` of order 4096 took 5.0 ms with one
vector, 5.3 with two and 6.0 with four, and of order 256 7.1, 7.7 and 10.9
µs. The blocks change the speed only.
"""
const TRANSPOSED_VECTORS = 1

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

# The transposed forms of trmv!: groups of C elements, from the first for an
# upper and from the last for a lower triangular op(A), then single elements.
@inline function trmv_dots!(::Val{W}, ::Val{C}, lay::Layout, lower::Bool, unit::Bool,
                            fa::OpFlag, a, x, n::Int) where {W,C}
    s = 1
    while s + C - 1 <= n
        trmv_dot_group!(Val(W), Val(C), lay, lower, unit, fa, a, x, n, s)
        s += C
    end
    while s <= n
        trmv_dot_group!(Val(W), Val(1), lay, lower, unit, fa, a, x, n, s)
        s += 1
    end
    return nothing
end

# The elements at positions s, ..., s + C - 1, computed from the values of x
# they read, then stored. Element c reads rows c + 1, ..., n of column c of A
# for an upper and rows 1, ..., c - 1 for a lower triangular op(A).
@inline function trmv_dot_group!(::Val{W}, ::Val{C}, lay::Layout, lower::Bool, unit::Bool,
                                 fa::OpFlag, a, x, n::Int, s::Int) where {W,C}
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    firsts = map(c -> lower ? 1 : c + 1, cols)
    lengths = map(c -> lower ? c - 1 : n - c, cols)
    sums = trmv_dot_sums(Val(W), lay, fa, a, x, cols, firsts, lengths)
    return trmv_dot_store!(fa, unit, a, x, cols, sums)
end
@inline function trmv_dot_store!(fa::OpFlag, unit::Bool, a, x, cols::Tuple, sums::Tuple)
    C = length(cols)
    R = real(eltype(a))
    ys = ntuple(Val(C)) do q
        @inline
        c = cols[q]
        d = unit ? one(R) : op_conj(fa, a[c, c])
        return fma_dot(sums[q], d, @inbounds(x[c]))
    end
    for q in 1:C
        @inbounds x[cols[q]] = ys[q]
    end
    return nothing
end

# The inner products of the parts of columns cols of A that start at rows
# firsts and have the given lengths with the same parts of x: by vectors of W
# lanes from the first row of each part, the vectors that all parts hold in
# one loop with one accumulator each, then the rest of each part's vectors,
# the lanes summed by `hsum`, and the elements after the last full vector of
# each part added one at a time from zero to that sum.
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple) where {W}
    T = eltype(a)
    return trmv_dot_sums(Val(W), lay, fa, a, x, cols, firsts, lengths, T)
end
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{T}) where {W,T<:Real}
    V = Vec{W,T}
    C = length(cols)
    vectors = map(m -> m ÷ W, lengths)
    accs = ntuple(_ -> zero(V), Val(C))
    k = 0
    @inbounds while k < minimum(vectors)
        accs = dot_vectors_step(Val(W), lay, a, x, cols, firsts, k, accs)
        k += 1
    end
    return dot_finish(Val(W), lay, a, x, cols, firsts, lengths, vectors, k, accs)
end
# The vectors of each part from k on, the lane sums and the elements left. A
# function of its own: a closure over the accumulators, which the loop above
# reassigns, would box them.
@inline function dot_finish(::Val{W}, lay::Layout, a, x, cols::Tuple, firsts::Tuple,
                            lengths::Tuple, vectors::Tuple, k::Int,
                            accs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T<:Real}
    V = Vec{W,T}
    C = length(cols)
    return ntuple(Val(C)) do q
        @inline
        acc = accs[q]
        c, f = cols[q], firsts[q]
        @inbounds for kk in k:(vectors[q] - 1)
            i = f + kk * W
            acc = fma(aget(lay, V, a, i, c), vget(lay, V, x, i), acc)
        end
        t = zero(T)
        @inbounds for i in (f + vectors[q] * W):(f + lengths[q] - 1)
            t = fma(a[i, c], x[i], t)
        end
        return hsum(acc) + t
    end
end
@inline function dot_vectors_step(::Val{W}, lay::Layout, a, x, cols::Tuple, firsts::Tuple,
                                  k::Int, accs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,
                                                                                         T<:Real}
    V = Vec{W,T}
    C = length(cols)
    return ntuple(@inline(q -> begin
                              i = firsts[q] + k * W
                              fma(aget(lay, V, a, i, cols[q]), vget(lay, V, x, i), accs[q])
                          end), Val(C))
end
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple,
                               ::Type{Complex{F}}) where {W,F}
    V = Vec{W,F}
    C = length(cols)
    conj_a = Val(fa isa ConjTrans)
    vectors = map(m -> m ÷ W, lengths)
    res = ntuple(_ -> zero(V), Val(C))
    ims = ntuple(_ -> zero(V), Val(C))
    k = 0
    @inbounds while k < minimum(vectors)
        res, ims = dot_vectors_step(Val(W), conj_a, lay, a, x, cols, firsts, k, res, ims)
        k += 1
    end
    return dot_finish(Val(W), lay, fa, a, x, cols, firsts, lengths, vectors, k, res, ims)
end
@inline function dot_finish(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                            firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                            res::Tuple{Vec{W,F},Vararg{Vec{W,F}}},
                            ims::Tuple{Vec{W,F},Vararg{Vec{W,F}}}) where {W,F}
    T = Complex{F}
    V = Vec{W,F}
    C = length(cols)
    conj_a = Val(fa isa ConjTrans)
    return ntuple(Val(C)) do q
        @inline
        sr, si = res[q], ims[q]
        c, f = cols[q], firsts[q]
        @inbounds for kk in k:(vectors[q] - 1)
            i = f + kk * W
            ar, ai = asget(lay, V, a, i, c)
            xr, xi = sget(lay, V, x, i)
            sr, si = split_fma(conj_a, sr, si, ar, ai, xr, xi)
        end
        t = zero(T)
        @inbounds for i in (f + vectors[q] * W):(f + lengths[q] - 1)
            t = fma_dot(t, op_conj(fa, a[i, c]), x[i])
        end
        return complex(hsum(sr), hsum(si)) + t
    end
end
@inline function dot_vectors_step(::Val{W}, conj_a::Val, lay::Layout, a, x, cols::Tuple,
                                  firsts::Tuple, k::Int,
                                  res::Tuple{Vec{W,F},Vararg{Vec{W,F}}},
                                  ims::Tuple{Vec{W,F},Vararg{Vec{W,F}}}) where {W,F}
    V = Vec{W,F}
    C = length(cols)
    pairs = ntuple(@inline(q -> begin
                               i = firsts[q] + k * W
                               ar, ai = asget(lay, V, a, i, cols[q])
                               xr, xi = sget(lay, V, x, i)
                               split_fma(conj_a, res[q], ims[q], ar, ai, xr, xi)
                           end), Val(C))
    return (map(first, pairs), map(last, pairs))
end
