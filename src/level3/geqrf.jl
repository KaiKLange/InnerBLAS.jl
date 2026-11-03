"""
    InnerBLAS.geqrf!(A, tau[, ws][, alg]) -> (A, tau)

Overwrite the `m × n` matrix `A` with its Householder QR factorization,
the `geqrf` of LAPACK: `A = Q R` with `R` upper trapezoidal, stored on and
above the diagonal, and `Q = H_1 H_2 ... H_k`, `k = min(m, n)`, the product
of the reflectors `H_j = I - tau[j] v_j v_j^H`, where `v_j` has zeros above
its row `j`, a one in row `j`, which is not stored, and its elements below
in `A` below the diagonal of column `j`. `tau` has `k` elements of the
element type of `A`.

The element type `T` of `A` and `tau` must satisfy
[`factorization_supported`](@ref) and have a norm: Float16, Float32, Float64
and their complex types. Dual numbers are rejected, since [`nrm2`](@ref) has
no contract for them. The factorization is computed in `T` in the stated
order, column by column. For column `j` with `alpha = A[j, j]` and `xnorm`
the [`nrm2`](@ref) of the column below the diagonal: if `xnorm` is zero and
`alpha` is real, `tau[j] = 0` and the column is unchanged; otherwise
`beta = -copysign(hypot(real(alpha), imag(alpha), xnorm), real(alpha))`
(`hypot(alpha, xnorm)` for a real type), `tau[j] = (beta - alpha) / beta`,
with the real and the imaginary part divided separately for a complex
type, the column below the diagonal is scaled by `divide(1, alpha - beta)`
with [`scal!`](@ref), and `A[j, j] = beta`. The columns to the right then
take `H_j^H`: for each column `c`, the product `w = conj(A[j, c])`, the
term of the leading one, plus the sum over the rows below the diagonal of
`conj(A[i, c]) v_i` accumulated from zero with `fma_dot` and added as one
term, the store of the reference [`gemv!`](@ref) with `'C'`, `α = 1` and
`β = 1`; then `A[j, c] = fma_axpy(-conj(tau[j]), conj(w), A[j, c])` for the
leading one and `A[i, c] = fma_axpy(-conj(tau[j]), scale(conj(w), v_i),
A[i, c])` below it, the elements of the reference [`gerc!`](@ref). A
column whose tail is empty takes the leading terms only. No column is
rescaled against underflow, unlike LAPACK's `larfg`. A tiny nonzero tail can
therefore overflow `divide(1, alpha - beta)` even when the input and its
norm are finite. Accuracy bounds require finite factors; the QR
`rounding_depth` and `underflow_weight` values are empirical test budgets,
not proved bounds for every panel and block schedule.

[`Unblocked`](@ref)`(norm, product, update)` composes `nrm2` with the
algorithm `norm`, `scal!` and `gerc!` with `update`, and `gemv!('C')` with
`product`, column by column without a workspace: each column to the right
of a reflector takes its product `w`, the element that `gemv!('C')` with
`product` computes, and then its update by the elements of `gerc!`, while
it is in cache. The scaling of the reflector multiplies every
element, as the reference does, without the quick paths of `scal!` for a
scalar of zero or one. With reference inner algorithms the bits are those
of the reference; the vectorized `nrm2` and `gemv!('C')` accumulate in
lanes, so their bits differ, and the inner algorithms are stated inputs.
[`vectorized_geqrf`](@ref)`(T)` is the vectorized composition and the
default.

[`Blocked`](@ref)`(nb, update, solve, panel)` factors the columns by blocks
of `nb`: the panel of a block with the algorithm `panel`, an `Unblocked`
or the reference; the triangular factor `T` of the block's reflectors,
the `larft` of LAPACK, by `gemv!('C')` with the panel's `product` and
`trmv!` with `solve`, with the leading one of each reflector as a
separate term; and the application of the block to the columns to its
right, the `larfb` of LAPACK, by `trmm!` with `solve` and `gemm!` with
`update` on views of `A`, with `T` and the products `W` in the workspace.
The bits are those of this composition with the stated inner algorithms,
which differ from the reference by the association of the blocks for
more than `nb` columns. For `n <= m`, `nb` at least `n` gives the bits of
the panel alone. For `n > m` the columns beyond `m` take the application
of the last block for every `nb`, so their bits can differ from those of
the panel even when one block covers all the columns. Without a workspace
the reference runs, so its bits depend on the workspace, and it is an
explicit choice: [`blocked_geqrf`](@ref)`(T)` gives the blocks of
[`DEFAULT_QR_NB`](@ref) columns with the vectorized panel and the
crossover [`DEFAULT_QR_CROSSOVER`](@ref). With a crossover `nx`, once at
most `nx` reflectors remain the panel factors the whole trailing matrix,
whose bits are then those of the panel on it, as in LAPACK's `geqrf`.

[`Fast`](@ref) explicitly selects the blocked algorithm with workspace
and the default without it, with its stated
crossover and bounds covering both paths.

An empty `A` returns `(A, tau)`. Raises a `DimensionMismatch` if `tau` does
not have `min(m, n)` elements, and an `ArgumentError` for an unsupported
element type, for a `tau` of another element type than `A`, for an
algorithm other than [`Reference`](@ref), `Unblocked`, `Blocked` or `Fast`, for an
inner algorithm that its kernel does not accept, and for a workspace of
fewer bytes than the query. `alg` defaults to [`default_algorithm(geqrf!,
A, tau)`](@ref default_algorithm), `vectorized_geqrf(T)` for the BLAS types
and the reference otherwise, which use no workspace, so the bits of a
default call do not depend on one. On a Xeon W-2145 the default takes 0.5
to 0.7 times as long as LAPACK at orders 16 to 128 and 1.2 to 4.4 times at
256 to 1024; `blocked_geqrf(T)` with a workspace takes 0.5 to 1.1 times for
Float64 and 0.5 to 1.5 times for ComplexF64.
"""
function geqrf!(A::AbstractMatrix, tau::AbstractVector,
                alg::Algorithm=default_algorithm(geqrf!, A, tau))
    return geqrf_checked!(A, tau, nothing, alg)
end
function geqrf!(A::AbstractMatrix, tau::AbstractVector, ws::Workspace,
                alg::Algorithm=default_algorithm(geqrf!, A, tau))
    return geqrf_checked!(A, tau, ws, alg)
end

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
                              alg::Algorithm=default_geqrf(T)) where {T}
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

The block width of [`blocked_geqrf`](@ref), 32 columns on every machine.
On a Xeon W-2145 32 columns took 0.85 times the time of 16 at order 1024
for Float64 and 0.87 for ComplexF64, and up to 1.06 times at orders 192
to 256 for Float64.
"""
const DEFAULT_QR_NB = 32

"""
    DEFAULT_QR_CROSSOVER

The crossover of [`blocked_geqrf`](@ref), 64 reflectors on every machine:
the trailing matrix of at most 64 reflectors, and every matrix of at most
64 rows or columns, is factored by the unblocked panel. On a Xeon W-2145
it took 0.72 to 0.97 times the time without a crossover at orders 32 to
128 (Float64 and ComplexF64), and the same from order 192.
"""
const DEFAULT_QR_CROSSOVER = 64
