"""
    InnerBLAS.trmm_pullback!(side, uplo, transA, diag, α, A, B, X̄, β, Ā, ws[, alg]) -> X̄

The pullback of [`trmm!`](@ref)`(side, uplo, transA, diag, α, A, B)` for
reverse-mode differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `B` is the operand before the call, which
`trmm!` overwrites, so the caller keeps a copy of it, `X̄` is the cotangent
of the result and is overwritten with the cotangent of `B`, and the
triangle `uplo` of `Ā` is overwritten with `β` times itself plus the
cotangent of `A` there; the other triangle of `Ā` is not written, nor is its
diagonal for a unit diagonal. `B` and `X̄` are `m × n`, and `A` and `Ā` are
`m × m` for `side = 'L'` and `n × n` for `'R'`.

The cotangent of `op(A)` is `conj(α)*X̄*Bᴴ` (`'L'`) or `conj(α)*Bᴴ*X̄`
(`'R'`) and that of `B` is `conj(α)*op(A)ᴴ*X̄` or `conj(α)*X̄*op(A)ᴴ`. The
composition:

1. The triangle of `Ā` by `gemmt!` with `β`: on the left
   `gemmt!(uplo, 'N', 'C', conj(α), X̄, B, β, Ā)` for `transA = 'N'` and
   `gemmt!(uplo, 'N', 'C', α, B, X̄, β, Ā)` otherwise, and on the right
   `gemmt!(uplo, 'C', 'N', conj(α), B, X̄, β, Ā)` and
   `gemmt!(uplo, 'C', 'N', α, X̄, B, β, Ā)`; for a complex type with
   `transA = 'T'` the call with `conj(β)` updates the conjugate of the
   triangle, which is conjugated before, unless `β == 0`, and after. With
   a unit diagonal the product covers the strict triangle only, as for
   [`trsm_pullback!`](@ref).
2. `X̄` by `trmm!(side, uplo, t, diag, 1, A, X̄)` in place, with `t` `'C'`
   for `transA = 'N'` and `'N'` otherwise; for a complex type with
   `transA = 'T'`, whose `op(A)ᴴ` is the conjugate of `A`, `X̄` is
   conjugated, multiplied by `trmm!(side, uplo, 'N', diag, 1, A, X̄)` and
   conjugated again. Then each element is `scale(conj(α), y)` with `y`
   converted to the compute type `T`, rounded once into `X̄`, which
   `α == 1` skips.

Each step has the bits of its kernel, and conjugation is exact. With
`α == 0`, `trmm!` reads neither `A` nor `B`: `X̄` is set to zero without
being read, `A`, `B` and `X̄` are not read, and each element of the
triangle of `Ā`, strict for a unit diagonal, is `scale(β, a)` in `T`, or
zero without being read for `β == 0`. With `β == 0`, `Ā` is not read. For
arrays of more than one element type or a widened reference algorithm, the
kernels of the steps run `Widened{real(T)}(Reference())`, as for
[`trsm_pullback!`](@ref).

The workspace `ws`, of at least [`trmm_pullback_workspace_size`](@ref)`(T,
side, m, n, alg)` bytes, holds the workspace of `gemmt!`, and for a widened
tiled algorithm also that of the widened `trmm!`; it is required,
must be exclusive to the call and must not alias the arrays. `alg` is the
algorithm of `gemmt!`: `Reference()`, `Widened{F}(Reference())`, `Unpacked`,
`Packed`, `BySize`, `Widened{F}` of the last three, [`Fast`](@ref) or
`Widened{F}(Fast())`, defaulting to that of `gemm!`; `trmm!`
runs `alg` itself for a reference algorithm, `Widened{real(T)}` of the
default algorithm of `trmm!` for the compute type with the workspace for a
widened tiled algorithm, and the default algorithm for the compute type
otherwise, as [`sygst!`](@ref) does. `X̄` and `Ā` must not
alias each other or the other arrays.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for an algorithm that the kernels do not accept and for a
workspace of fewer bytes than the query, all before any write, and the
errors of `trmm!` and `gemmt!`.
"""
function trmm_pullback!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
                        diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                        X̄::AbstractMatrix, β::Number, Ā::AbstractMatrix, ws::Workspace,
                        alg::Algorithm=default_algorithm(trmm_pullback!, A, B, X̄, Ā))
    alg = reference_precision(alg)
    kernel = :trmm_pullback!
    left = side_flag(side)
    lower = uplo_flag(uplo) isa Lower
    unit = diag_flag(diag)
    ta = pullback_flag(transA)
    check_arrays(kernel, A, B, X̄, Ā)
    m, n = size(B)
    k = left ? m : n
    (size(X̄) == (m, n) && size(A) == (k, k) && size(Ā) == (k, k)) ||
        throw_triangular_pullback_dims(kernel, size(A), size(B), size(X̄), size(Ā), left)
    check_product_pullback_algorithm(kernel, alg, A, B, X̄, Ā)
    T = compute_type(alg, A, B, X̄, Ā)
    check_result_type(kernel, T, X̄, :X̄)
    check_result_type(kernel, T, Ā, :Ā)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, trmm_pullback_workspace_size(T, side, m, n, alg))
    k == 0 && return X̄
    tconj = T <: Complex && ta == 'T'
    u = lower ? 'L' : 'U'
    if exact_zero(αT)
        fill_zero!(X̄, m, n)
        scale_triangle_in!(T, βT, Ā, lower, unit, k)
        return X̄
    end
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve A B X̄ Ā ws let A = canonical_matrix(A), B = canonical_matrix(B),
                                 X̄ = canonical_matrix(X̄), Ā = canonical_matrix(Ā)
        sa = step_algorithm(alg, T, A, B, X̄, Ā)
        # 1. The triangle of Ā, from X̄ before step 2 overwrites it.
        if left
            ta == 'N' ?
            pullback_triangle!(u, lower, unit, 'N', 'C', conj(αT), X̄, B, βT, Ā, k, ws, sa,
                               false) :
            pullback_triangle!(u, lower, unit, 'N', 'C', αT, B, X̄, βT, Ā, k, ws, sa, tconj)
        else
            ta == 'N' ?
            pullback_triangle!(u, lower, unit, 'C', 'N', conj(αT), B, X̄, βT, Ā, k, ws, sa,
                               false) :
            pullback_triangle!(u, lower, unit, 'C', 'N', αT, X̄, B, βT, Ā, k, ws, sa, tconj)
        end
        # 2. The cotangent of B: op(A)ᴴ X̄, then times conj(α) in the compute type.
        p = pullback_product_algorithm(sa, T)
        pw = p isa WidenedTriangular ? (ws,) : ()
        s, d = left ? 'L' : 'R', unit ? 'U' : 'N'
        if tconj
            conj_matrix!(X̄, m, n)
            trmm!(s, u, 'N', d, one(real(T)), A, X̄, pw..., p)
            conj_matrix!(X̄, m, n)
        else
            trmm!(s, u, ta == 'N' ? 'C' : 'N', d, one(real(T)), A, X̄, pw..., p)
        end
        exact_one(αT) || scale_into!(T, conj(αT), X̄, m, n)
    end
    return X̄
end

"""
    trmm_pullback_workspace_size(T, side, m, n[, alg]) -> Int

The bytes of workspace of `trmm_pullback!` for `B` of size `m × n`, the
side `'L'` or `'R'` and the compute type `T`: that of `gemmt!` for the order
of `A` with the other dimension of `B` as the inner one
(`gemmt_workspace_size`), and for a widened tiled algorithm the larger of
that and the workspace of the widened `trmm!` ([`trmm_workspace_size`](@ref)).
The rules of
[`trsm_pullback_workspace_size`](@ref) apply.
"""
function trmm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    (m >= 0 && n >= 0) || throw_workspace_dims(:trmm_pullback_workspace_size, m, n)
    check_product_pullback_algorithm(:trmm_pullback!, alg, NoElements{T}())
    S = widened(alg, T)
    bytes = gemmt_workspace_size(S, left ? m : n, left ? n : m, alg)
    p = pullback_product_algorithm(alg, S)
    p isa WidenedTriangular && (bytes = max(bytes, trmm_workspace_size(S, side, m, n, p)))
    return bytes
end

# The algorithm of the product of step 2 of `trmm_pullback!`: that of
# `sygst!` (`triangular_product_algorithm`), and for a widened tiled
# algorithm the widened vectorized `trmm!` of the compute type, which copies
# `A` and `X̄` into the workspace after the step that used it for `gemmt!`.
pullback_product_algorithm(alg::Algorithm, ::Type{T}) where {T} =
    triangular_product_algorithm(alg, T)
pullback_product_algorithm(::WidenedTiled, ::Type{T}) where {T} =
    Widened{real(T)}(default_triangular(T))

# `names` are the names of the triangular matrix, of the other operand and
# of the cotangent of the triangular matrix in the signature of `kernel`.
@noinline function throw_triangular_pullback_dims(kernel::Symbol, sa, sb, sxb, sab,
                                                  left::Bool, names=("A", "B", "Ā"))
    a, b, ab = names
    throw(DimensionMismatch("$kernel: $a has size $(sa[1]) × $(sa[2]), $b has size " *
                            "$(sb[1]) × $(sb[2]), X̄ has size $(sxb[1]) × $(sxb[2]), $ab has " *
                            "size $(sab[1]) × $(sab[2]); X̄ must have the size of $b, and $a " *
                            "and $ab must be square of the order of the " *
                            (left ? "rows" : "columns") * " of $b"))
end

default_algorithm(::typeof(trmm_pullback!), ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trmm_pullback!), ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}, ::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::typeof(trmm_pullback!)) = (:matrix, :matrix, :matrix, :matrix)

