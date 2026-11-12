"""
    InnerBLAS.dotc(x, y[, alg]) -> Number

The conjugated inner product `xᴴy = Σᵢ conj(xᵢ) yᵢ` of two vectors of equal
length. The read-only arguments may alias each other. For real element types
it equals [`dotu`](@ref). The result and accumulators have the promoted
product type, widened when an explicit [`Widened`](@ref) policy requests it.

Returns `zero` of the result type for empty vectors without reading them. Raises
a `DimensionMismatch` if the lengths differ and an `ArgumentError` for arrays
with offset axes or with element types that are not concrete. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(dotc, x, y)`](@ref default_algorithm).
"""
function dotc(x::AbstractVector, y::AbstractVector,
              alg::Algorithm=plain_algorithm(dotc, x, y))
    return dot_checked(:dotc, x, y, alg)
end

function dot_checked(kernel::Symbol, x::AbstractVector, y::AbstractVector, alg::Algorithm)
    check_arrays(kernel, x, y)
    n = check_lengths(kernel, x, y)
    check_algorithm(kernel, alg, x, y)
    n == 0 && return integer_value(zero(dot_result_type(alg, x, y)))
    flag = eltype(x) <: Real ? Trans() : ConjTrans()
    return integer_value(dot_kernel(alg, kernel_layout(alg, x, y), flag, x, y, n))
end

"""
    InnerBLAS.dotu(x, y[, alg]) -> Number

Return the unconjugated inner product `xᵀy = Σᵢ xᵢ yᵢ` of equal-length
vectors. Read-only operands may alias. The result type, empty-input behavior,
algorithm choices, and errors are those of [`dotc`](@ref); x is not conjugated.
"""
function dotu(x::AbstractVector, y::AbstractVector,
              alg::Algorithm=plain_algorithm(dotu, x, y))
    check_arrays(:dotu, x, y)
    n = check_lengths(:dotu, x, y)
    check_algorithm(:dotu, alg, x, y)
    n == 0 && return integer_value(zero(dot_result_type(alg, x, y)))
    return integer_value(dot_kernel(alg, kernel_layout(alg, x, y), Trans(), x, y, n))
end

"""
    InnerBLAS.dot(x, y[, alg]) -> Number

Return `Σᵢ conj(xᵢ) yᵢ`, with the first argument conjugated as in
`LinearAlgebra.dot` for numeric vectors. This is an alias of [`dotc`](@ref),
including its result type, aliasing rules, empty-input behavior, and errors.
"""
dot(x::AbstractVector, y::AbstractVector, alg::Algorithm=plain_algorithm(dotc, x, y)) =
    dot_checked(:dot, x, y, alg)

dot_result_type(x::AbstractVector, y::AbstractVector) = product_type(eltype(x), eltype(y))
dot_result_type(alg::Algorithm, x::AbstractVector, y::AbstractVector) =
    widened(alg, dot_result_type(x, y))

"""
    dot_kernel(alg, layout, flag, x, y, n)

The inner product of nonempty `x` and `y` of length `n`, with `x` conjugated
if `flag` is `ConjTrans()`. Methods are defined per algorithm and layout.
"""
function dot_kernel end
