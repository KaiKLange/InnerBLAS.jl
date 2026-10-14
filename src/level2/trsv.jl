"""
    InnerBLAS.trsv!(uplo, trans, diag, A, x[, alg]) -> x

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
`op(A)` and from the last for an upper triangular one. Every algorithm gives
these bits, except for the sign and payload of NaN results.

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
registers, and then solves its own elements one lane at a time.
Arrays without unit stride run the loops of `Reference`. If `x` is empty,
nothing is read or written. A zero on a diagonal that is read gives infinite
or NaN elements, as division by zero does; it is not checked. `x` must not
alias `A`.

Raises a `DimensionMismatch` if `A` is not square or `x` does not have its
order, and an `ArgumentError` for an invalid flag, for arrays with offset
axes, with element types that are not concrete or a compute type whose
components are not floating-point numbers, and for an `x` that cannot hold
values of `T`.
"""
function trsv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector,
               alg::Algorithm=default_algorithm(trsv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trsv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, alg)
end

"""
    InnerBLAS.trmv!(uplo, trans, diag, A, x[, alg]) -> x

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
lane grouping for every layout, loading non-unit strides and generic arrays
one element at a time. The untransposed path uses reference loops when the
layout is not unit-stride. If `x` is empty, nothing is read or written.
`x` must not alias `A`.

Raises the errors of `trsv!`, except that the compute type may have integer
components.
"""
function trmv!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
               A::AbstractMatrix, x::AbstractVector,
               alg::Algorithm=default_algorithm(trmv!, A, x))
    upper = uplo_flag(uplo) isa Upper
    return triangular_checked!(trmv!, upper, op_flag(trans, eltype(A)), diag_flag(diag), A,
                               x, alg)
end

# The checks of both kernels; the kernel is a type, so that each compiles only
# its own kernel.
function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool, fa::OpFlag,
                             unit::Bool, A::AbstractMatrix, x::AbstractVector,
                             alg::Algorithm)
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    n = vector_length(x)
    size(A) == (n, n) || throw_triangular_dims(kernel, size(A), n)
    check_algorithm(kernel, alg, A, x)
    T = compute_type(A, x)
    f === trsv! && !(real(T) <: AbstractFloat) && throw_triangular_type(kernel, T)
    check_result_type(kernel, T, x, :x)
    n == 0 && return x
    lower = op_lower(upper, fa)
    if f === trsv!
        # The flags of the left side of trsm!: forward for a lower op(A).
        trsv_kernel!(alg, layout(A, x), TrsmFlags(Val(true), lower, unit), fa, A, x, n)
    else
        trmv_kernel!(alg, layout(A, x), lower, unit, fa, A, x, n)
    end
    return x
end

@noinline throw_triangular_dims(kernel::Symbol, sa, n) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), x has length $n; " *
                            "A must be square with the length of x"))

@noinline throw_triangular_type(kernel::Symbol, ::Type{T}) where {T} =
    throw(ArgumentError("$kernel: the compute type $T does not have floating-point " *
                        "components"))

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
# reducing column grouping regresses the measured M1 N solves. Narrower
# transposed tiles remain an explicit tuning option, not a portable default.
# See doc/measurements/trsv_widths_apple-m1_20261013/README.md.
default_algorithm(::Union{typeof(trsv!),typeof(trmv!)}, A::AbstractMatrix{T},
                  x::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Vectorized{default_width(T),T <: Complex ? 2 : 4}() : Reference()
