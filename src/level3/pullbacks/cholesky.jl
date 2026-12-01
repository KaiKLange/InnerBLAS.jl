"""
    InnerBLAS.potrf_pullback!(uplo, F, F̄, ws[, alg]) -> F̄

The pullback of [`potrf!`](@ref)`(uplo, A)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` holds the factor that a successful call left
in the triangle `uplo`, and the triangle `uplo` of `F̄`, the cotangent of
that factor, is overwritten with the cotangent of the triangle `uplo` of
`A`, the stored triangle of a Hermitian matrix whose diagonal `potrf!`
reads as its real part, so that `F̄` can be the cotangent of the array that
the factor overwrote. The other triangle of `F` is not read and that of `F̄`
not written; they correspond to the triangle of `A` that `potrf!` neither
reads nor writes. `F` and `F̄` are `n × n`. A real element type takes the
symmetric factorization.

For `'L'`, `A = L Lᴴ`, the derivative of the factor is `dL = L Φ(L⁻¹ dA
L⁻ᴴ)`, with `Φ` the strictly lower triangle plus half the diagonal, so the
cotangent of the Hermitian matrix is `S = L⁻ᴴ Φ(Lᴴ L̄) L⁻¹` and that of a
stored element off the diagonal is `(S + Sᴴ)[i, j]` and of a diagonal one
`real(S[i, i])`. With `H = Φ(Lᴴ L̄) + Φ(Lᴴ L̄)ᴴ`, whose diagonal is that of
`Lᴴ L̄` not halved, `S + Sᴴ = L⁻ᴴ H L⁻¹`, and only the diagonal of the
result is halved. The composition, in a matrix `W` of the compute type in
the workspace:

1. `W` is the lower triangle of `F̄` with the real part of its diagonal and
   zeros above.
2. `W = Lᴴ W` by `trmm!('L', 'L', 'C', 'N', 1, F, W)`.
3. `W` becomes the Hermitian matrix `H` of its strictly lower triangle with
   the real part of its diagonal, the upper triangle the conjugate.
4. `W = L⁻ᴴ W L⁻¹` by `trsm!('L', 'L', 'C', 'N', 1, F, W)` and then
   `trsm!('R', 'L', 'N', 'N', 1, F, W)`.
5. The lower triangle of `F̄` is that of `W` off the diagonal and
   `real(W[i, i])/2` on it, the halving rounded once, exact unless the
   result is subnormal, with a zero imaginary part.

For `'U'`, `A = Uᴴ U`, the same with `U = Lᴴ`: `W = Ū Uᴴ` from the upper
triangle by `trmm!('R', 'U', 'C', 'N', 1, F, W)`, `H` from its upper
triangle, `W = U⁻¹ H U⁻ᴴ` by `trsm!('L', 'U', 'N', 'N', 1, F, W)` and then
`trsm!('R', 'U', 'C', 'N', 1, F, W)`, and the upper triangle stored. Each
step has the bits of its kernel. The pullback is defined for a successful
factorization, `info == 0`; it does not check `F`.

The workspace `ws`, of at least [`potrf_pullback_workspace_size`](@ref)`(T,
n, alg)` bytes, holds `W` and the workspaces of the kernels; it is required,
must be exclusive to the call and must not alias `F` or `F̄`. `alg` is the
algorithm of `trsm!`: `Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`,
`Unpacked`, `Packed`, `BySize` or [`Fast`](@ref), defaulting to that of `gemm!`; `trmm!`
runs `alg` itself for a reference algorithm and its default algorithm
otherwise, as [`sygst!`](@ref) does. With [`Fast`](@ref) on arrays of one BLAS type, every step runs `Fast`,
the products of `trmm!` included, which can change the bits; on other
arrays `Fast` selects the default. `F̄` must not alias `F`.

Raises a `DimensionMismatch` unless `F` and `F̄` are square of one order, an
`ArgumentError` for an invalid flag, a compute type whose components are
not floating-point numbers, an algorithm that the kernels do not accept and
a workspace of fewer bytes than the query, all before any write, and the
errors of `trmm!` and `trsm!`.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
potrf_pullback!(uplo::AbstractChar, F::AbstractMatrix, F̄::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(potrf_pullback!, F, F̄)) =
    potrf_pullback_checked!(uplo, F, F̄, ws, alg)

function potrf_pullback_checked!(uplo::AbstractChar, F::AbstractMatrix, F̄::AbstractMatrix,
                                 ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    kernel = :potrf_pullback!
    lower = uplo_flag(uplo) isa Lower
    check_arrays(kernel, F, F̄)
    n = size(F, 1)
    (size(F) == (n, n) && size(F̄) == (n, n)) || throw_potrf_pullback_dims(size(F), size(F̄))
    check_pullback_algorithm(kernel, alg, F, F̄)
    T = compute_type(alg, F, F̄)
    factorization_supported(T) || throw_factorization_type(kernel, T)
    check_result_type(kernel, T, F̄, :F̄)
    check_workspace(kernel, ws, potrf_pullback_bytes(T, n, alg))
    n == 0 && return F̄
    u = lower ? 'L' : 'U'
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve F ws let F = canonical_matrix(F)
        W, rest = pullback_buffer(T, ws, n, n)
        # 1. The triangle of F̄, the real part of its diagonal, zeros elsewhere.
        # The diagonal is stored after its column, and the zeros are stored
        # by loops of their own, so that each loop has no branch.
        @inbounds for j in 1:n
            rows = lower ? (j:n) : (1:j)
            for i in 1:(first(rows) - 1)
                W[i, j] = zero(T)
            end
            for i in rows
                W[i, j] = convert(T, F̄[i, j])
            end
            for i in (last(rows) + 1):n
                W[i, j] = zero(T)
            end
            W[j, j] = T(real(F̄[j, j]))
        end
        # 2. Lᴴ L̄ or Ū Uᴴ.
        pullback_trmm!(lower ? 'L' : 'R', u, 'C', 'N', one(real(T)), F, W, rest, alg, T)
        # 3. H from the triangle, with the real part of the diagonal.
        @inbounds for j in 1:n
            W[j, j] = T(real(W[j, j]))
        end
        mirror_conj!(W, n, lower)
        # 4. L⁻ᴴ H L⁻¹ or U⁻¹ H U⁻ᴴ.
        trsm!('L', u, lower ? 'C' : 'N', 'N', one(real(T)), F, W, rest, alg)
        trsm!('R', u, lower ? 'N' : 'C', 'N', one(real(T)), F, W, rest, alg)
        # 5. The triangle, the diagonal halved.
        half = real(T)(0.5)
        @inbounds for j in 1:n
            for i in (lower ? (j:n) : (1:j))
                F̄[i, j] = W[i, j]
            end
            F̄[j, j] = T(half * real(W[j, j]))
        end
    end
    return F̄
end

"""
    potrf_pullback_workspace_size(T, n[, alg]) -> Int

The bytes of workspace of `potrf_pullback!` for a factor of order `n` and
the compute type `T`: the matrix `W` of `n²` elements of `T` at a 64-byte
boundary, and after it the workspace of `trsm!` for an `n × n` right-hand
side on the larger of the two sides (`trsm_workspace_size`), and with
`Fast` that of `trmm!` (`trmm_workspace_size`) if larger. The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
potrf_pullback_workspace_size(::Type{T}, n::Integer, alg::Algorithm=default_gemm(T)) where {T} =
    potrf_pullback_bytes(T, n, alg)
function potrf_pullback_bytes(::Type{T}, n::Integer, alg::Algorithm) where {T}
    n >= 0 || throw_named_workspace_dims(:potrf_pullback_workspace_size, :n => n)
    check_pullback_algorithm(:potrf_pullback!, alg, NoElements{T}())
    S = widened(alg, T)
    kernels = max(trsm_workspace_size(S, 'L', n, n, alg), trsm_workspace_size(S, 'R', n, n, alg),
                  pullback_trmm_workspace_size(S, 'L', 'C', n, n, alg),
                  pullback_trmm_workspace_size(S, 'R', 'C', n, n, alg))
    total = bytes_product(n, n, sizeof(S)) + 63 + kernels
    total <= typemax(Int) ||
        throw_named_workspace_dims(:potrf_pullback_workspace_size, :n => n)
    return Int(total)
end

@noinline throw_potrf_pullback_dims(sf, sfb) =
    throw(DimensionMismatch("potrf_pullback!: F has size $(sf[1]) × $(sf[2]) and F̄ has size " *
                            "$(sfb[1]) × $(sfb[2]); both must be square of one order"))

default_algorithm(::typeof(potrf_pullback!), ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(potrf_pullback!), ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::typeof(potrf_pullback!)) = (:matrix, :matrix)

