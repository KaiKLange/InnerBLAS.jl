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
their reference orders. With a workspace, the lower product of a matrix of a
BLAS type with unit-stride columns and a vectorized panel, and for a real
type blocks of at most 384 columns, multiplies each block row on copies in
the workspace, and that of a Float32 or ComplexF32 matrix with unit-stride
columns takes the diagonal blocks on transposed copies, with the bits of
the product without one. The forward error bound combines the TRTRI residual
with the self-product error; [`rounding_depth`](@ref) supplies its product
depth. See the theory chapter on factorizations, inverses and solves.

Size the optional byte workspace with [`potri_workspace_size`](@ref).
An inner algorithm that requires workspace raises an error without it;
only the right side of a Sided solve is used. A call without an algorithm runs [`Fast`](@ref). The reproducible default is TRTRI's default
algorithm. [`Fast`](@ref) keeps its singularity check and workspace contract,
but for lower Float32/Float64 factors with workspace it multiplies the
block rows on copies at every block size, which can change the product
association, and for a BLAS type up to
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
    plain_kernel_wide(potri!, nothing, (size(A, 1),), A) &&
        return (A, plain_wide_info(potri!, eltype(A), uplo, A))
    return potri!(uplo, A, PLAIN_FAST)
end
function potri!(uplo::AbstractChar, A::AbstractMatrix,
                ws::Workspace)
    plain_kernel_wide(potri!, ws, (size(A, 1),), A) &&
        return (A, plain_wide_info(potri!, eltype(A), uplo, A, ws))
    return potri!(uplo, A, ws, PLAIN_FAST)
end
function potri!(uplo::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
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
right of the block, and 0 for the reference algorithm. For a BLAS type with
a vectorized panel and more than one block, and for a real type blocks of
at most 384 columns, it also holds the copy of a block row that the lower
product takes, `min(n - nb, 64) nb` elements at a 64-byte boundary, and for
Float32 and ComplexF32 the transposed copy of a diagonal block of
`min(n, nb)` columns from the order of `LAUUM_TRANSPOSED_BLOCK`. The
rules of `gemm_workspace_size` apply, with the checks of `potri!`.
"""
potri_workspace_size(::Type{T}, n::Integer) where {T} =
    plain_products_bytes(alg -> potri_workspace_size(T, n, alg), T)
function potri_workspace_size(::Type{T}, n::Integer, alg::Algorithm) where {T}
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

# Whether the lower product of `alg` on blocks of order `b` can take the
# product of the block row before a diagonal block, `trmm!('L', 'L', 'C')`
# with the block, on copies in the workspace with the same bits
# (`lauum_row_product!`): for a BLAS type with a vectorized panel, at the
# orders at which the product on the block takes its sums in the reference
# order, every order for a complex type and those of `trmm_real_tiles` for
# a real one. The products on the copies take them in that order at every
# order.
@inline lauum_copies(alg::Blocked, ::Type{T}, b::Integer) where {T} =
    is_blas_type(T) && alg.panel isa Vectorized && (T <: Complex || trmm_real_tiles(T, false, b, 0))
"""
    LAUUM_ROW_PRODUCT = (order=(Float32=8, Float64=24, ComplexF32=2, ComplexF64=4), columns=64)

The lower product of `potri!` with a workspace takes the block row before a
diagonal block of at least `order` columns, by element type, through its
transpose: at most `columns` columns of the row at a time are copied as
their transpose into the workspace, multiplied from the right by the block,
for a complex type by a copy of its conjugate, and copied back
(`lauum_row_product!`). The copies stay in the cache, and their
number changes the speed and not the bits: on a Xeon W-2145, copies of 64
columns took 0.65 to 0.97 of the time of the product on a copy of the
adjoint of the block at orders 500 to 2000, and copies of 256 columns up to
0.24 more at leading dimensions that are a power of two. A smaller block
of a real type takes the product with a copy of its adjoint from the left,
and one of a complex type the product on the block. The orders are those
from which the copies were faster on that machine with 64 and 128 columns
before the block: they took 0.41 to 0.75 (ComplexF32) and 0.65 to 0.91
(ComplexF64) of the time on the block below 24 columns, and 0.83 to 0.99
(Float32) of the time on the copy of the adjoint from 8 to 23.
"""
const LAUUM_ROW_PRODUCT = (order=(Float32=8, Float64=24, ComplexF32=2, ComplexF64=4),
                           columns=64)
"""
    LAUUM_TRANSPOSED_BLOCK = (Float32=59, Float64=nothing, ComplexF32=27, ComplexF64=nothing)

The order of a diagonal block, by element type, from which the lower
product of `potri!` with a workspace takes the block on a transposed copy,
or `nothing` for a type that takes none:
the transpose of the lower triangle is copied into the workspace, the upper
product runs there by vectors down its columns, and the transpose of the
result is copied back (`lauum_lower_transposed!`). The product on the block
(`lauum_lower_vectors!`) transposes blocks of 8 rows in registers for every
group of rows, in vectors of 8 lanes, where the upper product takes vectors
of 64 bytes. The bits are the same. On a Xeon W-2145 the copy took 0.89 to
0.90 (Float32) and 0.77 to 1.01 (ComplexF32) of the time on the block from
these orders to 64, and 1.05 to 1.5 times for Float64 and ComplexF64.
"""
const LAUUM_TRANSPOSED_BLOCK = (Float32=59, Float64=nothing, ComplexF32=27,
                                ComplexF64=nothing)
function lauum_block_copies(::Type{T}, b::Integer) where {T}
    is_blas_type(T) || return false
    least = type_entry(LAUUM_TRANSPOSED_BLOCK, T)
    return least !== nothing && b >= least
end
# The bytes of the copies for the order `n` and blocks of `nb` columns: none
# for one block, and otherwise `nb` rows of the columns of one copy. A block
# of `b <= nb` columns has at least `b` columns before it and at most
# `n - b`, so that this holds the copy of every block row, and the copy of
# the adjoint of a block below the order of `LAUUM_ROW_PRODUCT`. A complex
# type adds the copy of the conjugate of a block.
function lauum_row_bytes(::Type{T}, nb::Integer, n::Integer) where {T}
    n > nb || return 0
    columns = min(Int128(n) - nb, LAUUM_ROW_PRODUCT.columns)
    total = bytes_product(columns, nb, sizeof(T)) + 63
    T <: Complex && (total += bytes_product(nb, nb, sizeof(T)) + 63)
    total <= typemax(Int) || throw_named_workspace_dims(:potri_workspace_size, :n => n)
    return Int(total)
end
# The bytes of the transposed copy of the largest diagonal block, of
# `min(n, nb)` columns, where the lower product takes one
# (`LAUUM_TRANSPOSED_BLOCK`).
function lauum_block_bytes(::Type{T}, nb::Integer, n::Integer) where {T}
    b = min(n, nb)
    lauum_block_copies(T, b) || return 0
    total = bytes_product(b, b, sizeof(T)) + 63
    total <= typemax(Int) || throw_named_workspace_dims(:potri_workspace_size, :n => n)
    return Int(total)
end
lauum_copy_bytes(alg::Blocked, ::Type{T}, n::Integer) where {T} =
    max(lauum_copies(alg, T, alg.nb) ? lauum_row_bytes(T, alg.nb, n) : 0,
        lauum_block_bytes(T, alg.nb, n))

# The product of the block row `A[block, before]` with the adjoint of the
# lower triangular diagonal block `D` from the left, on copies in the
# workspace, with the bits of `trmm!('L', 'L', 'C', 'N', 1, D, ·, panel)` in
# the reference order. Element `(i, j)` of that product is the sum of
# `conj(D[p, i]) B[p, j]` for increasing `p >= i`. For a block of at least
# the order of `LAUUM_ROW_PRODUCT` columns, the transpose `W` of some columns
# of the row is multiplied from the right by the conjugate `E` of the block,
# `trmm!('R', 'L', 'N')`: element `(j, i)` is the sum of `W[j, p] E[p, i]`,
# the same terms in the same order, by vectors down the columns of `W`,
# where the product from the left takes one short sum per element; the
# copies are transposed in registers. A complex block is copied as its
# conjugate, and the row is not conjugated: the conjugate of a sum of
# conjugated terms has the same value but the other sign of a zero imaginary
# part. A smaller block of a real type is copied as its adjoint and
# multiplied from the left, `trmm!('L', 'U', 'N')`, which reads the adjoint
# by columns; one of a complex type is multiplied on the block.
function lauum_row_product!(panel::Algorithm, A::AbstractMatrix{T}, D::AbstractMatrix{T},
                            block::UnitRange{Int}, before::UnitRange{Int},
                            ws::Workspace) where {T}
    b, N = length(block), length(before)
    o = one(real(T))
    if b >= lauum_row_order(T)
        H = Val(false)
        rows = min(N, LAUUM_ROW_PRODUCT.columns)
        W, rest = workspace_buffer(T, ws, rows, b)
        E = lauum_conjugate(D, rest, b)
        GC.@preserve A ws for q0 in 1:rows:N
            nq = min(rows, N - q0 + 1)
            B = view(A, block, (q0 + first(before) - 1):(q0 + first(before) + nq - 2))
            Wq = view(W, 1:nq, 1:b)
            copy_transposed!(H, ColumnAddress(Wq), ColumnAddress(B), nq, b)
            trmm!('R', 'L', 'N', 'N', o, E, Wq, panel)
            copy_transposed!(H, ColumnAddress(B), ColumnAddress(Wq), b, nq)
        end
    elseif T <: Real
        U, _ = workspace_buffer(T, ws, b, b)
        @inbounds for j in 1:b, i in 1:j
            U[i, j] = D[j, i]
        end
        trmm!('L', 'U', 'N', 'N', o, U, view(A, block, before), panel)
    else
        trmm!('L', 'L', 'C', 'N', o, D, view(A, block, before), panel)
    end
    return nothing
end

# The lower triangular block `D` of order `b` for the product from the
# right: `D` for a real type, and for a complex type a copy of the conjugate
# of its lower triangle in the workspace. The columns of `D` have unit
# stride; the copy negates the imaginary components down each column.
@inline lauum_conjugate(D::AbstractMatrix{<:Real}, ws::Workspace, b::Int) = D
function lauum_conjugate(D::AbstractMatrix{T}, ws::Workspace, b::Int) where {T}
    E, _ = workspace_buffer(T, ws, b, b)
    R = real(T)
    GC.@preserve D ws begin
        s0, d0 = Ptr{R}(pointer(D)), Ptr{R}(pointer(E))
        ls, ld = 2 * stride(D, 2), 2 * stride(E, 2)
        for j in 0:(b - 1)
            s = s0 + (j * ls + 2j) * sizeof(R)
            d = d0 + (j * ld + 2j) * sizeof(R)
            @simd ivdep for k in 0:(b - j - 1)
                unsafe_store!(d, unsafe_load(s, 2k + 1), 2k + 1)
                unsafe_store!(d, -unsafe_load(s, 2k + 2), 2k + 2)
            end
        end
    end
    return E
end
lauum_row_order(::Type{T}) where {T} =
    is_blas_type(T) ? type_entry(LAUUM_ROW_PRODUCT.order, T) : 24

# The blocked product, the order of LAPACK's lauum, on disjoint views of A.
# With `copied`, or with a workspace where the copies keep the bits
# (`lauum_copies`) and the columns of A have unit stride, the lower product
# of the block row before a diagonal block runs on copies in the workspace
# (`lauum_row_product!`). With a workspace, the lower product of a diagonal
# block can run on a transposed copy (`lauum_block!`).
lauum_kernel!(alg::Blocked, lower::Bool, A::AbstractMatrix, n::Int,
              ws::Union{Workspace,Nothing}) = lauum_blocks!(alg, false, lower, A, n, ws)
function lauum_blocks!(alg::Blocked, copied::Bool, lower::Bool, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    o = one(real(T))
    t = T <: Complex ? 'C' : 'T'
    copied = ws !== nothing && layout(A) isa UnitStride &&
             (copied || lauum_copies(alg, T, min(alg.nb, n)))
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, n)
        block, before, after = j0:j1, 1:(j0 - 1), (j1 + 1):n
        b = j1 - j0 + 1
        D = view(A, block, block)
        if lower
            if j0 > 1 && copied
                lauum_row_product!(alg.panel, A, D, block, before, ws)
            elseif j0 > 1
                trmm!('L', 'L', t, 'N', o, D, view(A, block, before), alg.panel)
            end
            lauum_block!(true, D, b, ws)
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
# (`lauum_upper_vectors!`, `lauum_lower_vectors!`), the lower product with
# a workspace on a transposed copy from the order of
# `LAUUM_TRANSPOSED_BLOCK` (`lauum_lower_transposed!`); otherwise the
# scalar reference.
@inline function lauum_block!(lower::Bool, A::AbstractMatrix{T}, n::Int,
                              ws::Union{Workspace,Nothing}=nothing) where {T}
    if T <: BlasFloat && layout(A) isa UnitStride
        lower || return lauum_upper_vectors!(Val(panel_width(T)), Val(lauum_group(T)), A, n,
                                             lauum_step)
        ws !== nothing && lauum_block_copies(T, n) && return lauum_lower_transposed!(A, n, ws)
        return lauum_lower_vectors!(Val(LAUUM_LOWER_ORDER), Val(LAUUM_LOWER_ORDER), A, n)
    end
    return lauum_kernel!(Reference(), lower, A, n, nothing)
end
# The lower product of the block `A` of order `n` on a transposed copy.
# With `U` the transpose of `X`, element `(i, j)` of the lower product, the
# sum of `conj(X[p, i]) X[p, j]` for increasing `p >= i`, is the sum of
# `conj(U[i, p]) U[j, p]`: the terms of element `(j, i)` of the upper
# product of `U` in the same order, each with its factors exchanged
# (`lauum_swapped_step`). The copies exchange values only and read and
# write the lower triangle of `A` only.
@noinline function lauum_lower_transposed!(A::AbstractMatrix{T}, n::Int,
                                           ws::Workspace) where {T}
    U, _ = workspace_buffer(T, ws, n, n)
    P = Val(DEFAULT_VECTOR_BYTES ÷ sizeof(T))
    GC.@preserve A ws begin
        a, u = ColumnAddress(A), ColumnAddress(U)
        copy_lower_transposed!(P, u, a, n)
        lauum_upper_vectors!(Val(panel_width(T)), Val(lauum_group(T)), U, n,
                             lauum_swapped_step)
        copy_upper_transposed!(P, a, u, n)
    end
    return nothing
end
# The columns that a step of the upper product takes at once: independent
# chains of `fma` that hide its latency. They change the speed and not the
# bits.
lauum_group(::Type{T}) where {T} = T <: Complex ? 4 : 8
# Group independent rows of the lower product without changing each sum's
# arithmetic order. The lane count and group size are shared by all types.
const LAUUM_LOWER_ORDER = 8
# The lower product of an order with at most this many rows beyond a
# multiple of 8 reads those rows of `X` one element at a time, and of
# another order as one transposed block under a mask. On a Xeon W-2145 the
# block took 1.1 to 1.7 times as long for one and two rows and 0.5 to 1.0
# of the time from three.
const LAUUM_GATHERED_ROWS = 2

# The upper reference product by groups of G columns, each group by vectors
# of W rows: element (i, j) is the lane of row i in the chain of column j,
# which takes the terms `X[i, p] conj(X[j, p])` for increasing p from j by
# `fma` on components, as `fma_dot`, from zero, and stores the real part on
# the diagonal. The vectors of a group end at its last column, so the
# vector that holds the rows of the group, which every vector of the group
# reads, is the last one taken and stored. A vector reads the columns of
# the group and beyond, which the earlier groups do not write, and rows of
# the upper triangle only. The columns after the last full group are taken
# one at a time. `step` is `lauum_step`, or `lauum_swapped_step` for the
# product of a transposed lower block.
@noinline function lauum_upper_vectors!(::Val{W}, ::Val{G}, A::AbstractMatrix{T}, n::Int,
                                        step::S) where {W,G,T,S}
    a = ColumnAddress(A)
    GC.@preserve A begin
        j = 1
        while j <= n
            if j + G - 1 <= n
                lauum_upper_group!(Val(W), Val(G), a, j, n, step)
                j += G
            else
                lauum_upper_group!(Val(W), Val(1), a, j, n, step)
                j += 1
            end
        end
    end
    return nothing
end
@inline function lauum_upper_group!(::Val{W}, ::Val{G}, a::ColumnAddress, j::Int, n::Int,
                                    step::S) where {W,G,S}
    e = j + G - 1
    top = (e - 1) % W + 1
    top < W && lauum_upper_rows!(Val(W), Val(G), a, 1, top, j, n, step)
    i = top < W ? top + 1 : 1
    while i <= e
        lauum_upper_rows!(Val(W), Val(G), a, i, nothing, j, n, step)
        i += W
    end
    return nothing
end
# The W rows from row i, or the first `count`, of the G columns from j.
@inline function lauum_upper_rows!(::Val{W}, ::Val{G}, a::ColumnAddress{T}, i::Int, count,
                                   j::Int, n::Int, step::S) where {W,G,T,S}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(_ -> zero_parts(Val(W), T)), Val(G))
    rows = count === nothing ? W : count
    # Column j + k - 1 takes the steps from p = j + k - 1, and step p reads
    # the rows up to p.
    for p in j:(j + G - 2)
        x = panel_load(V, a, i, p, min(rows, p - i + 1))
        ts = lauum_steps(Val(G), step, ts, x, a, j, p, p - j + 1)
    end
    for p in (j + G - 1):n
        ts = lauum_steps(Val(G), step, ts, panel_load(V, a, i, p, count), a, j, p, G)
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
@inline lauum_steps(::Val{G}, step::S, ts::Tuple, x, a::ColumnAddress, j::Int, p::Int,
                    active::Int) where {G,S} =
    ntuple(Val(G)) do k
        @inline
        k <= active || return ts[k]
        return step(ts[k], x, panel_broadcast(typeof(first_part(x)),
                                              conj(@inbounds(a[j + k - 1, p]))))
    end
@inline lauum_step(t::V, x::V, b::V) where {V<:Vec} = fma(x, b, t)
@inline lauum_step((tr, ti)::Tuple{V,V}, (xr, xi)::Tuple{V,V}, (br, bi)::Tuple{V,V}) where {V<:Vec} =
    split_fma(Val(false), tr, ti, xr, xi, br, bi)
# The step of the lower product, `lauum_lower_step`, with the vector `x` of
# the transposed block in the place of the row of `X` and the broadcast `b`
# of the conjugate in the place of the conjugated element.
@inline lauum_swapped_step(t, x, b) = lauum_lower_step(t, b, x)
@inline first_part(x::Vec) = x
@inline first_part(x::Tuple) = x[1]

# The lower reference product by groups of G rows, each group by vectors of
# W columns: element (i, j) is the lane of column j in the chain of row i,
# which takes the terms `conj(X[p, i]) X[p, j]` for increasing p from i by
# `fma` on components, as `fma_dot`, from zero, and stores the real part on
# the diagonal. The rows of `X` are read by transposed blocks of W rows,
# the first from the first row of the group with the elements of the lower
# triangle only. The vectors of a group end at its last row, as in the
# upper product, and are transposed in registers into vectors of columns
# for the stores. The rows of `X` after the last whole block are read in
# one of two ways, selected once for the order (`LAUUM_GATHERED_ROWS`):
# one element at a time, with one group for each row after the last full
# group; or as one transposed block under a mask, with those rows as one
# group of fewer rows, whose chains take the steps of their rows only.
@noinline function lauum_lower_vectors!(::Val{W}, ::Val{G}, A::AbstractMatrix{T},
                                        n::Int) where {W,G,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        if n % G <= LAUUM_GATHERED_ROWS
            i = 1
            while i + G - 1 <= n
                lauum_lower_group!(Val(W), Val(G), Val(false), a, i, n, nothing)
                i += G
            end
            while i <= n
                lauum_lower_group!(Val(W), Val(1), Val(false), a, i, n, nothing)
                i += 1
            end
        else
            i = 1
            while i + G - 1 <= n
                lauum_lower_group!(Val(W), Val(G), Val(true), a, i, n, nothing)
                i += G
            end
            lauum_lower_group!(Val(W), Val(G), Val(true), a, i, n, n - i + 1)
        end
    end
    return nothing
end
# The group of the G rows from i, or of the `rows < G` last rows. `M` selects
# the transposed block under a mask for the rows that are left.
@inline function lauum_lower_group!(::Val{W}, ::Val{G}, ::Val{M}, a::ColumnAddress, i::Int,
                                    n::Int, rows::Union{Nothing,Int}) where {W,G,M}
    e = i + (rows === nothing ? G : rows) - 1
    top = (e - 1) % W + 1
    top < W && lauum_lower_columns!(Val(W), Val(G), Val(M), a, 1, top, i, n, rows)
    j = top < W ? top + 1 : 1
    while j <= e
        lauum_lower_columns!(Val(W), Val(G), Val(M), a, j, W, i, n, rows)
        j += W
    end
    return nothing
end
# The W columns from column j, or the first `cols`, of the rows of the
# group from i.
@inline function lauum_lower_columns!(::Val{W}, ::Val{G}, ::Val{M}, a::ColumnAddress{T},
                                      j::Int, cols::Int, i::Int, n::Int,
                                      rows::Union{Nothing,Int}) where {W,G,M,T}
    V = Vec{W,real(T)}
    ts = ntuple(@inline(_ -> zero_parts(Val(W), T)), Val(G))
    g = rows === nothing ? G : rows
    e = i + g - 1
    # Row i + k - 1 takes the steps from p = i + k - 1, and step p reads the
    # columns up to p.
    if rows === nothing && i + W - 1 <= n
        ts = lauum_first_steps(Val(G), ts,
                               lauum_transposed_lower(Val(W), a, i, j, cols, nothing), a, i)
        p = i + W
    elseif M
        left = min(W, n - i + 1)
        block = lauum_transposed_lower(Val(W), a, i, j, cols, left)
        for l in 1:left
            ts = lauum_row_steps(Val(G), ts, block[l], a, i, i + l - 1, min(l, g))
        end
        p = i + left
    else
        for q in i:(e - 1)
            x = lauum_row(V, a, q, j, min(cols, q - j + 1))
            ts = lauum_row_steps(Val(G), ts, x, a, i, q, q - i + 1)
        end
        p = e
    end
    while p + W - 1 <= n
        ts = lauum_block_steps(Val(G), ts, lauum_transposed(Val(W), a, p, j, cols, nothing), a,
                               i, p)
        p += W
    end
    if M
        if p <= n
            left = n - p + 1
            block = lauum_transposed(Val(W), a, p, j, cols, left)
            for l in 1:left
                ts = lauum_row_steps(Val(G), ts, block[l], a, i, p + l - 1, g)
            end
        end
    else
        while p <= n
            ts = lauum_row_steps(Val(G), ts, lauum_row(V, a, p, j, cols), a, i, p, g)
            p += 1
        end
    end
    lauum_lower_store!(Val(W), Val(G), a, ts, i, j, cols, g)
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
# along the rows, zeros in the lanes of the other columns. With a number
# `left`, the first `left` rows only are read, and the other vectors are
# zero.
@inline function lauum_transposed(::Val{W}, a::ColumnAddress{T}, p::Int, j::Int, cols::Int,
                                  left::Union{Nothing,Int}) where {W,T<:Real}
    V = Vec{W,T}
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return zero(V)
        left === nothing && return vload(V, pointer(a, p, j + l - 1))
        return vload(V, pointer(a, p, j + l - 1), lane_rows(Val(W), 1) <= left)
    end
    return transpose_square(Val(W), cs)
end
@inline function lauum_transposed(::Val{W}, a::ColumnAddress{Complex{F}}, p::Int, j::Int,
                                  cols::Int, left::Union{Nothing,Int}) where {W,F}
    V = Vec{W,F}
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return (zero(V), zero(V))
        left === nothing &&
            return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, j + l - 1))))
        return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, j + l - 1)),
                                  component_rows(Val(W), 1) <= left))
    end
    return map(tuple, transpose_square(Val(W), map(first, cs)),
               transpose_square(Val(W), map(last, cs)))
end
# The row of each of the two components of the W elements from row p.
@inline component_rows(::Val{W}, p::Int) where {W} =
    Vec{2W,Int}(ntuple(@inline(k -> p + (k - 1) >> 1), Val(2W)))
# Rows p, ..., p + W - 1 of the first `cols` columns from j as W vectors
# along the rows, each with the elements of the lower triangle only, zeros
# in the other lanes. With a number `left`, the first `left` rows only are
# read.
@inline function lauum_transposed_lower(::Val{W}, a::ColumnAddress{T}, p::Int, j::Int,
                                        cols::Int, left::Union{Nothing,Int}) where {W,T<:Real}
    V = Vec{W,T}
    rs = lane_rows(Val(W), p)
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return zero(V)
        left === nothing && return vload(V, pointer(a, p, j + l - 1), rs >= j + l - 1)
        return vload(V, pointer(a, p, j + l - 1), (rs >= j + l - 1) & (rs < p + left))
    end
    return transpose_square(Val(W), cs)
end
@inline function lauum_transposed_lower(::Val{W}, a::ColumnAddress{Complex{F}}, p::Int,
                                        j::Int, cols::Int,
                                        left::Union{Nothing,Int}) where {W,F}
    V = Vec{W,F}
    rs2 = component_rows(Val(W), p)
    cs = ntuple(Val(W)) do l
        @inline
        l <= cols || return (zero(V), zero(V))
        left === nothing &&
            return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, j + l - 1)),
                                      rs2 >= j + l - 1))
        return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, p, j + l - 1)),
                                  (rs2 >= j + l - 1) & (rs2 < p + left)))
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
# The elements of the `rows` rows from i in the first `cols` columns from j,
# from the chains `ts` of the rows, transposed in registers into vectors of the
# columns and stored under the mask of the lower triangle, the real part on
# the diagonal.
@inline function lauum_lower_store!(::Val{W}, ::Val{G}, a::ColumnAddress{T}, ts::Tuple,
                                    i::Int, j::Int, cols::Int, rows::Int) where {W,G,T<:Real}
    V = Vec{W,T}
    cs = transpose_square(Val(W), ntuple(@inline(k -> k <= G ? ts[k] : zero(V)), Val(W)))
    rs = lane_rows(Val(W), i)
    ntuple(Val(W)) do l
        @inline
        c = j + l - 1
        l <= cols && vstore(cs[l], pointer(a, i, c), (rs >= c) & (rs <= i + rows - 1))
        return nothing
    end
    return nothing
end
@inline function lauum_lower_store!(::Val{W}, ::Val{G}, a::ColumnAddress{Complex{F}},
                                    ts::Tuple, i::Int, j::Int, cols::Int,
                                    rows::Int) where {W,G,F}
    V = Vec{W,F}
    re = transpose_square(Val(W), ntuple(@inline(k -> k <= G ? ts[k][1] : zero(V)), Val(W)))
    im = transpose_square(Val(W), ntuple(@inline(k -> k <= G ? ts[k][2] : zero(V)), Val(W)))
    rs = lane_rows(Val(W), i)
    rs2 = component_rows(Val(W), i)
    ntuple(Val(W)) do l
        @inline
        c = j + l - 1
        if l <= cols
            v = interleave(re[l], vifelse(rs == c, zero(V), im[l]))
            vstore(v, Ptr{F}(pointer(a, i, c)), (rs2 >= c) & (rs2 <= i + rows - 1))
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
# product of the block row before the diagonal block on copies in the
# workspace (`lauum_row_product!`) at every block size and panel, in place
# of `trmm!('L', 'L', 'T')` on the block, whose inner products the default
# keeps in its lane order beyond order 384. The other steps are those of
# the inner `Blocked` algorithm.
"""
    TransposedLauum(inner::Blocked)

Internal lower-triangle POTRI algorithm selected by Fast for Float32 and
Float64 with a workspace. Multiply each block row before a diagonal block
on copies in the workspace, at every block size. The copies change the
product's association under Fast where the default keeps the product on
the block, while retaining `inner`'s factorization and workspace checks.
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
    return max(potri_workspace_size(T, n, alg.inner), lauum_row_bytes(T, alg.inner.nb, n))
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
