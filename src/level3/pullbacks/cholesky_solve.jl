"""
    InnerBLAS.potrs_pullback!(uplo, F, X, X̄, β, F̄, ws[, alg]) -> X̄

The pullback of [`potrs!`](@ref)`(uplo, F, B)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` holds the Cholesky factor in the triangle
`uplo`, `X` is the solution that `potrs!` stored in `B` and `X̄` its
cotangent, which is overwritten with the cotangent of `B`, and the triangle
`uplo` of `F̄` is overwritten with `β` times itself plus the cotangent of
the factor there. `F` and `F̄` are `n × n`, and `X` and `X̄` are `n × r`.
The other triangles of `F` and `F̄` are not read or written. A real element
type takes the symmetric factor.

With `A = L Lᴴ` (`'L'`) or `Uᴴ U` (`'U'`), the cotangent of `B` is
`A⁻¹ X̄` and that of `A` is `G = -A⁻¹ X̄ Xᴴ`; through `A = L Lᴴ` the
cotangent of `L` is the lower triangle of `(G + Gᴴ) L`, and through
`A = Uᴴ U` that of `U` is the upper triangle of `U (G + Gᴴ)`. The
composition, with `B̄ = A⁻¹ X̄`:

1. `X̄ = B̄` by `potrs!(uplo, F, X̄)`, two calls of `trsm!`.
2. For `'L'`, `V = Lᴴ X` by `trmm!('L', 'L', 'C', 'N', 1, F, V)` on a copy
   of `X` in the workspace and `gemmt!('L', 'N', 'C', -1, B̄, V, β, F̄)`,
   then `V = Lᴴ B̄` likewise and `gemmt!('L', 'N', 'C', -1, X, V, 1, F̄)`.
   For `'U'`, `V = U B̄` by `trmm!('L', 'U', 'N', 'N', 1, F, V)` and
   `gemmt!('U', 'N', 'C', -1, V, X, β, F̄)`, then `V = U X` and
   `gemmt!('U', 'N', 'C', -1, V, B̄, 1, F̄)`.

Each step has the bits of its kernel. With `β == 0`, `F̄` is not read. The
pullback is defined for a factor of a successful `potrf!`; it does not
check `F`.

The workspace `ws`, of at least [`potrs_pullback_workspace_size`](@ref)`(T,
n, r, alg)` bytes, holds `V` and the workspaces of the kernels; it is
required, must be exclusive to the call and must not alias the arrays.
`alg` is the algorithm of `trsm!` and `gemmt!`: `Reference()`,
`Unpacked`, `Packed`, `BySize` or [`Fast`](@ref), defaulting to that of `gemm!`; `trmm!`
runs `alg` itself for the reference algorithm and its default algorithm
otherwise, with the workspace for the products with an upper factor, which
keeps their bits. With [`Fast`](@ref) on arrays of one BLAS type, every step runs `Fast`,
the products of `trmm!` included, which can change the bits; on other
arrays `Fast` selects the default. As `potrs!`, the pullback takes arrays of one element type,
which `potrs!` accepts, and computes in it; it does not widen. `X̄` and `F̄`
must not alias each other or the other arrays.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for arrays of more than one element type or of a type that
`potrs!` does not take, for a widened or other algorithm that the kernels
do not accept and for a workspace of fewer bytes than the query, all before
any write.
"""
potrs_pullback!(uplo::AbstractChar, F::AbstractMatrix, X::AbstractMatrix, X̄::AbstractMatrix,
                β::Number, F̄::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(potrs_pullback!, F, X, X̄, F̄)) =
    potrs_pullback_checked!(uplo, F, X, X̄, β, F̄, ws, alg)

function potrs_pullback_checked!(uplo::AbstractChar, F::AbstractMatrix, X::AbstractMatrix,
                                 X̄::AbstractMatrix, β::Number, F̄::AbstractMatrix,
                                 ws::Workspace, alg::Algorithm)
    kernel = :potrs_pullback!
    lower = uplo_flag(uplo) isa Lower
    check_arrays(kernel, F, X, X̄, F̄)
    check_written(kernel, X̄, F̄)
    n, r = size(X)
    (size(X̄) == (n, r) && size(F) == (n, n) && size(F̄) == (n, n)) ||
        throw_triangular_pullback_dims(kernel, size(F), size(X), size(X̄), size(F̄), true,
                                       ("F", "X", "F̄"))
    check_solve_pullback_types(kernel, alg, F, X, X̄, F̄)
    check_pullback_algorithm(kernel, alg, F, X, X̄, F̄)
    T = eltype(F)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, potrs_pullback_bytes(T, n, r, alg))
    n == 0 && return X̄
    u = lower ? 'L' : 'U'
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve F X X̄ F̄ ws let F = canonical_matrix(F), X = canonical_matrix(X),
                                  X̄ = canonical_matrix(X̄), F̄ = canonical_matrix(F̄)
        V, rest = pullback_buffer(T, ws, n, r)
        # 1. B̄ = A⁻¹ X̄.
        potrs!(u, F, X̄, rest, alg)
        # 2. The triangle of the cotangent of the factor.
        one_ = one(real(T))
        if lower
            copy_converted!(V, X, n, r)
            pullback_trmm!('L', 'L', 'C', 'N', one_, F, V, rest, alg, T)
            gemmt!('L', 'N', 'C', -one_, X̄, V, βT, F̄, rest, alg)
            copy_converted!(V, X̄, n, r)
            pullback_trmm!('L', 'L', 'C', 'N', one_, F, V, rest, alg, T)
            gemmt!('L', 'N', 'C', -one_, X, V, one(T), F̄, rest, alg)
        else
            copy_converted!(V, X̄, n, r)
            pullback_trmm!('L', 'U', 'N', 'N', one_, F, V, rest, alg, T)
            gemmt!('U', 'N', 'C', -one_, V, X, βT, F̄, rest, alg)
            copy_converted!(V, X, n, r)
            pullback_trmm!('L', 'U', 'N', 'N', one_, F, V, rest, alg, T)
            gemmt!('U', 'N', 'C', -one_, V, X̄, one(T), F̄, rest, alg)
        end
    end
    return X̄
end

"""
    potrs_pullback_workspace_size(T, n, r[, alg]) -> Int

The bytes of workspace of `potrs_pullback!` for a factor of order `n`, `r`
right-hand sides and the compute type `T`: the matrix `V` of `n r` elements
of `T` at a 64-byte boundary, and after it the larger of the workspaces of
`potrs!` (`potrs_workspace_size`), of `gemmt!` of order `n` with inner
dimension `r` (`gemmt_workspace_size`) and of `trmm!` from the left for an
`n × r` right-hand side (`trmm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
potrs_pullback_workspace_size(::Type{T}, n::Integer, r::Integer,
                              alg::Algorithm=default_gemm(T)) where {T} =
    potrs_pullback_bytes(T, n, r, alg)
function potrs_pullback_bytes(::Type{T}, n::Integer, r::Integer, alg::Algorithm) where {T}
    (n >= 0 && r >= 0) ||
        throw_named_workspace_dims(:potrs_pullback_workspace_size, :n => n, :r => r)
    check_pullback_algorithm(:potrs_pullback!, alg, NoElements{T}())
    # The upper factor takes U B̄ and U X, the lower one Lᴴ X and Lᴴ B̄.
    kernels = max(potrs_workspace_size(T, n, r, alg), gemmt_workspace_size(T, n, r, alg),
                  pullback_trmm_workspace_size(T, 'L', 'N', n, r, alg),
                  pullback_trmm_workspace_size(T, 'L', 'C', n, r, alg))
    total = bytes_product(n, r, sizeof(T)) + 63 + kernels
    total <= typemax(Int) ||
        throw_named_workspace_dims(:potrs_pullback_workspace_size, :n => n, :r => r)
    return Int(total)
end

default_algorithm(::typeof(potrs_pullback!), ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(potrs_pullback!), ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}, ::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::typeof(potrs_pullback!)) = (:matrix, :matrix, :matrix, :matrix)

