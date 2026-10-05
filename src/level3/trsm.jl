"""
    InnerBLAS.trsm!(side, uplo, transA, diag, α, A, B[, alg]) -> B

Overwrite `B` with the solution `X` of `op(A)*X = α*B` (`side = 'L'`) or
`X*op(A) = α*B` (`side = 'R'`), where `A` is triangular.

`uplo` is `'U'` if `A` is upper triangular and `'L'` if it is lower
triangular; only that triangle of `A` is read. `transA` is `'N'`, `'T'` or
`'C'` for `op(A)` equal to `A`, its transpose or its adjoint, and `diag` is
`'U'` for a unit diagonal, which is not read, or `'N'` otherwise. Lowercase
letters are accepted. `A` is `m × m` for `side = 'L'` and `n × n` for
`side = 'R'`, where `B` is `m × n`.

The kernel computes in `T`, the promotion of the element types of `A` and
`B`, which must have floating-point components. `α` is converted to `real(T)`
if real and to `T` otherwise. Each element of `X` is computed by
substitution: with `op(A)` lower triangular and `side = 'L'`, the element
`(i, j)` starts from `t = α*B[i, j]`, then subtracts `op(A)[i, p]*X[p, j]`
for `p = 1, ..., i - 1` in this order, each with explicit `fma` on real
components (`fma_dot` with the negated first factor), and is then `t` divided
by `op(A)[i, i]` (`divide`), or `t` itself for a unit diagonal. An upper
triangular `op(A)` takes the rows from the last, and subtracts the terms
`p = m, ..., i + 1`. For `side = 'R'` the columns take the same roles: the
element `(i, j)` subtracts `X[i, p]*op(A)[p, j]` over the columns `p` before
`j` in the order of the substitution, from the first column for an upper
triangular `op(A)` and from the last for a lower triangular one. With
`α == 1` the start is `B[i, j]` itself. Complex division takes Smith's
algorithm with explicit `fma` (`divide`), not Base's.

These are the operations of every algorithm: [`Reference`](@ref) evaluates
them element by element, and a blocked driver keeps the order of the terms of
every element and so its bits.

With `α == 0`, `B` is set to zero without being read, and `A` is not read. If
`B` is empty, nothing is read or written. A zero on a diagonal that is read
gives infinite or NaN elements, as division by zero does; it is not checked.
`B` must not alias `A`.

Raises a `DimensionMismatch` if `A` is not square or does not have the order
that `side` requires, and an `ArgumentError` for an invalid flag, for arrays
with offset axes, with element types that are not concrete or a compute type
whose components are not floating-point numbers, for a complex `α` with a
nonzero imaginary part when `T` is real, and for a `B` that cannot hold
values of `T`. `alg` defaults to [`default_algorithm(trsm!, A, B)`](@ref
default_algorithm): for arrays of one BLAS element type the [`BySize`](@ref)
of `gemm!`, which runs its [`Unpacked`](@ref) tile; [`Reference`](@ref)
otherwise.

`Unpacked{W,R,NR,KU}` solves tiles of `R W` rows and `NR` columns of `B`,
each of which subtracts the terms of the unknowns solved before it with the
register tile of `gemm!` and then solves its own unknowns, with the bits of
`Reference` for every tile, except for the sign and payload of NaN results.
Arrays with unit-stride columns take the tiles; with `op(A)` transposed on
the left, a tile reads the rows of `A` one element at a time. Other layouts
run the loops of `Reference`.
"""
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               alg::Algorithm=default_algorithm(trsm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trsm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, alg)
end

"""
    TrsmFlags(left, forward, unit)

The side, the direction and the diagonal of a call of `trsm!` as run-time
values: `left` for `op(A)` on the left; `forward` for a substitution from the
first row (side 'L') or column (side 'R'), which is that of a lower
triangular `op(A)` on the left and an upper triangular one on the right; and
`unit` for a unit diagonal. As types, with the transpose flag, they gave 24
compiled entry points and drivers per element type and scalar, where the
values give 3, one per transpose flag.
"""
struct TrsmFlags
    left::Bool
    forward::Bool
    unit::Bool
end

function trsm_checked!(left::Bool, upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                       A::AbstractMatrix, B::AbstractMatrix, alg::Algorithm)
    check_arrays(:trsm!, A, B)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trsm_dims(left, size(A), size(B))
    check_trsm_algorithm(alg, A, B)
    T = compute_type(A, B)
    real(T) <: AbstractFloat || throw_trsm_type(T)
    check_result_type(:trsm!, T, B, :B)
    αT = convert_scalar(:trsm!, :α, T, α)
    (m == 0 || n == 0) && return B
    if iszero(αT)
        scale_columns!(alg, B, αT, m, n)
        return B
    end
    flags = TrsmFlags(left, op_lower(upper, fa) == left, unit)
    trsm_kernel!(alg, layout(A, B), flags, fa, αT, A, B, m, n)
    return B
end

@noinline throw_trsm_dims(left::Bool, sa, sb) =
    throw(DimensionMismatch("trsm!: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the " *
                            (left ? "rows" : "columns") * " of B"))

@noinline throw_trsm_type(::Type{T}) where {T} =
    throw(ArgumentError("trsm!: the compute type $T does not have floating-point " *
                        "components"))

# The algorithms of `trsm!`.
check_trsm_algorithm(::Reference, arrays::AbstractArray...) = nothing
check_trsm_algorithm(::Union{Unpacked,BySize}, arrays::AbstractArray...) =
    check_vectorized(:trsm!, arrays...)
check_trsm_algorithm(alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(:trsm!, alg)

"""
    trsm_kernel!(alg, layout, flags::TrsmFlags, fa, α, A, B, m, n)

Overwrite nonempty `B` of size `m × n` with the solution of
`op(A)*X = α*B` (`flags.left`) or `X*op(A) = α*B` for the triangle of `A`
that `flags.forward` and `fa` give, with nonzero `α` converted to the
compute type. Methods are defined per algorithm.
"""
function trsm_kernel! end
