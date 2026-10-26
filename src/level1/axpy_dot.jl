"""
    InnerBLAS.axpy_dot!(α, x, y, z[, alg]) -> Number

Overwrite `y` with `α*x + y` and return the inner product `Σᵢ conj(zᵢ) yᵢ`
of `z` and the updated `y`, in one pass over the vectors. `y` gets the bits
of [`axpy!`](@ref)`(α, x, y, alg)`, and the result has the bits of
[`dotc`](@ref)`(z, y, alg)` on the updated `y`, with the result type of
`dotc` and its error bound ([`rounding_depth`](@ref) and
[`underflow_weight`](@ref) of `dotc`). `z` may be `y` itself, for the
squared norm of the updated vector, and may alias `x`; `y` must not alias
`x`, and `z` must not overlap `y` otherwise. The vectors have equal
lengths.

The update computes in `T`, the promotion of the element types of `x` and
`y` widened by `alg` (`promote_type(F, T)` for `Widened{F}`), with `α`
converted to it as by `axpy!` with `alg`, and each updated element is
rounded once into `y`; the inner product reads the stored elements. With
`α == 0` after this conversion, `y` is not written and `x` is not read, and
the result is `dotc(z, y, alg)`. A widened `alg` can therefore update `y`
where the call without it, whose `α` converts to zero in a narrow type,
leaves it unchanged. Empty vectors give `zero` of the result type without
reading them.

Raises the errors of `axpy!` and of `dotc`: a `DimensionMismatch` if the
lengths differ, and an `ArgumentError` for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero
imaginary part when `T` is real, and for a `y` that cannot hold values of
`T`. `alg` is `Reference()`, `Widened{F}(Reference())`, which widens both
the update and the inner product, or `Vectorized{W,U}()` for vectors of one
BLAS element type. [`Fast`](@ref) selects the default algorithm;
`Widened{F}(Fast())` selects the widened reference. `alg` defaults to
[`default_algorithm(axpy_dot!, x, y, z)`](@ref default_algorithm), the
default of `dotc` for vectors of one element type and `Reference()`
otherwise, so that the default call gives the bits of `axpy!` followed by
`dotc` with their defaults.
"""
function axpy_dot!(α::Number, x::AbstractVector, y::AbstractVector, z::AbstractVector,
                   alg::Algorithm=default_algorithm(axpy_dot!, x, y, z))
    check_arrays(:axpy_dot!, x, y, z)
    n = check_lengths(:axpy_dot!, x, y)
    check_lengths(:axpy_dot!, y, z)
    check_algorithm(:axpy_dot!, alg, x, y, z)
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
        y[i] = fma_axpy(α, x[i], y[i])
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
