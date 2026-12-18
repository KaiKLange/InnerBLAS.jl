"""
    InnerBLAS.axpy!(α, x, y[, alg]) -> y

Overwrite `y` with `α*x + y`. `x` and `y` must have equal length and must not
alias.

The compute type `T` normally promotes the element types of `x` and `y`.
An explicit [`Widened`](@ref) algorithm can increase this precision.
`α` is converted to `real(T)` if it is real and to `T` otherwise, and the
kernel computes with the converted value.

With `α == 0` after conversion or empty vectors, returns `y` unchanged without
reading `x`, as the reference BLAS does. Raises a `DimensionMismatch` if the
lengths differ, and an `ArgumentError` for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero imaginary
part when `T` is real, and for a `y` that cannot hold values of `T`
(`check_result_type`): a real `y` for a complex `T`, or an integer or rational
`y` for floating-point data. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(axpy!, x, y)`](@ref default_algorithm).
"""
function axpy!(α::Number, x::AbstractVector, y::AbstractVector)
    a = plain_scalar(:axpy!, :α, α, x, y)
    return axpy!(a, x, y, plain_algorithm(axpy!, x, y))
end
function axpy!(α::Number, x::AbstractVector, y::AbstractVector,
               alg::Algorithm)
    check_arrays(:axpy!, x, y)
    n = check_lengths(:axpy!, x, y)
    check_algorithm(:axpy!, alg, x, y)
    T = compute_type(alg, x, y)
    check_result_type(:axpy!, T, y)
    αT = convert_scalar(:axpy!, :α, T, α)
    (n == 0 || exact_zero(αT)) && return y
    axpy_kernel!(alg, layout(x, y), αT, x, y, n)
    return y
end

"""
    axpy_kernel!(alg, layout, α, x, y, n)

Overwrite nonempty `y` of length `n` with `α*x + y` for nonzero `α`, which the
entry point has converted to the compute type. Methods are defined per
algorithm and layout. Returns `nothing`.
"""
function axpy_kernel! end
