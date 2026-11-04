"""
    InnerBLAS.potrf!(uplo, A[, ws][, alg]) -> (A, info)

Overwrite the triangle `uplo` of the Hermitian positive definite `A` with
its Cholesky factor, the `potrf` of LAPACK: `'L'` for the lower triangle,
`A = L L^H` with `L` lower triangular, and `'U'` for the upper one,
`A = U^H U`. The other triangle is not read or written, the diagonal is
read as its real part and holds the real positive diagonal of the factor.
`info` is 0 when the factorization completed, and otherwise the index of
the first column whose pivot, the diagonal element after the subtraction
of its terms, is not positive, a zero, negative or NaN value, tested before
the square root; the triangle then holds intermediate values of the stated
order. A real element type takes the symmetric factorization.

The element type `T` of `A` must satisfy [`factorization_supported`](@ref):
Float16, Float32, Float64 and their complex types, and with the ForwardDiff
extension real dual numbers of these, whose branches read their values. The
factor is computed in `T` in the stated order. The reference algorithm takes
the triangle column by column: for column `j`, the pivot is
`d = fma(-1, real(s), real(A[j, j]))` with `s` the sum of the products
`L[j, p] conj(L[j, p])` over `p < j` accumulated from zero with `fma_dot`,
and `L[j, j] = sqrt(d)`; then each element below the diagonal starts at
`A[i, j]`, subtracts the products `L[i, p] conj(L[j, p])` one at a time in
increasing `p` with `fma_dot`, and divides by `conj(L[j, j])` with `divide`,
the operations of the reference `trsm!`. The upper triangle takes the same
operations with the roles of rows and columns exchanged: `s` sums
`conj(U[p, j]) U[p, j]`, and `U[j, k]` subtracts `conj(U[p, j]) U[p, k]`.

The blocked algorithm [`Blocked`](@ref)`(nb, update, solve)` factors the
triangle by block columns of `nb` columns: the diagonal block in the order
above, then the rows below it (`'L'`) or the columns to its right (`'U'`)
by [`trsm!`](@ref) with the algorithm `solve`, and the trailing triangle by
[`herk!`](@ref) with `α = -1`, `β = 1` and the algorithm `update`, which
subtracts the sum of the block's `nb` products from each element as one
term. The bits are those of the same blocks with reference inner kernels
for every `update` and `solve` that `herk!` and `trsm!` accept, because
`nb` does not exceed the `kc` of a packed `update`; the composition of
the blocks and the inner algorithms are stated inputs, since the
association changes the values and can change the failure of a pivot
near zero. With `nb >= n` the blocked algorithm gives the bits of the
reference. An optional `Vectorized{W,1}()` panel argument to `Blocked`,
with `W` in `(2,4,8)`, selects the register block width of the diagonal panel
for BLAS element types with unit-stride columns. It preserves the default
arithmetic order and factor bits; other types and layouts use the scalar
panel. Other panel arguments retain the default panel selection.
The composed kernels run on disjoint views of `A`, which do not
alias.

The workspace holds the buffers of the composed kernels,
[`potrf_workspace_size`](@ref) bytes; an inner algorithm that needs one,
such as [`Packed`](@ref), raises an `ArgumentError` without it, where a
[`Sided`](@ref) `solve` counts only its side that the triangle uses, from
the right for `'L'` and from the left for `'U'`. An empty
`A` returns `(A, 0)`. Raises a `DimensionMismatch` if `A` is not square,
and an `ArgumentError` for an invalid `uplo`, for an unsupported element
type, for an algorithm other than [`Reference`](@ref), `Blocked` or `Fast()`, for an
`nb` above the `kc` of a packed `update`, and for a workspace of fewer
bytes than the query. `alg` defaults to [`default_algorithm(potrf!, A)`](@ref
default_algorithm), a `Blocked` of [`DEFAULT_FACTORIZATION_NB`](@ref) columns with
the default algorithms of `herk!` and `trsm!`. The algorithms of a profile,
`Blocked(DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)` with `p` from
[`tuned_profile`](@ref) or [`gemm_profile`](@ref), give the same bits and
take less time where the profile's tiles fill more of the vector registers.
"""
function potrf!(uplo::AbstractChar, A::AbstractMatrix,
                alg::Algorithm=default_algorithm(potrf!, A))
    return potrf_checked!(uplo_flag(uplo), A, nothing, alg)
end
function potrf!(uplo::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(potrf!, A))
    return potrf_checked!(uplo_flag(uplo), A, ws, alg)
end

"""
    DEFAULT_FACTORIZATION_NB

The block width of the default algorithms of the factorizations `potrf!`
and `getrf!` and of the inverses `trtri!` and `potri!`, 64 columns on every
machine: within the `kc` of every profile ([`PROFILE_KC`](@ref)), so that
the default gives the bits of the reference blocks, and the width of the
panel that the stated order factors, by vectors for a BLAS type with
unit-stride columns and by scalar loops otherwise.
"""
const DEFAULT_FACTORIZATION_NB = 64

function potrf_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:potrf!, A)
    n = check_potrf_dims(A)
    T = eltype(A)
    factorization_supported(T) || throw_factorization_type(:potrf!, T)
    alg = resolve_tuned(alg, T)   # `src/level3/potrf_blocked.jl`, after `Tuned`
    alg = resolve_factorization(potrf!, alg, T)
    check_potrf_algorithm(alg, A)
    # The lower factor solves from the right, the upper one from the left.
    ws === nothing && needs_workspace(alg, Val(uplo isa Upper)) &&
        throw_factorization_workspace(:potrf!, alg)
    ws === nothing || check_workspace(:potrf!, ws, potrf_workspace_size(T, n, alg))
    n == 0 && return (A, 0)
    return (A, potrf_kernel!(alg, uplo, A, n, ws))
end

function check_potrf_dims(A::AbstractMatrix)
    m, n = size(A)
    m == n && return n
    throw(DimensionMismatch("potrf!: A has size $m × $n; A must be square"))
end

# The reference and the blocked algorithm only: a widened reference would
# compute outside the supported element types.
check_potrf_algorithm(::Reference, A::AbstractMatrix) = nothing
function check_potrf_algorithm(alg::Blocked, A::AbstractMatrix)
    check_native(:potrf!, alg)
    check_potrf_panel(alg.panel)
    check_rank_k_algorithm(:potrf!, alg.update, A, A)
    check_solve_algorithm(alg.solve, A)
    kc = block_kc(alg.update)
    alg.nb <= kc || throw_blocked_kc(:potrf!, alg.nb, kc)
    return nothing
end
check_potrf_algorithm(alg::Algorithm, A::AbstractMatrix) = throw_algorithm(:potrf!, alg)

check_potrf_panel(::Algorithm) = nothing
function check_potrf_panel(::Vectorized{W,U}) where {W,U}
    W in (2, 4, 8) && U == 1 && return nothing
    throw(ArgumentError("potrf!: a Vectorized panel needs W in (2, 4, 8) and U = 1"))
end


# The algorithm of trsm!, each side of a Sided one.
check_solve_algorithm(alg::Sided, A::AbstractMatrix) =
    (check_solve_algorithm(alg.left, A); check_solve_algorithm(alg.right, A))
check_solve_algorithm(alg::Algorithm, A::AbstractMatrix) = check_trsm_algorithm(alg, A, A)

# The inner algorithms of a factorization compute in its element type: the
# contract of the blocked factorizations is the bits of the reference
# kernels on the same blocks, in the element type, and a widening inner
# algorithm would change the factors and the status. A mixed-precision
# factorization would be a contract of its own.
check_native(kernel::Symbol, alg::Widened) = throw_widened_inner(kernel, alg)
check_native(kernel::Symbol, alg::Sided) =
    (check_native(kernel, alg.left); check_native(kernel, alg.right))
check_native(kernel::Symbol, alg::Blocked) =
    (check_crossover(kernel, alg); check_native(kernel, alg.update);
     check_native(kernel, alg.solve); check_native(kernel, alg.panel))
# Only `geqrf!` takes a crossover (`Blocked`); the other kernels raise an
# error for a nonzero one rather than ignore it.
check_crossover(kernel::Symbol, alg::Blocked) =
    kernel === :geqrf! || alg.crossover == 0 || throw_crossover_kernel(kernel, alg.crossover)
@noinline throw_crossover_kernel(kernel::Symbol, c::Int) =
    throw(ArgumentError("$kernel: Blocked takes no crossover, got crossover = $c; only " *
                        "geqrf! factors a trailing matrix by its panel"))
check_native(kernel::Symbol, alg::Unblocked) =
    (check_native(kernel, alg.norm); check_native(kernel, alg.product);
     check_native(kernel, alg.update))
check_native(::Symbol, ::Algorithm) = nothing

@noinline throw_widened_inner(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: the inner algorithms of a factorization compute in its " *
                        "element type; $(nameof(typeof(alg))) widens the arithmetic"))

# The kc of a packed update, which a block width must not exceed so that
# the blocked factorization keeps the bits of the reference blocks.
block_kc(alg::Packed) = alg.kc
block_kc(alg::BySize) = alg.packed.kc
block_kc(::Algorithm) = typemax(Int)

# Whether an inner algorithm runs only with a workspace: on any side of a
# `Sided` solve, or with `side`, `Val(true)` for the solves from the left
# and `Val(false)` for those from the right, on that side only, which
# `trsm_side_algorithm` selects as `trsm!` does. A kernel that solves from
# one side checks only that side, so that a call without a workspace runs
# whenever its workspace query is 0.
needs_workspace(::Packed) = true
needs_workspace(alg::Sided) = needs_workspace(alg.left) || needs_workspace(alg.right)
needs_workspace(alg::Blocked) = needs_workspace(alg.update) || needs_workspace(alg.solve)
needs_workspace(::Algorithm) = false
needs_workspace(alg::Algorithm, side::Val) = needs_workspace(trsm_side_algorithm(alg, side))
needs_workspace(alg::Blocked, side::Val) =
    needs_workspace(alg.update) || needs_workspace(alg.solve, side)

@noinline throw_blocked_kc(kernel::Symbol, nb::Int, kc::Int) =
    throw(ArgumentError("$kernel: the block width nb = $nb exceeds the kc = $kc of the packed " *
                        "update; the blocks of the factorization must fit one reduction block"))
@noinline throw_factorization_workspace(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: the inner algorithms of $(nameof(typeof(alg))) need a " *
                        "workspace of $(string(kernel)[1:(end - 1)])_workspace_size bytes"))

"""
    potrf_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `potrf!` with the algorithm `alg` can
use for `A` of order `n` and element type `T`: the maximum over the block
columns of the [`Blocked`](@ref) algorithm of the queries of its composed
kernels, [`trsm_workspace_size`](@ref) for either side and
[`syrk_workspace_size`](@ref) for the trailing update, and 0 for the
reference algorithm. The rules of [`gemm_workspace_size`](@ref) apply, with
the checks of `potrf!`.
"""
function potrf_workspace_size(::Type{T}, n::Integer,
                              alg::Algorithm=default_potrf(T)) where {T}
    n >= 0 || throw_named_workspace_dims(:potrf_workspace_size, :n => n)
    alg = resolve_tuned(alg, T)
    alg = resolve_factorization(potrf!, alg, T)
    check_potrf_algorithm(alg, NoElements{T}())
    alg isa Blocked || return 0
    n <= typemax(Int) || throw_workspace_dims(:potrf_workspace_size, n, n)
    nb = alg.nb
    bytes = 0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + nb - 1, n)
        rest, cols = Int(n) - j1, j1 - j0 + 1
        rest == 0 && break
        bytes = max(bytes, trsm_workspace_size(T, 'R', rest, cols, alg.solve),
                    trsm_workspace_size(T, 'L', cols, rest, alg.solve),
                    syrk_workspace_size(T, rest, cols, alg.update))
        j0 = j1 + 1
    end
    return bytes
end

"""
    potrf_kernel!(alg, uplo, A, n, ws) -> info

Factor the triangle `uplo` of the nonempty `A` of order `n` in place, and
return 0 or the index of the first column whose pivot is not positive.
Methods are defined per algorithm. The panel of the diagonal block,
`potrf_panel!`, is shared by the reference and the blocked kernels.
"""
function potrf_kernel! end
