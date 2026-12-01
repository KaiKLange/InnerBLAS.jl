"""
    InnerBLAS.getrf_pullback!(F, ipiv, F̄, ws[, alg]) -> F̄

The pullback of [`getrf!`](@ref)`(A, ipiv)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` and `ipiv` hold the factors `P A = L U` of
a call with nonsingular leading `k × k` block of `U`, `k = min(m, n)`, and
`F̄`, the cotangent of the factors in the same layout, the strictly lower
trapezoid that of `L` and the upper trapezoid that of `U`, is overwritten
with the cotangent of `A`, so that `F̄` can be the cotangent of the array
that the factors overwrote. `F` and `F̄` are `m × n` and `ipiv` has length
`k`.

With `L̄` the strictly lower and `Ū` the upper trapezoid of `F̄`, `L₁` and
`U₁` the leading `k × k` blocks of `L` and `U`, `L₂` the rows of `L` below
`L₁` and `U₂` the columns of `U` right of `U₁`, and `M` the strictly lower
triangle of `Lᴴ L̄` plus the upper triangle of `Ū Uᴴ`, both `k × k`, the
cotangent of `P A` is `[L₁⁻ᴴ (M U₁⁻ᴴ - L₂ᴴ X₂); X₂]` with `X₂ = L̄₂ U₁⁻ᴴ`
for `m >= n`, and `[(L₁⁻ᴴ M - X₂ U₂ᴴ) U₁⁻ᴴ, X₂]` with `X₂ = L₁⁻ᴴ Ū₂` for
`m < n`, since `L₁⁻¹ P dA₁ U₁⁻¹`, `dA₁` the leading block, is the sum of the
strictly lower `L₁⁻¹ dL₁` and the upper `dU₁ U₁⁻¹`. The composition, in
matrices `W` and `V` of order `k` and `B` of the rows of `L₂` or the
columns of `U₂`, of the compute type in the workspace:

1. `W` is the upper triangle of the leading block of `F̄` with zeros below,
   and `W = W U₁ᴴ` by `trmm!('R', 'U', 'C', 'N', 1, U₁, W)`; for `m < n`,
   `B` is `Ū₂` and `W = W + B U₂ᴴ` by `gemm!('N', 'C')`.
2. `V` is the strictly lower triangle of the leading block of `F̄` with
   zeros elsewhere, and `V = L₁ᴴ V` by `trmm!('L', 'L', 'C', 'U', 1, L₁,
   V)`; for `m >= n`, `B` is `L̄₂` and `V = V + L₂ᴴ B` by `gemm!('C', 'N')`.
   The strictly lower triangle of `W` becomes that of `V`.
3. For `m >= n`: `B = B U₁⁻ᴴ` and `W = W U₁⁻ᴴ` by `trsm!('R', 'U', 'C',
   'N', 1, U₁, ·)`, `W = W - L₂ᴴ B` by `gemm!('C', 'N')` and `W = L₁⁻ᴴ W`
   by `trsm!('L', 'L', 'C', 'U', 1, L₁, W)`. For `m < n`: `B = L₁⁻ᴴ B` and
   `W = L₁⁻ᴴ W` by `trsm!('L', 'L', 'C', 'U')`, `W = W - B U₂ᴴ` by
   `gemm!('N', 'C')` and `W = W U₁⁻ᴴ` by `trsm!('R', 'U', 'C', 'N')`.
4. `F̄ = Pᵀ [W; B]` (`m >= n`) or `Pᵀ [W B]` (`m < n`): `W` and `B` are
   copied into `F̄`, and the rows `j` and `ipiv[j]` are interchanged for
   `j = k, ..., 1`.

Each step has the bits of its kernel, and the interchanges are exact; a
square factorization has no `B` and no `gemm!` step. A real element type
takes transposes. The pullback is defined for a factorization with
`info == 0`; it does not check `U`.

The workspace `ws`, of at least [`getrf_pullback_workspace_size`](@ref)`(T,
m, n, alg)` bytes, holds `W`, `V`, `B` and the workspaces of the kernels;
it is required, must be exclusive to the call and must not alias the
arrays. `alg` is the algorithm of `trsm!` and `gemm!`: `Reference()`,
`Widened{F}(Reference())`, `Widened{F}(Fast())`, `Unpacked`,
`Packed`, `BySize` or [`Fast`](@ref), defaulting to
that of `gemm!`; `trmm!` runs `alg` itself for a reference algorithm and
its default algorithm otherwise. With [`Fast`](@ref) on arrays of one BLAS type, every step runs `Fast`,
the products of `trmm!` included, which can change the bits; on other
arrays `Fast` selects the default. `F̄` must not alias `F`
or `ipiv`.

Raises a `DimensionMismatch` unless `F̄` has the size of `F` and `ipiv`
`min(m, n)` elements, and an `ArgumentError` for pivots that are not `Int`
row indices from 1 to `m`, a compute type whose components are not
floating-point numbers, an algorithm that the kernels do not accept and a
workspace of fewer bytes than the query, all before any write.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
getrf_pullback!(F::AbstractMatrix, ipiv::AbstractVector, F̄::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(getrf_pullback!, F, ipiv, F̄)) =
    getrf_pullback_checked!(F, ipiv, F̄, ws, alg)

function getrf_pullback_checked!(F::AbstractMatrix, ipiv::AbstractVector, F̄::AbstractMatrix,
                                 ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    kernel = :getrf_pullback!
    check_arrays(kernel, F, ipiv, F̄)
    m, n = size(F)
    k = min(m, n)
    (size(F̄) == (m, n) && vector_length(ipiv) == k) ||
        throw_getrf_pullback_dims(size(F), vector_length(ipiv), size(F̄))
    eltype(ipiv) === Int || throw_pivot_type(kernel, eltype(ipiv))
    check_pivots(ipiv, m)
    check_pullback_algorithm(kernel, alg, F, F̄)
    T = compute_type(alg, F, F̄)
    factorization_supported(T) || throw_factorization_type(kernel, T)
    check_result_type(kernel, T, F̄, :F̄)
    check_workspace(kernel, ws, getrf_pullback_bytes(T, m, n, alg))
    k == 0 && return F̄
    one_ = one(real(T))
    tall = m >= n
    br, bc = tall ? (m - k, n) : (m, n - k)
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve F ws let F = canonical_matrix(F)
        # W and V separate the upper and strictly lower cotangent terms.
        # Save the rectangular tail in B before overwriting any part of F̄.
        W, rest1 = pullback_buffer(T, ws, k, k)
        V, rest2 = pullback_buffer(T, rest1, k, k)
        B, rest = pullback_buffer(T, rest2, br, bc)
        L1, U1 = view(F, 1:k, 1:k), view(F, 1:k, 1:k)
        L2, U2 = view(F, (k + 1):m, 1:k), view(F, 1:k, (k + 1):n)
        @inbounds for j in 1:bc, i in 1:br
            B[i, j] = tall ? convert(T, F̄[k + i, j]) : convert(T, F̄[i, k + j])
        end
        # 1. Ū Uᴴ.
        @inbounds for j in 1:k, i in 1:k
            W[i, j] = i <= j ? convert(T, F̄[i, j]) : zero(T)
        end
        pullback_trmm!('R', 'U', 'C', 'N', one_, U1, W, rest, alg, T)
        tall || gemm!('N', 'C', one_, B, U2, one_, W, rest, alg)
        # 2. Lᴴ L̄, whose strictly lower triangle replaces that of W.
        @inbounds for j in 1:k, i in 1:k
            V[i, j] = i > j ? convert(T, F̄[i, j]) : zero(T)
        end
        pullback_trmm!('L', 'L', 'C', 'U', one_, L1, V, rest, alg, T)
        tall && m > n && gemm!('C', 'N', one_, L2, B, one_, V, rest, alg)
        @inbounds for j in 1:k, i in (j + 1):k
            W[i, j] = V[i, j]
        end
        # 3. The solves and the terms of L₂ or U₂.
        if tall
            m > n && trsm!('R', 'U', 'C', 'N', one_, U1, B, rest, alg)
            trsm!('R', 'U', 'C', 'N', one_, U1, W, rest, alg)
            m > n && gemm!('C', 'N', -one_, L2, B, one_, W, rest, alg)
            trsm!('L', 'L', 'C', 'U', one_, L1, W, rest, alg)
        else
            trsm!('L', 'L', 'C', 'U', one_, L1, B, rest, alg)
            trsm!('L', 'L', 'C', 'U', one_, L1, W, rest, alg)
            gemm!('N', 'C', -one_, B, U2, one_, W, rest, alg)
            trsm!('R', 'U', 'C', 'N', one_, U1, W, rest, alg)
        end
        # 4. Pᵀ [W; B] or Pᵀ [W B].
        @inbounds for j in 1:k, i in 1:k
            F̄[i, j] = W[i, j]
        end
        @inbounds for j in 1:bc, i in 1:br
            if tall
                F̄[k + i, j] = B[i, j]
            else
                F̄[i, k + j] = B[i, j]
            end
        end
        swap_pivot_rows!(F̄, ipiv, k:-1:1)
    end
    return F̄
end

"""
    getrf_pullback_workspace_size(T, m, n[, alg]) -> Int

The bytes of workspace of `getrf_pullback!` for `m × n` factors and the
compute type `T`, `k = min(m, n)`: the matrices `W` and `V` of `k²`
elements of `T` and `B` of `(m - k) n + m (n - k)` elements, each at a
64-byte boundary, and after them the largest workspace of the `trsm!` and
`gemm!` calls (`trsm_workspace_size`, `gemm_workspace_size`) and with `Fast`
of the `trmm!` calls (`trmm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
getrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Algorithm=default_gemm(T)) where {T} =
    getrf_pullback_bytes(T, m, n, alg)
function getrf_pullback_bytes(::Type{T}, m::Integer, n::Integer, alg::Algorithm) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:getrf_pullback_workspace_size, m, n)
    check_pullback_algorithm(:getrf_pullback!, alg, NoElements{T}())
    S = widened(alg, T)
    (m <= typemax(Int) && n <= typemax(Int)) ||
        throw_workspace_dims(:getrf_pullback_workspace_size, m, n)
    k = min(Int(m), Int(n))
    br, bc = m >= n ? (Int(m) - k, Int(n)) : (Int(m), Int(n) - k)
    kernels = max(trsm_workspace_size(S, 'L', k, k, alg), trsm_workspace_size(S, 'R', k, k, alg),
                  trsm_workspace_size(S, m >= n ? 'R' : 'L', br, bc, alg),
                  gemm_workspace_size(S, k, k, m >= n ? br : bc, alg),
                  pullback_trmm_workspace_size(S, 'R', 'C', k, k, alg),
                  pullback_trmm_workspace_size(S, 'L', 'C', k, k, alg))
    total = 2 * (bytes_product(k, k, sizeof(S)) + 63) + (bytes_product(br, bc, sizeof(S)) + 63) + kernels
    total <= typemax(Int) || throw_workspace_dims(:getrf_pullback_workspace_size, m, n)
    return Int(total)
end

@noinline throw_getrf_pullback_dims(sf, np, sfb) =
    throw(DimensionMismatch("getrf_pullback!: F has size $(sf[1]) × $(sf[2]), ipiv has " *
                            "length $np, F̄ has size $(sfb[1]) × $(sfb[2]); F̄ must have the " *
                            "size of F and ipiv min(m, n) elements"))

default_algorithm(::typeof(getrf_pullback!), ::AbstractMatrix, ::AbstractVector,
                  ::AbstractMatrix) = Reference()
default_algorithm(::typeof(getrf_pullback!), ::AbstractMatrix{T}, ::AbstractVector{Int},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::typeof(getrf_pullback!)) = (:matrix, :pivots, :matrix)

