"""
    InnerBLAS.copy!(y, x[, alg]) -> y

Overwrite `y` with `x`, element by element: the BLAS `copy`, with the
destination first as in Julia's `copy!(dst, src)`. `x` and `y` must have equal
length and must not alias. Each element is converted to the element type of
`y` as by `setindex!`; for equal element types the copy is exact.

Returns `y` unchanged for empty vectors. Raises a `DimensionMismatch` if the
lengths differ, and an `ArgumentError` for arrays with offset axes or with
element types that are not concrete, and for a complex `x` with a real `y`. A
conversion that the types do not allow, such as `0.5` to an integer type, raises
the error of `convert` after the elements before it have been copied. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(copy!, y, x)`](@ref default_algorithm): for the
four BLAS types `Streaming{W,2}(DEFAULT_STREAMING_BYTES)`, which requests
non-temporal stores when both vectors have unit stride and hold at least
16 MiB together. Cache behavior is target-dependent; see [`Streaming`](@ref).
"""
function copy!(y::AbstractVector, x::AbstractVector,
               alg::Algorithm=plain_algorithm(copy!, y, x))
    check_arrays(:copy!, y, x)
    check_written(:copy!, y)
    n = check_lengths(:copy!, x, y)
    check_algorithm(:copy!, loop_algorithm(alg), y, x)
    check_output_type(:copy!, compute_type(x, y), y)
    n == 0 && return y
    copy_kernel!(alg, layout(x, y), y, x, n)
    return y
end

"""
    InnerBLAS.swap!(x, y[, alg]) -> (x, y)

Exchange the elements of `x` and `y`, which must have equal length and the
same element type, and must not alias. The exchange is exact.

Returns `(x, y)` unchanged for empty vectors. Raises a `DimensionMismatch` if
the lengths differ, and an `ArgumentError` for arrays with offset axes or with
element types that are not concrete, and for different element types. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(swap!, x, y)`](@ref default_algorithm).
"""
function swap!(x::AbstractVector, y::AbstractVector,
               alg::Algorithm=plain_algorithm(swap!, x, y))
    check_arrays(:swap!, x, y)
    check_written(:swap!, x, y)
    n = check_lengths(:swap!, x, y)
    check_algorithm(:swap!, alg, x, y)
    eltype(x) === eltype(y) ||
        throw(ArgumentError("swap!: x has element type $(eltype(x)), y has element " *
                            "type $(eltype(y)); an exchange needs equal types"))
    n == 0 && return (x, y)
    swap_kernel!(alg, layout(x, y), x, y, n)
    return (x, y)
end

"""
    InnerBLAS.fill!(x, a[, alg]) -> x

Set every element of `x` to `a`, converted once to the element type of `x`.
`fill!(x, 0)` zeroes `x` without reading it.

Raises an `ArgumentError` for arrays with offset axes or with element types that
are not concrete, and for a complex `a` with a nonzero imaginary part when `x` is
real. A conversion that the type does not allow, such as `0.5` for integer data,
raises the error of `convert` before anything is written. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(fill!, x)`](@ref default_algorithm): for the four BLAS types
`Streaming{W,2}(DEFAULT_STREAMING_BYTES)`, which requests non-temporal stores for
a unit-stride x of at least 16 MiB. Cache behavior is target-dependent; see
[`Streaming`](@ref).
"""
function fill!(x::AbstractVector, a::Number)
    aT = plain_scalar(:fill!, :a, a, x)
    return fill!(x, aT, plain_algorithm(fill!, x))
end
function fill!(x::AbstractVector, a::Number, alg::Algorithm)
    fill_checked!(x, a, alg)
    return x
end

# The checks and the stores, apart from the public return, as `scal_checked!`.
function fill_checked!(x::AbstractVector, a::Number, alg::Algorithm)
    check_arrays(:fill!, x)
    check_written(:fill!, x)
    check_algorithm(:fill!, loop_algorithm(alg), x)
    T = eltype(x)
    aT = convert(T, convert_scalar(:fill!, :a, T, a))
    n = vector_length(x)
    n == 0 && return nothing
    fill_kernel!(alg, layout(x), aT, x, n)
    return nothing
end

"""
    copy_kernel!(alg, layout, y, x, n)

Overwrite nonempty `y` of length `n` with `x` of the same length. Methods are
defined per algorithm and layout. Returns `nothing`.
"""
function copy_kernel! end

"""
    swap_kernel!(alg, layout, x, y, n)

Exchange the elements of nonempty `x` and `y` of length `n` and equal element
type. Methods are defined per algorithm and layout. Returns `nothing`.
"""
function swap_kernel! end

"""
    fill_kernel!(alg, layout, a, x, n)

Set every element of nonempty `x` of length `n` to `a`, of the element type
of `x`, without reading `x`. Methods are defined per algorithm and layout.
Returns `nothing`.
"""
function fill_kernel! end
