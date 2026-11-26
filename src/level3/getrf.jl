"""
    InnerBLAS.getrf!(A, ipiv[, ws][, alg]) -> (A, ipiv, info)

Overwrite the `m × n` matrix `A` with the partial-pivoted LU factors
`P*A = L*U`. Store the unit lower trapezoidal `L` below the diagonal,
without its implicit diagonal, and the upper trapezoidal `U` on and above
it. `ipiv` contains `min(m,n)` Int entries: in column order, exchange row
`j` with row `ipiv[j]` to form `P`, as in LAPACK.

`info == 0` means every pivot is nonzero. Otherwise, it records the first
exactly zero pivot; factorization continues with that column of L unscaled
and a singular U. A NaN pivot is divided through and does not set `info`.
An empty matrix returns `(A, ipiv, 0)`.

The storage and compute type `T` must satisfy
[`factorization_supported`](@ref): Float16, Float32, Float64, their complex
types, or supported real ForwardDiff duals. Dual branches read primal values.
The factorization does not support widening.

Reference processes columns in order. For column `j`, solve the entries of
U above the diagonal by subtracting `L[p,q]*U[q,j]` for increasing `q < p`,
starting at `A[p,j]`. Update entries on and below the diagonal similarly
with increasing `q < j`. Both use `fma_dot` in reference TRSM order. Select
the first row at or below `j` with the largest [`iamax`](@ref) key, or the
first NaN: absolute value for real elements, sum of component absolute values
for complex ones. Exchange the pivot rows across every column, then divide
the entries below the pivot with `divide`. For `n > m`, the remaining
columns only need the U solve.

[`Blocked`](@ref)`(nb, update, solve)` factors panels of `nb` columns in
the same panel order, solves the block row to the right with
[`trsm!`](@ref) using `solve`, and updates the trailing matrix with
[`gemm!`](@ref) using `update`, `α = -1` and `β = 1`. Each block's inner
sum is subtracted as one term. The block width changes association and can
change pivot choices. Reproducible inner algorithms preserve the reference
composition for the same blocks; `nb` must not exceed a packed update's
`kc`. With `nb >= min(m,n)`, Blocked gives Reference's bits. Its `panel`
field does not select a different LU panel. [`Fast`](@ref) runs the default.

Size the optional byte workspace with [`getrf_workspace_size`](@ref).
Composed kernels use disjoint views of A and share workspace in sequence.
An inner Packed algorithm requires a workspace; only the left side of a
Sided solve is used.

Raises `DimensionMismatch` for an incorrect pivot-vector length, and
`ArgumentError` for unsupported types or algorithms, `nb` beyond a packed
update's `kc`, or a missing required or short supplied workspace. A call without an algorithm runs [`Fast`](@ref). The
reproducible default for BLAS element types is Blocked with
[`DEFAULT_FACTORIZATION_NB`](@ref) columns and the default GEMM and TRSM algorithms; other supported types use Reference. Profiles can supply inner
algorithms through `Blocked(DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)`.
"""
function getrf!(A::AbstractMatrix, ipiv::AbstractVector, alg::Algorithm)
    if alg isa Fast
        dims = size(A)
        takes_task_workspace(getrf!, alg, dims, A) &&
            return (A, ipiv, task_workspace_info(getrf!, alg, eltype(A), dims, A, ipiv))
    end
    return getrf_checked!(A, ipiv, nothing, alg)
end
function getrf!(A::AbstractMatrix, ipiv::AbstractVector)
    plain_kernel_wide(getrf!, nothing, size(A), A) &&
        return (A, ipiv, plain_wide_info(getrf!, eltype(A), A, ipiv))
    return getrf!(A, ipiv, PLAIN_FAST)
end
function getrf!(A::AbstractMatrix, ipiv::AbstractVector,
                ws::Workspace)
    plain_kernel_wide(getrf!, ws, size(A), A) &&
        return (A, ipiv, plain_wide_info(getrf!, eltype(A), A, ipiv, ws))
    return getrf!(A, ipiv, ws, PLAIN_FAST)
end
function getrf!(A::AbstractMatrix, ipiv::AbstractVector, ws::Workspace,
                alg::Algorithm)
    return getrf_checked!(A, ipiv, ws, alg)
end

function getrf_checked!(A::AbstractMatrix, ipiv::AbstractVector, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:getrf!, A, ipiv)
    check_written(:getrf!, A, ipiv)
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
getrf_workspace_size(::Type{T}, m::Integer, n::Integer) where {T} =
    plain_products_bytes(alg -> getrf_workspace_size(T, m, n, alg), T)
function getrf_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Algorithm) where {T}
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
