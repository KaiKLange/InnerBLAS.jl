"""
    InnerBLAS.syr!(uplo, α, x, A[, alg]) -> A
    InnerBLAS.her!(uplo, α, x, A[, alg]) -> A

Overwrite the triangle `uplo` of `A` with the same triangle of
`A + α*x*transpose(x)`, the symmetric rank-one update of the BLAS `syr`, or
of `A + α*x*adjoint(x)` with a real `α`, the Hermitian rank-one update of
`her`. `A` is `n × n` for `x` of length `n`, and must not alias `x`; `uplo`
is `'U'` for the upper triangle, `i <= j`, and `'L'` for the lower one. The
other triangle is not read or written. `her!` for a real element type is
`syr!`.

The kernel computes in `T`, the promotion of the element types of `x` and
`A`. `α` is converted to `real(T)` if it is real and to `T` otherwise for
`syr!`, and to `real(T)` for `her!`, which raises an `ArgumentError` for a
complex `α` with a nonzero imaginary part. Each element of the triangle is
`fma_axpy(α, scale(op(x[j]), x[i]), A[i, j])`, the element formula of
[`ger!`](@ref) with `op(x[j]) = x[j]` for `syr!` and `conj(x[j])` for
`her!`, in the order of `ger!` over the rows of each column, so the bits are
those of `ger!` on the elements of the triangle. The diagonal of `her!` for
a complex type takes the rule of [`herk!`](@ref): its real part with an
imaginary part of positive zero, since the product `conj(x[j]) x[j]` leaves
the rounding error of its two real products in the imaginary part.

With `α == 0` after conversion or an empty `A`, returns `A` unchanged
without reading `x` or `A`, with the diagonal bits of `her!` untouched, as
the reference `zher` does; a scalar with a zero value and nonzero further
components, such as a dual number, is not zero. Raises a
`DimensionMismatch` if `A` is not square with the length of `x`, and an
`ArgumentError` for an invalid `uplo`, for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero
imaginary part when the scalar must be real, and for an `A` that cannot
hold values of `T` (`check_result_type`). `alg` defaults to
[`default_algorithm(syr!, x, A)`](@ref default_algorithm); with
[`Vectorized`](@ref) every layout gives the bits of the reference kernel,
and a unit-stride `A` is loaded and stored by vectors whatever the stride
of `x`.
"""
function syr!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              alg::Algorithm=default_algorithm(syr!, x, A))
    syr_checked!(:syr!, Val(false), uplo_flag(uplo), α, x, A, alg)
    return A
end
function her!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              alg::Algorithm=default_algorithm(her!, x, A))
    syr_checked!(:her!, Val(true), uplo_flag(uplo), α, x, A, alg)
    return A
end

@doc (@doc syr!) her!

const SyrKernel = Union{typeof(syr!),typeof(her!)}

# Check the arguments and run the selected kernel; the public entry point
# returns `A`. For a real type her! is syr!.
function syr_checked!(kernel::Symbol, herm::Val, uplo::UpLo, α::Number, x::AbstractVector,
                      A::AbstractMatrix, alg::Algorithm)
    check_arrays(kernel, x, A)
    n = check_syr_dims(kernel, x, A)
    check_algorithm(kernel, alg, x, A)
    T = compute_type(alg, x, A)
    check_result_type(kernel, T, A, :A)
    αT = convert_scalar(kernel, :α, herm === Val(true) ? real(T) : T, α)
    (n == 0 || exact_zero(αT)) && return nothing
    h = T <: Real ? Val(false) : herm
    syr_kernel!(alg, layout(x, A), uplo, h, αT, x, A, n)
    return nothing
end

"""
    check_syr_dims(kernel, x, A) -> n

Raise a `DimensionMismatch` unless `A` is `n × n` for `x` of length `n`, and
return `n`.
"""
function check_syr_dims(kernel::Symbol, x::AbstractVector, A::AbstractMatrix)
    n = vector_length(x)
    size(A) == (n, n) && return n
    throw_syr_dims(kernel, size(A), n)
end

@noinline throw_syr_dims(kernel::Symbol, sa, n::Int) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), x has length $n; " *
                            "A must be square with the length of x"))

"""
    syr_kernel!(alg, layout, uplo, herm, α, x, A, n)

Overwrite the triangle `uplo` of nonempty `A` of size `n × n` with that of
`A + α*x*op(x)ᵀ` for nonzero `α` converted to the compute type, where `op`
conjugates `x` if `herm` is `Val(true)`, in which case `α` is real and the
diagonal is made real. Methods are defined per algorithm and layout.
Returns `nothing`.
"""
function syr_kernel! end
