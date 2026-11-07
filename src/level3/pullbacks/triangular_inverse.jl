"""
    InnerBLAS.trtri_pullback!(uplo, diag, X, X̄, ws[, alg]) -> X̄

The pullback of [`trtri!`](@ref)`(uplo, diag, A)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `X` holds the inverse that a successful call
left in the triangle `uplo`, and the triangle of `X̄`, the cotangent of that
inverse, is overwritten with the cotangent of the triangle of `A`, so that
`X̄` can be the cotangent of the array that the inverse overwrote. For a
unit diagonal, `diag == 'U'`, the diagonal of `X` is not read and that of
`X̄` neither read nor written. The other triangles are not read or written.
`X` and `X̄` are `n × n`.

Since `dX = -X dA X`, the cotangent of `A` is the triangle of `-Xᴴ X̄ Xᴴ`
for the triangle of `X̄`. The composition, in a matrix `W` of the compute
type in the workspace: `W` is the triangle of `X̄`, strict for a unit
diagonal, with zeros elsewhere; `W = Xᴴ W` by `trmm!('L', uplo, 'C', diag,
1, X, W)`; `W = W Xᴴ` by `trmm!('R', uplo, 'C', diag, 1, X, W)`; and the
triangle of `X̄` is `-W` there. Each product has the bits of `trmm!`, and
the negation is exact.

The workspace `ws`, of at least [`trtri_pullback_workspace_size`](@ref)`(T,
n)` bytes, holds `W`; it is required, must be exclusive to the call and
must not alias `X` or `X̄`. `alg` selects the algorithm of `trmm!` as for
[`trmm_pullback!`](@ref): `Reference()` and `Widened{F}(Reference())` run
themselves, and `Unpacked`, `Packed` and `BySize` select the default algorithm
of `trmm!` for the compute type. `Fast()` selects the existing derivative
composition; `Widened{F}(Fast())` selects its widened reference form.
The default is that of `gemm!`. `X̄` must not
alias `X`.

Raises a `DimensionMismatch` unless `X` and `X̄` are square of one order,
and an `ArgumentError` for an invalid flag, a compute type whose components
are not floating-point numbers, an algorithm that the kernels do not accept
and a workspace of fewer bytes than the query, all before any write.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
function trtri_pullback!(uplo::AbstractChar, diag::AbstractChar, X::AbstractMatrix,
                         X̄::AbstractMatrix, ws::Workspace,
                         alg::Algorithm=default_algorithm(trtri_pullback!, X, X̄))
    alg = reference_precision(alg)
    kernel = :trtri_pullback!
    lower = uplo_flag(uplo) isa Lower
    unit = diag_flag(diag)
    check_arrays(kernel, X, X̄)
    n = size(X, 1)
    (size(X) == (n, n) && size(X̄) == (n, n)) ||
        throw_square_pullback_dims(kernel, :X, size(X), :X̄, size(X̄))
    check_pullback_algorithm(kernel, alg, X, X̄)
    T = compute_type(alg, X, X̄)
    factorization_supported(T) || throw_factorization_type(kernel, T)
    check_result_type(kernel, T, X̄, :X̄)
    check_workspace(kernel, ws, trtri_pullback_workspace_size(T, n, alg))
    n == 0 && return X̄
    u, d = lower ? 'L' : 'U', unit ? 'U' : 'N'
    p = triangular_product_algorithm(alg, T)
    GC.@preserve ws begin
        # Ignore cotangents outside the stored triangle and on an implicit
        # diagonal: those input degrees of freedom were never read or written.
        W, _ = pullback_buffer(T, ws, n, n)
        @inbounds for j in 1:n, i in 1:n
            stored = (lower ? i >= j : i <= j) && !(unit && i == j)
            W[i, j] = stored ? convert(T, X̄[i, j]) : zero(T)
        end
        trmm!('L', u, 'C', d, one(real(T)), X, W, p)
        trmm!('R', u, 'C', d, one(real(T)), X, W, p)
        @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
            unit && i == j && continue
            X̄[i, j] = -W[i, j]
        end
    end
    return X̄
end

"""
    trtri_pullback_workspace_size(T, n[, alg]) -> Int

The bytes of workspace of `trtri_pullback!` for order `n` and the compute
type `T`: the matrix `W` of `n²` elements of `T` at a 64-byte boundary. The
rules of [`gemm_pullback_workspace_size`](@ref) apply.
"""
function trtri_pullback_workspace_size(::Type{T}, n::Integer,
                                       alg::Algorithm=default_gemm(T)) where {T}
    n >= 0 || throw_named_workspace_dims(:trtri_pullback_workspace_size, :n => n)
    check_pullback_algorithm(:trtri_pullback!, alg, NoElements{T}())
    total = bytes_product(n, n, sizeof(T)) + 63
    total <= typemax(Int) ||
        throw_named_workspace_dims(:trtri_pullback_workspace_size, :n => n)
    return Int(total)
end

