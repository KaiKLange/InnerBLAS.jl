"""
    InnerBLAS.scal!(α, x[, alg]) -> x

Overwrite `x` with `α*x`.

The kernel computes in `T`, the element type of `x`. `α` is converted to
`real(T)` if it is real and to `T` otherwise, and the kernel computes with the
converted value: a real `α` multiplies each real component once, and a complex
`α` of complex data uses the fixed form `(αr xr - αi xi, αr xi + αi xr)` with
one `fma` per component (`scale`).

Quick paths, tested after conversion: with `α == 0`, `x` is set to zero without
being read, so NaN and Inf entries do not propagate; the reference BLAS
multiplies instead. With `α == 1`, or an empty `x`, `x` is neither read nor
written. Raises an `ArgumentError` for arrays with offset axes or with element
types that are not concrete, and for a complex `α` with a nonzero imaginary part
when `x` is real. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(scal!, x)`](@ref default_algorithm).
"""
function scal!(α::Number, x::AbstractVector)
    a = plain_scalar(:scal!, :α, α, x)
    return scal!(a, x, plain_algorithm(scal!, x))
end
function scal!(α::Number, x::AbstractVector, alg::Algorithm)
    scal_checked!(α, x, alg)
    return x
end

# The checks and the update, apart from the public return: an out-of-line
# call returns nothing, so that a caller that passes a view need not keep
# the returned view in a GC frame.
function scal_checked!(α::Number, x::AbstractVector, alg::Algorithm)
    check_arrays(:scal!, x)
    check_algorithm(:scal!, alg, x)
    T = compute_type(alg, x)
    check_result_type(:scal!, T, x, :x)
    αT = convert_scalar(:scal!, :α, T, α)
    n = vector_length(x)
    (n == 0 || exact_one(αT)) && return nothing
    if exact_zero(αT)
        fill_kernel!(alg, layout(x), zero(eltype(x)), x, n)
    else
        scal_kernel!(alg, layout(x), αT, x, n)
    end
    return nothing
end

"""
    scal_kernel!(alg, layout, α, x, n)

Overwrite nonempty `x` of length `n` with `α*x` for `α` other than 0 and 1,
which the entry point has converted to the compute type. Methods are defined
per algorithm and layout. Returns `nothing`.
"""
function scal_kernel! end
