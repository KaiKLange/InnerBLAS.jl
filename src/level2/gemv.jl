"""
    InnerBLAS.gemv!(trans, α, A, x, β, y[, alg]) -> y
    InnerBLAS.gemv!(α, opA, x, β, y[, alg]) -> y

Overwrite `y` with `α*op(A)*x + β*y`.

In the first form `trans` is a BLAS character: `'N'` for `op(A) = A`, `'T'` for
`transpose(A)`, `'C'` for `adjoint(A)`; lowercase letters are accepted. In the
second form `opA` is `A`, `transpose(A)` or `adjoint(A)` as a `LinearAlgebra`
wrapper. Both forms compute the same result with the same operations.

The kernel computes in `T`, the promotion of the element types of `A`, `x` and
`y`. `α` and `β` are each converted to `real(T)` if real and to `T` otherwise,
and the kernel computes with the converted values; a real scalar therefore
stays real, and a complex kernel skips the products with its imaginary part.

With `β == 0` after conversion, `y` is written without being read, so NaN or
uninitialized values in `y` do not propagate. If `op(A)` has no columns or
`α == 0`, the result is `β*y` and `A` and `x` are not read. This includes
`op(A)` of size `m × 0`, where the reference BLAS would leave `y` unscaled.
If `y` is empty, nothing is read or written. `y` must not alias `A` or `x`.

Raises a `DimensionMismatch` if the sizes do not fit, and an `ArgumentError` for
an invalid `trans`, for arrays with offset axes or with element types that are
not concrete, for conjugation without transposition (`transpose(adjoint(A))` of
a complex `A`), for a complex scalar with a nonzero imaginary part when `T` is
real, and for a `y` that cannot hold values of `T` (`check_result_type`): a real
`y` for a complex `T`, or an integer or rational `y` for floating-point data.
Only `Reference()` is supported; other algorithms raise an `ArgumentError`.
`alg` defaults to [`default_algorithm(gemv!, A, x, y)`](@ref default_algorithm).
"""
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector,
               alg::Algorithm=default_algorithm(gemv!, A, x, y))
    return gemv_checked!(op_flag(trans, eltype(A)), α, A, x, β, y, alg)
end

function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, alg::Algorithm=default_algorithm(gemv!, opA, x, y))
    flag, A = unwrap_op(opA)
    return gemv_checked!(flag, α, A, x, β, y, alg)
end

function gemv_checked!(flag::OpFlag, α::Number, A::AbstractMatrix, x::AbstractVector,
                       β::Number, y::AbstractVector, alg::Algorithm)
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    alg isa Reference || throw_algorithm(:gemv!, alg)
    T = compute_type(A, x, y)
    check_result_type(:gemv!, T, y)
    αT = convert_scalar(:gemv!, :α, T, α)
    βT = convert_scalar(:gemv!, :β, T, β)
    m == 0 && return y
    if n == 0 || iszero(αT)
        return scale_output!(y, βT)
    end
    gemv_kernel!(alg, layout(A, x, y), flag, αT, A, x, βT, y, m, n)
    return y
end

"""
    gemv_kernel!(alg, layout, flag, α, A, x, β, y, m, n)

Overwrite nonempty `y` of length `m` with `α*op(A)*x + β*y` for `x` of
nonzero length `n` and nonzero `α`, where `op` is given by `flag`, `op(A)` has
size `m × n`, and `α` and `β` are converted to the compute type. With `β == 0`
it must not read `y`. Methods are defined per algorithm and layout.
"""
function gemv_kernel! end
