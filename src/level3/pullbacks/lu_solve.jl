"""
    InnerBLAS.getrs_pullback!(trans, F, ipiv, X, X̄, β, F̄, ws[, alg]) -> X̄

The pullback of [`getrs!`](@ref)`(trans, F, ipiv, B)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` and `ipiv` hold the factors `P M = L U` of
[`getrf!`](@ref), `X` is the solution that `getrs!` stored in `B` and `X̄`
its cotangent, which is overwritten with the cotangent of `B`, and `F̄` is
overwritten with `β` times itself plus the cotangent of the factors in
their packed layout, the strictly lower triangle that of `L` and the upper
triangle that of `U`, which [`getrf_pullback!`](@ref) maps to that of `M`.
`F` and `F̄` are `n × n`, `ipiv` has length `n`, and `X` and `X̄` are
`n × r`.

The cotangent of `B` is `B̄ = op(M)⁻ᴴ X̄` and that of `M` is `-B̄ Xᴴ` for
`trans = 'N'` and `-X B̄ᴴ` for `'C'`; through `P M = L U` the cotangent of
`L` is the strictly lower triangle of `P M̄ Uᴴ` and that of `U` the upper
triangle of `Lᴴ P M̄`. The composition for `'N'`, in matrices `V` and `Y`
of the compute type in the workspace:

1. `X̄ = B̄` by `getrs!('C', F, ipiv, X̄)`.
2. `V = P B̄`, a copy of `B̄` with the rows interchanged as `ipiv` records,
   in order, and `Y = U X` by `trmm!('L', 'U', 'N', 'N', 1, F, Y)` on a
   copy of `X`; the strictly lower triangle of `F̄` is updated by
   `gemmt!('L', 'N', 'C', -1, V[2:n, :], Y[1:n-1, :], β, F̄[2:n, 1:n-1])`.
3. `V = Lᴴ V` by `trmm!('L', 'L', 'C', 'U', 1, F, V)`, and the upper
   triangle of `F̄` by `gemmt!('U', 'N', 'C', -1, V, X, β, F̄)`.

For `'C'`, `X` and `B̄` exchange their roles in steps 2 and 3, and step 1
is `getrs!('N', F, ipiv, X̄)`. For a complex type with `'T'`, `Mᵀ X = B` is
`Mᴴ conj(X) = conj(B)`: `X̄` is conjugated in place, the conjugate of `X`
copied into the workspace, the steps of `'C'` run on them, and `X̄` is
conjugated again; the cotangent of `M` is the same. A real type takes
`'T'` as `'C'`. Each step has the bits of its kernel, and the interchanges
and conjugations are exact. With `β == 0`, `F̄` is not read.

The workspace `ws`, of at least [`getrs_pullback_workspace_size`](@ref)`(T,
n, r, alg)` bytes, holds `V`, `Y`, the conjugate of `X` and the workspaces
of the kernels; it is required, must be exclusive to the call and must not
alias the arrays. `alg` is the algorithm of `trsm!` and `gemmt!`:
`Reference()`, `Unpacked`, `Packed`, `BySize` or [`Fast`](@ref), defaulting to that of
`gemm!`; `trmm!` runs `alg` itself for the reference algorithm and its
default algorithm otherwise, with the workspace for the product with `U`,
which keeps its bits. With [`Fast`](@ref) on arrays of one BLAS type, every step runs `Fast`,
the products of `trmm!` included, which can change the bits; on other
arrays `Fast` selects the default. As `getrs!`, the pullback takes arrays of one
element type, which `getrs!` accepts, and computes in it; it does not
widen. `X̄` and `F̄` must not alias each other or the other arrays.

Raises a `DimensionMismatch` unless the sizes fit, and an `ArgumentError`
for an invalid flag, pivots that are not `Int` row indices from 1 to `n`,
arrays of more than one element type or of a type that `getrs!` does not
take, a widened or other algorithm that the kernels do not accept and a
workspace of fewer bytes than the query, all before any write.
"""
getrs_pullback!(trans::AbstractChar, F::AbstractMatrix, ipiv::AbstractVector, X::AbstractMatrix,
                X̄::AbstractMatrix, β::Number, F̄::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(getrs_pullback!, F, ipiv, X, X̄, F̄)) =
    getrs_pullback_checked!(trans, F, ipiv, X, X̄, β, F̄, ws, alg)

function getrs_pullback_checked!(trans::AbstractChar, F::AbstractMatrix, ipiv::AbstractVector,
                                 X::AbstractMatrix, X̄::AbstractMatrix, β::Number,
                                 F̄::AbstractMatrix, ws::Workspace, alg::Algorithm)
    kernel = :getrs_pullback!
    check_arrays(kernel, F, ipiv, X, X̄, F̄)
    check_written(kernel, X̄, F̄)
    n, r = size(X)
    (size(F) == (n, n) && size(F̄) == (n, n) && size(X̄) == (n, r) &&
     vector_length(ipiv) == n) ||
        throw_getrs_pullback_dims(size(F), vector_length(ipiv), size(X), size(X̄), size(F̄))
    eltype(ipiv) === Int || throw_pivot_type(kernel, eltype(ipiv))
    check_pivots(ipiv, n)
    check_solve_pullback_types(kernel, alg, F, X, X̄, F̄)
    check_pullback_algorithm(kernel, alg, F, X, X̄, F̄)
    T = eltype(F)
    tr = pullback_flag(trans)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, getrs_pullback_bytes(T, n, r, alg))
    n == 0 && return X̄
    tconj = T <: Complex && tr == 'T'
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve F X X̄ F̄ ws let F = canonical_matrix(F), X = canonical_matrix(X),
                                  X̄ = canonical_matrix(X̄), F̄ = canonical_matrix(F̄)
        V, rest1 = pullback_buffer(T, ws, n, r)
        Y, rest2 = pullback_buffer(T, rest1, n, r)
        Xc, rest = pullback_buffer(T, rest2, n, r)
        if tconj
            conj_matrix!(X̄, n, r)
            @inbounds for j in 1:r, i in 1:n
                Xc[i, j] = conj(convert(T, X[i, j]))
            end
            getrs_pullback_steps!('N', F, ipiv, X̄, Xc, X̄, βT, F̄, V, Y, rest, alg, n)
            conj_matrix!(X̄, n, r)
        elseif tr == 'N'
            getrs_pullback_steps!('C', F, ipiv, X̄, X̄, X, βT, F̄, V, Y, rest, alg, n)
        else
            getrs_pullback_steps!('N', F, ipiv, X̄, X, X̄, βT, F̄, V, Y, rest, alg, n)
        end
    end
    return X̄
end

# The steps of getrs_pullback!: the solve of step 1 with the flag `solve`
# on X̄, and the cotangent of the factors from M̄ = -first_ secondᴴ, of which
# one is X̄ after the solve and the other the solution X.
function getrs_pullback_steps!(solve::Char, F::AbstractMatrix, ipiv::AbstractVector,
                               X̄::AbstractMatrix, first_::AbstractMatrix,
                               second::AbstractMatrix, β::Number, F̄::AbstractMatrix,
                               V::AbstractMatrix, Y::AbstractMatrix, ws::Workspace,
                               alg::Algorithm, n::Int)
    T = eltype(V)
    r = size(X̄, 2)
    one_ = one(real(T))
    # 1. B̄ on X̄.
    getrs!(solve, F, ipiv, X̄, ws, alg)
    # 2. The strictly lower triangle: P times the first factor of M̄ and U
    # times the second.
    copy_converted!(V, first_, n, r)
    swap_pivot_rows!(V, ipiv, 1:n)
    copy_converted!(Y, second, n, r)
    pullback_trmm!('L', 'U', 'N', 'N', one_, F, Y, ws, alg, T)
    gemmt!('L', 'N', 'C', -one_, view(V, 2:n, 1:r), view(Y, 1:(n - 1), 1:r), β,
           view(F̄, 2:n, 1:(n - 1)), ws, alg)
    # 3. The upper triangle.
    pullback_trmm!('L', 'L', 'C', 'U', one_, F, V, ws, alg, T)
    gemmt!('U', 'N', 'C', -one_, V, second, β, F̄, ws, alg)
    return nothing
end

"""
    getrs_pullback_workspace_size(T, n, r[, alg]) -> Int

The bytes of workspace of `getrs_pullback!` for factors of order `n`, `r`
right-hand sides and the compute type `T`: three matrices of `n r` elements
of `T`, each at a 64-byte boundary, and after them the larger of the
workspaces of `getrs!` (`getrs_workspace_size`), of `gemmt!` of order
`n` with inner dimension `r` (`gemmt_workspace_size`) and of `trmm!` from
the left for an `n × r` right-hand side (`trmm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
getrs_pullback_workspace_size(::Type{T}, n::Integer, r::Integer,
                              alg::Algorithm=default_gemm(T)) where {T} =
    getrs_pullback_bytes(T, n, r, alg)
function getrs_pullback_bytes(::Type{T}, n::Integer, r::Integer, alg::Algorithm) where {T}
    (n >= 0 && r >= 0) ||
        throw_named_workspace_dims(:getrs_pullback_workspace_size, :n => n, :r => r)
    check_pullback_algorithm(:getrs_pullback!, alg, NoElements{T}())
    kernels = max(getrs_workspace_size(T, n, r, alg), gemmt_workspace_size(T, n, r, alg),
                  pullback_trmm_workspace_size(T, 'L', 'N', n, r, alg),
                  pullback_trmm_workspace_size(T, 'L', 'C', n, r, alg))
    total = 3 * (bytes_product(n, r, sizeof(T)) + 63) + kernels
    total <= typemax(Int) ||
        throw_named_workspace_dims(:getrs_pullback_workspace_size, :n => n, :r => r)
    return Int(total)
end

# The pullbacks of the solves with factors take the arrays of one element
# type that potrs! and getrs! take, and their algorithms, which do not widen.
function check_solve_pullback_types(kernel::Symbol, alg::Algorithm, F::AbstractMatrix,
                                    arrays::AbstractMatrix...)
    T = eltype(F)
    same_eltype(T, arrays...) || throw_solve_pullback_types(kernel, T, arrays...)
    factorization_supported(T) || throw_factorization_type(kernel, T)
    alg isa Widened && throw_solve_pullback_widened(kernel)
    return nothing
end
@noinline throw_solve_pullback_types(kernel::Symbol, T::Type, arrays::AbstractMatrix...) =
    throw(ArgumentError("$kernel: the arrays have element types $T, " *
                        join(map(a -> string(eltype(a)), arrays), ", ") *
                        "; the solves with factors take one element type"))
@noinline throw_solve_pullback_widened(kernel::Symbol) =
    throw(ArgumentError("$kernel: the solves with factors compute in their element type; " *
                        "a widened algorithm is not accepted"))

@noinline throw_getrs_pullback_dims(sf, np, sx, sxb, sfb) =
    throw(DimensionMismatch("getrs_pullback!: F has size $(sf[1]) × $(sf[2]), ipiv has " *
                            "length $np, X has size $(sx[1]) × $(sx[2]), X̄ has size " *
                            "$(sxb[1]) × $(sxb[2]), F̄ has size $(sfb[1]) × $(sfb[2]); F and " *
                            "F̄ must be square of the rows of X, X̄ of the size of X, and ipiv " *
                            "of their order"))

default_algorithm(::typeof(getrs_pullback!), ::AbstractMatrix, ::AbstractVector,
                  ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(getrs_pullback!), ::AbstractMatrix{T}, ::AbstractVector{Int},
                  ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::typeof(getrs_pullback!)) = (:matrix, :pivots, :matrix, :matrix, :matrix)

