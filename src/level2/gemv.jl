"""
    InnerBLAS.gemv!(trans, α, A, x, β, y[, alg]) -> y
    InnerBLAS.gemv!(α, opA, x, β, y[, alg]) -> y

Overwrite `y` with `α*op(A)*x + β*y`.

In the first form `trans` is a BLAS character: `'N'` for `op(A) = A`, `'T'` for
`transpose(A)`, `'C'` for `adjoint(A)`; lowercase letters are accepted. In the
second form `opA` is `A`, `transpose(A)` or `adjoint(A)` as a `LinearAlgebra`
wrapper. Both forms compute the same result with the same operations.

With `β == 0`, `y` is written without being read, so NaN or uninitialized
values in `y` do not propagate. If `op(A)` has no columns or `α == 0`, the
result is `β*y` and `A` and `x` are not read; this includes `op(A)` of size
`m × 0`, where the reference BLAS would leave `y` unscaled. If `y` is empty,
nothing is read or written. `y` must not alias `A` or `x`.

Raises a `DimensionMismatch` if the sizes do not fit, an `ArgumentError` for an
invalid `trans`, for arrays with offset axes, and for conjugation without
transposition (`transpose(adjoint(A))` of a complex `A`). `alg` defaults to
[`default_algorithm(gemv!, A, x, y)`](@ref default_algorithm).
"""
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, alg::Algorithm=default_algorithm(gemv!, A, x, y))
    return gemv_checked!(op_flag(trans, eltype(A)), α, A, x, β, y, alg)
end

function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, alg::Algorithm=default_algorithm(gemv!, opA, x, y))
    flag, A = unwrap_op(opA)
    return gemv_checked!(flag, α, A, x, β, y, alg)
end

function gemv_checked!(flag::OpFlag, α::Number, A::AbstractMatrix, x::AbstractVector,
                       β::Number, y::AbstractVector, alg::Algorithm)
    check_one_based(:gemv!, A, x, y)
    check_gemv_dims(flag, A, x, y)
    isempty(y) && return y
    if isempty(x) || iszero(α)
        return scale_output!(y, β)
    end
    gemv_kernel!(alg, layout(A, x, y), flag, α, A, x, β, y)
    return y
end

"""
    gemv_kernel!(alg, layout, flag, α, A, x, β, y)

Overwrite nonempty `y` with `α*op(A)*x + β*y` for nonempty `x` and nonzero `α`,
where `op` is given by `flag`. With `β == 0` it must not read `y`. Methods are
defined per algorithm and layout.
"""
function gemv_kernel! end
