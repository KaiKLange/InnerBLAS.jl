"""
    InnerBLAS.potri!(uplo, A[, ws][, alg]) -> (A, info)

Overwrite a Cholesky factor from [`potrf!`](@ref) with the selected
triangle of the inverse of the factored matrix. For `uplo = 'U'`, form
`inv(U)*inv(U)ᴴ`; for `'L'`, form `inv(L)ᴴ*inv(L)`. The other triangle is
neither read nor written, and the output diagonal is real. A zero factor
diagonal gives its first index as `info` and leaves A unchanged; otherwise
`info == 0`. An empty matrix returns `(A, 0)`.

The storage and compute type `T` must satisfy
[`factorization_supported`](@ref): Float16, Float32, Float64, their complex
types, or supported real ForwardDiff duals. Dual branches read primal values.
Widening is unsupported.

First apply [`trtri!`](@ref) with a nonunit diagonal to obtain `X`, the
inverse factor. Reference then forms its triangular self-product in LAPACK
LAUUM order. For the upper triangle, visit columns `j` in increasing order,
then entries `i < j` and the diagonal last. Accumulate
`X[i,p]*conj(X[j,p])` from zero for increasing `p >= j` with `fma_dot`.
For the lower triangle, exchange rows and columns and accumulate
`conj(X[p,i])*X[p,j]` for increasing `p >= i`. Keep only the real part
of a diagonal sum.

[`Blocked`](@ref)`(nb, update, solve, panel)` first uses that same algorithm
for TRTRI. Its self-product visits blocks in increasing order. For an upper
factor, multiply the block column above the diagonal by the diagonal
block's adjoint with [`trmm!`](@ref) using `panel`, form the diagonal
block's reference self-product, then add contributions from later columns
with [`gemm!`](@ref) and [`herk!`](@ref) using `update`. The lower case
uses the adjoint operations on block rows. A BySize or Tuned panel is
accepted as in TRTRI.

For reproducible inner algorithms, bits depend on `nb`, the update's
reduction block size `kc`, and for the lower triangle the panel's
vectorized TRMM reduction. Register tiles and the solve algorithm preserve
their reference orders. With a workspace, the lower product of a Float32 or
Float64 matrix with unit-stride columns, a vectorized panel and blocks of at
most 384 columns multiplies each block row by a copy of the adjoint of the
diagonal block in the workspace, with the bits of the product without one. The forward error bound combines the TRTRI residual
with the self-product error; [`rounding_depth`](@ref) supplies its product
depth. See the theory chapter on factorizations, inverses and solves.

Size the optional byte workspace with [`potri_workspace_size`](@ref).
An inner algorithm that requires workspace raises an error without it;
only the right side of a Sided solve is used. A call without an algorithm runs [`Fast`](@ref). The reproducible default is TRTRI's default
algorithm. [`Fast`](@ref) keeps its singularity check and workspace contract,
but for lower Float32/Float64 factors with workspace it can copy diagonal
adjoints and change the product association, and for a BLAS type up to
order 384 it inverts the factor as `trtri!` with `Fast` does, unblocked. A
profile supplies its update, solve and BySize panel algorithms.

Raises `DimensionMismatch` unless A is square, and `ArgumentError` for
invalid flags, offset axes, unsupported types or outer/inner algorithms,
or a missing required or short supplied workspace.
"""
function potri!(uplo::AbstractChar, A::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        dims = (size(A, 1),)
        takes_task_workspace(potri!, alg, dims, A) &&
            return (A, task_workspace_info(potri!, alg, eltype(A), dims, uplo, A))
    end
    return (A, potri_checked!(uplo_flag(uplo), A, nothing, alg))
end
function potri!(uplo::AbstractChar, A::AbstractMatrix)
    return potri!(uplo, A, plain_algorithm(potri!, A))
end
function potri!(uplo::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm=plain_algorithm(potri!, A))
    return (A, potri_checked!(uplo_flag(uplo), A, ws, alg))
end

function potri_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:potri!, A)
    check_written(:potri!, A)
    n = check_square(:potri!, A)
    T = eltype(A)
    factorization_supported(T) || throw_factorization_type(:potri!, T)
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(potri!, alg, T)
    check_potri_algorithm(alg, A)
    ws === nothing && needs_workspace(alg, Val(false)) &&
        throw_factorization_workspace(:potri!, alg)
    ws === nothing || check_workspace(:potri!, ws, potri_workspace_size(T, n, alg))
    n == 0 && return 0
    info = zero_diagonal(A, n)
    info == 0 || return info
    lower = uplo isa Lower
    trtri_kernel!(alg, lower, false, A, n, ws)
    lauum_kernel!(alg, lower, A, n, ws)
    return 0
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
right of the block, and 0 for the reference algorithm. For Float32 and
Float64 with a vectorized panel, more than one block and blocks of at most
384 columns, it also holds the copy of the adjoint of a diagonal block,
`nb^2` elements at a 64-byte boundary, which the lower product takes. The
rules of `gemm_workspace_size` apply, with the checks of `potri!`.
"""
function potri_workspace_size(::Type{T}, n::Integer, alg::Algorithm=plain_algorithm()) where {T}
    n >= 0 || throw_named_workspace_dims(:potri_workspace_size, :n => n)
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(potri!, alg, T)
    check_potri_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    bytes = max(trtri_workspace_size(T, n, alg), lauum_copy_bytes(alg, T, n))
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

# Whether the lower product of `alg` on blocks of order `b` can multiply the
# block row before a diagonal block by a copy of the adjoint of the block,
# as `trmm!('L', 'U', 'N')`, in place of `trmm!('L', 'L', 'T')` on the block,
# with the same bits: for Float32 and Float64 with a vectorized panel, at the
# orders at which the product on the block takes its sums in the reference
# order (`trmm_real_tiles`), as the product on the copy does at every order.
# Both read the same terms from the diagonal on; the copy has the adjoint by
# columns, where the product on the block gathers the rows of the block.
@inline lauum_copies(alg::Blocked, ::Type{T}, b::Integer) where {T} =
    T <: Union{Float32,Float64} && alg.panel isa Vectorized && trmm_real_tiles(T, false, b, 0)
# The bytes of that copy for the order `n`: none for one block.
lauum_copy_bytes(alg::Blocked, ::Type{T}, n::Integer) where {T} =
    n > alg.nb && lauum_copies(alg, T, alg.nb) ? Int(alg.nb)^2 * sizeof(T) + 63 : 0

# The blocked product, the order of LAPACK's lauum, on disjoint views of A.
# With `copied`, or with a workspace where the copy keeps the bits
# (`lauum_copies`) and the columns of A have unit stride, the lower product
# of the block row before a diagonal block takes the copy of the adjoint of
# the block in the workspace.
lauum_kernel!(alg::Blocked, lower::Bool, A::AbstractMatrix, n::Int,
              ws::Union{Workspace,Nothing}) = lauum_blocks!(alg, false, lower, A, n, ws)
function lauum_blocks!(alg::Blocked, copied::Bool, lower::Bool, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    o = one(real(T))
    t = T <: Complex ? 'C' : 'T'
    copied = ws !== nothing &&
             (copied || (lauum_copies(alg, T, min(alg.nb, n)) && layout(A) isa UnitStride))
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, n)
        block, before, after = j0:j1, 1:(j0 - 1), (j1 + 1):n
        b = j1 - j0 + 1
        D = view(A, block, block)
        if lower
            if j0 > 1 && copied
                U, _ = workspace_buffer(T, ws, b, b)
                @inbounds for j in 1:b, i in 1:j
                    U[i, j] = adjoint(D[j, i])
                end
                trmm!('L', 'U', 'N', 'N', o, U, view(A, block, before), alg.panel)
            elseif j0 > 1
                trmm!('L', 'L', t, 'N', o, D, view(A, block, before), alg.panel)
            end
            lauum_block!(true, D, b)
            if j1 < n
                P = view(A, after, block)
                j0 > 1 && compose_product!(t, 'N', P, view(A, after, before),
                                           view(A, block, before), ws, alg.update)
                compose_rank_k!('L', t, P, D, ws, alg.update)
            end
        else
            j0 > 1 && trmm!('R', 'U', t, 'N', o, D, view(A, before, block), alg.panel)
            lauum_block!(false, D, b)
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
# columns with unit stride, by vectors with the same operations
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
# Group independent rows of the lower product without changing each sum's
# arithmetic order. The lane count and group size are shared by all types.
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

Internal lower-triangle POTRI algorithm selected by Fast for Float32 and
Float64 with a workspace. Copy each diagonal block's adjoint into the
workspace before multiplying the preceding block row. The copied layout
changes the product's association under Fast, while retaining `inner`'s
factorization and workspace checks.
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
    b = Int(min(alg.inner.nb, n))
    return max(potri_workspace_size(T, n, alg.inner), b * b * sizeof(T) + 63)
end
rounding_depth(f::typeof(potri!), alg::TransposedLauum, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, alg.inner, T, n)
underflow_weight(f::typeof(potri!), alg::TransposedLauum, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, alg.inner, T, n)

"""
    UnblockedInverse(inner)

Internal POTRI algorithm selected by Fast up to order
`TRTRI_FAST_UNBLOCKED_ORDER` for BLAS types. Invert the factor in one step
with the inversion kernel of the diagonal blocks of `inner`, a `Blocked` or
`TransposedLauum` algorithm, then form the product with `inner`. The checks
and the workspace requirement are those of `inner`.
"""
struct UnblockedInverse{B<:Union{Blocked,TransposedLauum}} <: Algorithm
    inner::B
end
blocked_inverse(alg::Blocked) = alg
blocked_inverse(alg::TransposedLauum) = alg.inner
check_potri_algorithm(alg::UnblockedInverse, A::AbstractMatrix) =
    check_potri_algorithm(alg.inner, A)
needs_workspace(alg::UnblockedInverse, side::Val) = needs_workspace(alg.inner, side)
trtri_kernel!(alg::UnblockedInverse, lower::Bool, unit::Bool, A::AbstractMatrix, n::Int,
              ::Union{Workspace,Nothing}) =
    trtri_kernel!(inversion_panel(blocked_inverse(alg.inner).panel, eltype(A)), lower, unit,
                  A, n, nothing)
lauum_kernel!(alg::UnblockedInverse, lower::Bool, A::AbstractMatrix, n::Int,
              ws::Union{Workspace,Nothing}) = lauum_kernel!(alg.inner, lower, A, n, ws)
potri_workspace_size(::Type{T}, n::Integer, alg::UnblockedInverse) where {T} =
    potri_workspace_size(T, n, alg.inner)
rounding_depth(f::typeof(potri!), alg::UnblockedInverse, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, alg.inner, T, n)
underflow_weight(f::typeof(potri!), alg::UnblockedInverse, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, alg.inner, T, n)

lauum_kernel!(alg::TransposedLauum, lower::Bool, A::AbstractMatrix, n::Int,
              ws::Union{Workspace,Nothing}) =
    lauum_blocks!(alg.inner, true, lower, A, n, ws)
