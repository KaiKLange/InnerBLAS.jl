"""
    InnerBLAS.potrs!(uplo, A, B[, ws][, alg]) -> B

Overwrite the `n × m` matrix `B` with the solution `X` of `M X = B`, where
the triangle `uplo` of the `n × n` matrix `A` holds the Cholesky factor of
`M` from [`potrf!`](@ref), the `potrs` of LAPACK: `M = U^H U` for `'U'` and
`M = L L^H` for `'L'`. The other triangle of `A` is not read.

The element type `T` of `A` and `B`, which must be the same, must satisfy
[`factorization_supported`](@ref): Float16, Float32, Float64 and their
complex types, and with the ForwardDiff extension real dual numbers of
these, whose branches read their values. The solution is the composition of
two calls of [`trsm!`](@ref) with `α = 1` and the algorithm `alg`: for
`'U'`, `trsm!('L', 'U', 'C', 'N', 1, A, B)` and then
`trsm!('L', 'U', 'N', 'N', 1, A, B)`; for `'L'`,
`trsm!('L', 'L', 'N', 'N', 1, A, B)` and then
`trsm!('L', 'L', 'C', 'N', 1, A, B)`, with `'T'` in place of `'C'` for a
real type. The factor solve uses reproducible TRSM drivers for both substitutions,
including when `Fast` resolves it to a tiled algorithm. On x86-64, `Fast`
with a workspace and a profile whose packed tile is the first `:avx512` tile
runs the packed solve of a complex `B` of fewer than 32 columns with the
diagonal blocks that `trsm!` takes for it (`TRSM_FAST_DIAGONAL`), which
changes neither the bits nor the workspace query. A zero on the
diagonal of the factor gives infinite or NaN elements, as in `trsm!`; it is
not checked.

The bound of the residual is that of the theory, chapter "Factorizations,
inverses and solves": `|B - F^H F X| <= K γ(D) (|B| + |F^H| |Y| + |F^H| |F|
|X|)` elementwise for `'U'` with the factor `F` and `Y` the result of the
first solve, and the same with `L` and `L^H` exchanged for `'L'`, with
`D` of [`rounding_depth`](@ref), the sum of the depths of the two solves.
The workspace is that of `trsm!` on the left, [`potrs_workspace_size`](@ref)
bytes, which both calls use in turn; an algorithm that needs one on the
left side, such as [`Packed`](@ref), raises an `ArgumentError` without it.
An empty `B` returns `B`. Raises a
`DimensionMismatch` if `A` is not square or `B` does not have its rows, and
an `ArgumentError` for an invalid `uplo`, for arrays with offset axes, for
element types that differ or are not supported, for an algorithm that
`trsm!` does not accept or that widens the arithmetic, and for a workspace
of fewer bytes than the query.
`B` must not alias `A`. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(potrs!, A, B)`](@ref default_algorithm), that of
`trsm!`; [`Tuned`](@ref)`()` stands for the `trsm` algorithm of the profile.
"""
function potrs!(uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        dims = (size(A, 1), size(B, 2))
        takes_task_workspace(potrs!, alg, dims, A, B) &&
            return with_task_workspace(potrs!, alg, eltype(B), dims, uplo, A, B)
    end
    return potrs_checked!(uplo_flag(uplo), A, B, nothing, alg)
end
function potrs!(uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix)
    return potrs!(uplo, A, B, plain_algorithm(potrs!, A, B))
end
function potrs!(uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix, ws::Workspace,
                alg::Algorithm=plain_algorithm(potrs!, A, B))
    return potrs_checked!(uplo_flag(uplo), A, B, ws, alg)
end

# With `queried`, the workspace is checked against the query of that
# algorithm, of which `alg` is a form that needs no more
# (`fast_factor_solve`).
function potrs_checked!(uplo::UpLo, A::AbstractMatrix, B::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Algorithm,
                        queried::Union{Algorithm,Nothing}=nothing)
    check_arrays(:potrs!, A, B)
    check_written(:potrs!, B)
    n = check_square(:potrs!, A)
    size(B, 1) == n || throw_solve_dims(:potrs!, size(A), size(B))
    T = check_solve_types(:potrs!, A, B)
    alg = alg isa Tuned ? tuned_trsm(T) : alg
    alg = resolve_factorization(potrs!, alg, T)
    check_native(:potrs!, alg)
    check_solve_algorithm(alg, A)
    ws === nothing && needs_workspace(alg, Val(true)) &&
        throw_factorization_workspace(:potrs!, alg)
    ws === nothing ||
        check_workspace(:potrs!, ws, potrs_workspace_size(T, n, size(B, 2),
                                                          queried === nothing ? alg : queried))
    isempty(B) && return B
    o = one(real(T))
    t = T <: Complex ? 'C' : 'T'
    if uplo isa Lower
        compose_solve!('L', 'N', 'N', o, A, B, ws, alg)
        compose_solve!('L', t, 'N', o, A, B, ws, alg)
    else
        compose_solve!('U', t, 'N', o, A, B, ws, alg)
        compose_solve!('U', 'N', 'N', o, A, B, ws, alg)
    end
    return B
end

# The element type of a solve: that of A and B, one of the factorization
# types.
function check_solve_types(kernel::Symbol, A::AbstractMatrix, B::AbstractMatrix)
    T = eltype(A)
    eltype(B) === T || throw_solve_types(kernel, T, eltype(B))
    factorization_supported(T) || throw_factorization_type(kernel, T)
    return T
end

@noinline throw_solve_types(kernel::Symbol, TA::Type, TB::Type) =
    throw(ArgumentError("$kernel: A has element type $TA and B $TB; the solves take one " *
                        "element type"))
@noinline throw_solve_dims(kernel::Symbol, sa, sb) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]) and B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the rows of B"))

# A solve from the left with α, with the workspace when the caller passed
# one. The caller has checked the workspace against the query of `trsm!` on
# the left for `B` with `alg`, which is the query of each solve, so a solve
# with the algorithm of the left side does not repeat the check.
@inline function compose_solve!(uplo::Char, trans::Char, diag::Char, α::Real, A::AbstractMatrix,
                                B::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Algorithm)
    ws === nothing && return trsm!('L', uplo, trans, diag, α, A, B, alg)
    left = trsm_side_algorithm(alg, Val(true))
    left isa Union{Reference,Unpacked,Packed,BySize} ||
        return trsm!('L', uplo, trans, diag, α, A, B, ws, alg)
    upper = uplo_flag(uplo) isa Upper
    return trsm_checked!(Val(true), upper, op_flag(trans, eltype(A)), diag_flag(diag), α, A, B,
                         ws, left, true)
end

"""
    potrs_workspace_size(T, n, m[, alg]) -> Int

The number of bytes of workspace that `potrs!` with the algorithm `alg` of
`trsm!` can use for a factor of order `n` and `m` right-hand sides of
element type `T`: [`trsm_workspace_size`](@ref)`(T, 'L', n, m, alg)`, whose
rules apply with the checks of `potrs!`.
"""
function potrs_workspace_size(::Type{T}, n::Integer, m::Integer,
                              alg::Algorithm=plain_algorithm()) where {T}
    (n >= 0 && m >= 0) ||
        throw_solve_workspace_dims(:potrs_workspace_size, n, m)
    alg = alg isa Tuned ? tuned_trsm(T) : alg
    alg = resolve_factorization(potrs!, alg, T)
    check_native(:potrs!, alg)
    check_solve_algorithm(alg, NoElements{T}())
    return trsm_workspace_size(T, 'L', n, m, alg)
end

# Out of line, so that the checked entries, which inline the query, hold no
# boxed names of the dimensions.
@noinline throw_solve_workspace_dims(query::Symbol, n, m) =
    throw_named_workspace_dims(query, :n => n, :m => m)

default_algorithm(::typeof(potrs!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_trsm(T)
default_algorithm(::typeof(potrs!), A::AbstractMatrix, B::AbstractMatrix) = Reference()

# The depth (theory, chapter "Factorizations, inverses and solves"): the sum
# of the depths of the two solves of order n. The underflow weight is that
# of each solve; the allowance of the second reaches the residual multiplied
# by the factor of the first, |F^H| for 'U' and |L| for 'L', which a test
# applies to the allowance of each row.
function rounding_depth(::typeof(potrs!), alg::Algorithm, ::Type{T}, n::Integer) where {T<:Number}
    return checked_depth(Int128(2) * rounding_depth(trsm!, Reference(), T, n))
end
function underflow_weight(::typeof(potrs!), alg::Algorithm, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return underflow_weight(trsm!, Reference(), T, one(real(T)), n)
end
