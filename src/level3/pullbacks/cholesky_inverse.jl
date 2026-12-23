"""
    InnerBLAS.potri_pullback!(uplo, F, C̄, ws[, alg]) -> C̄

The pullback of [`potri!`](@ref)`(uplo, F)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` is the Cholesky factor in the triangle
`uplo` before the call, which `potri!` overwrites with the inverse `C` of
the factored matrix, so the caller keeps a copy of it, and the triangle of
`C̄`, the cotangent of that of `C`, whose diagonal is read as its real part
since that of `C` is real, is overwritten with the cotangent of the
triangle of `F`, so that `C̄` can be the cotangent of the array that `C`
overwrote. The other triangles are not read or written. `F` and `C̄` are
`n × n`. A real element type takes transposes.

For `'L'`, `C = L⁻ᴴ L⁻¹` and `dC = -C dA C` with `dA = dL Lᴴ + L dLᴴ`, so
with `H` the Hermitian matrix of the triangle of `C̄` and its doubled
diagonal, `H = C̄ₜ + C̄ₜᴴ`, the cotangent of `L` is the lower triangle of
`-C H C L = -L⁻ᴴ L⁻¹ H L⁻ᴴ`. For `'U'`, `C = U⁻¹ U⁻ᴴ`, and that of `U` is
the upper triangle of `-U C H C = -U⁻ᴴ H U⁻¹ U⁻ᴴ`. The composition, in a
matrix `W` of the compute type in the workspace that starts as `H`: for
`'L'`, `trsm!('L', 'L', 'N', 'N', 1, F, W)`, `trsm!('L', 'L', 'C', 'N', 1,
F, W)` and `trsm!('R', 'L', 'C', 'N', 1, F, W)`; for `'U'`, `trsm!('L',
'U', 'C', 'N', 1, F, W)`, `trsm!('R', 'U', 'N', 'N', 1, F, W)` and
`trsm!('R', 'U', 'C', 'N', 1, F, W)`; then the triangle of `C̄` is `-W`
there. If doubling a finite diagonal entry would overflow, the first solve
uses forward substitution in increasing index order. For each such entry
it starts with the undoubled seed and adds a second copy divided by the
pivot after the division. The intermediate results of the solves must
fit the compute type. The pullback is defined for a factor with a nonzero
diagonal, `info == 0`; it does not check `F`.

The workspace `ws`, of at least [`potri_pullback_workspace_size`](@ref)`(T,
n, alg)` bytes, holds `W` and the workspace of `trsm!`; it is required,
must be exclusive to the call and must not alias `F` or `C̄`. `alg` is the
algorithm of `trsm!`: `Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`,
`Unpacked`, `Packed`, `BySize` or [`Fast`](@ref), defaulting to that of `gemm!`.
With `Fast` on arrays of one BLAS type, the solves run `Fast`, which can
change the bits; on other arrays `Fast` selects the default. `C̄` must not
alias `F`.

Raises a `DimensionMismatch` unless `F` and `C̄` are square of one order,
and an `ArgumentError` for an invalid flag, a compute type whose components
are not floating-point numbers, an algorithm that the kernels do not accept
and a workspace of fewer bytes than the query, all before any write.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
potri_pullback!(uplo::AbstractChar, F::AbstractMatrix, C̄::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(potri_pullback!, F, C̄)) =
    potri_pullback_checked!(uplo, F, C̄, ws, alg)

function potri_pullback_checked!(uplo::AbstractChar, F::AbstractMatrix, C̄::AbstractMatrix,
                                 ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    kernel = :potri_pullback!
    lower = uplo_flag(uplo) isa Lower
    check_arrays(kernel, F, C̄)
    n = size(F, 1)
    (size(F) == (n, n) && size(C̄) == (n, n)) ||
        throw_square_pullback_dims(kernel, :F, size(F), :C̄, size(C̄))
    check_pullback_algorithm(kernel, alg, F, C̄)
    T = compute_type(alg, F, C̄)
    factorization_supported(T) || throw_factorization_type(kernel, T)
    check_result_type(kernel, T, C̄, :C̄)
    check_workspace(kernel, ws, potri_pullback_bytes(T, n, alg))
    n == 0 && return C̄
    one_ = one(real(T))
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve F ws let F = canonical_matrix(F)
        W, rest = pullback_buffer(T, ws, n, n)
        split = false
        @inbounds for j in 1:n
            c = convert(real(T), real(C̄[j, j]))
            large = doubling_overflows(c)
            split |= large
            W[j, j] = T(large ? c : c + c)
            for i in (lower ? ((j + 1):n) : (1:(j - 1)))
                W[i, j] = convert(T, C̄[i, j])
            end
        end
        mirror_conj!(W, n, lower)
        if split
            potri_first_solve!(lower ? NoTrans() : ConjTrans(), F, W, C̄, n)
        else
            trsm!('L', lower ? 'L' : 'U', lower ? 'N' : 'C', 'N', one_, F, W, rest, alg)
        end
        if lower
            trsm!('L', 'L', 'C', 'N', one_, F, W, rest, alg)
            trsm!('R', 'L', 'C', 'N', one_, F, W, rest, alg)
        else
            trsm!('R', 'U', 'N', 'N', one_, F, W, rest, alg)
            trsm!('R', 'U', 'C', 'N', one_, F, W, rest, alg)
        end
        @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
            C̄[i, j] = store_value(eltype(C̄), -W[i, j])
        end
    end
    return C̄
end

# Defer just the extra diagonal contribution. Scaling a whole column
# instead could discard a subnormal seed before a small pivot amplifies it.
@noinline function potri_first_solve!(fa, F, W::AbstractMatrix{T}, C̄, n) where {T}
    R = real(T)
    @inbounds for j in 1:n, i in 1:n
        t = W[i, j]
        for p in 1:(i - 1)
            t = fma_dot(t, -op_widened(fa, R, F, i, p), W[p, j])
        end
        a = op_widened(fa, R, F, i, i)
        x = divide(t, a)
        if i == j && doubling_overflows(convert(R, real(C̄[i, i])))
            x += divide(W[i, i], a)
        end
        W[i, j] = x
    end
    return W
end

"""
    potri_pullback_workspace_size(T, n[, alg]) -> Int

The bytes of workspace of `potri_pullback!` for order `n` and the compute
type `T`: the matrix `W` of `n²` elements of `T` at a 64-byte boundary, and
after it the workspace of `trsm!` for an `n × n` right-hand side on the
larger of the two sides (`trsm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
potri_pullback_workspace_size(::Type{T}, n::Integer, alg::Algorithm=default_gemm(T)) where {T} =
    potri_pullback_bytes(T, n, alg)
function potri_pullback_bytes(::Type{T}, n::Integer, alg::Algorithm) where {T}
    n >= 0 || throw_named_workspace_dims(:potri_pullback_workspace_size, :n => n)
    check_pullback_algorithm(:potri_pullback!, alg, NoElements{T}())
    S = widened(alg, T)
    kernels = max(trsm_workspace_size(S, 'L', n, n, alg), trsm_workspace_size(S, 'R', n, n, alg))
    total = bytes_product(n, n, sizeof(S)) + 63 + kernels
    total <= typemax(Int) ||
        throw_named_workspace_dims(:potri_pullback_workspace_size, :n => n)
    return Int(total)
end

@noinline throw_square_pullback_dims(kernel::Symbol, a::Symbol, sa, b::Symbol, sb) =
    throw(DimensionMismatch("$kernel: $a has size $(sa[1]) × $(sa[2]) and $b has size " *
                            "$(sb[1]) × $(sb[2]); both must be square of one order"))

const InversePullbackKernel = Union{typeof(trtri_pullback!),typeof(potri_pullback!)}
default_algorithm(::InversePullbackKernel, ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::InversePullbackKernel, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::InversePullbackKernel) = (:matrix, :matrix)

