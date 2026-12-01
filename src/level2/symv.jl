"""
    InnerBLAS.symv!(uplo, α, A, x, β, y[, ws][, alg]) -> y
    InnerBLAS.hemv!(uplo, α, A, x, β, y[, ws][, alg]) -> y

Overwrite `y` with `α*A*x + β*y`, using the symmetric matrix (`symv!`) or
Hermitian matrix (`hemv!`) represented by triangle `uplo` of A. A must be
`n × n` and both vectors length `n`. The output y must not alias A or x;
read-only A and x may alias each other.

`uplo` is `'U'` for the upper triangle or `'L'` for the lower triangle.
The other triangle is never read. HEMV reads only the real part of a complex
diagonal; with real A it behaves as SYMV, including for complex vectors.
Scalars and the compute type follow [`gemv!`](@ref).

Reference and vectorized algorithms accumulate each dense row in increasing
column order. Their bits match `gemv!('N')` on the represented dense matrix,
including conjugation and complex diagonal arithmetic. The vectorized column
route reuses each stored entry for its two contributions; it keeps accumulators
in y when beta is zero and y has unit stride and the compute type, or in
workspace otherwise. A unit-stride matrix can also use register row blocks,
which read stored entries twice but keep sums in registers. Both routes have
the same accumulation order. [`Fast`](@ref) may use a fused column reduction
with a different order.

After scalar conversion, beta zero overwrites y without reading it, and alpha
zero scales y without reading A or x. Empty matrices leave y unchanged.
A supplied workspace must have at least [`symv_workspace_size`](@ref) bytes,
be exclusive to the call, and not alias an operand.

Raises `DimensionMismatch` for incompatible sizes, and `ArgumentError` for
invalid flags, offset axes, non-concrete element types, unsupported scalar or
output conversions, or insufficient workspace. A call without an algorithm runs [`Fast`](@ref). The reproducible default algorithm is
[`default_algorithm(symv!, A, x, y)`](@ref default_algorithm), matching GEMV.
"""
function symv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, alg::Algorithm)
    return symv_checked!(:symv!, Val(false), uplo_flag(uplo), α, A, x, β, y, nothing, alg)
end
function symv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector)
    a, b = plain_scalar(:symv!, :α, α, A, x, y), plain_scalar(:symv!, :β, β, A, x, y)
    return symv!(uplo, a, A, x, b, y, plain_algorithm(symv!, A, x, y))
end
function symv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace)
    a = plain_scalar(:symv!, :α, α, A, x, y)
    b = plain_scalar(:symv!, :β, β, A, x, y)
    return symv!(uplo, a, A, x, b, y, ws, plain_algorithm(symv!, A, x, y))
end
function symv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace,
               alg::Algorithm)
    return symv_checked!(:symv!, Val(false), uplo_flag(uplo), α, A, x, β, y, ws, alg)
end
function hemv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, alg::Algorithm)
    return symv_checked!(:hemv!, Val(true), uplo_flag(uplo), α, A, x, β, y, nothing, alg)
end
function hemv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector)
    a, b = plain_scalar(:hemv!, :α, α, A, x, y), plain_scalar(:hemv!, :β, β, A, x, y)
    return hemv!(uplo, a, A, x, b, y, plain_algorithm(hemv!, A, x, y))
end
function hemv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace)
    a = plain_scalar(:hemv!, :α, α, A, x, y)
    b = plain_scalar(:hemv!, :β, β, A, x, y)
    return hemv!(uplo, a, A, x, b, y, ws, plain_algorithm(hemv!, A, x, y))
end
function hemv!(uplo::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace,
               alg::Algorithm)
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
function symv_workspace_size(::Type{T}, n::Integer, alg::Algorithm=plain_algorithm()) where {T}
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
