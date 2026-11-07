"""
    InnerBLAS.getrf!(A, ipiv[, ws][, alg]) -> (A, ipiv, info)

Overwrite the `m × n` matrix `A` with its LU factorization with partial
pivoting by rows, the `getrf` of LAPACK: `P A = L U` with `L` unit lower
trapezoidal, stored below the diagonal without its unit diagonal, `U`
upper trapezoidal, stored on and above the diagonal, and `P` the
permutation of the row interchanges, recorded in `ipiv` of length
`min(m, n)`: row `j` was interchanged with row `ipiv[j]`, in the order of
the columns, as LAPACK records it. `info` is 0 when every pivot is
nonzero, and otherwise the index of the first column whose pivot is
exactly zero; the factorization then completes with that column of `L`
unscaled, as LAPACK does, and `U` is singular. A NaN pivot is not a zero
pivot: it is divided through, and `info` stays 0.

The element type `T` of `A` must satisfy [`factorization_supported`](@ref):
Float16, Float32, Float64 and their complex types, and with the ForwardDiff
extension real dual numbers of these, whose branches read their values.
`ipiv` holds `Int` indices. The factor is computed in `T` in the stated
order. The reference algorithm takes the columns of `A` in increasing order:
for column `j`, each element of `U` above the diagonal starts at `A[p, j]`
and subtracts the products `L[p, q] U[q, j]` over `q < p` one at a time in
increasing `q` with `fma_dot`, the operations of the reference `trsm!` with
a unit diagonal; each element on and below the diagonal starts at `A[i, j]`
and subtracts `L[i, q] U[q, j]` over `q < j` the same way; the pivot row is
the first row from `j` on whose element has the largest key of
[`iamax`](@ref), the absolute value of a real element or the sum of the
absolute values of the parts of a complex one, and the first NaN if there is
one; rows `j` and the pivot row are interchanged over all `n` columns; and
the elements below the pivot are divided by it with `divide`. For `n > m`,
the columns beyond `m` take the first step only.

The blocked algorithm [`Blocked`](@ref)`(nb, update, solve)` factors the
columns by blocks of `nb`: the panel of a block, its columns over all
rows from the block's first row, in the order above, then the rows of the
block in the columns to its right by [`trsm!`](@ref) with the unit lower
diagonal block and the algorithm `solve`, and the trailing matrix by
[`gemm!`](@ref) with `α = -1`, `β = 1` and the algorithm `update`, which
subtracts the sum of the block's `nb` products from each element as one
term. The bits are those of the same blocks with reference inner kernels
for every `update` and `solve` that `gemm!` and `trsm!` accept, because
`nb` does not exceed the `kc` of a packed `update`; the composition and
the inner algorithms are stated inputs, since the association changes the
values and so can change the pivots. With `nb >= min(m, n)` the blocked
algorithm gives the bits of the reference. The composed kernels run on
disjoint views of `A`, which do not alias.

The workspace holds the buffers of the composed kernels,
[`getrf_workspace_size`](@ref) bytes; an inner algorithm that needs one,
such as [`Packed`](@ref), raises an `ArgumentError` without it, where a
[`Sided`](@ref) `solve` counts only its left side, the side of the solves.
An empty
`A` returns `(A, ipiv, 0)`. Raises a `DimensionMismatch` if `ipiv` does not
have `min(m, n)` elements, and an `ArgumentError` for an unsupported
element type of `A` or `ipiv`, for an algorithm other than
[`Reference`](@ref), `Blocked` or `Fast()`, for an `nb` above the `kc` of a packed
`update`, and for a workspace of fewer bytes than the query. `alg`
defaults to [`default_algorithm(getrf!, A, ipiv)`](@ref default_algorithm),
a `Blocked` of [`DEFAULT_FACTORIZATION_NB`](@ref) columns with the default
algorithms of `gemm!` and `trsm!`. The algorithms of a profile,
`Blocked(DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)` with `p` from
[`tuned_profile`](@ref) or [`gemm_profile`](@ref), give the same bits and
take less time where the profile's tiles fill more of the vector registers.
"""
function getrf!(A::AbstractMatrix, ipiv::AbstractVector,
                alg::Algorithm=default_algorithm(getrf!, A, ipiv))
    return getrf_checked!(A, ipiv, nothing, alg)
end
function getrf!(A::AbstractMatrix, ipiv::AbstractVector, ws::Workspace,
                alg::Algorithm=default_algorithm(getrf!, A, ipiv))
    return getrf_checked!(A, ipiv, ws, alg)
end

function getrf_checked!(A::AbstractMatrix, ipiv::AbstractVector, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:getrf!, A, ipiv)
    eltype(ipiv) === Int || throw_pivot_type(eltype(ipiv))
    m, n = size(A)
    k = min(m, n)
    vector_length(ipiv) == k || throw_getrf_dims(m, n, vector_length(ipiv))
    T = eltype(A)
    factorization_supported(T) || throw_factorization_type(:getrf!, T)
    alg = resolve_tuned(factorization_roles(getrf!, alg), T)
    alg = resolve_factorization(getrf!, alg, T)
    check_getrf_algorithm(alg, A)
    ws === nothing && needs_workspace(alg, Val(true)) &&
        throw_factorization_workspace(:getrf!, alg)
    ws === nothing || check_workspace(:getrf!, ws, getrf_workspace_size(T, m, n, alg))
    k == 0 && return (A, ipiv, 0)
    return (A, ipiv, getrf_kernel!(alg, A, ipiv, m, n, ws))
end

@noinline throw_pivot_type(E::Type) =
    throw(ArgumentError("getrf!: ipiv has element type $E; the pivot indices are Int"))
@noinline throw_getrf_dims(m::Int, n::Int, k::Int) =
    throw(DimensionMismatch("getrf!: A has size $m × $n and ipiv has length $k; ipiv must " *
                            "have min(m, n) = $(min(m, n)) elements"))

check_getrf_algorithm(::Reference, A::AbstractMatrix) = nothing
function check_getrf_algorithm(alg::Blocked, A::AbstractMatrix)
    check_native(:getrf!, alg)
    # The vectorized products sum without the blocks of the reference.
    alg.update isa Vectorized && throw_algorithm(:getrf!, alg.update)
    check_gemm_algorithm(alg.update, A, A, A)
    check_solve_algorithm(alg.solve, A)
    kc = block_kc(alg.update)
    alg.nb <= kc || throw_blocked_kc(:getrf!, alg.nb, kc)
    return nothing
end
check_getrf_algorithm(alg::Algorithm, A::AbstractMatrix) = throw_algorithm(:getrf!, alg)

"""
    getrf_workspace_size(T, m, n[, alg]) -> Int

The number of bytes of workspace that `getrf!` with the algorithm `alg` can
use for an `m × n` matrix of element type `T`: the maximum over the column
blocks of the [`Blocked`](@ref) algorithm of the queries of its composed
kernels, [`trsm_workspace_size`](@ref) for the left solve of the block's
rows and [`gemm_workspace_size`](@ref) for the trailing update, and 0 for
the reference algorithm. The rules of `gemm_workspace_size` apply, with the
checks of `getrf!`.
"""
function getrf_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Algorithm=default_getrf(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:getrf_workspace_size, m, n)
    alg = resolve_tuned(factorization_roles(getrf!, alg), T)
    alg = resolve_factorization(getrf!, alg, T)
    check_getrf_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    (m <= typemax(Int) && n <= typemax(Int)) || throw_workspace_dims(:getrf_workspace_size, m, n)
    nb = alg.nb
    k = min(Int(m), Int(n))
    bytes = 0
    j0 = 1
    while j0 <= k
        j1 = min(j0 + nb - 1, k)
        cols = j1 - j0 + 1
        rows, right = Int(m) - j1, Int(n) - j1
        right == 0 && break
        bytes = max(bytes, trsm_workspace_size(T, 'L', cols, right, alg.solve))
        rows == 0 || (bytes = max(bytes, gemm_workspace_size(T, rows, right, cols, alg.update)))
        j0 = j1 + 1
    end
    return bytes
end

"""
    getrf_kernel!(alg, A, ipiv, m, n, ws) -> info

Factor the nonempty `m × n` matrix `A` in place with the pivots in `ipiv`,
and return 0 or the index of the first column whose pivot is zero. Methods
are defined per algorithm. The panel of a block, `getrf_panel!`, is shared
by the reference and the blocked kernels.
"""
function getrf_kernel! end
