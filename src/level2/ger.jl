"""
    InnerBLAS.ger!(α, x, y, A[, alg]) -> A
    InnerBLAS.geru!(α, x, y, A[, alg]) -> A
    InnerBLAS.gerc!(α, x, y, A[, alg]) -> A

Overwrite `A` with `A + α*x*transpose(y)`, the rank-one update of the BLAS
`ger` and `geru`; `gerc!` uses `adjoint(y)`, the conjugated `y`. `geru!` is
`ger!`. `A` is `m × n` for `x` of length `m` and `y` of length `n`, and must
not alias `x` or `y`. For complex data, `InnerBLAS.ger!` is unconjugated;
`LinearAlgebra.BLAS.ger!` uses the conjugated update instead.

The kernel computes in `T`, the promotion of the element types of `x`, `y`
and `A`. `α` is converted to `real(T)` if it is real and to `T` otherwise,
and the kernel computes with the converted value. Each element is
`fma_axpy(α, scale(op(y[j]), x[i]), A[i, j])`: the product of the two
elements formed by `scale`, then added to `A[i, j]` times `α` by `fma`.
The product has one rounding for real data and two per component for complex
data; a complex `α` also requires two fused operations per component.

With `α == 0` after conversion or an empty `A`, returns `A` unchanged
without reading `x` or `y`, as the reference BLAS does. Raises a
`DimensionMismatch` if the lengths do not fit, and an `ArgumentError` for
arrays with offset axes or with element types that are not concrete, for a
complex `α` with a nonzero imaginary part when `T` is real, and for an `A`
that cannot hold values of `T` (`check_result_type`): a real `A` for a
complex `T`, or an integer or rational `A` for floating-point data. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(ger!, x, y, A)`](@ref default_algorithm);
with [`Vectorized`](@ref) every layout gives the bits of the reference
kernel. With operands of one element type, a unit-stride `A` is loaded and
stored by vectors whatever the strides of `x` and `y`.
"""
function ger!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix)
    a = plain_scalar(:ger!, :α, α, x, y, A)
    return ger!(a, x, y, A, plain_algorithm(ger!, x, y, A))
end
function ger!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
              alg::Algorithm)
    ger_checked!(:ger!, Val(false), α, x, y, A, alg)
    return A
end
function geru!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix)
    a = plain_scalar(:geru!, :α, α, x, y, A)
    return geru!(a, x, y, A, plain_algorithm(geru!, x, y, A))
end
geru!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
      alg::Algorithm) =
    (ger_checked!(:geru!, Val(false), α, x, y, A, alg); A)
function gerc!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix)
    a = plain_scalar(:gerc!, :α, α, x, y, A)
    return gerc!(a, x, y, A, plain_algorithm(ger!, x, y, A))
end
function gerc!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
               alg::Algorithm)
    ger_checked!(:gerc!, Val(eltype(y) <: Complex), α, x, y, A, alg)
    return A
end

@doc (@doc ger!) geru!
@doc (@doc ger!) gerc!

# Check the arguments and run the selected kernel; the public entry point
# returns `A`.
function ger_checked!(kernel::Symbol, conj_y::Val, α::Number, x::AbstractVector,
                      y::AbstractVector, A::AbstractMatrix, alg::Algorithm, fast::Bool=false)
    check_arrays(kernel, x, y, A)
    m, n = check_ger_dims(x, y, A, kernel)
    check_algorithm(kernel, alg, x, y, A)
    T = compute_type(alg, x, y, A)
    check_result_type(kernel, T, A, :A)
    αT = convert_scalar(kernel, :α, T, α)
    (m == 0 || n == 0 || exact_zero(αT)) && return nothing
    lay = layout(A, x, y)
    if Sys.ARCH === :aarch64 && fast && alg isa Vectorized && T === ComplexF64 &&
       lay isa UnitStride && 8192 <= m <= 24576 && 8 <= n <= 32 && αT == -1
        # One complex element fits a NEON vector. Four columns can then
        # share x while keeping both parts of each coefficient in registers.
        GC.@preserve x y A ger_group_sizes!(Vectorized{1,2}(), Val(4), lay, T, conj_y,
                                           αT, Contiguous(x), y, ColumnAddress(A), m, 1, n)
    else
        ger_kernel!(alg, lay, conj_y, αT, x, y, A, m, n)
    end
    return nothing
end

"""
    check_ger_dims(x, y, A) -> (m, n)

Raise a `DimensionMismatch` unless `A` is `m × n` for `x` of length `m` and
`y` of length `n`, and return `(m, n)`.
"""
function check_ger_dims(x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
                        kernel::Symbol=:ger!)
    m, n = size(A)
    nx = vector_length(x)
    ny = vector_length(y)
    nx == m && ny == n && return (m, n)
    throw_ger_dims(kernel, m, n, nx, ny)
end

@noinline throw_ger_dims(kernel::Symbol, m::Int, n::Int, nx::Int, ny::Int) =
    throw(DimensionMismatch("$kernel: A has size $m × $n, x has length $nx, " *
                            "y has length $ny"))

"""
    ger_kernel!(alg, layout, conj_y, α, x, y, A, m, n)

Overwrite nonempty `A` of size `m × n` with `A + α*x*op(y)ᵀ` for nonzero `α`
converted to the compute type, where `op` conjugates `y` if `conj_y` is
`Val(true)`. Methods are defined per algorithm and layout. Returns
`nothing`.
"""
function ger_kernel! end
