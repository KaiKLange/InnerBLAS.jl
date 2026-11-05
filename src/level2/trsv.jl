"""
    InnerBLAS.trsv!(uplo, trans, diag, A, x[, ws][, alg]) -> x

Overwrite `x` with the solution of `op(A)*y = x` for a triangular `A`.

`uplo` is `'U'` if `A` is upper triangular and `'L'` if it is lower
triangular; only that triangle of `A` is read. `trans` is `'N'`, `'T'` or
`'C'` for `op(A)` equal to `A`, its transpose or its adjoint, and `diag` is
`'U'` for a unit diagonal, which is not read, or `'N'` otherwise. Lowercase
letters are accepted. `A` is `n × n` and `x` has length `n`.

The kernel computes in `T`, the promotion of the element types of `A` and
`x`, which must have floating-point components. Each element of the solution
is computed by substitution, with the operations of
[`trsm!`](@ref)`('L', uplo, trans, diag, 1, A, X)` for `X` the one column
`x`: it starts from `x[i]`, subtracts `op(A)[i, p]*y[p]` for the unknowns `p`
before it in the order of the substitution, each with `fma` on real
components, and is divided by `op(A)[i, i]` unless the diagonal is a unit
one. The substitution runs from the first element for a lower triangular
`op(A)` and from the last for an upper triangular one. Every explicit
algorithm gives these bits, except for the sign and payload of NaN results.

If the output element type is narrower than `T`, each solved value is
rounded on storage and later substitutions use that stored value. Complex
division uses Smith's formula with fused operations. It is not fully scaled:
extreme finite or infinite divisors can produce intermediate overflow or NaN
even when a finite quotient exists.

`alg` defaults to [`default_algorithm(trsv!, A, x)`](@ref default_algorithm):
for arrays of one BLAS element type `T`, [`Vectorized`](@ref)`{W,U}` with
`W = default_width(T)` and `U` 4 for a real and 2 for a complex type, and
[`Reference`](@ref) otherwise. For `op(A) = A`, `Vectorized{W,U}` takes
groups of `U` columns of `A` in the order of the substitution: it solves the
elements of the group and subtracts their columns from the later elements of
`x`, `W` at a time, each by the columns in order. With `op(A)` transposed it
solves blocks of `W` elements with the tiles of `trsm!`: each block subtracts
the terms of the elements solved before it, reading blocks of `W` rows of
`op(A)` as vectors along the columns of `A` and transposing them in
registers, and then solves its own elements one lane at a time. The
column form loads `A` with unit stride by vectors and `x` by its own
layout, and the transposed form reads such an `A` by vectors and a strided
`x` one element at a time; other arrays run the loops of `Reference`. If `x` is empty,
nothing is read or written. A zero on a diagonal that is read gives infinite
or NaN elements, as division by zero does; it is not checked. `x` must not
alias `A`.

A workspace `ws` of [`trsv_workspace_size`](@ref) bytes, which must not
alias `A` or `x`, lets `Vectorized` copy a strided `x` of the element type of
a unit-stride `A` of a BLAS type into it for the column form, from order 32,
and copy the result back, with the same bits: without it, the column form
loads and stores the strided elements once per group of `U` columns, or of 8
columns from order 40 for `U < 8`, which gives the same bits. A transposed
`op(A)` does not use it.

[`Widened{F}`](@ref Widened)`(Reference())` computes in
`promote_type(F, T)`. `Widened{F}(Vectorized{W,U}())`, for arrays of one
element type among the BLAS types, `Float16` and `ComplexF16` and a BLAS
compute type, requires a workspace `ws` of
[`trsv_workspace_size`](@ref) bytes, which must not alias `A` or `x` and
must be exclusive to the call. For `A` with unit stride it copies `x` into
it in the compute type and solves the copy, by the column form for
`op(A) = A` and by the blocks of the tiles of `trsm!` with `op(A)`
transposed, reading `A` by vectors of `W` lanes of the compute type that
convert its elements, and rounds each unknown to the element type of `x` as
it solves it; otherwise it runs `Widened{F}(Reference())`. Its bits are
those of `Widened{F}(Reference())`. A workspace given with another algorithm
is not used, except by `Vectorized` as above.

With [`Fast`](@ref), `op(A)` transposed and one BLAS element type with
unit-stride `A` and `x` solve from order 65 by blocks of 32 unknowns, the
terms of the unknowns before a block by the inner products of `gemv!` with
`op(A)`, with other bits than the default.

Raises a `DimensionMismatch` if `A` is not square or `x` does not have its
order, and an `ArgumentError` for an invalid flag, for arrays with offset
axes, with element types that are not concrete or a compute type whose
components are not floating-point numbers, and for an `x` that cannot hold
values of `T`, for a workspace shorter than [`trsv_workspace_size`](@ref)
for the algorithm, and for a missing workspace of the widened vectorized
algorithm.
"""
function trsv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector,
               alg::Algorithm=default_algorithm(trsv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trsv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, nothing, alg)
end
function trsv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector, ws::Workspace,
               alg::Algorithm=default_algorithm(trsv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trsv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, ws, alg)
end

"""
    InnerBLAS.trmv!(uplo, trans, diag, A, x[, ws][, alg]) -> x

Overwrite `x` with `op(A)*x` for a triangular `A`, with the flags of
[`trsv!`](@ref): only the triangle `uplo` of `A` is read, and a unit diagonal
is not read.

The kernel computes in `T`, the promotion of the element types of `A` and
`x`. Each element `i` of the result is the sum of `op(A)[i, p]*x[p]` over the
columns `p` of row `i` of the triangle of `op(A)` from the diagonal outward,
`p = i, i + 1, ...` for an upper and `p = i, i - 1, ...` for a lower
triangular `op(A)`, accumulated from positive zero
with explicit `fma` on real components as in the reference `gemv!`, the term
of a unit diagonal being `1*x[i]`; it is stored as it is. Every element reads
the elements of `x` as they were. These are the operations of
[`Reference`](@ref), and of `Vectorized` for `op(A) = A`, except for the sign
and payload of NaN results. Accumulating from positive zero can turn an exact
negative-zero product into positive zero, including a one-element product with
a unit diagonal. The sign of zero need not match an external BLAS.

`alg` defaults to [`default_algorithm(trmv!, A, x)`](@ref default_algorithm),
that of `trsv!`. For `op(A) = A`, `Vectorized{W,U}` takes groups of `U`
columns of `A`, adds them to the elements that they reach, `W` at a time,
each by the columns in order, and then computes the elements of the group,
with the bits of `Reference`. With `op(A)` transposed it computes each
element in another order, as the vectorized `gemv!` computes an element of
its `'T'` form: the inner product of the off-diagonal part of its column of
`A`, conjugated for `'C'`, with the same part of `x`, in `W` lanes from the
first row of the part, each lane from zero by `fma` in the order of the rows,
the lanes summed by a tree of halves (`hsum`), the elements after the last
full vector added one at a time from zero and that sum added to the lanes'
one; then the term of the diagonal is added by `fma_dot`. These bits depend
on `W`, which every default gives on every machine, and not on `U`, the
number of elements per group. The transposed vectorized path preserves this
lane grouping for every layout, loading `A` and `x` each by its own layout,
non-unit strides and generic arrays one element at a time. The
untransposed path loads `A` with unit stride by vectors and `x` by its own
layout, and uses reference loops for other matrices. If `x` is empty,
nothing is read or written.
`x` must not alias `A`. With a workspace of [`trsv_workspace_size`](@ref)
bytes, `Vectorized` runs both forms on a copy of a strided `x` in it, as
`trsv!` does for its column form, with the same bits.

`Widened{F}(Vectorized{W,U}())` requires a workspace `ws` of
[`trsv_workspace_size`](@ref) bytes, as for `trsv!`: it copies `x` into it
in the compute type, runs `Vectorized{W,U}` on the copy, whose `W` counts
lanes of the compute type and whose loads convert the elements of `A`, and
stores each element of the copy into `x` once. Its bits are those of
`Vectorized{W,U}` on arrays of the converted values, rounded to the
element type of `x`; for `op(A) = A` they are those of
`Widened{F}(Reference())`.

Raises the errors of `trsv!`, except that the compute type may have integer
components.
"""
function trmv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector,
               alg::Algorithm=default_algorithm(trmv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trmv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, nothing, alg)
end
function trmv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector, ws::Workspace,
               alg::Algorithm=default_algorithm(trmv!, A, x))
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
without one. `alg` defaults to the default algorithm for arrays of element
type `T`. A negative dimension or a byte count that does not fit `Int`
raises an `ArgumentError`, and an algorithm that the kernels reject for
arrays of element type `T` raises their `ArgumentError`.
"""
function trsv_workspace_size(::Type{T}, n::Integer,
                             alg::Algorithm=default_triangular(T)) where {T}
    n >= 0 || throw_workspace_dims(:trsv_workspace_size, n, 1)
    check_triangular_algorithm(:trsv!, alg, NoElements{T}())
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
            x[i] = xc[i]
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

# TRSV is an explicit exception to the nominal register-budget heuristic:
# reducing column grouping slows the untransposed solves on an Apple M1.
# Narrower transposed tiles remain an explicit tuning option, not a portable
# default.
default_algorithm(::Union{typeof(trsv!),typeof(trmv!)}, A::AbstractMatrix{T},
                  x::AbstractVector{T}) where {T<:BlasFloat} = default_triangular(T)
default_triangular(::Type{T}) where {T} =
    is_blas_type(T) ? Vectorized{default_width(T),T <: Complex ? 2 : 4}() : Reference()
