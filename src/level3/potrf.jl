"""
    InnerBLAS.potrf!(uplo, A[, ws][, alg]) -> (A, info)

Overwrite the stored triangle of the Hermitian positive definite matrix `A`
with its Cholesky factor: `A = L*Lᴴ` for `uplo = 'L'`, or `A = Uᴴ*U`
for `'U'`. Real inputs use the symmetric factorization. The other triangle
is neither read nor written. Read only the real part of the diagonal and
store a real positive factor diagonal.

`info == 0` means success. Otherwise, `info` is the first pivot index with
a zero, negative or NaN pivot after subtracting earlier terms, checked before
the square root. The selected triangle then contains the partial state of
the chosen algorithm. An empty matrix returns `(A, 0)`.

The storage and compute type `T` must satisfy
[`factorization_supported`](@ref): Float16, Float32, Float64, their complex
types, or supported real ForwardDiff duals. Dual branches read primal values.
The factorization does not support widening.

Reference processes columns in order. In a lower factor, the pivot is
`d = fma(-1, real(s), real(A[j,j]))`, where `s` accumulates
`L[j,p]*conj(L[j,p])` from zero for increasing `p < j` with `fma_dot`.
Store `sqrt(d)`, then update each entry below it by subtracting
`L[i,p]*conj(L[j,p])` in increasing `p`, starting at `A[i,j]`, and divide
by the conjugated pivot with `divide`. The upper factor uses the same
operations with rows and columns exchanged: its terms are
`conj(U[p,j])*U[p,j]` and `conj(U[p,j])*U[p,k]`.

[`Blocked`](@ref)`(nb, update, solve)` factors each diagonal block in that
order, computes its off-diagonal block with [`trsm!`](@ref) using `solve`,
and updates the trailing triangle with [`herk!`](@ref) using `update`,
`α = -1` and `β = 1`. Each block's inner sum is subtracted as one term.
The block width changes association and can change whether a near-zero pivot
fails. Reproducible inner algorithms preserve the reference composition for
the same blocks; `nb` must not exceed a packed update's `kc`. With
`nb >= n`, Blocked gives Reference's bits. [`Fast`](@ref) retains its
explicit allowance for alternative associations.

An optional `Vectorized{W,1}()` panel, with `W` in `(2,4,8)`, selects the
register-block width for BLAS matrices with unit stride down columns. It
preserves the panel's arithmetic order; other types and layouts use the
scalar panel. Other panel arguments select the default panel.

Size the optional byte workspace with [`potrf_workspace_size`](@ref).
It is shared in sequence by the composed kernels, whose views of `A` are
disjoint. An inner Packed algorithm requires a workspace. For a Sided solve,
only the used side matters: right for a lower factor, left for an upper one.

Raises `DimensionMismatch` unless `A` is square, and `ArgumentError` for
invalid flags, unsupported types or algorithms, `nb` beyond a packed
update's `kc`, or a missing required or short supplied workspace. A call without an algorithm runs [`Fast`](@ref). The
reproducible default for BLAS element types is Blocked with
[`DEFAULT_FACTORIZATION_NB`](@ref) columns and the default HERK and TRSM algorithms; other supported types use Reference. Profiles can supply inner
algorithms through `Blocked(DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)`.
"""
function potrf!(uplo::AbstractChar, A::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        dims = (size(A, 1),)
        takes_task_workspace(potrf!, alg, dims, A) &&
            return (A, task_workspace_info(potrf!, alg, eltype(A), dims, uplo, A))
    end
    return potrf_checked!(uplo_flag(uplo), A, nothing, alg)
end
function potrf!(uplo::AbstractChar, A::AbstractMatrix)
    plain_kernel_wide(potrf!, nothing, (size(A, 1),), A) &&
        return (A, plain_wide_info(potrf!, eltype(A), uplo, A))
    return potrf!(uplo, A, PLAIN_FAST)
end
function potrf!(uplo::AbstractChar, A::AbstractMatrix,
                ws::Workspace)
    plain_kernel_wide(potrf!, ws, (size(A, 1),), A) &&
        return (A, plain_wide_info(potrf!, eltype(A), uplo, A, ws))
    return potrf!(uplo, A, ws, PLAIN_FAST)
end
function potrf!(uplo::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
    return potrf_checked!(uplo_flag(uplo), A, ws, alg)
end

"""
    DEFAULT_FACTORIZATION_NB

The block width of the default algorithms of the factorizations `potrf!`
and `getrf!` and of the inverses `trtri!` and `potri!`, 64 columns on every
machine: within the `kc` of every profile ([`PROFILE_KC`](@ref)), so that
the default gives the bits of the reference blocks, and the width of the
panel that the stated order factors, by vectors for a BLAS type with
columns with unit stride and by scalar loops otherwise.
"""
const DEFAULT_FACTORIZATION_NB = 64

function potrf_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                        alg::Algorithm)
    check_arrays(:potrf!, A)
    check_written(:potrf!, A)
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
    throw_square_dims(:potrf!, m, n)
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
potrf_workspace_size(::Type{T}, n::Integer) where {T} =
    plain_products_bytes(alg -> potrf_workspace_size(T, n, alg), T)
function potrf_workspace_size(::Type{T}, n::Integer,
                              alg::Algorithm) where {T}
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
