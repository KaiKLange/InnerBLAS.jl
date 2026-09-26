"""
    InnerBLAS.axpy!(α, x, y[, alg]) -> y

Overwrite `y` with `α*x + y`. `x` and `y` must have equal length and must not
alias.

With `α == 0` or empty vectors, returns `y` unchanged without reading `x`, as
the reference BLAS does. Raises a `DimensionMismatch` if the lengths differ and
an `ArgumentError` for arrays with offset axes. `alg` defaults to
[`default_algorithm(axpy!, x, y)`](@ref default_algorithm).
"""
function axpy!(α::Number, x::AbstractVector, y::AbstractVector,
               alg::Algorithm=default_algorithm(axpy!, x, y))
    check_one_based(:axpy!, x, y)
    check_lengths(:axpy!, x, y)
    (isempty(y) || iszero(α)) && return y
    axpy_kernel!(alg, layout(x, y), α, x, y)
    return y
end

"""
    axpy_kernel!(alg, layout, α, x, y)

Overwrite nonempty `y` with `α*x + y` for nonzero `α`. Methods are defined per
algorithm and layout.
"""
function axpy_kernel! end
