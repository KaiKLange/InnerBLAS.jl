"""
    InnerBLAS.axpby!(α, x, β, y[, alg]) -> y

Overwrite `y` with `α*x + β*y`. `x` and `y` must have equal length and must
not alias.

The kernel computes in `T`, the promotion of the element types of `x` and `y`.
`α` and `β` are converted to `real(T)` if they are real and to `T` otherwise,
and the kernel computes with the converted values. With nonzero `α` and `β`,
each element is `fma_axpy(α, x[i], scale(β, y[i]))`: for real data,
`fma(α, x[i], β*y[i])`.

Quick paths, tested after conversion: with `α == 0`, `x` is not read and `y`
becomes `β*y`, which with `β == 0` sets `y` to zero without reading it and
with `β == 1` leaves `y` unwritten. With `β == 0` and `α != 0`, `y` becomes
`α*x` without being read, so NaN or uninitialized values in `y` do not
propagate. Empty vectors return `y` unchanged.

Raises a `DimensionMismatch` if the lengths differ, and an `ArgumentError` for
arrays with offset axes or with element types that are not concrete, for a
complex `α` or `β` with a nonzero imaginary part when `T` is real, and for a `y`
that cannot hold values of `T` (`check_result_type`): a real `y` for a complex
`T`, or an integer or rational `y` for floating-point data. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(axpby!, x, y)`](@ref default_algorithm).
"""
function axpby!(α::Number, x::AbstractVector, β::Number, y::AbstractVector)
    a = plain_scalar(:axpby!, :α, α, x, y)
    b = plain_scalar(:axpby!, :β, β, x, y)
    return axpby!(a, x, b, y, plain_algorithm(axpby!, x, y))
end
function axpby!(α::Number, x::AbstractVector, β::Number, y::AbstractVector,
                alg::Algorithm)
    axpby_checked!(α, x, β, y, alg)
    return y
end

# The checks and the update, apart from the public return, as `scal_checked!`.
function axpby_checked!(α::Number, x::AbstractVector, β::Number, y::AbstractVector,
                        alg::Algorithm)
    check_arrays(:axpby!, x, y)
    n = check_lengths(:axpby!, x, y)
    check_algorithm(:axpby!, alg, x, y)
    T = compute_type(alg, x, y)
    check_result_type(:axpby!, T, y)
    αT = convert_scalar(:axpby!, :α, T, α)
    βT = convert_scalar(:axpby!, :β, T, β)
    n == 0 && return nothing
    # Branch before loading operands: alpha zero excludes x, and beta zero
    # excludes the old y even when either contains NaN or uninitialized data.
    if exact_zero(αT)
        scale_output!(alg, y, βT, n)
    elseif exact_zero(βT)
        scale_copy_kernel!(alg, layout(x, y), αT, x, y, n)
    else
        axpby_kernel!(alg, layout(x, y), αT, x, βT, y, n)
    end
    return nothing
end

"""
    axpby_kernel!(alg, layout, α, x, β, y, n)

Overwrite nonempty `y` of length `n` with `α*x + β*y` for nonzero `α` and
`β`, which the entry point has converted to the compute type. Methods are
defined per algorithm and layout. Returns `nothing`.
"""
function axpby_kernel! end

"""
    scale_copy_kernel!(alg, layout, α, x, y, n)

Overwrite nonempty `y` of length `n` with `α*x`, each element computed by
`scale`, without reading `y`. Methods are defined per algorithm and layout.
Returns `nothing`.
"""
function scale_copy_kernel! end
