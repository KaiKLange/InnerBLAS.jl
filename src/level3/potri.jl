"""
    InnerBLAS.potri!(uplo, A[, ws][, alg]) -> (A, info)

Overwrite the triangle `uplo` of `A`, which holds the Cholesky factor of
[`potrf!`](@ref), with that of the inverse of the factored matrix, the
`potri` of LAPACK: for `'U'`, `A = U^H U` and the result is the upper
triangle of `inv(U) inv(U)^H`; for `'L'`, `A = L L^H` and the result is the
lower triangle of `inv(L)^H inv(L)`. The other triangle is not read or
written, and the diagonal of the result is real. `info` is 0 when the
inverse was computed, and otherwise the index of the first diagonal element
of the factor that is exactly zero; `A` is then unchanged.

The element type `T` of `A` must satisfy [`factorization_supported`](@ref):
Float16, Float32, Float64 and their complex types, and with the ForwardDiff
extension real dual numbers of these, whose branches read their values. The
result is the composition of [`trtri!`](@ref)`(uplo, 'N', A, alg)`, which
gives the inverse `X` of the factor, and the product of `X` with its adjoint
in the order of LAPACK's `lauum`, both in `T`. The reference product takes
the columns `j` of the triangle in increasing order for `'U'`, and each
element `i <= j` in increasing `i`, the diagonal last: the sum of
`X[i, p] conj(X[j, p])` over `p >= j`, accumulated from zero with `fma_dot`
in increasing `p`, the diagonal term first, and for the diagonal the real
part of the sum. For `'L'` the order is the adjoint: the rows `i` in
increasing order, and each element `j <= i` in increasing `j`, the diagonal
last, the sum of `conj(X[p, i]) X[p, j]` over `p >= i`.

The blocked algorithm [`Blocked`](@ref)`(nb, update, solve, panel)` takes
`trtri!` with the same algorithm and then the block columns of `nb`
columns in increasing order: for `'U'`, the block column above the
diagonal block is multiplied by the adjoint of the diagonal block of `X`
from the right by [`trmm!`](@ref) with the algorithm `panel`, which may be
a `BySize` or `Tuned()` as for `trtri!`, the diagonal
block becomes the reference product of its block, and with the columns to
the right of the block the product of their rows above the diagonal block
with the adjoint of their rows of the block is added to the block column
by [`gemm!`](@ref) with `β = 1` and the algorithm `update`, and the
product of their rows of the block with its adjoint to the diagonal block
by [`herk!`](@ref) with `β = 1` and `update`. `'L'` takes the adjoints of
these operations on the rows beside the diagonal block. The bits are those
of the composition with the stated inner algorithms: they depend on `nb`,
on the reduction blocks of `update`, `kc` of a packed or by-size
algorithm, and for `'L'` on `panel`, whose vectorized `trmm!` with the
adjoint from the left accumulates in lanes; they do not depend on the
tiles of `update` or on `solve`, which gives the bits of its reference.

The bound is that of the theory, chapter "Factorizations, inverses and
solves": a forward bound of the result from the residual of the inverse
of `trtri!` and the error of the product, whose depth is
[`rounding_depth`](@ref)`(potri!, alg, T, n)`. The workspace holds the
buffers of the composed kernels, [`potri_workspace_size`](@ref) bytes; an
inner algorithm that needs one, such as [`Packed`](@ref), raises an
`ArgumentError` without it, where a [`Sided`](@ref) `solve` counts only its
right side, the side of the solves of `trtri!`. An empty `A` returns
`(A, 0)`. Raises a
`DimensionMismatch` if `A` is not square, and an `ArgumentError` for an
invalid `uplo`, for arrays with offset axes, for an unsupported element
type, for an algorithm other than [`Reference`](@ref) or `Blocked`, for
inner algorithms that the composed kernels do not accept, and for a
workspace of fewer bytes than the query. `alg` defaults to
[`default_algorithm(potri!, A)`](@ref default_algorithm), that of
`trtri!`.
[`Fast`](@ref) selects this default, retaining its singularity preflight,
workspace requirements and arithmetic, except that for `'L'`, Float32 or
Float64 and a workspace it multiplies by copied adjoints of the diagonal
blocks, with other bits; with a profile it takes the profile's algorithms
for `update` and `solve` and its `BySize` as `panel`, with the bits of
`Fast()`.
"""
function potri!(uplo::AbstractChar, A::AbstractMatrix, alg::Algorithm=default_algorithm(potri!, A))
    return potri_checked!(uplo_flag(uplo), A, nothing, alg)
end
function potri!(uplo::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(potri!, A))
    return potri_checked!(uplo_flag(uplo), A, ws, alg)
end

function potri_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:potri!, A)
    n = check_square(:potri!, A)
    T = eltype(A)
    factorization_supported(T) || throw_factorization_type(:potri!, T)
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(potri!, alg, T)
    check_potri_algorithm(alg, A)
    ws === nothing && needs_workspace(alg, Val(false)) &&
        throw_factorization_workspace(:potri!, alg)
    ws === nothing || check_workspace(:potri!, ws, potri_workspace_size(T, n, alg))
    n == 0 && return (A, 0)
    info = zero_diagonal(A, n)
    info == 0 || return (A, info)
    lower = uplo isa Lower
    trtri_kernel!(alg, lower, false, A, n, ws)
    lauum_kernel!(alg, lower, A, n, ws)
    return (A, 0)
end

check_potri_algorithm(::Reference, A::AbstractMatrix) = nothing
function check_potri_algorithm(alg::Blocked, A::AbstractMatrix)
    check_trtri_algorithm(:potri!, alg, A)
    check_gemm_algorithm(alg.update, A, A, A)
    check_rank_k_algorithm(:potri!, alg.update, A, A)
    return nothing
end
check_potri_algorithm(alg::Algorithm, A::AbstractMatrix) = throw_algorithm(:potri!, alg)

"""
    potri_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `potri!` with the algorithm `alg` can
use for `A` of order `n` and element type `T`: the maximum of
[`trtri_workspace_size`](@ref) and, over the block columns of the
[`Blocked`](@ref) algorithm, of [`gemm_workspace_size`](@ref) and
[`syrk_workspace_size`](@ref) for the products with the columns to the
right of the block, and 0 for the reference algorithm. The rules of
`gemm_workspace_size` apply, with the checks of `potri!`.
"""
function potri_workspace_size(::Type{T}, n::Integer, alg::Algorithm=default_trtri(T)) where {T}
    n >= 0 || throw_named_workspace_dims(:potri_workspace_size, :n => n)
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(potri!, alg, T)
    check_potri_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    bytes = trtri_workspace_size(T, n, alg)
    n = Int(n)
    j0 = 1
    while j0 <= n
        j1 = block_end(j0, alg.nb, n)
        b, k = j1 - j0 + 1, n - j1
        if k > 0
            bytes = max(bytes, gemm_workspace_size(T, j0 - 1, b, k, alg.update),
                        gemm_workspace_size(T, b, j0 - 1, k, alg.update),
                        syrk_workspace_size(T, b, k, alg.update))
        end
        j1 == n && break
        j0 = j1 + 1
    end
    return bytes
end

"""
    lauum_kernel!(alg, lower, A, n, ws)

Overwrite the triangle of the inverse `X` of a Cholesky factor in the
nonempty `A` of order `n` with that of `X X^H` (upper) or `X^H X` (lower).
Methods are defined per algorithm; the reference is in
`src/reference/potri.jl`.
"""
function lauum_kernel! end

# The blocked product, the order of LAPACK's lauum, on disjoint views of A.
function lauum_kernel!(alg::Blocked, lower::Bool, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    o = one(real(T))
    t = T <: Complex ? 'C' : 'T'
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, n)
        block, before, after = j0:j1, 1:(j0 - 1), (j1 + 1):n
        D = view(A, block, block)
        if lower
            j0 > 1 && trmm!('L', 'L', t, 'N', o, D, view(A, block, before), alg.panel)
            lauum_block!(true, D, j1 - j0 + 1)
            if j1 < n
                P = view(A, after, block)
                j0 > 1 && compose_product!(t, 'N', P, view(A, after, before),
                                           view(A, block, before), ws, alg.update)
                compose_rank_k!('L', t, P, D, ws, alg.update)
            end
        else
            j0 > 1 && trmm!('R', 'U', t, 'N', o, D, view(A, before, block), alg.panel)
            lauum_block!(false, D, j1 - j0 + 1)
            if j1 < n
                P = view(A, block, after)
                j0 > 1 && compose_product!('N', t, view(A, before, after), P,
                                           view(A, before, block), ws, alg.update)
                compose_rank_k!('U', 'N', P, D, ws, alg.update)
            end
        end
        j0 = j1 + 1
    end
    return nothing
end

# The reference product of a diagonal block. For a matrix of a BLAS type with
# unit-stride columns, by vectors with the same operations
# (`lauum_upper_vectors!`, `lauum_lower_vectors!`); otherwise the scalar
# reference.
@inline function lauum_block!(lower::Bool, A::AbstractMatrix{T}, n::Int) where {T}
    if T <: BlasFloat && layout(A) isa UnitStride
        lower && return lauum_lower_vectors!(Val(LAUUM_LOWER_ORDER), Val(LAUUM_LOWER_ORDER),
                                             A, n)
        return lauum_upper_vectors!(Val(panel_width(T)), Val(lauum_group(T)), A, n)
    end
    return lauum_kernel!(Reference(), lower, A, n, nothing)
end
# The columns that a step of the upper product takes at once: independent
# chains of `fma` that hide its latency. They change the speed and not the
# bits.
lauum_group(::Type{T}) where {T} = T <: Complex ? 4 : 8
# The lanes and the rows of a group of the lower product, for every type. On
# a Xeon W-2145 at order 64, groups of 4 rows took 1.4 times as long,
# and vectors of 16 lanes of Float32 1.1 times.
const LAUUM_LOWER_ORDER = 8

# The upper reference product by groups of G columns, each group by vectors
# of W rows: element (i, j) is the lane of row i in the chain of column j,
# which takes the terms `X[i, p] conj(X[j, p])` for increasing p from j by
# `fma` on components, as `fma_dot`, from zero, and stores the real part on
# the diagonal. The vectors of a group end at its last column, so the
# vector that holds the rows of the group, which every vector of the group
# reads, is the last one taken and stored. A vector reads the columns of
# the group and beyond, which the earlier groups do not write, and rows of
# the upper triangle only. The columns after the last full group are taken
# one at a time.
@noinline function lauum_upper_vectors!(::Val{W}, ::Val{G}, A::AbstractMatrix{T},
                                        n::Int) where {W,G,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        j = 1
        while j <= n
            if j + G - 1 <= n
                lauum_upper_group!(Val(W), Val(G), a, j, n)
                j += G
            else
                lauum_upper_group!(Val(W), Val(1), a, j, n)
                j += 1
            end
        end
    end
    return nothing
end
@inline function lauum_upper_group!(::Val{W}, ::Val{G}, a::ColumnAddress, j::Int,
                                    n::Int) where {W,G}
    e = j + G - 1
    top = (e - 1) % W + 1
    top < W && lauum_upper_rows!(Val(W), Val(G), a, 1, top, j, n)
    i = top < W ? top + 1 : 1
    while i <= e
        lauum_upper_rows!(Val(W), Val(G), a, i, nothing, j, n)
        i += W
    end
    return nothing
end
# The W rows from row i, or the first `count`, of the G columns from j.
@inline function lauum_upper_rows!(::Val{W}, ::Val{G}, a::ColumnAddress{T}, i::Int, count,
                                   j::Int, n::Int) where {W,G,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(_ -> zero_parts(Val(W), T)), Val(G))
    rows = count === nothing ? W : count
    # Column j + k - 1 takes the steps from p = j + k - 1, and step p reads
    # the rows up to p.
    for p in j:(j + G - 2)
        x = panel_load(V, a, i, p, min(rows, p - i + 1))
        ts = lauum_steps(Val(G), ts, x, a, j, p, p - j + 1)
    end
    for p in (j + G - 1):n
        ts = lauum_steps(Val(G), ts, panel_load(V, a, i, p, count), a, j, p, G)
    end
    for k in 1:G
        c = j + k - 1
        m = min(rows, c - i + 1)
        m > 0 && panel_store!(a, i, c, lauum_diagonal(Val(W), ts[k], c - i + 1),
                              m == W ? nothing : m)
    end
    return nothing
end
# Step p of the chains of the first `active` columns of the group.
@inline lauum_steps(::Val{G}, ts::Tuple, x, a::ColumnAddress, j::Int, p::Int,
                    active::Int) where {G} =
    ntuple(Val(G)) do k
        @inline
        k <= active || return ts[k]
        return lauum_step(ts[k], x, panel_broadcast(typeof(first_part(x)),
                                                    conj(@inbounds(a[j + k - 1, p]))))
    end
@inline lauum_step(t::V, x::V, b::V) where {V<:Vec} = fma(x, b, t)
@inline lauum_step((tr, ti)::Tuple{V,V}, (xr, xi)::Tuple{V,V}, (br, bi)::Tuple{V,V}) where {V<:Vec} =
    split_fma(Val(false), tr, ti, xr, xi, br, bi)
@inline first_part(x::Vec) = x
@inline first_part(x::Tuple) = x[1]

# The lower reference product by groups of G rows, each group by vectors of
# W columns: element (i, j) is the lane of column j in the chain of row i,
# which takes the terms `conj(X[p, i]) X[p, j]` for increasing p from i by
# `fma` on components, as `fma_dot`, from zero, and stores the real part on
# the diagonal. The rows of `X` are read by transposed blocks of W rows,
# the first from the first row of the group with the elements of the lower
# triangle only, and one element at a time when fewer than W rows are left.
# The vectors of a group end at its last row, as in the upper product, and
# are transposed in registers into vectors of columns for the stores.
@noinline function lauum_lower_vectors!(::Val{W}, ::Val{G}, A::AbstractMatrix{T},
                                        n::Int) where {W,G,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        i = 1
        while i <= n
            if i + G - 1 <= n
                lauum_lower_group!(Val(W), Val(G), a, i, n)
                i += G
            else
                lauum_lower_group!(Val(W), Val(1), a, i, n)
                i += 1
            end
        end
    end
    return nothing
end
@inline function lauum_lower_group!(::Val{W}, ::Val{G}, a::ColumnAddress, i::Int,
                                    n::Int) where {W,G}
    e = i + G - 1
    top = (e - 1) % W + 1
    top < W && lauum_lower_columns!(Val(W), Val(G), a, 1, top, i, n)
    j = top < W ? top + 1 : 1
    while j <= e
        lauum_lower_columns!(Val(W), Val(G), a, j, W, i, n)
        j += W
    end
    return nothing
end
# The W columns from column j, or the first `cols`, of the G rows from i.
@inline function lauum_lower_columns!(::Val{W}, ::Val{G}, a::ColumnAddress{T}, j::Int,
                                      cols::Int, i::Int, n::Int) where {W,G,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(_ -> zero_parts(Val(W), T)), Val(G))
    e = i + G - 1
    # Row i + k - 1 takes the steps from p = i + k - 1, and step p reads the
    # columns up to p.
    if i + W - 1 <= n
        ts = lauum_first_steps(Val(G), ts, lauum_transposed_lower(Val(W), a, i, j, cols), a,
                               i)
        p = i + W
    else
        for p in i:(e - 1)
            x = lauum_row(V, a, p, j, min(cols, p - j + 1))
            ts = lauum_row_steps(Val(G), ts, x, a, i, p, p - i + 1)
        end
        p = e
    end
    while p + W - 1 <= n
        ts = lauum_block_steps(Val(G), ts, lauum_transposed(Val(W), a, p, j, cols), a, i, p)
        p += W
    end
    while p <= n
        ts = lauum_row_steps(Val(G), ts, lauum_row(V, a, p, j, cols), a, i, p, G)
        p += 1
    end
    lauum_lower_store!(Val(W), Val(G), a, ts, i, j, cols)
    return nothing
end
# Step p of the chains of the first `active` rows of the group, with the
# row `x` of `X`.
@inline lauum_row_steps(::Val{G}, ts::Tuple, x, a::ColumnAddress, i::Int, p::Int,
                        active::Int) where {G} =
    ntuple(Val(G)) do k
        @inline
        k <= active || return ts[k]
        return lauum_lower_step(ts[k], panel_broadcast(typeof(first_part(x)),
                                                       conj(@inbounds(a[p, i + k - 1]))), x)
    end
@inline lauum_lower_step(t::V, b::V, x::V) where {V<:Vec} = fma(b, x, t)
@inline lauum_lower_step((tr, ti)::Tuple{V,V}, (br, bi)::Tuple{V,V},
                         (xr, xi)::Tuple{V,V}) where {V<:Vec} =
    split_fma(Val(false), tr, ti, br, bi, xr, xi)
# The W steps of the rows of a transposed block from p, in order.
@generated function lauum_block_steps(::Val{G}, ts, rows::NTuple{W,Any}, a::ColumnAddress,
                                      i::Int, p::Int) where {G,W}
    body = [:(ts = lauum_row_steps(Val(G), ts, rows[$l], a, i, p + $(l - 1), G)) for l in 1:W]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ts
    end
end
# The first `m` elements of row p from column j, zeros after them.
@inline function lauum_row(::Type{Vec{W,F}}, a::ColumnAddress{T}, p::Int, j::Int,
                           m::Int) where {W,F,T}
    v = ntuple(@inline(l -> l <= m ? @inbounds(a[p, j + l - 1]) : zero(T)), Val(W))
    T <: Real && return Vec{W,F}(v)
    return (Vec{W,F}(map(real, v)), Vec{W,F}(map(imag, v)))
end
# Rows p, ..., p + W - 1 of the first `cols` columns from j as W vectors
# along the rows, zeros in the lanes of the other columns.
@inline function lauum_transposed(::Val{W}, a::ColumnAddress{T}, p::Int, j::Int,
                                  cols::Int) where {W,T<:Real}
    V = Vec{W,T}
    cs = ntuple(@inline(l -> l <= cols ? vload(V, pointer(a, p, j + l - 1)) : zero(V)), Val(W))
    return transpose_square(Val(W), cs)
end
@inline function lauum_transposed(::Val{W}, a::ColumnAddress{Complex{F}}, p::Int, j::Int,
                                  cols::Int) where {W,F}
    V = Vec{W,F}
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return (zero(V), zero(V))
        return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, j + l - 1))))
    end
    return map(tuple, transpose_square(Val(W), map(first, cs)),
               transpose_square(Val(W), map(last, cs)))
end
# Rows p, ..., p + W - 1 of the first `cols` columns from j as W vectors
# along the rows, each with the elements of the lower triangle only, zeros
# in the other lanes.
@inline function lauum_transposed_lower(::Val{W}, a::ColumnAddress{T}, p::Int, j::Int,
                                        cols::Int) where {W,T<:Real}
    V = Vec{W,T}
    rs = lane_rows(Val(W), p)
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return zero(V)
        return vload(V, pointer(a, p, j + l - 1), rs >= j + l - 1)
    end
    return transpose_square(Val(W), cs)
end
@inline function lauum_transposed_lower(::Val{W}, a::ColumnAddress{Complex{F}}, p::Int,
                                        j::Int, cols::Int) where {W,F}
    V = Vec{W,F}
    rs2 = Vec{2W,Int}(ntuple(@inline(k -> p + (k - 1) >> 1), Val(2W)))
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return (zero(V), zero(V))
        return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, j + l - 1)),
                                  rs2 >= j + l - 1))
    end
    return map(tuple, transpose_square(Val(W), map(first, cs)),
               transpose_square(Val(W), map(last, cs)))
end
# The W steps of the first transposed block, from the first row i of the
# group: row i + l - 1 is a step of the first min(l, G) rows of the group.
@generated function lauum_first_steps(::Val{G}, ts, rows::NTuple{W,Any}, a::ColumnAddress,
                                      i::Int) where {G,W}
    body = [:(ts = lauum_row_steps(Val(G), ts, rows[$l], a, i, i + $(l - 1), $(min(l, G))))
            for l in 1:W]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ts
    end
end
# The elements of the G rows from i in the first `cols` columns from j, from
# the chains `ts` of the rows, transposed in registers into vectors of the
# columns and stored under the mask of the lower triangle, the real part on
# the diagonal.
@inline function lauum_lower_store!(::Val{W}, ::Val{G}, a::ColumnAddress{T}, ts::Tuple,
                                    i::Int, j::Int, cols::Int) where {W,G,T<:Real}
    V = Vec{W,T}
    cs = transpose_square(Val(W), ntuple(@inline(k -> k <= G ? ts[k] : zero(V)), Val(W)))
    rs = lane_rows(Val(W), i)
    ntuple(Val(W)) do l
        @inline
        c = j + l - 1
        l <= cols && vstore(cs[l], pointer(a, i, c), (rs >= c) & (rs <= i + G - 1))
        return nothing
    end
    return nothing
end
@inline function lauum_lower_store!(::Val{W}, ::Val{G}, a::ColumnAddress{Complex{F}},
                                    ts::Tuple, i::Int, j::Int, cols::Int) where {W,G,F}
    V = Vec{W,F}
    re = transpose_square(Val(W), ntuple(@inline(k -> k <= G ? ts[k][1] : zero(V)), Val(W)))
    im = transpose_square(Val(W), ntuple(@inline(k -> k <= G ? ts[k][2] : zero(V)), Val(W)))
    rs = lane_rows(Val(W), i)
    rs2 = Vec{2W,Int}(ntuple(@inline(k -> i + (k - 1) >> 1), Val(2W)))
    ntuple(Val(W)) do l
        @inline
        c = j + l - 1
        if l <= cols
            v = interleave(re[l], vifelse(rs == c, zero(V), im[l]))
            vstore(v, Ptr{F}(pointer(a, i, c)), (rs2 >= c) & (rs2 <= i + G - 1))
        end
        return nothing
    end
    return nothing
end
# The real part of the sum in lane d, the diagonal, of a complex chain.
@inline lauum_diagonal(::Val{W}, t::Vec, d::Int) where {W} = t
@inline function lauum_diagonal(::Val{W}, (tr, ti)::Tuple{V,V}, d::Int) where {W,V<:Vec}
    return (tr, vifelse(Vec{W,Int}(ntuple(identity, Val(W))) == d, zero(V), ti))
end

# The composed calls with α = 1 and β = 1, with the workspace when the
# caller passed one.
@inline function compose_product!(ta::Char, tb::Char, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                                  C::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                                  alg::Algorithm) where {T}
    o = one(real(T))
    ws === nothing && return gemm!(ta, tb, o, A, B, o, C, alg)
    return gemm!(ta, tb, o, A, B, o, C, ws, alg)
end
@inline function compose_rank_k!(uplo::Char, trans::Char, A::AbstractMatrix{T},
                                 C::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                                 alg::Algorithm) where {T}
    o = one(real(T))
    ws === nothing && return herk!(uplo, trans, o, A, o, C, alg)
    return herk!(uplo, trans, o, A, o, C, ws, alg)
end

default_algorithm(::typeof(potri!), A::AbstractMatrix{T}) where {T<:BlasFloat} = default_trtri(T)
default_algorithm(::typeof(potri!), A::AbstractMatrix) = Reference()

# The depth of the product (theory, chapter "Factorizations, inverses and
# solves"): the reference product of order n has the depth of an inner
# product of n terms from zero, n for a real and 2n for a complex type. For
# Blocked, the largest over the block columns of the depth of the trmm! or
# of the reference product of the block, and the depth of gemm! with the
# columns to the right, which adds the block's sum to the sum of trmm! as
# the term β C with β = 1. The bound of potri! combines this depth with
# that of trtri! with the same algorithm. The underflow weight adds those of
# the same steps.
function rounding_depth(::typeof(potri!), alg::Reference, ::Type{T}, n::Integer) where {T<:Number}
    check_dims(n)
    return rounding_depth(trmv!, Reference(), T, n)
end
function rounding_depth(::typeof(potri!), alg::Blocked, ::Type{T}, n::Integer) where {T<:Number}
    alg = resolve_factorization(potri!, alg, T)
    check_dims(n)
    D = 0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, Int(n))
        b, k = j1 - j0 + 1, Int(n) - j1
        d = max(rounding_depth(potri!, Reference(), T, b), rounding_depth(trmm!, alg.panel, T, b))
        k > 0 && (d += rounding_depth(gemm!, alg.update, T, Int(n), Int(n), k))
        D = max(D, d)
        j0 = j1 + 1
    end
    return D
end

function underflow_weight(::typeof(potri!), alg::Reference, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return underflow_weight(trmv!, Reference(), T, n)
end
function underflow_weight(::typeof(potri!), alg::Blocked, ::Type{T},
                          n::Integer) where {T<:Number}
    alg = resolve_factorization(potri!, alg, T)
    check_dims(n)
    o = one(real(T))
    μ = 0.0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, Int(n))
        b, k = j1 - j0 + 1, Int(n) - j1
        w = max(up(underflow_weight(potri!, Reference(), T, b)),
                up(underflow_weight(trmm!, alg.panel, T, o, b)))
        k > 0 && (w = add_up(w, up(underflow_weight(gemm!, alg.update, T, o, Int(n), Int(n), k))))
        μ = max(μ, w)
        j0 = j1 + 1
    end
    return μ
end

# The product of `Fast` for the lower triangle of a real type
# (`TransposedLauum`): the blocks of the order of `lauum_kernel!` with the
# product of the block row before the diagonal block by the adjoint of the
# block taken as `trmm!('L', 'U', 'N')` on a copy of that adjoint in the
# workspace, in place of `trmm!('L', 'L', 'T')` on the block, whose inner
# products the default keeps in its lane order. The other steps are those of
# the inner `Blocked` algorithm.
"""
    TransposedLauum(inner::Blocked)

The algorithm of `potri!` with `'L'` that [`Fast`](@ref) selects for
Float32 and Float64 with a workspace: `inner` with each diagonal block's
adjoint copied into the workspace for the product of the block row before
it. Internal. On a Xeon W-2145 with AVX-512 code the copy and the product
took 0.17 to 0.40 times the time of the transposed product for blocks of 64
columns; for ComplexF64 it took 1.13 to 1.28 times as long.
"""
struct TransposedLauum{B<:Blocked} <: Algorithm
    inner::B
end
check_potri_algorithm(alg::TransposedLauum, A::AbstractMatrix) =
    check_potri_algorithm(alg.inner, A)
needs_workspace(alg::TransposedLauum, side::Val) = needs_workspace(alg.inner, side)
trtri_kernel!(alg::TransposedLauum, lower::Bool, unit::Bool, A::AbstractMatrix, n::Int,
              ws::Union{Workspace,Nothing}) = trtri_kernel!(alg.inner, lower, unit, A, n, ws)
function potri_workspace_size(::Type{T}, n::Integer, alg::TransposedLauum) where {T}
    b = min(alg.inner.nb, Int(n))
    return max(potri_workspace_size(T, n, alg.inner), b * b * sizeof(T) + 63)
end
rounding_depth(f::typeof(potri!), alg::TransposedLauum, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, alg.inner, T, n)
underflow_weight(f::typeof(potri!), alg::TransposedLauum, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, alg.inner, T, n)

function lauum_kernel!(alg::TransposedLauum, lower::Bool, A::AbstractMatrix{T}, n::Int,
                       ws::Union{Workspace,Nothing}) where {T}
    inner = alg.inner
    lower && ws !== nothing || return lauum_kernel!(inner, lower, A, n, ws)
    o = one(real(T))
    t = T <: Complex ? 'C' : 'T'
    j0 = 1
    while j0 <= n
        j1 = min(j0 + inner.nb - 1, n)
        block, before, after = j0:j1, 1:(j0 - 1), (j1 + 1):n
        b = j1 - j0 + 1
        D = view(A, block, block)
        if j0 > 1
            U, _ = workspace_buffer(T, ws, b, b)
            @inbounds for j in 1:b, i in 1:j
                U[i, j] = adjoint(D[j, i])
            end
            trmm!('L', 'U', 'N', 'N', o, U, view(A, block, before), inner.panel)
        end
        lauum_block!(true, D, b)
        if j1 < n
            P = view(A, after, block)
            j0 > 1 && compose_product!(t, 'N', P, view(A, after, before),
                                       view(A, block, before), ws, inner.update)
            compose_rank_k!('L', t, P, D, ws, inner.update)
        end
        j0 = j1 + 1
    end
    return nothing
end
