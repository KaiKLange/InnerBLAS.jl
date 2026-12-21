"""
    InnerBLAS.gemv!(trans, α, A, x, β, y[, ws][, alg]) -> y
    InnerBLAS.gemv!(α, opA, x, β, y[, ws][, alg]) -> y

Overwrite y with `α*op(A)*x + β*y`. The output length and input length must
match the rows and columns of `op(A)`; y must not alias A or x.

`trans` is `'N'`, `'T'`, or `'C'` for A, its transpose, or its adjoint;
lowercase flags are accepted. The wrapper form accepts A, `transpose(A)`,
or `adjoint(A)` and has the same operations as the corresponding character
form. A wrapper passed as A to the character form composes both operations.
Conjugation without transposition is unsupported for complex A.

The compute type T is the promotion of the array element types, unless
[`Widened`](@ref) requests another type. Real scalars convert to `real(T)`
and complex scalars to T. After conversion, beta zero overwrites y without
reading it. Alpha zero or an empty inner dimension scales y by beta without
reading A or x, including `m × 0` matrices. Empty y is neither read nor written.

[`Vectorized`](@ref)`{W,U}` with untransposed A keeps U vectors of W row
accumulators in registers, preserving Reference's increasing-column order.
Transposed or adjoint A uses groups of U dot products, each with the order of
`dotu` or `dotc` using `Vectorized{W,1}()`, followed by the reference store.
Unit-stride A uses vector loads independently of x and y's strides; other
matrix layouts load lanes individually.

For unit-stride A, x, and y, an untransposed matrix of at least 1 MiB and
32 columns can use a column route when beta is zero or workspace is supplied.
It holds accumulators in y or workspace and preserves the register route's
bits. [`Streaming`](@ref)`{W,U}(min_bytes)` selects this route from `min_bytes`
without a column-count minimum and allows any stride of x. [`Fast`](@ref) can
select a different reduction order for transposed calls.

A supplied workspace is a one-based byte vector with unit stride and at least
[`gemv_workspace_size`](@ref) bytes. It must be exclusive to the call and not
alias an operand. Invalid workspace is rejected before output is written.

Raises `DimensionMismatch` for incompatible sizes and `ArgumentError` for
invalid flags, offset axes, non-concrete element types, unsupported conjugation,
or scalar and output types that cannot represent the compute result. A call without an algorithm runs [`Fast`](@ref). The
reproducible default is [`default_algorithm(gemv!, A, x, y)`](@ref default_algorithm).
"""
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, alg::Algorithm)
    return gemv_checked!(op_flag(trans, eltype(A)), α, A, x, β, y, nothing, alg)
end
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector)
    a, b = plain_scalar(:gemv!, :α, α, A, x, y), plain_scalar(:gemv!, :β, β, A, x, y)
    return gemv!(trans, a, A, x, b, y, plain_algorithm(gemv!, A, x, y))
end
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace)
    a = plain_scalar(:gemv!, :α, α, A, x, y)
    b = plain_scalar(:gemv!, :β, β, A, x, y)
    return gemv!(trans, a, A, x, b, y, ws, plain_algorithm(gemv!, A, x, y))
end
function gemv!(trans::AbstractChar, α::Number, A::AbstractMatrix, x::AbstractVector,
               β::Number, y::AbstractVector, ws::Workspace,
               alg::Algorithm)
    return gemv_checked!(op_flag(trans, eltype(A)), α, A, x, β, y, ws, alg)
end

function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, alg::Algorithm)
    flag, A = unwrap_op(opA)
    return gemv_checked!(flag, α, A, x, β, y, nothing, alg)
end
function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector)
    a, b = plain_scalar(:gemv!, :α, α, opA, x, y), plain_scalar(:gemv!, :β, β, opA, x, y)
    return gemv!(a, opA, x, b, y, plain_algorithm(gemv!, opA, x, y))
end
function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, ws::Workspace)
    a = plain_scalar(:gemv!, :α, α, opA, x, y)
    b = plain_scalar(:gemv!, :β, β, opA, x, y)
    return gemv!(a, opA, x, b, y, ws, plain_algorithm(gemv!, opA, x, y))
end
function gemv!(α::Number, opA::AbstractMatrix, x::AbstractVector, β::Number,
               y::AbstractVector, ws::Workspace,
               alg::Algorithm)
    flag, A = unwrap_op(opA)
    return gemv_checked!(flag, α, A, x, β, y, ws, alg)
end

function gemv_checked!(flag::OpFlag, α::Number, A::AbstractMatrix, x::AbstractVector,
                       β::Number, y::AbstractVector, ws::Union{Workspace,Nothing},
                       alg::Algorithm, fast::Bool=false)
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    check_algorithm(:gemv!, alg, A, x, y)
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
    lay = kernel_layout(alg, A, x, y)
    # Beyond 16 MiB, reading a single contiguous stream can outweigh
    # the extra passes over the short, cache-resident accumulator.
    if Sys.ARCH === :aarch64 && fast && T === Float64 && alg isa Vectorized{8,4} &&
       flag isa NoTrans && lay isa UnitStride && (exact_zero(βT) || ws !== nothing) &&
       1024 <= m <= 3072 && n >= 1024 && widemul(m, n) >= 2^21
        gemv_kernel!(Vectorized{8,1}(), lay, flag, αT, A, x, βT, y, m, n, ws)
    else
        gemv_kernel!(alg, lay, flag, αT, A, x, βT, y, m, n, ws)
    end
    return y
end

"""
    gemv_workspace_size(T, m, n[, alg]) -> Int

Return a sufficient byte count for [`gemv!`](@ref) with `op(A)` of size
`m × n`. Use the same algorithm for the query and the call. Omitting
`alg` selects [`Fast`](@ref).

[`Vectorized`](@ref) and [`Streaming`](@ref) reserve
`m * sizeof(T) + 63` bytes for a 64-byte-aligned vector of accumulators
in compute precision. The untransposed column algorithm can use this
buffer when `β != 0`. The reference kernel needs zero bytes.

The workspace is optional. If supplied, it must have at least the queried
length. Negative dimensions, an unsupported algorithm or an unrepresentable
byte count raise `ArgumentError`.
"""
function gemv_workspace_size(::Type{T}, m::Integer, n::Integer,
                             alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:gemv_workspace_size, m, n)
    check_algorithm(:gemv!, alg, NoElements{T}())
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
