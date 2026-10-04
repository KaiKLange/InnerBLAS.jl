"""
    InnerBLAS.gemm!(transA, transB, α, A, B, β, C[, alg]) -> C
    InnerBLAS.gemm!(α, opA, opB, β, C[, alg]) -> C

Overwrite `C` with `α*op(A)*op(B) + β*C`.

In the first form `transA` and `transB` are BLAS characters: `'N'` for the
matrix as stored, `'T'` for its transpose and `'C'` for its adjoint;
lowercase letters are accepted. In the second form `opA` and `opB` are
matrices or `transpose` and `adjoint` wrappers of them. Both forms compute
the same result with the same operations.

The kernel computes in `T`, the promotion of the element types of `A`, `B`
and `C`. `α` and `β` are each converted to `real(T)` if real and to `T`
otherwise, and the kernel computes with the converted values. Each element
of `C` is the inner product of a row of `op(A)` and a column of `op(B)`,
accumulated from zero in the order of the inner index with explicit `fma`,
and then stored as `α*s + β*C[i, j]`, as `gemv!` computes each element of
its output.

With `β == 0` after conversion, `C` is written without being read, so NaN or
uninitialized values in `C` do not propagate. If the inner dimension is zero
or `α == 0`, the result is `β*C` and `A` and `B` are not read. If `C` is
empty, nothing is read or written. `C` must not alias `A` or `B`.

Raises a `DimensionMismatch` if the sizes do not fit, and an `ArgumentError`
for an invalid flag, for arrays with offset axes or with element types that
are not concrete, for conjugation without transposition, for a complex scalar
with a nonzero imaginary part when `T` is real, and for a `C` that cannot hold
values of `T` (`check_result_type`). `alg` defaults to
[`default_algorithm(gemm!, A, B, C)`](@ref default_algorithm):
[`Unpacked`](@ref) with the budget tile, one vector of 64 bytes by 6 columns,
for arrays of one BLAS element type, and [`Reference`](@ref) otherwise. Every
algorithm gives the bits of the reference kernel. With `Unpacked`, real
types with unit-stride columns of `A`, `B` and `C` take register tiles for
every pair of flags, `transpose(A)*B` at about a quarter of the speed of the
others because it reads the rows of `A` one element at a time; complex types
and other layouts run the loops of the reference kernel.
"""
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix,
               alg::Algorithm=default_algorithm(gemm!, A, B, C))
    return gemm_flag_b!(op_flag(transA, eltype(A)), transB, α, A, B, β, C, alg)
end

# The flags one at a time: a call with both of them, each one of three types,
# has nine combinations, more than Julia splits, and allocated; one call per
# flag splits three.
gemm_flag_b!(fa::OpFlag, transB::AbstractChar, α::Number, A::AbstractMatrix,
             B::AbstractMatrix, β::Number, C::AbstractMatrix, alg::Algorithm) =
    gemm_checked!(fa, op_flag(transB, eltype(B)), α, A, B, β, C, alg)

function gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number,
               C::AbstractMatrix, alg::Algorithm=default_algorithm(gemm!, opA, opB, C))
    fa, A = unwrap_op(opA)
    fb, B = unwrap_op(opB)
    return gemm_checked!(fa, fb, α, A, B, β, C, alg)
end

function gemm_checked!(fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                       B::AbstractMatrix, β::Number, C::AbstractMatrix, alg::Algorithm)
    check_arrays(:gemm!, A, B, C)
    m, n, k = check_gemm_dims(fa, fb, A, B, C)
    check_gemm_algorithm(alg, A, B, C)
    T = compute_type(A, B, C)
    check_result_type(:gemm!, T, C, :C)
    αT = convert_scalar(:gemm!, :α, T, α)
    βT = convert_scalar(:gemm!, :β, T, β)
    (m == 0 || n == 0) && return C
    if k == 0 || iszero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    gemm_kernel!(alg, layout(A, B, C), fa, fb, αT, A, B, βT, C, m, n, k)
    return C
end

"""
    check_gemm_dims(fa, fb, A, B, C) -> (m, n, k)

Raise a `DimensionMismatch` unless `op(A)` is `m × k`, `op(B)` is `k × n` and
`C` is `m × n`, and return `(m, n, k)`.
"""
function check_gemm_dims(fa::OpFlag, fb::OpFlag, A::AbstractMatrix, B::AbstractMatrix,
                         C::AbstractMatrix)
    m, k = op_size(fa, A)
    kb, n = op_size(fb, B)
    k == kb && size(C) == (m, n) && return (m, n, k)
    throw_gemm_dims((m, k), (kb, n), size(C))
end

@noinline throw_gemm_dims(sa, sb, sc) =
    throw(DimensionMismatch("gemm!: op(A) has size $(sa[1]) × $(sa[2]), op(B) has size " *
                            "$(sb[1]) × $(sb[2]), C has size $(sc[1]) × $(sc[2])"))

# The algorithms of `gemm!`: `Reference`, and `Unpacked` for arrays of one
# BLAS element type. An entry point calls this before its quick paths, so
# that an unsupported algorithm raises an error for empty arrays as well.
check_gemm_algorithm(::Reference, arrays::AbstractArray...) = nothing
check_gemm_algorithm(::Unpacked, arrays::AbstractArray...) =
    check_vectorized(:gemm!, arrays...)
check_gemm_algorithm(alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(:gemm!, alg)

# The quick path: `C = β*C` column by column (`scale_output!`), by the
# elementwise kernels of `Vectorized` for `Unpacked`, whose results do not
# depend on their parameters.
function scale_columns!(alg::Algorithm, C::AbstractMatrix, β::Number, m::Int, n::Int)
    loop = scale_algorithm(alg)
    for j in 1:n
        scale_output!(loop, view(C, :, j), β, m)
    end
    return nothing
end
scale_algorithm(alg::Reference) = alg
scale_algorithm(::Unpacked{W}) where {W} = Vectorized{W,2}()

"""
    gemm_kernel!(alg, layout, fa, fb, α, A, B, β, C, m, n, k)

Overwrite nonempty `C` of size `m × n` with `α*op(A)*op(B) + β*C` for an inner
dimension `k >= 1` and nonzero `α`, where `fa` and `fb` give `op`, and `α` and
`β` are converted to the compute type. With `β == 0` it must not read `C`.
Methods are defined per algorithm.
"""
function gemm_kernel! end
