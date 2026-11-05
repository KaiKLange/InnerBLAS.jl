"""
    InnerBLAS.symv!(uplo, α, A, x, β, y[, ws][, alg]) -> y
    InnerBLAS.hemv!(uplo, α, A, x, β, y[, ws][, alg]) -> y

Overwrite `y` with `α*A*x + β*y` for a symmetric `A` given by its triangle
`uplo`, the symmetric matrix-vector product of the BLAS `symv`, or for a
Hermitian `A`, the product of `hemv`. `A` is `n × n` for `x` and `y` of
length `n`; `y` must not alias `A` or `x`, which may alias each other.
`uplo` is `'U'` for the upper triangle, `i <= j`, and `'L'` for the lower
one. The other triangle is not read, and `hemv!` reads only the real part
of the diagonal. `hemv!` with a real `A` is `symv!`, also for complex `x`
or `y`.

The kernel computes in `T`, the promotion of the element types of `A`, `x`
and `y`, with `α` and `β` converted as in [`gemv!`](@ref). Each element of
`y` is the sum of the products of its row of the symmetric matrix with `x`
over the columns in increasing order from zero, as the reference `gemv!`
with `'N'` computes it on the dense matrix, and is then stored as
`fma_axpy(α, s, scale(β, y[i]))`; the elements of the other triangle are
read from the stored one, conjugated for `hemv!` after the conversion to
the compute type, and the diagonal of `hemv!` with a complex `A` is its
real part with a zero imaginary part, the complex number that the dense
matrix holds, so that its product takes the zero terms of a complex
product. The bits are
those of `gemv!('N')` on the dense symmetric or Hermitian matrix for every
explicit algorithm and layout.

The vectorized algorithm takes the stored triangle column by column: the
rows of a column above (`'U'`) or below (`'L'`) the diagonal update the
accumulators of those rows as the column form of `gemv!` does, and the
column's own element accumulates the products of the same rows one at a
time. The accumulators are `y` itself when `β == 0`, `y` has unit stride
and the element type of `y` is the compute type, and otherwise a workspace
of [`symv_workspace_size`](@ref) bytes. Without one, an `A` of unit stride
takes blocks of [`SYMV_ROW_VECTORS`](@ref) vectors of rows, whose sums run
over the columns of the dense matrix in registers, and reads each stored
element twice; other layouts run the reference loops. The default
algorithm of a BLAS type takes these blocks also with `y` or a workspace as
the accumulators up to the orders of [`SYMV_ROW_ORDERS`](@ref). Both give
the same bits. With [`Fast`](@ref), one BLAS element type with unit-stride `A` and `x`
takes the products of each column with `x` in the lanes of a vector per
column, summed at the end of the column, when `y` or the workspace holds the
accumulators, with other bits.

With `β == 0`, `y` is not read. An empty `A` returns `y` unchanged; with
`α == 0` after conversion, `y` is scaled by `β` without reading `A` or `x`.
Raises a `DimensionMismatch` if `A` is not square with the lengths of `x`
and `y`, and an `ArgumentError` for an invalid `uplo`, for arrays with
offset axes or with element types that are not concrete, for a complex
scalar with a nonzero imaginary part when `T` is real, for a `y` that
cannot hold values of `T`, and for a workspace of fewer bytes than the
query. `alg` defaults to [`default_algorithm(symv!, A, x, y)`](@ref
default_algorithm), that of `gemv!`.
"""
function symv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, alg::Algorithm=default_algorithm(symv!, A, x, y))
    return symv_checked!(:symv!, Val(false), uplo_flag(uplo), α, A, x, β, y, nothing, alg)
end
function symv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace,
               alg::Algorithm=default_algorithm(symv!, A, x, y))
    return symv_checked!(:symv!, Val(false), uplo_flag(uplo), α, A, x, β, y, ws, alg)
end
function hemv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, alg::Algorithm=default_algorithm(hemv!, A, x, y))
    return symv_checked!(:hemv!, Val(true), uplo_flag(uplo), α, A, x, β, y, nothing, alg)
end
function hemv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace,
               alg::Algorithm=default_algorithm(hemv!, A, x, y))
    return symv_checked!(:hemv!, Val(true), uplo_flag(uplo), α, A, x, β, y, ws, alg)
end

@doc (@doc symv!) hemv!

const SymvKernel = Union{typeof(symv!),typeof(hemv!)}

function symv_checked!(kernel::Symbol, herm::Val, uplo::UpLo, α::Number, A::AbstractMatrix,
                       x::AbstractVector, β::Number, y::AbstractVector,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(kernel, A, x, y)
    n = check_symv_dims(kernel, A, x, y)
    check_algorithm(kernel, loop_algorithm(alg), A, x, y)
    T = compute_type(alg, A, x, y)
    check_result_type(kernel, T, y)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    ws === nothing || check_workspace(kernel, ws, symv_workspace_size(T, n, alg))
    n == 0 && return y
    if exact_zero(αT)
        scale_output!(alg, y, βT, n)
        return y
    end
    # A real matrix is Hermitian, and hemv! of it is symv! even for complex
    # vectors: its diagonal is the real stored element, not a complex number.
    h = T <: Real || eltype(A) <: Real ? Val(false) : herm
    symv_kernel!(alg, layout(A, x, y), uplo, h, αT, A, x, βT, y, n, ws)
    return y
end

"""
    check_symv_dims(kernel, A, x, y) -> n

Raise a `DimensionMismatch` unless `A` is `n × n` for `x` and `y` of length
`n`, and return `n`.
"""
function check_symv_dims(kernel::Symbol, A::AbstractMatrix, x::AbstractVector,
                         y::AbstractVector)
    nx, ny = vector_length(x), vector_length(y)
    size(A) == (nx, nx) && ny == nx && return nx
    throw_symv_dims(kernel, size(A), nx, ny)
end

@noinline throw_symv_dims(kernel::Symbol, sa, nx::Int, ny::Int) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), x has length $nx, " *
                            "y has length $ny; A must be square with the common length"))

"""
    symv_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `symv!` and `hemv!` with the algorithm
`alg` can use for `A` of order `n` in the compute type `T`: for
[`Vectorized`](@ref) and [`Streaming`](@ref) a vector of `n` elements of
`T` at a 64-byte boundary, `n * sizeof(T) + 63` bytes, which holds the
accumulators when `y` cannot, and 0 for the reference kernel. The rules of
[`gemv_workspace_size`](@ref) apply, with the checks of `symv!`.
"""
function symv_workspace_size(::Type{T}, n::Integer, alg::Algorithm=default_gemv(T)) where {T}
    n >= 0 || throw_workspace_dims(:symv_workspace_size, n, n)
    check_algorithm(:symv!, loop_algorithm(alg), NoElements{T}())
    loop_algorithm(alg) isa Vectorized || return 0
    n <= (typemax(Int) - 63) ÷ sizeof(T) || throw_workspace_dims(:symv_workspace_size, n, n)
    return Int(n) * sizeof(T) + 63
end

"""
    symv_kernel!(alg, layout, uplo, herm, α, A, x, β, y, n, ws)

Overwrite nonempty `y` of length `n` with `α*A*x + β*y` for the symmetric
(`herm` `Val(false)`) or Hermitian matrix given by the triangle `uplo` of
`A`, with nonzero `α` and the scalars converted to the compute type.
Methods are defined per algorithm and layout. Returns `nothing`.
"""
function symv_kernel! end
