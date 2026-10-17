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
[`factorization_supported`](@ref): Float32, Float64, ComplexF32 and
ComplexF64. The factorization is computed in `T` in the stated order,
column by column. For column `j` with `alpha = A[j, j]` and `xnorm` the
[`nrm2`](@ref) of the column below the diagonal: if `xnorm` is zero and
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
rescaled against underflow, unlike LAPACK's `larfg`.

[`Unblocked`](@ref)`(norm, product, update)` composes `nrm2` with the
algorithm `norm`, `scal!` and `gerc!` with `update`, and `gemv!('C')` with
`product` on views of `A`, with the products `w` in a workspace of
[`geqrf_workspace_size`](@ref) bytes; without one, the call runs the
reference loops, with the bits of the reference. With reference inner
algorithms the bits are those of the reference; the vectorized `nrm2` and
`gemv!('C')` accumulate in lanes, so their bits differ, and the inner
algorithms are stated inputs. The default takes the reference `nrm2` and
`gemv!` and the default `gerc!`, whose bits are those of its reference, so
that a default call gives the bits of the reference with or without a
workspace; [`vectorized_geqrf`](@ref)`(T)` is the vectorized composition.
A blocked form waits for `trmm!`.

An empty `A` returns `(A, tau)`. Raises a `DimensionMismatch` if `tau` does
not have `min(m, n)` elements, and an `ArgumentError` for an unsupported
element type, for a `tau` of another element type than `A`, for an
algorithm other than [`Reference`](@ref) or `Unblocked`, for an inner
algorithm that its kernel does not accept, and for a workspace of fewer
bytes than the query. `alg` defaults to [`default_algorithm(geqrf!, A,
tau)`](@ref default_algorithm), the `Unblocked` of the reference `nrm2` and
`gemv!` and the default `gerc!`.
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
    factorization_supported(T) || throw_factorization_type(:geqrf!, T)
    eltype(tau) === T || throw_tau_type(T, eltype(tau))
    check_geqrf_algorithm(alg, A)
    ws === nothing || check_workspace(:geqrf!, ws, geqrf_workspace_size(T, m, n, alg))
    k == 0 && return (A, tau)
    geqrf_kernel!(alg, A, tau, m, n, ws)
    return (A, tau)
end

@noinline throw_geqrf_dims(m::Int, n::Int, k::Int) =
    throw(DimensionMismatch("geqrf!: A has size $m × $n and tau has length $k; tau must " *
                            "have min(m, n) = $(min(m, n)) elements"))
@noinline throw_tau_type(T::Type, E::Type) =
    throw(ArgumentError("geqrf!: tau has element type $E; the reflector scalars have the " *
                        "element type $T of A"))

check_geqrf_algorithm(::Reference, A::AbstractMatrix) = nothing
function check_geqrf_algorithm(alg::Unblocked, A::AbstractMatrix)
    alg.norm isa Nrm2Sequential ? check_vectorized(:geqrf!, A) :
    check_algorithm(:nrm2, alg.norm, A)
    alg.product isa Widened && throw_algorithm(:geqrf!, alg.product)
    check_algorithm(:gemv!, loop_algorithm(alg.product), A)
    check_algorithm(:gerc!, alg.update, A)
    return nothing
end
check_geqrf_algorithm(alg::Algorithm, A::AbstractMatrix) = throw_algorithm(:geqrf!, alg)

"""
    geqrf_workspace_size(T, m, n[, alg]) -> Int

The number of bytes of workspace that `geqrf!` with the algorithm `alg` can
use for an `m × n` matrix of element type `T`: for [`Unblocked`](@ref), the
products of a reflector with the columns to its right, `max(n - 1, 0)`
elements of `T` at a 64-byte boundary, `max(n - 1, 0) * sizeof(T) + 63`
bytes, and 0 for the reference algorithm. The rules of
[`gemv_workspace_size`](@ref) apply.
"""
function geqrf_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Algorithm=default_geqrf(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(m, n)
    alg isa Unblocked || return 0
    len = max(Int(n) - 1, 0)
    len <= (typemax(Int) - 63) ÷ sizeof(T) || throw_workspace_dims(m, n)
    return len * sizeof(T) + 63
end

"""
    geqrf_kernel!(alg, A, tau, m, n, ws)

Factor the nonempty `m × n` matrix `A` in place with the reflector scalars
in `tau`. Methods are defined per algorithm. Returns `nothing`.
"""
function geqrf_kernel! end
