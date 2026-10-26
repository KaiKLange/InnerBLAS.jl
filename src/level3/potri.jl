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
`ArgumentError` without it. An empty `A` returns `(A, 0)`. Raises a
`DimensionMismatch` if `A` is not square, and an `ArgumentError` for an
invalid `uplo`, for arrays with offset axes, for an unsupported element
type, for an algorithm other than [`Reference`](@ref) or `Blocked`, for
inner algorithms that the composed kernels do not accept, and for a
workspace of fewer bytes than the query. `alg` defaults to
[`default_algorithm(potri!, A)`](@ref default_algorithm), that of
`trtri!`.
[`Fast`](@ref) selects this default, retaining its singularity preflight,
workspace requirements and arithmetic.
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
    ws === nothing && needs_workspace(alg) && throw_factorization_workspace(:potri!, alg)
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
    n >= 0 || throw_workspace_dims(:potri_workspace_size, n, n)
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
            lauum_kernel!(Reference(), true, D, j1 - j0 + 1, nothing)
            if j1 < n
                P = view(A, after, block)
                j0 > 1 && compose_product!(t, 'N', P, view(A, after, before),
                                           view(A, block, before), ws, alg.update)
                compose_rank_k!('L', t, P, D, ws, alg.update)
            end
        else
            j0 > 1 && trmm!('R', 'U', t, 'N', o, D, view(A, before, block), alg.panel)
            lauum_kernel!(Reference(), false, D, j1 - j0 + 1, nothing)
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
