# The blocked kernel of `getrf!`: the composition of the panel, `trsm!` and
# `gemm!` over column blocks of `nb` columns, on disjoint views of `A`. The
# bits are those of `getrf_reference!` with the same `nb` for every accepted
# inner algorithm: every algorithm of `trsm!` gives the bits of its
# reference, and `gemm!` gives the bits of its reference for `k <= kc`,
# which `check_getrf_algorithm` ensures for the block width.

function getrf_kernel!(alg::Blocked, A::AbstractMatrix, ipiv::AbstractVector, m::Int, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    k = min(m, n)
    nb = alg.nb
    info = 0
    # The vector panel leaves the interchanges of the columns to its left,
    # which no later step reads, to one pass over those columns at the end.
    deferred = vector_panel(A)
    j0 = 1
    while j0 <= k
        j1 = min(j0 + nb - 1, k)
        info = getrf_block_panel!(A, ipiv, m, n, j0, j1, info, !deferred)
        if j1 < n
            block, right = j0:j1, (j1 + 1):n
            U12 = view(A, block, right)
            compose_unit_trsm!(view(A, block, block), U12, ws, alg.solve)
            j1 < m && compose_gemm!(view(A, (j1 + 1):m, block), U12,
                                    view(A, (j1 + 1):m, right), ws, alg.update)
        end
        j0 = j1 + 1
    end
    deferred && swap_left_rows!(A, ipiv, k, nb)
    return info
end

# The interchanges of the blocks of `nb` columns after the block of each
# column `c`, in the columns of the first `k`: per column the moves of
# `swap_panel_rows!` after every later panel, in the same order, while the
# column is in cache.
function swap_left_rows!(A::AbstractMatrix, ipiv::AbstractVector, k::Int, nb::Int)
    @inbounds for c in 1:k
        for j in (((c - 1) ÷ nb + 1) * nb + 1):k
            p = ipiv[j]
            p == j && continue
            x = A[j, c]
            A[j, c] = A[p, c]
            A[p, c] = x
        end
    end
    return nothing
end

# The composed calls, with the workspace when the caller passed one.
@inline function compose_unit_trsm!(L::AbstractMatrix{T}, B::AbstractMatrix{T},
                                    ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    ws === nothing && return trsm!('L', 'L', 'N', 'U', one(real(T)), L, B, alg)
    return trsm!('L', 'L', 'N', 'U', one(real(T)), L, B, ws, alg)
end
@inline function compose_gemm!(A::AbstractMatrix{T}, B::AbstractMatrix{T}, C::AbstractMatrix{T},
                               ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    ws === nothing && return gemm!('N', 'N', -one(real(T)), A, B, one(real(T)), C, alg)
    return gemm!('N', 'N', -one(real(T)), A, B, one(real(T)), C, ws, alg)
end

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with
# the defaults of gemm! and trsm!, and the reference for other element
# types.
default_algorithm(::typeof(getrf!), A::AbstractMatrix{T},
                  ::AbstractVector{Int}) where {T<:BlasFloat} = default_getrf(T)
function default_getrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T))
end

# The panel of the blocked form. For a matrix of a BLAS type with unit-stride
# columns, the elements on and below the diagonal of each column and the
# division by the pivot run by vectors of rows (`getrf_panel_vectors!`);
# otherwise the scalar panel of the reference.
# With `left = false` the vector panel leaves the rows of the columns to its
# left in place for `swap_left_rows!`.
@inline function getrf_block_panel!(A::AbstractMatrix{T}, ipiv::AbstractVector, m::Int,
                                    n::Int, j0::Int, j1::Int, info::Int,
                                    left::Bool=true) where {T}
    vector_panel(A) &&
        return getrf_panel_vectors!(Val(panel_width(T)), A, ipiv, m, n, j0, j1, info, left)
    return getrf_panel!(A, ipiv, m, n, j0, j1, info)
end
vector_panel(A::AbstractMatrix{T}) where {T} = T <: BlasFloat && layout(A) isa UnitStride

# Update W rows of the panel together, preserving the scalar panel's
# increasing-q subtraction order and its division by the pivot.
#
# Apply each pivot to completed columns immediately. Defer the same swaps
# on a later column until that column is processed, keeping pivot order.
# This avoids repeatedly touching every column of the panel.
#
# The columns run in blocks of W. Before the columns of a block after the
# first, the block takes the deferred swaps of the earlier pivots, its rows
# above the block, and the terms of the earlier columns of the panel in the
# rows from the block, by register tiles of several columns
# (`getrf_panel_prefix!`). Each element keeps its chain in increasing q: the
# later pivots move whole rows, of the earlier columns and of the partial
# sums alike, so the bits are those of a column at a time.
@noinline function getrf_panel_vectors!(::Val{W}, A::AbstractMatrix{T}, ipiv::AbstractVector,
                                        m::Int, n::Int, j0::Int, j1::Int, info::Int,
                                        left::Bool) where {W,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        # The first pivot of the panel that interchanges rows.
        s = j1 + 1
        @inbounds for b in j0:W:j1
            e = min(b + W - 1, j1)
            if b > j0
                swap_panel_rows!(A, ipiv, s, b - 1, b, e)
                for j in b:e
                    getrf_panel_upper!(Val(W), a, j, j0, m, b - 1)
                end
                getrf_panel_prefix!(Val(W), a, j0, b, e, m)
            end
            # The columns of the block from their terms of column b on.
            for j in b:e
                swap_panel_rows!(A, ipiv, max(s, b), j - 1, j, j)
                getrf_panel_upper!(Val(W), a, j, b, m)
                i = j
                while i + PANEL_VECTORS * W - 1 <= m
                    getrf_panel_rows!(Val(W), Val(PANEL_VECTORS), a, i, j, b)
                    i += PANEL_VECTORS * W
                end
                while i + W - 1 <= m
                    getrf_panel_rows!(Val(W), Val(1), a, i, j, b)
                    i += W
                end
                i <= m && getrf_panel_rows!(Val(W), Val(1), a, i, j, b, m - i + 1)
                p = j - 1 + iamax(view(A, j:m, j))
                ipiv[j] = p
                if p != j
                    swap_rows!(A, j, p, j0, j)
                    s = min(s, j)
                end
                pivot = a[j, j]
                if iszero(branch_value(pivot))
                    info == 0 && (info = j)
                else
                    i = j + 1
                    while i + W - 1 <= m
                        getrf_divide_rows!(Val(W), a, i, j, pivot)
                        i += W
                    end
                    i <= m && getrf_divide_rows!(Val(W), a, i, j, pivot, m - i + 1)
                end
            end
        end
        left && swap_panel_rows!(A, ipiv, j0, j1, 1, j0 - 1)
        swap_panel_rows!(A, ipiv, j0, j1, j1 + 1, n)
    end
    return info
end
# The interchanges of rows of the panel of columns j0, ..., j1 in the
# columns c0, ..., c1, column by column, in the order of the panel: the
# moves of the reference, which swaps each pair of rows in every column when
# the panel finds it, along the columns instead of the rows.
function swap_panel_rows!(A::AbstractMatrix, ipiv::AbstractVector, j0::Int, j1::Int, c0::Int,
                          c1::Int)
    @inbounds for c in c0:c1, j in j0:j1
        p = ipiv[j]
        p == j && continue
        x = A[j, c]
        A[j, c] = A[p, c]
        A[p, c] = x
    end
    return nothing
end
# Solve the part of column j above the diagonal in blocks of W rows, the
# blocks from row j0 to row p1, whose terms of the columns before j0 are
# subtracted. Subtract earlier, completed blocks in increasing q, then solve
# the current block in registers. A solved lane may update only later lanes.
# This keeps the scalar panel's arithmetic order and leaves rows beyond the
# block intact.
@inline function getrf_panel_upper!(::Val{W}, a::ColumnAddress{T}, j::Int, j0::Int,
                                    m::Int, p1::Int=j - 1) where {W,T}
    V = Vec{W,real(T)}
    p = j0
    while p <= p1
        rows = min(W, j - p)
        count = p + W - 1 <= m ? nothing : rows
        t0 = panel_load(V, a, p, j, count)
        t = t0
        for q in j0:(p - 1)
            t = panel_rows_step(Val(W), (t,), a, p, q, panel_broadcast(V, @inbounds(a[q, j])),
                                count)[1]
        end
        t = upper_in_block(Val(W), t, a, p, rows, count)
        count === nothing && rows < W && (t = lane_select(lane_mask(Val(W), rows), t, t0))
        panel_store!(a, p, j, t, count)
        p += W
    end
    return nothing
end
# The terms of the rows p, ..., p + rows - 2 of a block on its later rows:
# step l takes lane l of `t`, which is final, broadcast, by `panel_rows_step`
# with column p + l - 1 of `a`, in the lanes after l.
@generated function upper_in_block(::Val{W}, t, a::ColumnAddress{T}, p::Int, rows::Int,
                                   count) where {W,T}
    body = Expr[]
    for l in 1:(W - 1)
        push!(body, quote
            $l < rows || return t
            let b = lane_broadcast(V, t, $l)
                u = panel_rows_step(Val(W), (t,), a, p, p + $(l - 1), b, count)[1]
                t = lane_select(Vec{W,Int}(ntuple(identity, Val(W))) > $l, u, t)
            end
        end)
    end
    return quote
        $(Expr(:meta, :inline))
        V = Vec{W,real(T)}
        $(body...)
        return t
    end
end
@inline lane_broadcast(::Type{V}, t::Vec, l::Int) where {V} = V(@inbounds t[l])
@inline lane_broadcast(::Type{V}, t::Tuple, l::Int) where {V} =
    (V(@inbounds t[1][l]), V(@inbounds t[2][l]))
@inline lane_select(m, x::Vec, y::Vec) = vifelse(m, x, y)
@inline lane_select(m, x::Tuple, y::Tuple) = (vifelse(m, x[1], y[1]), vifelse(m, x[2], y[2]))

# U vectors of W rows from row i, the first `count` rows of one vector with
# an Int: U independent chains, each with the operations of one vector, the
# terms of the columns j0, ..., j - 1.
@inline function getrf_panel_rows!(::Val{W}, ::Val{U}, a::ColumnAddress{T}, i::Int, j::Int,
                                   j0::Int, count=nothing) where {W,U,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(u -> panel_load(V, a, i + (u - 1) * W, j, count)), Val(U))
    for q in j0:(j - 1)
        ts = panel_rows_step(Val(W), ts, a, i, q, panel_broadcast(V, @inbounds(a[q, j])),
                             count)
    end
    for u in 1:U
        panel_store!(a, i + (u - 1) * W, j, ts[u], count)
    end
    return nothing
end
# Step q of the U chains: each subtracts its rows of column q of `a` times
# the broadcast `b`, by `fma` on components with the negated element of `a`,
# the operations of `fma_dot`.
@inline panel_rows_step(::Val{W}, ts::NTuple{U,V}, a::ColumnAddress, i::Int, q::Int, b::V,
                        count) where {W,U,V<:Vec} =
    ntuple(@inline(u -> fma(-panel_load(V, a, i + (u - 1) * W, q, count), b, ts[u])), Val(U))
@inline function panel_rows_step(::Val{W}, ts::NTuple{U,Tuple{V,V}}, a::ColumnAddress, i::Int,
                                 q::Int, (br, bi)::Tuple{V,V}, count) where {W,U,V<:Vec}
    return ntuple(Val(U)) do u
        @inline
        ar, ai = panel_load(V, a, i + (u - 1) * W, q, count)
        return split_fma(Val(false), ts[u][1], ts[u][2], -ar, -ai, br, bi)
    end
end
# The vector, or the vectors of parts, of W rows of column j from row i, all
# rows or the first `count`, zeros after them; the store of the same rows;
# and the broadcast of an element.
@inline panel_load(::Type{V}, a::ColumnAddress{<:Real}, i::Int, j::Int, ::Nothing) where {V} =
    aget(UnitStride(), V, a, i, j)
@inline panel_load(::Type{Vec{W,T}}, a::ColumnAddress{T}, i::Int, j::Int,
                   count::Int) where {W,T<:Real} =
    aget_partial(Val(W), a, i, j, count)
@inline panel_load(::Type{V}, a::ColumnAddress{<:Complex}, i::Int, j::Int,
                   ::Nothing) where {V} =
    asget(UnitStride(), V, a, i, j)
@inline panel_load(::Type{Vec{W,F}}, a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                   count::Int) where {W,F} =
    asget_partial(Val(W), a, i, j, count)
@inline panel_store!(a::ColumnAddress{T}, i::Int, j::Int, t::Vec{W,T}, ::Nothing) where {W,T} =
    store_lanes(t, pointer(a, i, j))
@inline panel_store!(a::ColumnAddress{T}, i::Int, j::Int, t::Vec{W,T}, count::Int) where {W,T} =
    vstore(t, pointer(a, i, j), lane_mask(Val(W), count))
@inline panel_store!(a::ColumnAddress{Complex{F}}, i::Int, j::Int, (tr, ti)::Tuple{V,V},
                     ::Nothing) where {F,V} =
    ysput!(UnitStride(), Contiguous{Complex{F}}(pointer(a, 1, j)), i, tr, ti)
@inline panel_store!(a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                     (tr, ti)::Tuple{Vec{W,F},Vec{W,F}}, count::Int) where {W,F} =
    vstore(interleave(tr, ti), Ptr{F}(pointer(a, i, j)), lane_mask(Val(2W), 2count))
@inline panel_broadcast(::Type{V}, b::Real) where {V} = V(b)
@inline panel_broadcast(::Type{V}, b::Complex) where {V} = (V(real(b)), V(imag(b)))

# The terms of the columns j0, ..., b - 1 of the panel in the rows from b of
# the columns b, ..., e: register tiles of C columns and R vectors of W rows,
# sixteen vectors of sums, which load each element of the earlier columns
# once for C columns. Each sum takes its terms in increasing q with the
# operations of `panel_rows_step`, and the store keeps its value.
@inline function getrf_panel_prefix!(::Val{W}, a::ColumnAddress{T}, j0::Int, b::Int, e::Int,
                                     m::Int) where {W,T}
    C = prefix_columns(Val(W), T)
    R = prefix_rows(Val(W), T)
    c = b
    while c + C - 1 <= e
        getrf_prefix_columns!(Val(W), Val(R), Val(C), a, j0, b, c, m)
        c += C
    end
    while c <= e
        getrf_prefix_columns!(Val(W), Val(1), Val(1), a, j0, b, c, m)
        c += 1
    end
    return nothing
end
@inline prefix_columns(::Val{W}, ::Type{T}) where {W,T} = T <: Complex ? min(W, 8) : min(W, 16)
@inline prefix_rows(::Val{W}, ::Type{T}) where {W,T} =
    max(1, 16 ÷ (prefix_columns(Val(W), T) * (T <: Complex ? 2 : 1)))
@inline function getrf_prefix_columns!(::Val{W}, ::Val{R}, ::Val{C}, a::ColumnAddress{T},
                                       j0::Int, b::Int, c::Int, m::Int) where {W,R,C,T}
    i = b
    while i + R * W - 1 <= m
        getrf_prefix_tile!(Val(W), Val(R), Val(C), a, j0, b, i, c, nothing)
        i += R * W
    end
    while i + W - 1 <= m
        getrf_prefix_tile!(Val(W), Val(1), Val(C), a, j0, b, i, c, nothing)
        i += W
    end
    i <= m && getrf_prefix_tile!(Val(W), Val(1), Val(C), a, j0, b, i, c, m - i + 1)
    return nothing
end
@inline function getrf_prefix_tile!(::Val{W}, ::Val{R}, ::Val{C}, a::ColumnAddress{T}, j0::Int,
                                    b::Int, i::Int, c::Int, count) where {W,R,C,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(k -> ntuple(@inline(r -> panel_load(V, a, i + (r - 1) * W, c + k - 1,
                                                            count)), Val(R))), Val(C))
    for q in j0:(b - 1)
        xs = ntuple(@inline(r -> panel_load(V, a, i + (r - 1) * W, q, count)), Val(R))
        ts = prefix_steps(V, ts, xs, a, q, c)
    end
    for k in 1:C, r in 1:R
        panel_store!(a, i + (r - 1) * W, c + k - 1, ts[k][r], count)
    end
    return nothing
end
# Step q of the sums of a tile: the rows `xs` of column q times the
# broadcast element of row q of each column of the tile.
@inline prefix_steps(::Type{V}, ts::NTuple{C,NTuple{R,Any}}, xs::NTuple{R,Any},
                     a::ColumnAddress, q::Int, c::Int) where {V,C,R} =
    ntuple(@inline(k -> prefix_column_steps(ts[k], xs,
                                            panel_broadcast(V, @inbounds(a[q, c + k - 1])))),
           Val(C))
@inline prefix_column_steps(t::NTuple{R,Any}, xs::NTuple{R,Any}, y) where {R} =
    ntuple(@inline(r -> prefix_step(t[r], xs[r], y)), Val(R))
# One term of `panel_rows_step` on a loaded vector of rows.
@inline prefix_step(t::Vec, x::Vec, y::Vec) = fma(-x, y, t)
@inline prefix_step(t::Tuple{V,V}, (xr, xi)::Tuple{V,V}, (yr, yi)::Tuple{V,V}) where {V<:Vec} =
    split_fma(Val(false), t[1], t[2], -xr, -xi, yr, yi)

# The vectors of rows that the vectorized panels of `getrf!` and `potrf!`
# take at once: independent chains of `fma` that hide its latency. Their
# number changes the speed and not the bits.
const PANEL_VECTORS = 4

# The W rows from row i of column j, or the first `count`, divided by the
# pivot as `divide` divides.
@inline function getrf_divide_rows!(::Val{W}, a::ColumnAddress{T}, i::Int, j::Int, pivot::T,
                                    count=nothing) where {W,T<:Real}
    V = Vec{W,T}
    panel_store!(a, i, j, panel_load(V, a, i, j, count) / V(pivot), count)
    return nothing
end
@inline function getrf_divide_rows!(::Val{W}, a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                                    pivot::Complex{F}, count=nothing) where {W,F}
    V = Vec{W,F}
    panel_store!(a, i, j, left_divide(panel_load(V, a, i, j, count)..., pivot), count)
    return nothing
end
# The lanes of the panels of `getrf!` and of the lower `potrf!`.
panel_width(::Type{T}) where {T} = default_width(T)

"""
    RecursiveGetrf(inner::Blocked)

The algorithm of `getrf!` that [`Fast`](@ref) selects for a BLAS element
type and an `m × n` matrix with `n <= m` and a column count within
`GETRF_FAST_COLUMNS`: the columns split in halves, the left half factored, the right
half updated by the unit lower triangle of the left half (`trsm!` with
`inner.solve`) and the product of the rows below it (`gemm!` with
`inner.update`), then factored, down to blocks of `GETRF_FAST_BASE`
columns, which take the panel of the blocked form. The pivot rule and the
interchanges are those of the blocked form; the order of the sums depends
on the recursion. Internal.
"""
struct RecursiveGetrf{B<:Blocked} <: Algorithm
    inner::B
end

"""
    GETRF_FAST_COLUMNS = 64:128
    GETRF_FAST_BASE = 16

The column counts of a Float32 or Float64 matrix for which Fast selects the
recursive LU, and the maximum width of a recursion leaf. The recursion
stops at a leaf and uses the ordinary panel algorithm. On the Xeon W-2145
the recursion took 0.91 to 1.09 of the time of the blocked default within
these counts, 1.02 to 1.15 for fewer columns and 1.04 to 1.42 for the
complex types, which keep the default. These thresholds choose a schedule;
they do not change pivot selection or the singularity contract.
"""
const GETRF_FAST_COLUMNS = 64:128
const GETRF_FAST_BASE = 16
@inline getrf_recursion(::Type{T}, m::Integer, n::Integer) where {T} =
    T <: Union{Float32,Float64} && n <= m && n in GETRF_FAST_COLUMNS

check_getrf_algorithm(alg::RecursiveGetrf, A::AbstractMatrix) = check_getrf_algorithm(alg.inner, A)
needs_workspace(alg::RecursiveGetrf, side::Val) = needs_workspace(alg.inner, side)
# The products and solves of the recursion have at most m rows and n columns
# and inner dimensions.
function getrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::RecursiveGetrf) where {T}
    bytes = getrf_workspace_size(T, m, n, alg.inner)
    getrf_recursion(T, m, n) || return bytes
    return max(bytes, gemm_workspace_size(T, m, n, n, alg.inner.update),
               trsm_workspace_size(T, 'L', n, n, alg.inner.solve))
end

function getrf_kernel!(alg::RecursiveGetrf, A::AbstractMatrix, ipiv::AbstractVector, m::Int,
                       n::Int, ws::Union{Workspace,Nothing})
    getrf_recursion(eltype(A), m, n) || return getrf_kernel!(alg.inner, A, ipiv, m, n, ws)
    return getrf_recursive!(alg.inner, A, ipiv, m, n, 1, n, 0, ws)
end

# Columns c0, ..., c1, whose rows from c0 hold the updates of the columns
# before c0.
function getrf_recursive!(inner::Blocked, A::AbstractMatrix, ipiv::AbstractVector, m::Int,
                          n::Int, c0::Int, c1::Int, info::Int, ws::Union{Workspace,Nothing})
    c1 - c0 + 1 <= GETRF_FAST_BASE && return getrf_block_panel!(A, ipiv, m, n, c0, c1, info)
    cm = c0 + (c1 - c0 + 1) ÷ 2 - 1
    info = getrf_recursive!(inner, A, ipiv, m, n, c0, cm, info, ws)
    left, right = c0:cm, (cm + 1):c1
    U12 = view(A, left, right)
    compose_unit_trsm!(view(A, left, left), U12, ws, inner.solve)
    compose_gemm!(view(A, (cm + 1):m, left), U12, view(A, (cm + 1):m, right), ws, inner.update)
    return getrf_recursive!(inner, A, ipiv, m, n, cm + 1, c1, info, ws)
end
