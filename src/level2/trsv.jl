"""
    InnerBLAS.trsv!(uplo, trans, diag, A, x[, ws][, alg]) -> x

Overwrite x with the solution of `op(A)*y = x`, where A is `n × n` and x
has length n. The output x must not alias A.

`uplo` is `'U'` or `'L'` for the stored triangle. `trans` is `'N'`, `'T'`,
or `'C'` for A, its transpose, or its adjoint. `diag` is `'U'` for a unit
diagonal, which is not read, or `'N'` otherwise. Lowercase flags are accepted;
the unstored triangle is never read.

The compute type is the promotion of the array element types and must have
floating-point components. Substitution proceeds forward for lower triangular
`op(A)` and backward for upper triangular `op(A)`. Each unknown starts at
x[i], subtracts prior terms with fused operations on real components, and
then divides by its diagonal unless the diagonal is unit. Reference and
reproducible vectorized solves follow the operations of a one-column left
[`trsm!`](@ref). A narrower output rounds each unknown on storage, and later
substitutions use that stored value.

Complex division uses Smith's formula with fused operations. It is not fully
scaled: extreme finite or infinite divisors can overflow intermediates or
produce NaN even when a finite quotient exists. A zero diagonal is not checked;
it produces infinities or NaNs through division. Empty x is neither read nor
written.

A call without an algorithm runs [`Fast`](@ref). The reproducible default for arrays of one BLAS type is [`Vectorized`](@ref), otherwise
[`Reference`](@ref). Untransposed vectorized solves update groups of columns;
transposed solves use register blocks while preserving substitution order,
and below small orders the loop of the reference, with the same operations.
A supplied workspace of [`trsv_workspace_size`](@ref) bytes can hold an aligned
copy of a strided x for the column route. It must be exclusive to the call
and must not alias A or x. Copying changes data access, not result bits.

[`Widened`](@ref)`{F}(Reference())` uses `promote_type(F, T)`.
`Widened{F}(Vectorized{W,U}())` requires workspace, supported BLAS or Float16
storage, and a BLAS compute type. For unit-stride A it solves a compute-type
copy of x, rounding each unknown to x's storage type before reuse; other
layouts use the widened reference. W counts compute-type lanes. Its bits
match the widened reference. [`Fast`](@ref) can instead select blocked
transposed solves with a different accumulation order.

Raises `DimensionMismatch` for incompatible sizes. Invalid flags, offset axes,
non-concrete or unsupported element types, an incompatible output type,
insufficient workspace, or a missing required workspace raise `ArgumentError`.
"""
function trsv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector,
               alg::Algorithm=plain_algorithm(trsv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trsv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, nothing, alg)
end
function trsv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector, ws::Workspace,
               alg::Algorithm=plain_algorithm(trsv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trsv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, ws, alg)
end

"""
    InnerBLAS.trmv!(uplo, trans, diag, A, x[, ws][, alg]) -> x

Overwrite x with `op(A)*x` for a triangular A, using the flags of
[`trsv!`](@ref). Only the stored triangle is read, and a unit diagonal is not
read. A is square with order `length(x)`; x must not alias A. Every result
uses the original x values, and empty x is neither read nor written.

The compute type is the promotion of the array element types. Reference
accumulates each row from the diagonal outward, from positive zero, with
fused operations on real components. A unit diagonal contributes `1*x[i]`.
Accumulation from positive zero can turn a negative-zero product into positive
zero, even for a one-element unit-triangular product; zero signs can differ
from an external BLAS.

Untransposed [`Vectorized`](@ref) follows the same order as Reference by
updating groups of columns in a direction that preserves unread x values.
The transposed vectorized route forms a dot product of the off-diagonal
column in W lanes, reduces them with the fixed `hsum` tree, adds a separately
accumulated scalar tail, and finally adds the diagonal term. This order
matches transposed GEMV and depends on W but not the column group count U.
Each operand uses its own layout, including scalar lane loads for generic
or strided arrays. [`Fast`](@ref) may select other reduction orders.

A call without an algorithm runs [`Fast`](@ref). The reproducible default algorithm is [`default_algorithm(trmv!, A, x)`](@ref
default_algorithm), the same choice as TRSV. An optional workspace of
[`trsv_workspace_size`](@ref) bytes can hold a contiguous copy of strided x
for either form, preserving its bits. The workspace must be exclusive to the
call and must not alias A or x.

[`Widened`](@ref)`{F}(Vectorized{W,U}())` requires workspace for a compute-type
copy of x. It converts A's elements on load and stores each final element to
x once; W counts compute-type lanes. Its results match that vectorized
algorithm on converted inputs, rounded to x's storage type. For untransposed
A, these also match the widened reference.

Raises the errors of TRSV, except the compute type may have integer components.
"""
function trmv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector,
               alg::Algorithm=plain_algorithm(trmv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trmv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, nothing, alg)
end
function trmv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector, ws::Workspace,
               alg::Algorithm=plain_algorithm(trmv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trmv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, ws, alg)
end

# The checks of both kernels; the kernel is a type, so that each compiles only
# its own kernel.
function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool, fa::OpFlag,
                             unit::Bool, A::AbstractMatrix, x::AbstractVector,
                             ws::Union{Workspace,Nothing}, alg::Algorithm)
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    n = check_triangular_dims(kernel, A, x)
    check_triangular_algorithm(kernel, alg, A, x)
    T = compute_type(alg, A, x)
    f === trsv! && !solve_supported(T) && throw_solve_type(kernel, T)
    check_result_type(kernel, T, x, :x)
    alg isa WidenedTriangular && ws === nothing &&
        throw_triangular_workspace(kernel, :trsv_workspace_size, alg)
    ws === nothing || check_workspace(kernel, ws, trsv_workspace_size(T, n, alg))
    n == 0 && return x
    lower = op_lower(upper, fa)
    if alg isa WidenedTriangular
        triangular_widened!(f, alg, lower, unit, fa, A, x, n, ws)
    elseif ws !== nothing && copies_vector(f, alg, fa, A, x, n)
        triangular_copied!(f, alg, lower, unit, fa, A, x, n, ws)
    elseif f === trsv!
        # The flags of the left side of trsm!: forward for a lower op(A).
        trsv_kernel!(alg, layout(A, x), TrsmFlags(Val(true), lower, unit), fa, A, x, n)
    else
        trmv_kernel!(alg, layout(A, x), lower, unit, fa, A, x, n)
    end
    return x
end

"""
    trsv_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `trsv!` and `trmv!` with the
algorithm `alg` need or can use for `x` of length `n` and element type `T`:
a copy of `x` in the compute type at a 64-byte boundary, `n * sizeof(S) + 63`
bytes for the compute type `S`, for [`Vectorized`](@ref) and for
[`Widened{F}`](@ref Widened)`(Vectorized{W,U}())`, whose compute type is
`promote_type(F, T)`, and 0 for the other algorithms. The widened algorithm
needs it; `Vectorized` uses it for a strided `x` and an `A` of unit stride
of one BLAS element type, as the docstrings of the kernels state, and runs
without one. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element
type `T`. A negative dimension or a byte count that does not fit `Int`
raises an `ArgumentError`, and an algorithm that the kernels reject for
arrays of element type `T` raises their `ArgumentError`.
"""
function trsv_workspace_size(::Type{T}, n::Integer,
                             alg::Algorithm=plain_algorithm()) where {T}
    n >= 0 || throw_workspace_dims(:trsv_workspace_size, n, 1)
    check_triangular_algorithm(alg isa Peeled ? :trmv! : :trsv!, alg, NoElements{T}())
    alg isa Union{WidenedTriangular,Vectorized} || return 0
    bytes = alg isa WidenedTriangular ? sizeof(widened(alg, T)) : sizeof(T)
    n <= (typemax(Int) - 63) ÷ bytes || throw_workspace_dims(:trsv_workspace_size, n, 1)
    return Int(n) * bytes + 63
end

# The widened vectorized trsv! and trmv!: a copy of `x` in the compute type
# `S` in the workspace, converted exactly, on which the vectorized kernels
# run, reading `A` by loads that convert its elements to `S`; each element
# of the copy is then stored into `x` once. The column form of `trsv!`, and
# its tiles of `trsm!` with `op(A)` transposed, which read `A` through a
# converted panel, round each unknown to the element type of `x` as they
# solve it, so that the later terms read it as the widened reference reads
# it from `x`, and their bits are those of the widened reference. Where the
# vectorized kernel has the reference order, for `trsv!` and for the column
# forms of `trmv!` with an `A` without unit stride, the widened reference
# runs on `x`, with the same bits.
@noinline function triangular_widened!(f::Union{typeof(trsv!),typeof(trmv!)},
                                       alg::Widened{F,Vectorized{W,U}}, lower::Bool,
                                       unit::Bool, fa::OpFlag, A::AbstractMatrix,
                                       x::AbstractVector, n::Int, ws::Workspace) where {F,W,U}
    S = compute_type(alg, A, x)
    check_vectorized_length(f === trsv! ? :trsv! : :trmv!, n)
    lay = storage_layout(A)
    if !(lay isa UnitStride) && (fa isa NoTrans || f === trsv!)
        reference = Widened{F}(Reference())
        if f === trsv!
            trsv_kernel!(reference, lay, TrsmFlags(Val(true), lower, unit), fa, A, x, n)
        else
            trmv_kernel!(reference, lay, lower, unit, fa, A, x, n)
        end
        return nothing
    end
    GC.@preserve A ws begin
        offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
        xc = view(workspace_matrix(S, ws, offset, n, 1), :, 1)
        @inbounds for i in 1:n
            xc[i] = convert(S, x[i])
        end
        a = matrix_address(lay, A)
        if f === trsv! && fa isa NoTrans
            trsv_columns!(Val(W), Val(U), S, lower, unit, a, address(UnitStride(), xc), n,
                          eltype(x))
        elseif f === trsv!
            # Blocks of one vector, as for trsv_kernel!, on the copy.
            trsm_left!(Val(W), Val(TRANSPOSED_VECTORS), Val(1), Val(1), lower,
                       tile_product(S, fa, NoTrans(), Val(false)), unit, fa,
                       tile_scalar(S, one(real(S))), first_address(A), stride(A, 2),
                       first_address(xc), n, n, 1, eltype(x))
        elseif fa isa NoTrans
            trmv_columns!(Val(W), Val(U), S, lower, unit, a, address(UnitStride(), xc), n)
        else
            trmv_dots!(Val(W), Val(U), lay, S, lower, unit, fa, a,
                       address(UnitStride(), xc), n)
        end
        @inbounds for i in 1:n
            x[i] = store_value(eltype(x), xc[i])
        end
    end
    return nothing
end

# The order of a square A of the length of x.
function check_triangular_dims(kernel::Symbol, A::AbstractMatrix, x::AbstractVector)
    n = vector_length(x)
    size(A) == (n, n) || throw_triangular_dims(kernel, size(A), n)
    return n
end
@noinline throw_triangular_dims(kernel::Symbol, sa, n) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), x has length $n; " *
                            "A must be square with the length of x"))

"""
    trsv_kernel!(alg, layout, flags::TrsmFlags, fa, A, x, n)
    trmv_kernel!(alg, layout, lower::Bool, unit::Bool, fa, A, x, n)

Overwrite nonempty `x` of length `n` with the solution of `op(A)*y = x`, or
with `op(A)*x`, for the triangle of `A` that `fa` and the direction of
`flags` or `lower`, whether `op(A)` is lower triangular, give. Methods are
defined per algorithm.
"""
function trsv_kernel! end
@doc (@doc trsv_kernel!) function trmv_kernel! end

# TRSV's column grouping is an explicit exception to the nominal register
# budget. Transposed solves can use narrower vectors through an explicit
# algorithm without changing the portable default.
default_algorithm(::Union{typeof(trsv!),typeof(trmv!)}, A::AbstractMatrix{T},
                  x::AbstractVector{T}) where {T<:BlasFloat} = default_triangular(T)
default_triangular(::Type{T}) where {T} =
    is_blas_type(T) ? Vectorized{default_width(T),T <: Complex ? 2 : 4}() : Reference()
