"""
    InnerBLAS.gemv!(trans, α, A, x, β, y[, ws][, alg]) -> y
    InnerBLAS.gemv!(α, opA, x, β, y[, ws][, alg]) -> y

Overwrite `y` with `α*op(A)*x + β*y`.

In the first form `trans` is a BLAS character: `'N'` for `op(A) = A`, `'T'` for
`transpose(A)`, `'C'` for `adjoint(A)`; lowercase letters are accepted. In the
second form `opA` is `A`, `transpose(A)` or `adjoint(A)` as a `LinearAlgebra`
wrapper. Applying the character form to the unwrapped matrix with the
corresponding flag gives the same operations as the wrapper form. Passing a
wrapper as `A` to the character form instead composes the two operations.

The kernel computes in `T`, the promotion of the element types of `A`, `x` and
`y`. `α` and `β` are each converted to `real(T)` if real and to `T` otherwise,
and the kernel computes with the converted values; a real scalar therefore
stays real, and a complex kernel skips the products with its imaginary part.

With `β == 0` after conversion, `y` is written without being read, so NaN or
uninitialized values in `y` do not propagate. If `op(A)` has no columns or
`α == 0`, the result is `β*y` and `A` and `x` are not read. This includes
`op(A)` of size `m × 0`, where the reference BLAS would leave `y` unscaled.
If `y` is empty, nothing is read or written. `y` must not alias `A` or `x`.

Raises a `DimensionMismatch` if the sizes do not fit, and an `ArgumentError` for
an invalid `trans`, for arrays with offset axes or with element types that are
not concrete, for conjugation without transposition (`transpose(adjoint(A))` of
a complex `A`), for a complex scalar with a nonzero imaginary part when `T` is
real, and for a `y` that cannot hold values of `T` (`check_result_type`): a real
`y` for a complex `T`, or an integer or rational `y` for floating-point data.
`alg` defaults to [`default_algorithm(gemv!, A, x, y)`](@ref default_algorithm).

With [`Vectorized{W,U}`](@ref Vectorized), `op(A) = A` is computed in the axpy
form with register blocks of `U` vectors of `W` rows of `y`, which gives the
bits of the reference kernel for every element, and `transpose(A)` or
`adjoint(A)` in the dot form with groups of `U` columns, which gives for each
element the inner product of its column with `x` as `dotu` for transpose
and `dotc` for adjoint compute it with
`Vectorized{W,1}`, followed by the store of the reference kernel. For
unit-stride `A`, `x` and `y`, a matrix of at least 1 MiB and 32 columns uses
the column form when `β == 0` or a workspace is supplied. The column form
visits each matrix column once and retains its accumulators in `y` for
`β == 0`, or in `ws` otherwise. It gives the same bits as the
register-blocked form. A unit-stride `A` is loaded by vectors whatever the
strides of `x` and `y` (ComplexF64 in two-component pieces when the vector
loop gathers); other matrix layouts load elements individually into the same
lanes.

[`Streaming{W,U}`](@ref Streaming)`(min_bytes)` uses the same column form
from `min_bytes`, without a minimum column count; it requires unit-stride `A`
and `y`, accepts any stride of `x`, and has the same workspace condition. A supplied workspace is a one-based, unit-stride
byte vector of at least [`gemv_workspace_size`](@ref) bytes. It must be
exclusive to the call and must not alias `A`, `x` or `y`. An invalid workspace
raises an `ArgumentError` before output is written.
"""
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector,
               alg::Algorithm=default_algorithm(gemv!, A, x, y))
    return gemv_checked!(op_flag(trans, eltype(A)), α, A, x, β, y, nothing, alg)
end
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace,
               alg::Algorithm=default_algorithm(gemv!, A, x, y))
    return gemv_checked!(op_flag(trans, eltype(A)), α, A, x, β, y, ws, alg)
end

function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, alg::Algorithm=default_algorithm(gemv!, opA, x, y))
    flag, A = unwrap_op(opA)
    return gemv_checked!(flag, α, A, x, β, y, nothing, alg)
end
function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, ws::Workspace,
               alg::Algorithm=default_algorithm(gemv!, opA, x, y))
    flag, A = unwrap_op(opA)
    return gemv_checked!(flag, α, A, x, β, y, ws, alg)
end

function gemv_checked!(flag::OpFlag, α::Number, A::AbstractMatrix, x::AbstractVector,
                       β::Number, y::AbstractVector, ws::Union{Workspace,Nothing},
                       alg::Algorithm)
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    check_algorithm(:gemv!, loop_algorithm(alg), A, x, y)
    T = compute_type(alg, A, x, y)
    check_result_type(:gemv!, T, y)
    αT = convert_scalar(:gemv!, :α, T, α)
    βT = convert_scalar(:gemv!, :β, T, β)
    ws === nothing || check_workspace(:gemv!, ws, gemv_workspace_size(T, m, n, alg))
    m == 0 && return y
    if n == 0 || exact_zero(αT)
        scale_output!(alg, y, βT, m)
        return y
    end
    gemv_kernel!(alg, kernel_layout(alg, A, x, y), flag, αT, A, x, βT, y, m, n, ws)
    return y
end

"""
    gemv_workspace_size(T, m, n[, alg]) -> Int

The number of bytes of workspace that `gemv!` with the algorithm `alg` can
use for `op(A)` of size `m × n` in the compute type `T`: for
[`Vectorized`](@ref) and [`Streaming`](@ref) a vector of `m` elements of `T`
at a 64-byte boundary,
`m * sizeof(T) + 63` bytes, which holds the accumulators of the column form
of `op(A) = A` with `β != 0`, and 0 for the reference kernel. A call with a
smaller workspace raises an `ArgumentError`; a call without one computes
without it. The default algorithm is the default for arrays of type `T`.
Negative dimensions raise an `ArgumentError` for every algorithm, and an
algorithm that `gemv!` rejects for arrays of element type `T` raises the
`ArgumentError` of `gemv!`.
For a vectorized algorithm, the same error is raised when the required byte
count exceeds `typemax(Int)`.
"""
function gemv_workspace_size(::Type{T}, m::Integer, n::Integer,
                             alg::Algorithm=default_gemv(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:gemv_workspace_size, m, n)
    check_algorithm(:gemv!, loop_algorithm(alg), NoElements{T}())
    loop_algorithm(alg) isa Vectorized || return 0
    m <= (typemax(Int) - 63) ÷ sizeof(T) || throw_workspace_dims(:gemv_workspace_size, m, n)
    return Int(m) * sizeof(T) + 63
end

# The error of a workspace query whose dimensions are negative or whose size
# in bytes does not fit Int.
@noinline throw_workspace_dims(query::Symbol, m, n) =
    throw(ArgumentError("$query: the dimensions must be nonnegative and the workspace " *
                        "size in bytes must fit Int; got m = $m, n = $n"))
# The same error for a query with other dimensions, given by name.
@noinline throw_named_workspace_dims(query::Symbol, dims::Pair{Symbol}...) =
    throw(ArgumentError("$query: the dimensions must be nonnegative and the workspace " *
                        "size in bytes must fit Int; got " * named_dims(dims)))
# The error of a query whose dimensions are negative.
@noinline throw_negative_dims(query::Symbol, dims::Pair{Symbol}...) =
    throw(ArgumentError("$query: the dimensions must be nonnegative; got " *
                        named_dims(dims)))
named_dims(dims) = join(("$(first(d)) = $(last(d))" for d in dims), ", ")

"""
    gemv_kernel!(alg, layout, flag, α, A, x, β, y, m, n[, ws])

Overwrite nonempty `y` of length `m` with `α*op(A)*x + β*y` for `x` of
nonzero length `n` and nonzero `α`, where `op` is given by `flag`, `op(A)` has
size `m × n`, and `α` and `β` are converted to the compute type. With `β == 0`
it must not read `y`. `ws` is a checked workspace of `gemv_workspace_size`
bytes or `nothing`. Methods are defined per algorithm and layout; a method
without `ws` runs without a workspace.
"""
function gemv_kernel! end
gemv_kernel!(alg::Algorithm, lay::Layout, flag::OpFlag, α::Number, A::AbstractMatrix,
             x::AbstractVector, β::Number, y::AbstractVector, m::Int, n::Int,
             ws::Union{Workspace,Nothing}) =
    gemv_kernel!(alg, lay, flag, α, A, x, β, y, m, n)
