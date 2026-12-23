"""
    InnerBLAS.axpy_dot!(α, x, y, z[, alg]) -> Number

Update `y = α*x + y` and return `Σᵢ conj(zᵢ) yᵢ` using the updated, stored
y values in one pass. All vectors must have equal length. The output y must
not alias x. Read-only z may alias x, and `z === y` is supported for the
squared norm of the updated vector; any other overlap of z with y is invalid.

Reference and Vectorized give the bits of [`axpy!`](@ref) followed by
[`dotc`](@ref) with the same algorithm. The update uses the promoted x/y
compute type, widened by an explicit [`Widened`](@ref) algorithm, and each
stored update rounds to y's element type before entering the dot product.
The result type and error bounds are those of dotc on z and the updated y.

Alpha converts as in axpy! before testing for zero. A converted zero leaves
y unchanged, does not read x, and returns dotc(z, y, alg). Widening can keep
an alpha nonzero when it would underflow in the storage type. Empty vectors
return zero of the result type without reading them.

Accepted algorithms include Reference, widened Reference, and Vectorized for
one BLAS element type. [`Fast`](@ref) can use masked tails or alignment peeling
with a different reduction order; widened Fast uses the widened reference.
Omitting the algorithm selects [`Fast`](@ref). The reproducible default
uses the `dotc` algorithm when all three vectors have one BLAS element
type and `Reference()` otherwise. For mixed types, compare the result
with separate calls that also use `Reference()`.

Raises the dimension, element-type, scalar-conversion, and output-type errors
of axpy! and dotc. Both pairs of element types are checked before any write,
including when the converted alpha is zero.
"""
function axpy_dot!(α::Number, x::AbstractVector, y::AbstractVector, z::AbstractVector)
    a = plain_scalar(:axpy_dot!, :α, α, x, y)
    return axpy_dot!(a, x, y, z, plain_algorithm(axpy_dot!, x, y, z))
end
function axpy_dot!(α::Number, x::AbstractVector, y::AbstractVector, z::AbstractVector,
                   alg::Algorithm)
    check_arrays(:axpy_dot!, x, y, z)
    n = check_lengths(:axpy_dot!, x, y)
    check_lengths(:axpy_dot!, y, z)
    check_algorithm(:axpy_dot!, alg, x, y)
    check_algorithm(:axpy_dot!, alg, z, y)
    T = compute_type(alg, x, y)
    check_result_type(:axpy_dot!, T, y)
    αT = convert_scalar(:axpy_dot!, :α, T, α)
    n == 0 && return integer_value(zero(dot_result_type(alg, z, y)))
    flag = eltype(z) <: Real ? Trans() : ConjTrans()
    exact_zero(αT) &&
        return integer_value(dot_kernel(alg, kernel_layout(alg, z, y), flag, z, y, n))
    lay = layout(x, y, z)
    z === y &&
        return integer_value(axpy_dot_kernel!(alg, lay, Val(true), flag, αT, x, y, z, n))
    return integer_value(axpy_dot_kernel!(alg, lay, Val(false), flag, αT, x, y, z, n))
end

"""
    axpy_dot_kernel!(alg, layout, same, flag, α, x, y, z, n)

Overwrite nonempty `y` of length `n` with `α*x + y` for nonzero `α` and
return the inner product of `z` and the updated `y`, with `z` conjugated
if `flag` is `ConjTrans()`; `same` is `Val(true)` when `z` is `y`. Methods
are defined per algorithm and layout.
"""
function axpy_dot_kernel! end

# Reference kernel of `axpy_dot!`.
#
# Evaluation: for i = 1, ..., n, the update of the reference `axpy!`,
# `y[i] = fma_axpy(α, x[i], y[i])`, and then the update of the reference
# `dotc` with the stored element, `s = fma_dot(s, conj(z[i]), y[i])`, from
# `s = 0`. Each element of `y` and the sum therefore have the bits of the two
# reference kernels, and their depths and weights.
function axpy_dot_kernel!(alg::ReferenceAlgorithm, ::Layout, ::Val{same},
                          flag::Union{Trans,ConjTrans}, α::Number, x::AbstractVector,
                          y::AbstractVector, z::AbstractVector, n::Int) where {same}
    s = zero(dot_result_type(alg, z, y))
    R = real(typeof(s))
    @inbounds for i in 1:n
        y[i] = store_value(eltype(y), fma_axpy(α, x[i], y[i]))
        # Reload the stored value so a narrower y rounds before the dot.
        yi = y[i]
        zi = same ? yi : z[i]
        s = fma_dot(s, op_conj(flag, widen_to(R, zi)), widen_to(R, yi))
    end
    return s
end

default_algorithm(::typeof(axpy_dot!), ::AbstractVector, ::AbstractVector,
                  ::AbstractVector) = Reference()
default_algorithm(::typeof(axpy_dot!), x::AbstractVector{T}, y::AbstractVector{T},
                  z::AbstractVector{T}) where {T<:BlasFloat} = default_algorithm(dotc, z, y)
array_kinds(::typeof(axpy_dot!)) = (:vector, :vector, :vector)
