# The blocked kernel of `potrf!`: the composition of the panel, `trsm!` and
# `herk!` over block columns of `nb` columns, on disjoint views of `A`. The
# bits are those of `potrf_reference!` with the same `nb` for every accepted
# inner algorithm: every algorithm of `trsm!` gives the bits of its
# reference, and `herk!` gives the bits of its reference for `k <= kc`,
# which `check_potrf_algorithm` ensures for the block width.

function potrf_kernel!(alg::Blocked, uplo::UpLo, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    lower = uplo isa Lower
    nb = alg.nb
    j0 = 1
    while j0 <= n
        j1 = min(j0 + nb - 1, n)
        info = potrf_block_panel!(uplo, A, j0, j1, alg.panel)
        info == 0 || return info
        j1 == n && break
        block, rest = j0:j1, (j1 + 1):n
        diagonal = view(A, block, block)
        trailing = view(A, rest, rest)
        if lower
            panel = view(A, rest, block)
            compose_trsm!('R', 'L', diagonal, panel, ws, alg.solve)
            compose_herk!('L', 'N', panel, trailing, ws, alg.update)
        else
            panel = view(A, block, rest)
            compose_trsm!('L', 'U', diagonal, panel, ws, alg.solve)
            compose_herk!('U', 'C', panel, trailing, ws, alg.update)
        end
        j0 = j1 + 1
    end
    return 0
end

# The diagonal block of the blocked form. For a matrix of a BLAS type with
# unit-stride columns, by vectors: the upper panel by blocks of rows
# (`potrf_upper_panel!`), the lower one by blocks of columns from
# `LOWER_BLOCK_ORDER` columns (`potrf_lower_panel!`) and by columns below
# it (`potrf_panel_vectors!`); otherwise the scalar panel of the reference.
@inline function potrf_block_panel!(uplo::UpLo, A::AbstractMatrix{T}, j0::Int,
                                    j1::Int) where {T}
    if T <: BlasFloat && layout(A) isa UnitStride
        uplo isa Lower || return potrf_upper_panel!(Val(block_width(T)), A, j0, j1)
        j1 - j0 + 1 >= LOWER_BLOCK_ORDER &&
            return potrf_lower_panel!(Val(block_width(T)), A, j0, j1)
        return potrf_panel_vectors!(Val(panel_width(T)), A, j0, j1)
    end
    return potrf_panel!(uplo, A, j0, j1)
end
# A caller-selected register block changes only scheduling, not association.
# Other panel arguments retain the default selection for compatibility.
@inline potrf_block_panel!(uplo, A, j0, j1, ::Algorithm) =
    potrf_block_panel!(uplo, A, j0, j1)
@inline function potrf_block_panel!(uplo, A::AbstractMatrix{T}, j0, j1,
                                    ::Vectorized{W,1}) where {T,W}
    if T <: BlasFloat && layout(A) isa UnitStride
        return uplo isa Lower ? potrf_lower_panel!(Val(W), A, j0, j1) :
                                potrf_upper_panel!(Val(W), A, j0, j1)
    end
    return potrf_panel!(uplo, A, j0, j1)
end

# The width of the lower panel from which it takes blocks of columns. On a
# Xeon W-2145 with AVX-512 code, the blocks took 0.54 to 0.7 times the time
# of the columns at order 64 and at most 1.07 times from order 32, and up to
# 1.7 times at orders 16 to 28 for the real types. It changes the speed and
# not the bits.
const LOWER_BLOCK_ORDER = 32

# The scalar panel with the elements below each pivot by vectors of W: each
# element starts from its value, subtracts `L[i, p] conj(L[j, p])` for
# increasing p by `fma` on components, as `fma_dot`, and is divided by the
# conjugated pivot as `divide` divides (`left_divide` for a complex type),
# the operations of the scalar panel, so the bits are the same. The terms
# are loaded from the columns by vectors. It solves the columns from jb, the
# earlier ones complete.
@noinline function potrf_panel_vectors!(::Val{W}, A::AbstractMatrix{T}, j0::Int, j1::Int,
                                        jb::Int=j0) where {W,T}
    R = real(T)
    a = ColumnAddress(A)
    GC.@preserve A begin
        @inbounds for j in jb:j1
            s = zero(T)
            for p in j0:(j - 1)
                s = fma_dot(s, a[j, p], conj(a[j, p]))
            end
            d = fma(-one(R), real(s), real(a[j, j]))
            branch_value(d) > 0 || return j
            pivot = T(sqrt(d))
            unsafe_store!(pointer(a, j, j), pivot)
            c = conj(pivot)
            i = j + 1
            while i + PANEL_VECTORS * W - 1 <= j1
                potrf_panel_rows!(Val(W), Val(PANEL_VECTORS), a, i, j, j0, c)
                i += PANEL_VECTORS * W
            end
            while i + W - 1 <= j1
                potrf_panel_rows!(Val(W), Val(1), a, i, j, j0, c)
                i += W
            end
            i <= j1 && potrf_panel_rows!(Val(W), Val(1), a, i, j, j0, c, j1 - i + 1)
        end
    end
    return 0
end
# U vectors of W rows from row i of the lower panel, the first `count` rows
# of one vector with an Int, as U independent chains of the operations of
# one vector (`panel_rows_step`), then divided by the conjugated pivot as
# `divide` divides.
@inline function potrf_panel_rows!(::Val{W}, ::Val{U}, a::ColumnAddress{T}, i::Int, j::Int,
                                   j0::Int, c::T, count=nothing) where {W,U,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(u -> panel_load(V, a, i + (u - 1) * W, j, count)), Val(U))
    for p in j0:(j - 1)
        ts = panel_rows_step(Val(W), ts, a, i, p, panel_broadcast(V, conj(@inbounds(a[j, p]))),
                             count)
    end
    for u in 1:U
        panel_store!(a, i + (u - 1) * W, j, panel_divide(ts[u], c), count)
    end
    return nothing
end
@inline panel_divide(t::Vec{W,T}, c::T) where {W,T<:Real} = t / Vec{W,T}(c)
@inline panel_divide((tr, ti)::Tuple{V,V}, c::Complex) where {V<:Vec} = left_divide(tr, ti, c)

# The lower panel by blocks of W columns, with the operations of the scalar
# panel: each element `L[i, j]` starts from its value, subtracts
# `L[i, p] conj(L[j, p])` for increasing p by `fma` on components, as
# `fma_dot`, and is divided by the conjugated pivot as `divide` divides. In
# each block, the pivot sums and the elements of the diagonal block take the
# terms of the earlier columns as vectors along the rows of the block, in
# registers, and the terms of the block one element at a time, and are
# stored by columns. When a pivot is not positive, the columns of the block
# before it are completed below it by the scalar operations, the state of the
# scalar panel. Otherwise the rows below the block take their terms by
# vectors along the rows, the columns of the block as W independent chains
# (`potrf_lower_rows!`).
@noinline function potrf_lower_panel!(::Val{W}, A::AbstractMatrix{T}, j0::Int,
                                      j1::Int) where {W,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        b = j0
        @inbounds while b <= j1
            e = min(b + W - 1, j1)
            if e - b + 1 == W
                info = potrf_lower_diagonal!(Val(W), a, j0, b, j1)
                info == 0 || return info
                e < j1 && potrf_lower_rows!(Val(W), a, j0, b, j1)
            else
                # The last block, with fewer than W columns and no rows
                # below it, by columns.
                return potrf_panel_vectors!(Val(panel_width(T)), A, j0, j1, b)
            end
            b = e + 1
        end
    end
    return 0
end

# The pivots and the diagonal block of the W columns from b of the lower
# panel; returns 0, or the index of a pivot that is not positive after the
# columns of the block before it are completed down the panel.
@inline function potrf_lower_diagonal!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int,
                                       j1::Int) where {W,T}
    R = real(T)
    s = zero_parts(Val(W), T)
    ts = ntuple(@inline(m -> lower_diagonal_column(Val(W), a, b, m)), Val(W))
    for p in j0:(b - 1)
        x = column_load(Val(W), a, b, p)
        s = lower_pivot_step(s, x)
        ts = lower_steps(ts, negated(x), a, p, b)
    end
    @inbounds for k in 1:W
        j = b + k - 1
        sk = lane(s, k)
        for p in b:(j - 1)
            sk = fma_dot(sk, a[j, p], conj(a[j, p]))
        end
        d = fma(-one(R), real(sk), real(a[j, j]))
        if !(branch_value(d) > 0)
            potrf_lower_scalar!(a, j0, b, j - 1, b + W, j1)
            return j
        end
        pivot = T(sqrt(d))
        unsafe_store!(pointer(a, j, j), pivot)
        c = conj(pivot)
        for m in (k + 1):W
            i = b + m - 1
            t = lane(ts[k], m)
            for p in b:(j - 1)
                t = fma_dot(t, -a[i, p], conj(a[j, p]))
            end
            unsafe_store!(pointer(a, i, j), divide(t, c))
        end
    end
    return 0
end

# The elements of the columns j2, ..., j3 of the lower panel in the rows
# i2, ..., i3 by the scalar operations, from their values, for columns
# whose pivots are stored.
@inline function potrf_lower_scalar!(a::ColumnAddress{T}, j0::Int, j2::Int, j3::Int, i2::Int,
                                     i3::Int) where {T}
    @inbounds for j in j2:j3
        c = conj(a[j, j])
        for i in i2:i3
            t = a[i, j]
            for p in j0:(j - 1)
                t = fma_dot(t, -a[i, p], conj(a[j, p]))
            end
            unsafe_store!(pointer(a, i, j), divide(t, c))
        end
    end
    return nothing
end

# The rows from b + W to j1 of the W columns from b of the lower panel,
# whose pivots and diagonal block are complete, by vectors of W rows and a
# last vector of the rows left.
@inline function potrf_lower_rows!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int,
                                   j1::Int) where {W,T}
    i = b + W
    while i + W - 1 <= j1
        lower_row_block!(Val(W), a, j0, b, i, nothing)
        i += W
    end
    i <= j1 && lower_row_block!(Val(W), a, j0, b, i, j1 - i + 1)
    return nothing
end
# W rows from i, or the first `count`, of the columns of the block from b: a
# chain per column through the earlier columns, then the terms of the block
# and the division by the conjugated pivots.
@inline function lower_row_block!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int, i::Int,
                                  count) where {W,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(m -> panel_load(V, a, i, b + m - 1, count)), Val(W))
    for p in j0:(b - 1)
        ts = lower_steps(ts, negated(panel_load(V, a, i, p, count)), a, p, b)
    end
    solved = lower_block_solve(Val(W), ts, a, b)
    for k in 1:W
        panel_store!(a, i, b + k - 1, solved[k], count)
    end
    return nothing
end

@inline negated(x::Vec) = -x
@inline negated((re, im)::Tuple{V,V}) where {V<:Vec} = (-re, -im)
# The elements of column b + m - 1 in the rows b + m, ..., b + W - 1 of the
# diagonal block, below its diagonal, with zeros in the other lanes, which no
# element reads.
@inline function lower_diagonal_column(::Val{W}, a::ColumnAddress{T}, b::Int,
                                       m::Int) where {W,T}
    j = b + m - 1
    v = ntuple(@inline(k -> k > m ? @inbounds(a[b + k - 1, j]) : zero(T)), Val(W))
    T <: Real && return Vec{W,T}(v)
    return (Vec{W,real(T)}(map(real, v)), Vec{W,real(T)}(map(imag, v)))
end
# The step p of the pivot sums of the rows of a block: `L[j, p] conj(L[j, p])`
# by `fma` on components, as `fma_dot`.
@inline lower_pivot_step(s::Vec, x::Vec) = fma(x, x, s)
@inline lower_pivot_step(s::Tuple{V,V}, x::Tuple{V,V}) where {V<:Vec} =
    split_fma(Val(false), s[1], s[2], x[1], x[2], x[1], -x[2])
# The step p of the chains of the columns of a block from b: the negated
# rows `xs` of column p times the broadcasts of `conj(L[b + m - 1, p])`.
@inline lower_steps(ts::NTuple{W,Any}, xs, a::ColumnAddress, p::Int, b::Int) where {W} =
    ntuple(@inline(m -> lower_step(ts[m], xs, conj(@inbounds(a[b + m - 1, p])))), Val(W))
@inline lower_step(t::Vec, x::Vec, y::Real) = fma(x, typeof(t)(y), t)
@inline function lower_step(t::Tuple{V,V}, x::Tuple{V,V}, y::Complex) where {V<:Vec}
    return split_fma(Val(false), t[1], t[2], x[1], x[2], V(real(y)), V(imag(y)))
end
# The columns of a block from b, as vectors along the rows: each subtracts the
# terms of the columns before it in the block, the solved columns times the
# broadcasts of `conj(L[j, p])`, and is divided by its conjugated pivot.
@generated function lower_block_solve(::Val{W}, ts::Tuple, a::ColumnAddress{T},
                                      b::Int) where {W,T}
    body = Expr[]
    names = [Symbol(:l, k) for k in 1:W]
    for k in 1:W
        push!(body, :(t = ts[$k]))
        for m in 1:(k - 1)
            push!(body, :(t = lower_step(t, negated($(names[m])),
                                         conj(@inbounds(a[b + $(k - 1), b + $(m - 1)])))))
        end
        push!(body, :($(names[k]) = panel_divide(t, conj(@inbounds(a[b + $(k - 1),
                                                                       b + $(k - 1)])))))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(names...),)
    end
end

# The upper panel by blocks of W rows, with the operations of the scalar
# panel: each element `U[j, i]` starts from its value, subtracts
# `conj(U[p, j]) U[p, i]` for increasing p by `fma` on components, as
# `fma_dot`, and is divided by the conjugated pivot as `divide` divides. In
# each block, the pivots and the elements of the diagonal block are taken by
# rows as in the scalar panel. When a pivot is not positive, the rows of the
# block before it are completed across the panel by the scalar operations
# and the later elements keep their values, the state of the scalar panel.
# Otherwise the rows of the block beyond its diagonal block take their terms
# by vectors along the columns (`potrf_upper_rows!`). The terms of the
# earlier blocks are subtracted from them in place, which the rows of the
# block only hold until they are complete. The last rows of a panel of at
# least W rows, fewer than W, take blocks of W / 2, W / 4, ... rows in the
# same way (`potrf_upper_last!`). On a Xeon W-2145 with AVX-512 code the
# blocks of 4 and 2 rows and columns took 0.55 to 0.85 times the time of
# single rows and columns for orders 12 to 63 that are not multiples of 8.
@noinline function potrf_upper_panel!(::Val{W}, A::AbstractMatrix{T}, j0::Int,
                                      j1::Int) where {W,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        b = j0
        @inbounds while b <= j1
            e = min(b + W - 1, j1)
            if e - b + 1 == W
                info = potrf_upper_diagonal!(Val(W), a, j0, b, j1)
                info == 0 || return info
                e < j1 && potrf_upper_rows!(Val(W), a, j0, b, j1)
            else
                # The last block, with fewer than W rows and no columns
                # beyond it: after a block of W rows, blocks of halving
                # width, and the rows one at a time for a panel of fewer
                # than W rows, which took up to 1.4 times as long by blocks.
                b > j0 && return potrf_upper_last!(Val(W ÷ 2), A, j0, b, j1)
                return potrf_upper_single_rows!(a, j0, b, j1)
            end
            b = e + 1
        end
    end
    return 0
end

# The rows from b to j1 of the upper panel, fewer than 2W: a block of W rows
# when W rows remain, then the rows left by blocks of W / 2 rows, and the
# last rows by the scalar operations. The blocks of earlier rows that a block
# reads have whole multiples of its rows, so it takes their terms in the
# same order. Blocks of 2 rows serve complex types only: on a Xeon W-2145 a
# real type took 0.79 to 0.99 times as long without them and a complex type
# 1.02 to 1.06 times as long, at orders 2 to 63. A function of its own, which
# kept the panel of orders that are multiples of W at its time, with the
# address of `A`, whose unit row stride is then a constant.
@noinline function potrf_upper_last!(::Val{W}, A::AbstractMatrix, j0::Int, b::Int,
                                     j1::Int) where {W}
    a = ColumnAddress(A)
    GC.@preserve A begin
        return potrf_upper_tail!(Val(W), a, j0, b, j1)
    end
end
@inline function potrf_upper_tail!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int,
                                   j1::Int) where {W,T}
    if (W >= 4 || W == 2 && T <: Complex) && b + W - 1 <= j1
        info = potrf_upper_diagonal!(Val(W), a, j0, b, j1)
        info == 0 || return info
        b + W - 1 < j1 && potrf_upper_rows!(Val(W), a, j0, b, j1)
        b += W
    end
    W >= 4 && return potrf_upper_tail!(Val(W ÷ 2), a, j0, b, j1)
    return potrf_upper_single_rows!(a, j0, b, j1)
end
# The rows b, ..., j1 of the upper panel one at a time, the last ones of the
# panel, by the scalar operations.
@inline function potrf_upper_single_rows!(a::ColumnAddress{T}, j0::Int, b::Int,
                                          j1::Int) where {T}
    R = real(T)
    @inbounds for j in b:j1
        s = zero(T)
        for p in j0:(j - 1)
            s = fma_dot(s, conj(a[p, j]), a[p, j])
        end
        d = fma(-one(R), real(s), real(a[j, j]))
        branch_value(d) > 0 || return j
        pivot = T(sqrt(d))
        unsafe_store!(pointer(a, j, j), pivot)
        potrf_upper_scalar!(a, j0, j, j, j + 1, j1)
    end
    return 0
end

# The pivots and the diagonal block of the W rows from b of the upper panel;
# returns 0, or the index of a pivot that is not positive after the rows of
# the block before it are completed across the panel. The pivot sums and the
# elements of the block take the terms of the earlier blocks of rows as
# vectors along the columns of the block, in registers, and the terms of
# the block one element at a time, so that the block is stored only as its
# rows complete.
@inline function potrf_upper_diagonal!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int,
                                       j1::Int) where {W,T}
    R = real(T)
    s = zero_parts(Val(W), T)
    ts = ntuple(@inline(m -> diagonal_column(Val(W), a, b, m)), Val(W))
    for pb in j0:W:(b - 1)
        us = transposed_block(Val(W), a, pb, b)
        s = pivot_steps(s, us)
        xs = map(negated_conj, us)
        ts = diagonal_steps(ts, xs, a, pb, b)
    end
    @inbounds for k in 1:W
        j = b + k - 1
        sk = lane(s, k)
        for p in b:(j - 1)
            sk = fma_dot(sk, conj(a[p, j]), a[p, j])
        end
        d = fma(-one(R), real(sk), real(a[j, j]))
        if !(branch_value(d) > 0)
            potrf_upper_scalar!(a, j0, b, j - 1, b + W, j1)
            return j
        end
        pivot = T(sqrt(d))
        unsafe_store!(pointer(a, j, j), pivot)
        c = conj(pivot)
        for m in (k + 1):W
            i = b + m - 1
            t = lane(ts[m], k)
            for p in b:(j - 1)
                t = fma_dot(t, -conj(a[p, j]), a[p, i])
            end
            unsafe_store!(pointer(a, j, i), divide(t, c))
        end
    end
    return 0
end

# The steps of the rows pb, ..., pb + W - 1 on the columns of the diagonal
# block; a function of its own, since a closure over the loop's `ts` would
# box it.
@inline diagonal_steps(ts::NTuple{W,Any}, xs, a::ColumnAddress, pb::Int, b::Int) where {W} =
    ntuple(@inline(m -> upper_column_steps(ts[m], xs, a, pb, b + m - 1)), Val(W))
@inline zero_parts(::Val{W}, ::Type{T}) where {W,T<:Real} = zero(Vec{W,T})
@inline zero_parts(::Val{W}, ::Type{Complex{F}}) where {W,F} = (zero(Vec{W,F}), zero(Vec{W,F}))
# Lane k of a vector or of a pair of vectors of parts.
@inline lane(v::Vec, k::Int) = @inbounds v[k]
@inline lane((re, im)::Tuple{V,V}, k::Int) where {V<:Vec} = @inbounds complex(re[k], im[k])
# The elements of column b + m - 1 in the rows b, ..., b + m - 2 of the
# diagonal block, the upper triangle above its diagonal, with zeros in the
# other lanes, which no element reads.
@inline function diagonal_column(::Val{W}, a::ColumnAddress{T}, b::Int, m::Int) where {W,T}
    i = b + m - 1
    v = ntuple(@inline(k -> k < m ? @inbounds(a[b + k - 1, i]) : zero(T)), Val(W))
    T <: Real && return Vec{W,T}(v)
    return (Vec{W,real(T)}(map(real, v)), Vec{W,real(T)}(map(imag, v)))
end
# The W steps of the pivot sums of the columns of a block from the rows
# `us` of a block of earlier rows: `conj(U[p, j]) U[p, j]` by `fma` on
# components, as `fma_dot`.
@generated function pivot_steps(s, us::NTuple{W,Any}) where {W}
    body = Expr[]
    for l in 1:W
        if s <: Tuple
            push!(body, :(s = split_fma(Val(false), s[1], s[2], us[$l][1], -us[$l][2],
                                        us[$l][1], us[$l][2])))
        else
            push!(body, :(s = fma(us[$l], us[$l], s)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return s
    end
end

# The elements of the rows j2, ..., j3 of the upper panel in the columns
# i2, ..., i3 by the scalar operations, from their values, for rows whose
# pivots are stored.
@inline function potrf_upper_scalar!(a::ColumnAddress{T}, j0::Int, j2::Int, j3::Int, i2::Int,
                                     i3::Int) where {T}
    @inbounds for j in j2:j3
        c = conj(a[j, j])
        for i in i2:i3
            t = a[j, i]
            for p in j0:(j - 1)
                t = fma_dot(t, -conj(a[p, j]), a[p, i])
            end
            unsafe_store!(pointer(a, j, i), divide(t, c))
        end
    end
    return nothing
end

# The W rows from b of the upper panel in the columns from b + W to j1, whose
# pivots and diagonal block are complete. The terms of each earlier block of
# rows pb are subtracted from each column as a vector along the rows, with
# the rows of `-conj(U[pb:pb+W-1, b:b+W-1])` transposed once per block and
# the elements `U[p, i]` broadcast. The terms of the block itself and the
# division take each block of W columns as W vectors along the rows, by the
# transposes of `transposed_block`, then a block of 4 and one of 2 of the
# columns left as W vectors of their width, and a last column one element at
# a time.
@inline function potrf_upper_rows!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int,
                                   j1::Int) where {W,T}
    i0 = b + W
    for pb in j0:W:(b - 1)
        xs = map(negated_conj, transposed_block(Val(W), a, pb, b))
        for i in i0:j1
            t = upper_column_steps(column_load(Val(W), a, b, i), xs, a, pb, i)
            column_store!(a, b, i, t)
        end
    end
    i = i0
    while i + W - 1 <= j1
        rows = transposed_block(Val(W), a, b, i)
        solved = upper_block_solve(Val(W), rows, a, b)
        columns_store!(Val(W), a, b, i, solved)
        i += W
    end
    # The columns left: blocks of 4 and 2 columns as vectors of their width
    # along the columns, then a last column one element at a time.
    if W >= 8 && i + 3 <= j1
        tail_block_solve!(Val(W), Val(4), a, b, i)
        i += 4
    end
    if W >= 4 && i + 1 <= j1
        tail_block_solve!(Val(W), Val(2), a, b, i)
        i += 2
    end
    @inbounds for i in i:j1, j in b:(b + W - 1)
        t = a[j, i]
        for p in b:(j - 1)
            t = fma_dot(t, -conj(a[p, j]), a[p, i])
        end
        unsafe_store!(pointer(a, j, i), divide(t, conj(a[j, j])))
    end
    return nothing
end

# The W rows from b of the w columns from i of the upper panel, w < W, by the
# operations of `upper_block_solve` on W vectors of w lanes along the
# columns, loaded and stored by transposes of squares of w rows.
@inline function tail_block_solve!(::Val{W}, ::Val{w}, a::ColumnAddress, b::Int,
                                   i::Int) where {W,w}
    rows = tail_rows(Val(W), Val(w), a, b, i)
    solved = upper_block_solve(Val(W), rows, a, b)
    tail_store!(Val(W), Val(w), a, b, i, solved)
    return nothing
end
@inline function tail_rows(::Val{W}, ::Val{w}, a::ColumnAddress, b::Int,
                           i::Int) where {W,w}
    squares = ntuple(@inline(c -> transposed_block(Val(w), a, b + (c - 1) * w, i)),
                     Val(W ÷ w))
    return tail_concat(squares...)
end
@inline function tail_store!(::Val{W}, ::Val{w}, a::ColumnAddress, b::Int, i::Int,
                             solved::Tuple) where {W,w}
    for c in 1:(W ÷ w)
        columns_store!(Val(w), a, b + (c - 1) * w, i,
                       ntuple(@inline(k -> solved[(c - 1) * w + k]), Val(w)))
    end
    return nothing
end
@inline tail_concat() = ()
@inline tail_concat(x::Tuple, rest::Tuple...) = (x..., tail_concat(rest...)...)

@inline negated_conj(x::Vec) = -x
@inline negated_conj((re, im)::Tuple{V,V}) where {V<:Vec} = (-re, im)

# Rows r, ..., r + W - 1 of column i, as a vector or a pair of vectors of
# parts, and their store.
@inline column_load(::Val{W}, a::ColumnAddress{T}, r::Int, i::Int) where {W,T<:Real} =
    vload(Vec{W,T}, pointer(a, r, i))
@inline column_load(::Val{W}, a::ColumnAddress{Complex{F}}, r::Int, i::Int) where {W,F} =
    deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, r, i))))
@inline column_store!(a::ColumnAddress{T}, r::Int, i::Int, t::Vec) where {T<:Real} =
    vstore(t, pointer(a, r, i))
@inline column_store!(a::ColumnAddress{Complex{F}}, r::Int, i::Int,
                      (tr, ti)::Tuple{V,V}) where {F,V<:Vec} =
    vstore(interleave(tr, ti), Ptr{F}(pointer(a, r, i)))

# The W steps of the rows pb, ..., pb + W - 1 on column i: the vector factors
# `xs` times the broadcasts of `U[p, i]`, by `fma` on components, as
# `fma_dot`.
@generated function upper_column_steps(t, xs::NTuple{W,Any}, a::ColumnAddress{T}, pb::Int,
                                       i::Int) where {W,T}
    body = Expr[]
    for l in 1:W
        y = :(@inbounds(a[pb + $(l - 1), i]))
        if T <: Complex
            push!(body, :(let y = $y, V = typeof(t[1])
                              t = split_fma(Val(false), t[1], t[2], xs[$l][1], xs[$l][2],
                                            V(real(y)), V(imag(y)))
                          end))
        else
            push!(body, :(t = fma(xs[$l], typeof(t)($y), t)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end

# The rows b, ..., b + W - 1 of a block of W columns, as vectors along the
# rows: each subtracts the terms of the rows before it in the block, the
# broadcasts of `-conj(U[p, j])` times the solved rows, and is divided by
# its conjugated pivot.
@generated function upper_block_solve(::Val{W}, rows::Tuple, a::ColumnAddress{T},
                                      b::Int) where {W,T}
    body = Expr[]
    names = [Symbol(:u, k) for k in 1:W]
    for k in 1:W
        push!(body, :(t = rows[$k]))
        for m in 1:(k - 1)
            x = :(-conj(@inbounds(a[b + $(m - 1), b + $(k - 1)])))
            if T <: Complex
                push!(body, :(let x = $x, V = typeof(t[1])
                                  t = split_fma(Val(false), t[1], t[2], V(real(x)),
                                                V(imag(x)), $(names[m])[1], $(names[m])[2])
                              end))
            else
                push!(body, :(t = fma(typeof(t)($x), $(names[m]), t)))
            end
        end
        c = :(conj(@inbounds(a[b + $(k - 1), b + $(k - 1)])))
        push!(body, T <: Complex ? :($(names[k]) = left_divide(t[1], t[2], $c)) :
                    :($(names[k]) = t / typeof(t)($c)))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(names...),)
    end
end

# The W rows `solved`, vectors along the columns i, ..., i + W - 1, stored in
# these columns by transposes in registers.
@inline function columns_store!(::Val{W}, a::ColumnAddress{T}, r::Int, i::Int,
                                solved::Tuple) where {W,T<:Real}
    cols = transpose_square(Val(W), solved)
    for l in 1:W
        vstore(cols[l], pointer(a, r, i + l - 1))
    end
    return nothing
end
@inline function columns_store!(::Val{W}, a::ColumnAddress{Complex{F}}, r::Int, i::Int,
                                solved::Tuple) where {W,F}
    re = transpose_square(Val(W), map(first, solved))
    im = transpose_square(Val(W), map(last, solved))
    for l in 1:W
        vstore(interleave(re[l], im[l]), Ptr{F}(pointer(a, r, i + l - 1)))
    end
    return nothing
end

# Rows p, ..., p + W - 1 of the columns i, ..., i + W - 1 of `a`, as W
# vectors along the rows, or W pairs of vectors of parts: the columns loaded
# as vectors and transposed in registers.
@inline function transposed_block(::Val{W}, a::ColumnAddress{T}, p::Int,
                                  i::Int) where {W,T<:Real}
    cols = ntuple(@inline(k -> vload(Vec{W,T}, pointer(a, p, i + k - 1))), Val(W))
    return transpose_square(Val(W), cols)
end
@inline function transposed_block(::Val{W}, a::ColumnAddress{Complex{F}}, p::Int,
                                  i::Int) where {W,F}
    cols = ntuple(@inline(k -> deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, i + k - 1))))),
                  Val(W))
    re = transpose_square(Val(W), map(first, cols))
    im = transpose_square(Val(W), map(last, cols))
    return map(tuple, re, im)
end
# The W steps of a block in order: the broadcast factors `xs` times the rows,
# by `fma` on components, as `fma_dot`.
@generated function block_steps(t, rows::NTuple{W,Any}, xs::NTuple{W,Any}) where {W}
    body = Expr[]
    for l in 1:W
        if t <: Tuple
            push!(body, :(t = split_fma(Val(false), t[1], t[2], xs[$l][1], xs[$l][2],
                                        rows[$l][1], rows[$l][2])))
        else
            push!(body, :(t = fma(xs[$l], rows[$l], t)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end

# The composed calls, with the workspace when the caller passed one. The
# conjugate transpose of a real type is its transpose.
@inline function compose_trsm!(side::Char, uplo::Char, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                               ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    trans = T <: Complex ? 'C' : 'T'
    ws === nothing && return trsm!(side, uplo, trans, 'N', one(real(T)), A, B, alg)
    return trsm!(side, uplo, trans, 'N', one(real(T)), A, B, ws, alg)
end
@inline function compose_herk!(uplo::Char, trans::Char, A::AbstractMatrix{T},
                               C::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                               alg::Algorithm) where {T}
    t = trans == 'N' ? 'N' : T <: Complex ? 'C' : 'T'
    ws === nothing && return herk!(uplo, t, -one(real(T)), A, one(real(T)), C, alg)
    return herk!(uplo, t, -one(real(T)), A, one(real(T)), C, ws, alg)
end

# `Tuned()` as an inner algorithm stands for the profile's algorithm of the
# kernel, resolved once at the entry as the kernels resolve it
# (`src/tuned.jl`); a `Tuned` side of a `Sided` solve resolves in `trsm!`.
resolve_tuned(alg::Algorithm, ::Type{T}) where {T} = alg
resolve_tuned(alg::Blocked, ::Type{T}) where {T} =
    Blocked(alg.nb, alg.update isa Tuned ? tuned_algorithm(T) : alg.update,
            alg.solve isa Tuned ? tuned_trsm(T) : alg.solve, alg.panel;
            crossover=alg.crossover)
check_solve_algorithm(::Tuned, A::AbstractMatrix) = nothing

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with the
# defaults of herk! and trsm!, and the reference for other element types.
default_algorithm(::typeof(potrf!), A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_potrf(T)
function default_potrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T))
end

# The rows of a block of the upper panel, the columns of a block of the lower
# one, and the lanes of their vectors. On a Xeon W-2145 with AVX-512 code, 8
# took the least time for every BLAS type at orders 32 to 64 in either
# triangle, and at most 1.1 times the least at order 16 for the upper one; 4
# took up to 1.6 times as long and 16 up to 1.6 times, 2.0 at order 16. With
# AVX2 code, 8 took at most 1.15 times the time of 4 at orders 32 to 64, and
# 1.22 times for the lower Float64 panel at order 32, less than the panels by
# columns. The width changes the speed and not the bits.
block_width(::Type{T}) where {T} = 8
