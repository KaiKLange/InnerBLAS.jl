"""
    InnerBLAS.getrs!(trans, A, ipiv, B[, ws][, alg]) -> B

Overwrite the `n × m` matrix `B` with the solution `X` of `op(M) X = B`,
where the `n × n` matrix `A` and the pivots `ipiv` hold the LU factorization
`P M = L U` of [`getrf!`](@ref), the `getrs` of LAPACK: `op(M)` is `M`,
its transpose or its adjoint for `trans` in `'N'`, `'T'` and `'C'`, `'T'`
and `'C'` being the same for a real type; lowercase letters are accepted.

The element type `T` of `A` and `B`, which must be the same, must satisfy
[`factorization_supported`](@ref): Float16, Float32, Float64 and their
complex types, and with the ForwardDiff extension real dual numbers of
these, whose branches read their values. `ipiv` holds `n` `Int` row indices
from 1 to `n`. For `'N'` the rows of `B` are interchanged as `ipiv` records,
row `j` with row `ipiv[j]` for `j = 1, ..., n` in turn, and then come two
calls of [`trsm!`](@ref) with `α = 1` and the algorithm `alg`:
`trsm!('L', 'L', 'N', 'U', 1, A, B)` with the unit lower triangle and
`trsm!('L', 'U', 'N', 'N', 1, A, B)`. For `'T'` and `'C'`,
`trsm!('L', 'U', trans, 'N', 1, A, B)`, then
`trsm!('L', 'L', trans, 'U', 1, A, B)`, and then the interchanges in the
reverse order, `j = n, ..., 1`. The interchanges are exact. Both substitutions use reproducible TRSM
drivers, including when `Fast` resolves the factor solve to a tiled algorithm. On x86-64, `Fast` with a workspace
and a profile whose packed tile is the first `:avx512` tile runs the packed solves of a complex `B` of fewer than 32
columns with the diagonal blocks that `trsm!` takes for them (`TRSM_FAST_DIAGONAL`), which changes neither the bits
nor the workspace query. A zero on the diagonal of `U` gives
infinite or NaN elements, as in `trsm!`; it is not checked.

The bound of the residual is that of the theory, chapter "Factorizations,
inverses and solves": for `'N'`, `|P B - L U X| <= K γ(D) (|P B| + |L| |Y|
+ |L| |U| |X|)` elementwise with `Y` the result of the first solve, and the
same with the transposed factors in the other order for `'T'` and `'C'`,
with `D` of [`rounding_depth`](@ref), the sum of the depths of the two
solves. The workspace is that of `trsm!` on the left,
[`getrs_workspace_size`](@ref) bytes, which both calls use in turn; an
algorithm that needs one on the left side, such as [`Packed`](@ref), raises
an `ArgumentError` without it. An
empty `B` returns `B`. Raises a `DimensionMismatch` if `A` is not square or
`B` does not have its rows or `ipiv` does not have `n` elements, and an
`ArgumentError` for an invalid flag, for arrays with offset axes, for
element types that differ or are not supported, for pivots that are not
`Int` or not row indices, for an algorithm that `trsm!` does not accept or
that widens the arithmetic, and for a workspace of fewer bytes than the
query, before any write. `B` must not alias `A` or `ipiv`. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(getrs!, A, ipiv, B)`](@ref default_algorithm), that
of `trsm!`; [`Tuned`](@ref)`()` stands for the `trsm` algorithm of the
profile.
"""
function getrs!(trans::AbstractChar, A::AbstractMatrix, ipiv::AbstractVector, B::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        dims = (size(A, 1), size(B, 2))
        takes_task_workspace(getrs!, alg, dims, A, B) &&
            return with_task_workspace(getrs!, alg, eltype(B), dims, trans, A, ipiv, B)
    end
    return getrs_checked!(trans, A, ipiv, B, nothing, alg)
end
function getrs!(trans::AbstractChar, A::AbstractMatrix, ipiv::AbstractVector,
                B::AbstractMatrix)
    return getrs!(trans, A, ipiv, B, plain_algorithm(getrs!, A, ipiv, B))
end
function getrs!(trans::AbstractChar, A::AbstractMatrix, ipiv::AbstractVector, B::AbstractMatrix,
                ws::Workspace, alg::Algorithm=plain_algorithm(getrs!, A, ipiv, B))
    return getrs_checked!(trans, A, ipiv, B, ws, alg)
end

# With `queried`, the workspace is checked against the query of that
# algorithm, as in `potrs_checked!`.
function getrs_checked!(trans::AbstractChar, A::AbstractMatrix, ipiv::AbstractVector,
                        B::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Algorithm,
                        queried::Union{Algorithm,Nothing}=nothing)
    check_arrays(:getrs!, A, ipiv, B)
    check_written(:getrs!, B)
    n = check_square(:getrs!, A)
    size(B, 1) == n || throw_solve_dims(:getrs!, size(A), size(B))
    eltype(ipiv) === Int || throw_pivot_type(:getrs!, eltype(ipiv))
    vector_length(ipiv) == n || throw_getrs_pivots(n, vector_length(ipiv))
    T = check_solve_types(:getrs!, A, B)
    fa = op_flag(trans, T)
    alg = alg isa Tuned ? tuned_trsm(T) : alg
    alg = resolve_factorization(getrs!, alg, T)
    check_native(:getrs!, alg)
    check_solve_algorithm(alg, A)
    check_pivots(ipiv, n)
    ws === nothing && needs_workspace(alg, Val(true)) &&
        throw_factorization_workspace(:getrs!, alg)
    ws === nothing ||
        check_workspace(:getrs!, ws, getrs_workspace_size(T, n, size(B, 2),
                                                          queried === nothing ? alg : queried))
    isempty(B) && return B
    o = one(real(T))
    if fa isa NoTrans
        swap_pivot_rows!(B, ipiv, 1:n)
        compose_solve!('L', 'N', 'U', o, A, B, ws, alg)
        compose_solve!('U', 'N', 'N', o, A, B, ws, alg)
    else
        t = fa isa ConjTrans ? 'C' : 'T'
        compose_solve!('U', t, 'N', o, A, B, ws, alg)
        compose_solve!('L', t, 'U', o, A, B, ws, alg)
        swap_pivot_rows!(B, ipiv, n:-1:1)
    end
    return B
end

# Every pivot is a row index.
function check_pivots(ipiv::AbstractVector, n::Int)
    @inbounds for j in eachindex(ipiv)
        1 <= ipiv[j] <= n || throw_pivot_index(j, ipiv[j], n)
    end
    return nothing
end

# Interchange row j of B with row ipiv[j] over all columns, for j in order.
# Each column takes the moves of the whole order, as the row-by-row form
# gives them, so the result is the same for every grouping of the columns.
# A row by row pass strides by the leading dimension for every pivot, which
# a cache holds only for a small `B`: a larger one is taken in groups of
# columns of about `SWAP_GROUP_BYTES`, and one with columns of at least a
# quarter of that column by column.
function swap_pivot_rows!(B::AbstractMatrix, ipiv::AbstractVector, order)
    n, m = size(B)
    column = n * swap_element_bytes(eltype(B))
    if column * m <= SWAP_GROUP_BYTES
        swap_pivot_columns!(B, ipiv, order, 1, m)
    elseif 4 * column >= SWAP_GROUP_BYTES
        @inbounds for c in 1:m, j in order
            p = ipiv[j]
            p == j && continue
            b = B[j, c]
            B[j, c] = B[p, c]
            B[p, c] = b
        end
    else
        group = SWAP_GROUP_BYTES ÷ column
        c0 = 1
        while c0 <= m
            c1 = min(c0 + group - 1, m)
            swap_pivot_columns!(B, ipiv, order, c0, c1)
            c0 = c1 + 1
        end
    end
    return B
end

# The interchanges of `order` in the columns c0, ..., c1, row by row.
@inline function swap_pivot_columns!(B::AbstractMatrix, ipiv::AbstractVector, order, c0::Int,
                                     c1::Int)
    @inbounds for j in order
        p = ipiv[j]
        p == j && continue
        for c in c0:c1
            b = B[j, c]
            B[j, c] = B[p, c]
            B[p, c] = b
        end
    end
    return nothing
end

# The bytes of a group of columns of the interchanges: half of a 32 KiB L1
# data cache. It changes the speed only.
const SWAP_GROUP_BYTES = 16384
swap_element_bytes(::Type{T}) where {T} = isbitstype(T) ? sizeof(T) : sizeof(Int)

@noinline throw_pivot_type(kernel::Symbol, E::Type) =
    throw(ArgumentError("$kernel: ipiv has element type $E; the pivot indices are Int"))
@noinline throw_getrs_pivots(n::Int, k::Int) =
    throw(DimensionMismatch("getrs!: A has order $n and ipiv has length $k; ipiv must have " *
                            "$n elements"))
@noinline throw_pivot_index(j::Int, p::Int, n::Int) =
    throw(ArgumentError("getrs!: ipiv[$j] = $p is not a row index from 1 to $n"))

"""
    getrs_workspace_size(T, n, m[, alg]) -> Int

The number of bytes of workspace that `getrs!` with the algorithm `alg` of
`trsm!` can use for factors of order `n` and `m` right-hand sides of
element type `T`: [`trsm_workspace_size`](@ref)`(T, 'L', n, m, alg)`, whose
rules apply with the checks of `getrs!`.
"""
function getrs_workspace_size(::Type{T}, n::Integer, m::Integer,
                              alg::Algorithm=plain_algorithm()) where {T}
    (n >= 0 && m >= 0) ||
        throw_solve_workspace_dims(:getrs_workspace_size, n, m)
    alg = alg isa Tuned ? tuned_trsm(T) : alg
    alg = resolve_factorization(getrs!, alg, T)
    check_native(:getrs!, alg)
    check_solve_algorithm(alg, NoElements{T}())
    return trsm_workspace_size(T, 'L', n, m, alg)
end

default_algorithm(::typeof(getrs!), A::AbstractMatrix{T}, ::AbstractVector{Int},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_trsm(T)
default_algorithm(::typeof(getrs!), A::AbstractMatrix, ::AbstractVector, B::AbstractMatrix) =
    Reference()

# The depth and the underflow weight, as for potrs!: the sum of the depths
# of the two solves of order n, and the weight of each solve, whose
# allowance for the second reaches the residual multiplied by the factor of
# the first.
function rounding_depth(::typeof(getrs!), alg::Algorithm, ::Type{T}, n::Integer) where {T<:Number}
    return checked_depth(Int128(2) * rounding_depth(trsm!, Reference(), T, n))
end
function underflow_weight(::typeof(getrs!), alg::Algorithm, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    return underflow_weight(trsm!, Reference(), T, one(real(T)), n)
end
