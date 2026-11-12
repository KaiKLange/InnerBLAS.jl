"""
    InnerBLAS.geqrf!(A, tau[, ws][, alg]) -> (A, tau)

Overwrite the `m × n` matrix `A` with its Householder QR factorization
`A = Q*R`. Store the upper trapezoidal `R` on and above the diagonal.
Below it, column `j` stores the tail of reflector
`H_j = I - tau[j]*v_j*v_jᴴ`; `v_j` has zeros above row `j` and an
implicit one at row `j`. Then `Q = H_1*...*H_k`, where `k = min(m,n)`.
`tau` has `k` elements of the same type as `A`.

Float16, Float32, Float64 and their complex types are supported. Dual
numbers are rejected because [`nrm2`](@ref) has no contract for them. All
arithmetic uses the element type `T`.

The reference algorithm constructs reflectors in column order. For
`alpha = A[j,j]` and the tail norm `xnorm`, a zero tail with real `alpha`
gives `tau[j] = 0` and leaves the column unchanged. Otherwise set
`beta = -copysign(hypot(real(alpha), imag(alpha), xnorm), real(alpha))`
(omit `imag(alpha)` for real types), `tau[j] = (beta-alpha)/beta`, scale
the tail by `divide(1, alpha-beta)`, and store `beta` on the diagonal.
Complex division by real `beta` operates on the two components separately.

Each later column takes `H_jᴴ`: compute its product with `v_j` in the
reference [`gemv!`](@ref) `'C'` order, with the implicit leading one as
a separate term, then apply the reference [`gerc!`](@ref) update. Empty
tails take only the leading term. Reflectors are not rescaled against
underflow: a tiny nonzero tail can overflow `divide(1, alpha-beta)` even
with finite input and norm. Accuracy bounds require finite factors. QR's
`rounding_depth` and `underflow_weight` are empirical test budgets, not
proved bounds for every panel and block schedule.

[`Unblocked`](@ref)`(norm, product, update)` composes `nrm2`, `gemv!('C')`
and the scaling/rank-one updates with those algorithms, without workspace.
It applies each reflector product and update while the affected columns are
in cache. Reflector scaling multiplies every element, including for a scale
of zero or one. Reference inner algorithms reproduce the reference bits;
vectorized norm and product reductions use their stated lane association.
[`vectorized_geqrf`](@ref)`(T)` is the default for BLAS types; other supported
types use Reference. A call without an algorithm runs it without a workspace,
and the blocked QR of `workspace_geqrf(T, m, n)` with one: the blocks of
`blocked_geqrf(T)`, of `QR_WIDE_BLOCK.nb` columns from `QR_WIDE_BLOCK.order`
rows and columns. The two give different bits. A plain call takes the
workspace of its task from `TASK_WORKSPACE_WORK` elementary products
([`task_workspace`](@ref)) and then runs the blocked form.

[`Blocked`](@ref)`(nb, update, solve, panel)` factors panels with Reference
or Unblocked, forms the triangular reflector factor with the panel's product
algorithm and TRMV using `solve`, then updates the trailing matrix with TRMM
using `solve` and GEMM using `update`. Its workspace holds the reflector
factor and intermediate products. The block association changes the bits.
For `n <= m`, one block gives the panel's bits. For `n > m`, columns beyond
`m` still receive a block application and can differ even with one block.
Without a workspace, explicit Blocked uses Reference.

[`blocked_geqrf`](@ref)`(T)` selects `DEFAULT_QR_NB`, a vectorized panel
and `DEFAULT_QR_CROSSOVER`. When at most `crossover` reflectors remain, the
panel handles the entire trailing matrix. [`Fast`](@ref) selects blocked
QR with workspace and the default without it, as a call without an algorithm
does; its bounds cover both paths.

An empty matrix returns `(A, tau)`. Size the workspace with
[`geqrf_workspace_size`](@ref). Raises `DimensionMismatch` for an incorrect
`tau` length, and `ArgumentError` for unsupported or unequal element types,
unsupported outer or inner algorithms, or a short workspace.
"""
function geqrf!(A::AbstractMatrix, tau::AbstractVector, alg::Algorithm)
    return geqrf_checked!(A, tau, nothing, alg)
end
function geqrf!(A::AbstractMatrix, tau::AbstractVector)
    T = eltype(A)
    m, n = size(A)
    takes_task_workspace(T, task_work(m, n, min(m, n)), A, tau) ||
        return geqrf!(A, tau, default_algorithm(geqrf!, A, tau))
    alg = workspace_geqrf(T, m, n)
    return with_task_workspace(geqrf!, geqrf_workspace_size(T, m, n, alg), alg, A, tau)
end
function geqrf!(A::AbstractMatrix, tau::AbstractVector, ws::Workspace,
                alg::Algorithm=workspace_geqrf(A, tau))
    return geqrf_checked!(A, tau, ws, alg)
end

"""
    QR_WIDE_BLOCK = (order=512, nb=48)

Block width of the blocked QR that `geqrf!` selects with a workspace and
without an algorithm, and that [`Fast`](@ref) selects: `nb` reflector columns
when the matrix has at least `order` rows and columns, and `DEFAULT_QR_NB`
otherwise. The wider block shortens the trailing updates of large matrices
(0.85 to 0.95 of the time from order 512 to 2048 on a Xeon with AVX-512);
below `order` the narrower block is faster.
"""
const QR_WIDE_BLOCK = (order=512, nb=48)

"""
    workspace_geqrf(T, m, n) -> Algorithm

The algorithm of `geqrf!` of an `m × n` matrix with a workspace and without an
algorithm: for a BLAS type the blocked QR of [`blocked_geqrf`](@ref) with the
block width of `QR_WIDE_BLOCK`, whose panel factors a matrix with at most
`DEFAULT_QR_CROSSOVER` rows or columns alone; the default without a workspace
for other types. `geqrf_workspace_size(T, m, n)` sizes its workspace.
"""
function workspace_geqrf(::Type{T}, m::Integer, n::Integer) where {T}
    is_blas_type(T) || return default_geqrf(T)
    b = blocked_geqrf(T)
    nb = min(m, n) >= QR_WIDE_BLOCK.order ? QR_WIDE_BLOCK.nb : b.nb
    return Blocked(nb, b.update, b.solve, b.panel; crossover=b.crossover)
end
workspace_geqrf(A::AbstractMatrix{T}, ::AbstractVector{T}) where {T<:BlasFloat} =
    workspace_geqrf(T, size(A, 1), size(A, 2))
workspace_geqrf(A::AbstractMatrix, tau::AbstractVector) = default_algorithm(geqrf!, A, tau)

function geqrf_checked!(A::AbstractMatrix, tau::AbstractVector, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:geqrf!, A, tau)
    m, n = size(A)
    k = min(m, n)
    vector_length(tau) == k || throw_geqrf_dims(m, n, vector_length(tau))
    T = eltype(A)
    (factorization_supported(T) && norm_supported(T)) || throw_qr_type(T)
    eltype(tau) === T || throw_tau_type(T, eltype(tau))
    alg = resolve_factorization(geqrf!, alg, T)
    check_geqrf_algorithm(alg, A)
    ws === nothing || check_workspace(:geqrf!, ws, geqrf_workspace_size(T, m, n, alg))
    k == 0 && return (A, tau)
    geqrf_kernel!(alg, A, tau, m, n, ws)
    return (A, tau)
end

@noinline throw_geqrf_dims(m::Int, n::Int, k::Int) =
    throw(DimensionMismatch("geqrf!: A has size $m × $n and tau has length $k; tau must " *
                            "have min(m, n) = $(min(m, n)) elements"))
@noinline throw_qr_type(T::Type) =
    throw(ArgumentError("geqrf!: the compute type $T is not supported; the QR factorization " *
                        "takes Float16, Float32, Float64 and their complex types"))
@noinline throw_tau_type(T::Type, E::Type) =
    throw(ArgumentError("geqrf!: tau has element type $E; the reflector scalars have the " *
                        "element type $T of A"))

check_geqrf_algorithm(::Reference, A::AbstractMatrix) = nothing
function check_geqrf_algorithm(alg::Unblocked, A::AbstractMatrix)
    check_native(:geqrf!, alg)
    alg.norm isa Nrm2Sequential ? check_vectorized(:geqrf!, A) :
    check_algorithm(:nrm2, alg.norm, A)
    alg.product isa Widened && throw_algorithm(:geqrf!, alg.product)
    check_algorithm(:gemv!, loop_algorithm(alg.product), A)
    check_algorithm(:gerc!, alg.update, A)
    return nothing
end
function check_geqrf_algorithm(alg::Blocked, A::AbstractMatrix)
    check_native(:geqrf!, alg)
    alg.panel isa Union{Reference,Unblocked} || throw_algorithm(:geqrf!, alg.panel)
    check_geqrf_algorithm(alg.panel, A)
    alg.update isa Tuned || check_gemm_algorithm(alg.update, A, A, A)
    check_algorithm(:trmm!, alg.solve, A, A)
    return nothing
end
check_geqrf_algorithm(alg::Algorithm, A::AbstractMatrix) = throw_algorithm(:geqrf!, alg)

"""
    geqrf_workspace_size(T, m, n[, alg]) -> Int

The number of bytes of workspace that `geqrf!` with the algorithm `alg` can
use for an `m × n` matrix of element type `T`: for [`Blocked`](@ref), the
maximum over the blocks of the triangular factor of the block and the
products of the block with the columns to its right, each at a 64-byte
boundary, and the workspace of `gemm!` for the products; and 0 for
[`Unblocked`](@ref) and the reference algorithm, which use none.
For [`Fast`](@ref), the query covers the blocked algorithm selected by
the policy for a call with workspace.
The rules of [`gemv_workspace_size`](@ref) apply, with the checks of
`geqrf!`.
"""
function geqrf_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Algorithm=workspace_geqrf(T, m, n)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:geqrf_workspace_size, m, n)
    alg = resolve_factorization(geqrf!, alg, T)
    check_geqrf_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    (m <= typemax(Int) && n <= typemax(Int)) || throw_workspace_dims(:geqrf_workspace_size, m, n)
    nb = alg.nb
    k = min(Int(m), Int(n))
    bytes = Int128(0)
    j0 = 1
    while j0 <= k && k - j0 + 1 > alg.crossover
        j1 = j0 - 1 + min(nb, k - j0 + 1)
        kb = j1 - j0 + 1
        rows, right = Int(m) - j0 + 1, Int(n) - j1
        # The sizes are counted in Int128, and each term is checked against
        # typemax(Int) before it is added, so that a product beyond the range
        # of Int raises the error of the query instead of wrapping.
        total = geqrf_buffer_bytes(Int128(geqrf_workspace_size(T, rows, kb, alg.panel)), 1, m, n) +
                geqrf_buffer_bytes(Int128(kb) * kb, sizeof(T), m, n) +
                geqrf_buffer_bytes(Int128(right) * kb, sizeof(T), m, n) + 63
        if right > 0 && j1 < m
            total += max(gemm_workspace_size(T, right, kb, Int(m) - j1, alg.update),
                         gemm_workspace_size(T, Int(m) - j1, right, kb, alg.update))
        end
        bytes = max(bytes, total)
        j0 = j1 + 1
    end
    if j0 <= k
        # The trailing matrix by the panel.
        rows, cols = Int(m) - j0 + 1, Int(n) - j0 + 1
        bytes = max(bytes, Int128(geqrf_workspace_size(T, rows, cols, alg.panel)))
    end
    bytes <= typemax(Int) || throw_workspace_dims(:geqrf_workspace_size, m, n)
    return Int(bytes)
end

# The bytes of `count` elements of `size` bytes rounded up to a multiple of
# 64, as Int128, for a count of at most 2^126; bytes beyond typemax(Int) - 63
# raise the error of the query.
function geqrf_buffer_bytes(count::Int128, size::Int, m::Integer, n::Integer)
    count <= (typemax(Int) - 63) ÷ size || throw_workspace_dims(:geqrf_workspace_size, m, n)
    bytes = count * size
    return bytes + (64 - bytes % 64) % 64
end

"""
    geqrf_kernel!(alg, A, tau, m, n, ws)

Factor the nonempty `m × n` matrix `A` in place with the reflector scalars
in `tau`. Methods are defined per algorithm. Returns `nothing`.
"""
function geqrf_kernel! end

"""
    DEFAULT_QR_NB

Block width of [`blocked_geqrf`](@ref): 32 reflector columns on every
machine. This is an explicit association choice; changing it can change
factorization bits. Pass a different `nb` to `Blocked` when needed.
"""
const DEFAULT_QR_NB = 32

"""
    DEFAULT_QR_CROSSOVER

Unblocked crossover of [`blocked_geqrf`](@ref): 64 remaining reflectors
on every machine. At or below this count, the panel algorithm factors the
whole trailing matrix. A matrix with at most 64 rows or columns therefore
uses only the panel algorithm.
"""
const DEFAULT_QR_CROSSOVER = 64
