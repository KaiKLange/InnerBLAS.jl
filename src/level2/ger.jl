"""
    InnerBLAS.ger!(α, x, y, A[, alg]) -> A
    InnerBLAS.geru!(α, x, y, A[, alg]) -> A
    InnerBLAS.gerc!(α, x, y, A[, alg]) -> A

Overwrite `A` with `A + α*x*transpose(y)`, the rank-one update of the BLAS
`ger` and `geru`; `gerc!` uses `adjoint(y)`, the conjugated `y`. `geru!` is
`ger!`. `A` is `m × n` for `x` of length `m` and `y` of length `n`, and must
not alias `x` or `y`.

The kernel computes in `T`, the promotion of the element types of `x`, `y`
and `A`. `α` is converted to `real(T)` if it is real and to `T` otherwise,
and the kernel computes with the converted value. Each element is
`fma_axpy(α, scale(op(y[j]), x[i]), A[i, j])`: the product of the two
elements rounded once per real component (`scale`), then added to `A[i, j]`
times `α` by `fma`.

With `α == 0` after conversion or an empty `A`, returns `A` unchanged
without reading `x` or `y`, as the reference BLAS does. Raises a
`DimensionMismatch` if the lengths do not fit, and an `ArgumentError` for
arrays with offset axes or with element types that are not concrete, for a
complex `α` with a nonzero imaginary part when `T` is real, and for an `A`
that cannot hold values of `T` (`check_result_type`): a real `A` for a
complex `T`, or an integer or rational `A` for floating-point data. `alg`
defaults to [`default_algorithm(ger!, x, y, A)`](@ref default_algorithm);
with [`Vectorized`](@ref) every layout gives the bits of the reference
kernel.
"""
function ger!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
              alg::Algorithm=default_algorithm(ger!, x, y, A))
    ger_checked!(Val(false), α, x, y, A, alg)
    return A
end
geru!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
      alg::Algorithm=default_algorithm(ger!, x, y, A)) = ger!(α, x, y, A, alg)
function gerc!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
               alg::Algorithm=default_algorithm(ger!, x, y, A))
    ger_checked!(Val(eltype(y) <: Complex), α, x, y, A, alg)
    return A
end

@doc (@doc ger!) geru!
@doc (@doc ger!) gerc!

# Check the arguments and run the selected kernel; the public entry point
# returns `A`.
function ger_checked!(conj_y::Val, α::Number, x::AbstractVector, y::AbstractVector,
                      A::AbstractMatrix, alg::Algorithm)
    check_arrays(:ger!, x, y, A)
    m, n = check_ger_dims(x, y, A)
    check_algorithm(:ger!, alg, x, y, A)
    T = compute_type(x, y, A)
    check_result_type(:ger!, T, A, :A)
    αT = convert_scalar(:ger!, :α, T, α)
    (m == 0 || n == 0 || iszero(αT)) && return nothing
    ger_kernel!(alg, layout(A, x, y), conj_y, αT, x, y, A, m, n)
    return nothing
end

"""
    check_ger_dims(x, y, A) -> (m, n)

Raise a `DimensionMismatch` unless `A` is `m × n` for `x` of length `m` and
`y` of length `n`, and return `(m, n)`.
"""
function check_ger_dims(x::AbstractVector, y::AbstractVector, A::AbstractMatrix)
    m, n = size(A)
    nx = vector_length(x)
    ny = vector_length(y)
    nx == m && ny == n && return (m, n)
    throw_ger_dims(m, n, nx, ny)
end

@noinline throw_ger_dims(m::Int, n::Int, nx::Int, ny::Int) =
    throw(DimensionMismatch("ger!: A has size $m × $n, x has length $nx, " *
                            "y has length $ny"))

"""
    ger_kernel!(alg, layout, conj_y, α, x, y, A, m, n)

Overwrite nonempty `A` of size `m × n` with `A + α*x*op(y)ᵀ` for nonzero `α`
converted to the compute type, where `op` conjugates `y` if `conj_y` is
`Val(true)`. Methods are defined per algorithm and layout. Returns
`nothing`.
"""
function ger_kernel! end
