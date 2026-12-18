"""
    InnerBLAS.trsm_pullback!(side, uplo, transA, diag, α, A, X, X̄, β, Ā, ws[, alg]) -> X̄

The pullback of [`trsm!`](@ref)`(side, uplo, transA, diag, α, A, B)` for
reverse-mode differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `X` is the solution that `trsm!` stored in `B`
and `X̄` its cotangent, which is overwritten with the cotangent of `B`, and
the triangle `uplo` of `Ā` is overwritten with `β` times itself plus the
cotangent of `A` there; the other triangle of `Ā` is not written, nor is its
diagonal for a unit diagonal, which `trsm!` does not read. `X` and `X̄` are
`m × n`, and `A` and `Ā` are `m × m` for `side = 'L'` and `n × n` for `'R'`.

With `Y = op(A)⁻ᴴ X̄` (`'L'`) or `Y = X̄ op(A)⁻ᴴ` (`'R'`), the cotangent of `B`
is `conj(α) Y` and that of `op(A)` is `-Y Xᴴ` (`'L'`) or `-Xᴴ Y` (`'R'`), of
which `A` takes its triangle, transposed for `transA = 'T'` and adjoint for
`'C'`. The composition, with the algorithm `alg` for every call:

1. `Y` by `trsm!(side, uplo, t, diag, 1, A, X̄)` on `X̄` in place, with `t`
   `'C'` for `transA = 'N'` and `'N'` otherwise; for a complex type with
   `transA = 'T'`, whose `op(A)⁻ᴴ` is the inverse of the conjugate of `A`,
   `X̄` is conjugated first, so that the solve gives `Z = conj(Y)`.
2. The triangle of `Ā` by `gemmt!(uplo, ·, ·, -1, P, Q, β, Ā)`, with
   `P Q` equal to `Y Xᴴ` for `'N'` and `X Yᴴ` otherwise on the left, and
   `Xᴴ Y` for `'N'` and `Yᴴ X` otherwise on the right; for a complex type
   with `transA = 'T'` the triangle of `Ā` is conjugated, unless `β == 0`,
   updated by `gemmt!` with `conj(β)` and `P Q` equal to `X Zᵀ` (`'L'`) or
   `Zᵀ X` (`'R'`), and conjugated again. With a unit diagonal the product
   covers the strict triangle only, as `gemmt!` on the blocks of rows
   `2:m` and columns `1:m-1` (lower) or rows `1:m-1` and columns `2:m`
   (upper) of `Ā`.
3. `X̄ = conj(α) Y`: `Z` is conjugated in place, and each element is
   `scale(conj(α), y)` with `y` converted to the compute type `T`, rounded
   once into `X̄`, which `α == 1` skips.

Each step has the bits of its kernel, and conjugation is exact. With
`α == 0`, `trsm!` reads neither `A` nor `B`: `X̄` is set to zero without
being read, `A` and `X` are not read, and each element of the triangle of
`Ā`, strict for a unit diagonal, is `scale(β, a)` in `T`, or zero without
being read for `β == 0`. With `β == 0`, `Ā` is not read. For arrays of more
than one element type or a widened reference algorithm, the kernels of the
steps run `Widened{real(T)}(Reference())`, so that each computes in `T`
although it reads only some of the arrays.

The workspace `ws`, of at least [`trsm_pullback_workspace_size`](@ref)`(T,
side, m, n, alg)` bytes, holds the workspaces of `trsm!` and `gemmt!`; it
is required, must be exclusive to the call and must not alias the arrays.
`alg` is an algorithm of `trsm!` and `gemmt!` with the same parameters, as
for [`pocong!`](@ref): `Reference()`, `Widened{F}(Reference())`,
`Unpacked`, `Packed`, `BySize`, and [`Fast`](@ref).
For arrays of one supported storage type, `Widened{F}` also accepts
`Unpacked`, `Packed` and `BySize`. These algorithms use compute precision
for intermediate arrays. `Widened{F}(Fast())` selects widened tiles when
supported and the widened reference otherwise. The algorithm defaults to
[`default_algorithm(trsm_pullback!, A, X, X̄, Ā)`](@ref default_algorithm),
that of `gemm!`. The pullback uses a reproducible substitution order for
the solve. The association of `gemmt!` depends on the selected algorithm. `X̄` and
`Ā` must not alias each other or the other arrays.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for a compute type whose components are not floating-point
numbers, for an algorithm that the kernels do not accept and for a
workspace of fewer bytes than the query, all before any write, and the
errors of `trsm!` and `gemmt!`.
"""
function trsm_pullback!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
                        diag::AbstractChar, α::Number, A::AbstractMatrix, X::AbstractMatrix,
                        X̄::AbstractMatrix, β::Number, Ā::AbstractMatrix, ws::Workspace,
                        alg::Algorithm=default_algorithm(trsm_pullback!, A, X, X̄, Ā))
    alg = reference_precision(alg)
    kernel = :trsm_pullback!
    left = side_flag(side)
    lower = uplo_flag(uplo) isa Lower
    unit = diag_flag(diag)
    ta = pullback_flag(transA)
    check_arrays(kernel, A, X, X̄, Ā)
    m, n = size(X)
    k = left ? m : n
    (size(X̄) == (m, n) && size(A) == (k, k) && size(Ā) == (k, k)) ||
        throw_trsm_pullback_dims(size(A), size(X), size(X̄), size(Ā), left)
    check_product_pullback_algorithm(kernel, alg, A, X, X̄, Ā)
    T = compute_type(alg, A, X, X̄, Ā)
    solve_supported(T) || throw_solve_type(kernel, T)
    check_result_type(kernel, T, X̄, :X̄)
    check_result_type(kernel, T, Ā, :Ā)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, trsm_pullback_workspace_size(T, side, m, n, alg))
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
    GC.@preserve A X X̄ Ā ws let A = canonical_matrix(A), X = canonical_matrix(X),
                                 X̄ = canonical_matrix(X̄), Ā = canonical_matrix(Ā)
        sa = step_algorithm(alg, T, A, X, X̄, Ā)
        # 1. Y, or Z = conj(Y), on X̄.
        cotangent_solve!(T, left, lower, unit, ta, A, X̄, ws, sa, m, n)
        # 2. The triangle of Ā.
        q = tconj ? 'T' : 'C'
        if left
            ta == 'N' ?
            pullback_triangle!(u, lower, unit, 'N', 'C', -one(real(T)), X̄, X, βT, Ā, k, ws,
                               sa, false) :
            pullback_triangle!(u, lower, unit, 'N', q, -one(real(T)), X, X̄, βT, Ā, k, ws,
                               sa, tconj)
        else
            ta == 'N' ?
            pullback_triangle!(u, lower, unit, 'C', 'N', -one(real(T)), X, X̄, βT, Ā, k, ws,
                               sa, false) :
            pullback_triangle!(u, lower, unit, q, 'N', -one(real(T)), X̄, X, βT, Ā, k, ws,
                               sa, tconj)
        end
        # 3. The cotangent of B, conj(α) Y in the compute type.
        cotangent_scale!(T, ta, αT, X̄, m, n)
    end
    return X̄
end

# The cotangent of B alone, for a constant A: steps 1 and 3 of
# `trsm_pullback!` with its arguments other than X, β and Ā, which give X̄
# the bits of the pullback without the products of step 2. The Enzyme rules
# call it for the arrays of a primal call.
function trsm_cotangent_b!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
                           diag::AbstractChar, α::Number, A::AbstractMatrix,
                           X̄::AbstractMatrix, ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    kernel = :trsm_pullback!
    left = side_flag(side)
    lower = uplo_flag(uplo) isa Lower
    unit = diag_flag(diag)
    ta = pullback_flag(transA)
    check_arrays(kernel, A, X̄)
    m, n = size(X̄)
    k = left ? m : n
    size(A) == (k, k) || throw_trsm_pullback_dims(size(A), size(X̄), size(X̄), size(A), left)
    check_product_pullback_algorithm(kernel, alg, A, X̄)
    T = compute_type(alg, A, X̄)
    solve_supported(T) || throw_solve_type(kernel, T)
    check_result_type(kernel, T, X̄, :X̄)
    αT = convert_scalar(kernel, :α, T, α)
    check_workspace(kernel, ws, trsm_pullback_workspace_size(T, side, m, n, alg))
    k == 0 && return X̄
    if exact_zero(αT)
        fill_zero!(X̄, m, n)
        return X̄
    end
    cotangent_solve!(T, left, lower, unit, ta, A, X̄, ws, step_algorithm(alg, T, A, X̄), m, n)
    cotangent_scale!(T, ta, αT, X̄, m, n)
    return X̄
end

# Step 1: Y = op(A)⁻ᴴ X̄ (left) or X̄ op(A)⁻ᴴ (right) on X̄, or Z = conj(Y)
# for a complex type with transA = 'T'.
function cotangent_solve!(::Type{T}, left::Bool, lower::Bool, unit::Bool, ta::Char,
                          A::AbstractMatrix, X̄::AbstractMatrix, ws::Workspace,
                          sa::Algorithm, m::Int, n::Int) where {T}
    T <: Complex && ta == 'T' && conj_matrix!(X̄, m, n)
    trsm!(left ? 'L' : 'R', lower ? 'L' : 'U', ta == 'N' ? 'C' : 'N', unit ? 'U' : 'N',
          one(real(T)), A, X̄, ws, sa)
    return nothing
end
# Step 3: X̄ = conj(α) Y from Y or Z on X̄.
function cotangent_scale!(::Type{T}, ta::Char, αT::Number, X̄::AbstractMatrix, m::Int,
                          n::Int) where {T}
    T <: Complex && ta == 'T' && conj_matrix!(X̄, m, n)
    exact_one(αT) || scale_into!(T, conj(αT), X̄, m, n)
    return nothing
end

# The triangle `u` of Ā, or its strict triangle for a unit diagonal, plus
# s op(P) op(Q) by gemmt!, within the conjugate of Ā for `conj_out`. The
# blocks are views of the same type in both cases.
function pullback_triangle!(u::Char, lower::Bool, unit::Bool, fp::Char, fq::Char, s::Number,
                            P::AbstractMatrix, Q::AbstractMatrix, β::Number,
                            Ā::AbstractMatrix, k::Int, ws::Workspace, alg::Algorithm,
                            conj_out::Bool)
    r, c = !unit ? (1:k, 1:k) : lower ? (2:k, 1:(k - 1)) : (1:(k - 1), 2:k)
    Pv = fp == 'N' ? view(P, r, 1:size(P, 2)) : view(P, 1:size(P, 1), r)
    Qv = fq == 'N' ? view(Q, 1:size(Q, 1), c) : view(Q, c, 1:size(Q, 2))
    Āv = view(Ā, r, c)
    b = length(r)
    conj_out && !exact_zero(β) && conj_triangle!(Āv, lower, b)
    gemmt!(u, fp, fq, s, Pv, Qv, conj_out ? conj(β) : β, Āv, ws, alg)
    conj_out && conj_triangle!(Āv, lower, b)
    return nothing
end

@inline function conj_matrix!(X::AbstractMatrix, m::Int, n::Int)
    eltype(X) <: Real && return nothing
    @inbounds for j in 1:n, i in 1:m
        X[i, j] = conj(X[i, j])
    end
    return nothing
end
@inline function conj_triangle!(C::AbstractMatrix, lower::Bool, n::Int)
    eltype(C) <: Real && return nothing
    @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
        C[i, j] = conj(C[i, j])
    end
    return nothing
end
@inline function fill_zero!(X::AbstractMatrix, m::Int, n::Int)
    @inbounds for j in 1:n, i in 1:m
        X[i, j] = zero(eltype(X))
    end
    return nothing
end
# X = a X with each product in the compute type T, rounded once into X.
function scale_into!(::Type{T}, a::Number, X::AbstractMatrix, m::Int, n::Int) where {T}
    @inbounds for j in 1:n, i in 1:m
        X[i, j] = scale(a, convert(T, X[i, j]))
    end
    return nothing
end
# The triangle of Ā, the strict triangle for a unit diagonal, times β in the
# compute type T, rounded once into Ā, or zeros without reading Ā for
# β == 0.
function scale_triangle_in!(::Type{T}, β::Number, Ā::AbstractMatrix, lower::Bool, unit::Bool,
                            k::Int) where {T}
    @inbounds for j in 1:k, i in (lower ? (j:k) : (1:j))
        unit && i == j && continue
        Ā[i, j] = exact_zero(β) ? zero(T) : scale(β, convert(T, Ā[i, j]))
    end
    return nothing
end

"""
    trsm_pullback_workspace_size(T, side, m, n[, alg]) -> Int

The bytes of workspace of `trsm_pullback!` for `X` of size `m × n`, the
side `'L'` or `'R'` and the compute type `T`: the larger of the workspace
of `trsm!` (`trsm_workspace_size`) and that of `gemmt!` for the order of
`A` with the other dimension of `X` as the inner one
(`gemmt_workspace_size`). `alg` defaults to the default algorithm for
arrays of element type `T`. Negative dimensions, a byte count above
`typemax(Int)` and an algorithm that the kernel rejects raise an
`ArgumentError`.
"""
function trsm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer,
                                      n::Integer, alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    (m >= 0 && n >= 0) || throw_workspace_dims(:trsm_pullback_workspace_size, m, n)
    check_product_pullback_algorithm(:trsm_pullback!, alg, NoElements{T}())
    return max(trsm_workspace_size(T, side, m, n, alg),
               gemmt_workspace_size(T, left ? m : n, left ? n : m, alg))
end

@noinline throw_trsm_pullback_dims(sa, sx, sxb, sab, left::Bool) =
    throw(DimensionMismatch("trsm_pullback!: A has size $(sa[1]) × $(sa[2]), X has size " *
                            "$(sx[1]) × $(sx[2]), X̄ has size $(sxb[1]) × $(sxb[2]), Ā has " *
                            "size $(sab[1]) × $(sab[2]); X̄ must have the size of X, and A " *
                            "and Ā must be square of the order of the " *
                            (left ? "rows" : "columns") * " of X"))

default_algorithm(::typeof(trsm_pullback!), ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trsm_pullback!), ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}, ::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::typeof(trsm_pullback!)) = (:matrix, :matrix, :matrix, :matrix)

