# The pullbacks of reverse-mode differentiation (implementation plan, section
# 4.3): compositions of existing kernels with a stated order. The cotangent
# `X̄` of an array `X` is defined for a real function `L` by
# `dL = real(Σ conj(X̄[i, j]) dX[i, j])`, the convention of ChainRules.

"""
    InnerBLAS.gemm_pullback_a!(transA, transB, α, B, C̄, β, Ā, ws[, alg]) -> Ā
    InnerBLAS.gemm_pullback_b!(transA, transB, α, A, C̄, β, B̄, ws[, alg]) -> B̄

The pullbacks of [`gemm!`](@ref)`(transA, transB, α, A, B, β, C)` for
reverse-mode differentiation: given the cotangent `C̄` of the result,
`gemm_pullback_a!` overwrites `Ā` with `β*Ā` plus the cotangent of `A`, and
`gemm_pullback_b!` overwrites `B̄` with `β*B̄` plus the cotangent of `B`.

The cotangent `X̄` of an array `X` is defined for a real function `L` by
`dL = real(sum(conj(X̄[i, j])*dX[i, j]))`, the convention of ChainRules. The
cotangent of `op(A)` is then `conj(α)*C̄*op(B)ᴴ` and that of `op(B)` is
`conj(α)*op(A)ᴴ*C̄`; the cotangent of `A` is that of `op(A)`, its transpose
or its adjoint for `transA` equal to `'N'`, `'T'` or `'C'`, and likewise for
`B`. `op(A)` is `m × k`, `op(B)` is `k × n` and `C̄` is `m × n`, so `Ā` has
the size of `A` and `B̄` that of `B`; `A` and `B` are the operands of the
forward call. `β = 1` accumulates, as a reverse pass adds the contributions
of several uses of an array; with `β == 0` the output is not read, and with
`α == 0` the operands are not read. A real element type takes `'C'` as `'T'`.

Each is one call of `gemm!` with the algorithm `alg`, so each element has
the bits and the error bound of that call. For `gemm_pullback_a!`, with
`ᾱ = conj(α)`:

| `transA` | `transB` | call |
|:-------- |:-------- |:---- |
| `'N'` | `'N'` | `gemm!('N', 'C', ᾱ, C̄, B, β, Ā)` |
| `'N'` | `'T'` | `gemm!('C', 'T', ᾱ, B, C̄, β, transpose(Ā))` |
| `'N'` | `'C'` | `gemm!('N', 'N', ᾱ, C̄, B, β, Ā)` |
| `'T'` | `'N'` | `gemm!('N', 'C', ᾱ, C̄, B, β, transpose(Ā))` |
| `'T'` | `'T'` | `gemm!('C', 'T', ᾱ, B, C̄, β, Ā)` |
| `'T'` | `'C'` | `gemm!('T', 'T', ᾱ, B, C̄, β, Ā)` |
| `'C'` | any | `gemm!(transB, 'C', α, B, C̄, β, Ā)` |

and for `gemm_pullback_b!`:

| `transB` | `transA` | call |
|:-------- |:-------- |:---- |
| `'N'` | `'N'` | `gemm!('C', 'N', ᾱ, A, C̄, β, B̄)` |
| `'N'` | `'T'` | `gemm!('T', 'C', ᾱ, C̄, A, β, transpose(B̄))` |
| `'N'` | `'C'` | `gemm!('N', 'N', ᾱ, A, C̄, β, B̄)` |
| `'T'` | `'N'` | `gemm!('C', 'N', ᾱ, A, C̄, β, transpose(B̄))` |
| `'T'` | `'T'` | `gemm!('T', 'C', ᾱ, C̄, A, β, B̄)` |
| `'T'` | `'C'` | `gemm!('T', 'T', ᾱ, C̄, A, β, B̄)` |
| `'C'` | any | `gemm!('C', transA, α, C̄, A, β, B̄)` |

A real element type takes the rows without `transpose`, since a conjugate is
then the identity: `'N'` with `'T'` for `Ā` is `gemm!('N', 'N', α, C̄, B, β,
Ā)`, and so on. The rows with `transpose`, for a complex type, are the
cotangents that need a conjugate without a transpose, which the flags of
`gemm!` cannot state: the transpose of the output is copied into a matrix of
the compute type in the workspace, unless `β == 0`, `gemm!` updates the
copy, and the copy is transposed back into the output; the copies are exact.

The workspace `ws`, of at least [`gemm_pullback_workspace_size`](@ref)`(T,
m, n, k, alg)` bytes, holds that copy and the workspace of `gemm!`; it is
required, must be exclusive to the call and must not alias the arrays. `alg`
is an algorithm of `gemm!`: `Reference()`, `Widened{F}(Reference())`,
`Unpacked`, `Packed` or `BySize`, and defaults to
[`default_algorithm(gemm_pullback_a!, B, C̄, Ā)`](@ref default_algorithm),
that of `gemm!`. The output must not alias the other arguments.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for an algorithm that `gemm!` does not accept and for a
workspace of fewer bytes than the query, and the errors of `gemm!`.
"""
function gemm_pullback_a!(transA::AbstractChar, transB::AbstractChar, α::Number,
                          B::AbstractMatrix, C̄::AbstractMatrix, β::Number, Ā::AbstractMatrix,
                          ws::Workspace,
                          alg::Algorithm=default_algorithm(gemm_pullback_a!, B, C̄, Ā))
    kernel = :gemm_pullback_a!
    check_arrays(kernel, B, C̄, Ā)
    ta, tb = pullback_flag(transA), pullback_flag(transB)
    m, n = size(C̄)
    k, nb = op_size(op_flag(tb, eltype(B)), B)
    sa = ta == 'N' ? (m, k) : (k, m)
    (nb == n && size(Ā) == sa) ||
        throw_gemm_pullback_dims(kernel, :B, (k, nb), size(C̄), :Ā, size(Ā), sa)
    return gemm_pullback!(kernel, true, ta, tb, α, B, C̄, β, Ā, m, n, k, ws, alg)
end

function gemm_pullback_b!(transA::AbstractChar, transB::AbstractChar, α::Number,
                          A::AbstractMatrix, C̄::AbstractMatrix, β::Number, B̄::AbstractMatrix,
                          ws::Workspace,
                          alg::Algorithm=default_algorithm(gemm_pullback_b!, A, C̄, B̄))
    kernel = :gemm_pullback_b!
    check_arrays(kernel, A, C̄, B̄)
    ta, tb = pullback_flag(transA), pullback_flag(transB)
    m, n = size(C̄)
    ma, k = op_size(op_flag(ta, eltype(A)), A)
    sb = tb == 'N' ? (k, n) : (n, k)
    (ma == m && size(B̄) == sb) ||
        throw_gemm_pullback_dims(kernel, :A, (ma, k), size(C̄), :B̄, size(B̄), sb)
    return gemm_pullback!(kernel, false, ta, tb, α, A, C̄, β, B̄, m, n, k, ws, alg)
end

@doc (@doc gemm_pullback_a!) gemm_pullback_b!

const GemmPullbackKernel = Union{typeof(gemm_pullback_a!),typeof(gemm_pullback_b!)}

# The flag as an uppercase letter, checked.
function pullback_flag(c::AbstractChar)
    op_flag(c, Float64)
    return uppercase(c)
end

# The pullback of one operand: `M` is the other operand of the forward call
# and `out` the cotangent to update.
function gemm_pullback!(kernel::Symbol, cot_a::Bool, ta::Char, tb::Char, α::Number,
                        M::AbstractMatrix, C̄::AbstractMatrix, β::Number,
                        out::AbstractMatrix, m::Int, n::Int, k::Int, ws::Workspace,
                        alg::Algorithm)
    check_pullback_algorithm(kernel, alg, M, C̄, out)
    T = compute_type(alg, M, C̄, out)
    check_result_type(kernel, T, out, cot_a ? :Ā : :B̄)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, gemm_pullback_workspace_size(T, m, n, k, alg))
    conj_α, cbar_first, f1, f2, transposed = gemm_pullback_call(cot_a, ta, tb, T <: Complex)
    s = conj_α ? conj(αT) : αT
    X1, X2 = cbar_first ? (C̄, M) : (M, C̄)
    if transposed
        GC.@preserve ws begin
            r, c = size(out)
            offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
            W = workspace_matrix(T, ws, offset, c, r)
            rest = view(ws, (offset + r * c * sizeof(T) + 1):lastindex(ws))
            exact_zero(βT) || transpose_copy!(W, out, r, c)
            gemm!(f1, f2, s, X1, X2, βT, W, rest, alg)
            transpose_copy!(out, W, c, r)
        end
    else
        gemm!(f1, f2, s, X1, X2, βT, out, ws, alg)
    end
    return out
end

# The call of gemm! of a pullback, as the tables of the docstring state it:
# whether the scalar is conjugated, whether C̄ is the first factor, the
# flags of the two factors and whether the call updates the transpose of the
# output. A conjugate without a transpose (`'J'`) is the identity for a
# real type; for a complex type its product is transposed.
function gemm_pullback_call(cot_a::Bool, ta::Char, tb::Char, complex::Bool)
    # The output's own flag and the flag of the other operand.
    own, other = cot_a ? (ta, tb) : (tb, ta)
    own == 'C' && return cot_a ? (false, false, other, 'C', false) :
                         (false, true, 'C', other, false)
    if own == 'N'
        # The other operand's factor: op(B)ᴴ on the right for Ā, op(A)ᴴ on
        # the left for B̄.
        f = other == 'N' ? 'C' : other == 'C' ? 'N' : 'J'
        f == 'J' && complex && return cot_a ? (true, false, 'C', 'T', true) :
                                      (true, true, 'T', 'C', true)
        f = f == 'J' ? 'N' : f
        return cot_a ? (true, true, 'N', f, false) : (true, false, f, 'N', false)
    end
    # own == 'T': the conjugate of op(B) on the left of C̄ᵀ for Ā, of op(A)
    # on the right of C̄ᵀ for B̄.
    f = other == 'T' ? 'C' : other == 'C' ? 'T' : 'J'
    f == 'J' && complex && return cot_a ? (true, true, 'N', 'C', true) :
                                  (true, false, 'C', 'N', true)
    f = f == 'J' ? 'N' : f
    return cot_a ? (true, false, f, 'T', false) : (true, true, 'T', f, false)
end

# dest[j, i] = src[i, j] for the r × c matrix src.
function transpose_copy!(dest::AbstractMatrix, src::AbstractMatrix, r::Int, c::Int)
    @inbounds for i in 1:r, j in 1:c
        dest[j, i] = src[i, j]
    end
    return nothing
end

"""
    gemm_pullback_workspace_size(T, m, n, k[, alg]) -> Int

The bytes of workspace of `gemm_pullback_a!` and `gemm_pullback_b!` for
`op(A)` of size `m × k`, `op(B)` of size `k × n` and the compute type `T`:
for a complex `T`, a matrix of `max(m k, k n)` elements of `T` at a 64-byte
boundary for the transposed output, and after it the largest workspace of
`gemm!` (`gemm_workspace_size`) for the four shapes of the calls, an output
of `m × k` or `k × m` with inner dimension `n` and one of `k × n` or `n × k`
with inner dimension `m`. `alg` defaults to the default algorithm for
arrays of element type `T`. Negative dimensions, a byte count above
`typemax(Int)` and an algorithm that the kernels reject raise an
`ArgumentError`.
"""
function gemm_pullback_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0 && k >= 0) || throw_gemm_pullback_workspace_dims(m, n, k)
    check_pullback_algorithm(:gemm_pullback_a!, alg, NoElements{T}())
    inner = max(gemm_workspace_size(T, m, k, n, alg), gemm_workspace_size(T, k, m, n, alg),
                gemm_workspace_size(T, k, n, m, alg), gemm_workspace_size(T, n, k, m, alg))
    total = Int128(inner)
    T <: Complex && (total += Int128(max(m, n)) * k * sizeof(T) + 63)
    total <= typemax(Int) || throw_gemm_pullback_workspace_dims(m, n, k)
    return Int(total)
end

@noinline throw_gemm_pullback_workspace_dims(m, n, k) =
    throw(ArgumentError("gemm_pullback_workspace_size: m, n and k must be nonnegative and " *
                        "the size must fit Int; got m = $m, n = $n, k = $k"))
@noinline throw_gemm_pullback_dims(kernel::Symbol, name::Symbol, so, sc, oname::Symbol, sg,
                                   se) =
    throw(DimensionMismatch("$kernel: op($(String(name))) has size $(so[1]) × $(so[2]), " *
                            "C̄ has size $(sc[1]) × $(sc[2]), $oname has size " *
                            "$(sg[1]) × $(sg[2]); expected $oname of size $(se[1]) × $(se[2])"))

# The algorithms of the pullbacks: those of the products they compose.
check_pullback_algorithm(kernel::Symbol, ::ReferenceAlgorithm, arrays::AbstractArray...) =
    nothing
check_pullback_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                         arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_pullback_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

default_algorithm(::GemmPullbackKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::GemmPullbackKernel, ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::GemmPullbackKernel) = (:matrix, :matrix, :matrix)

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
3. `X̄ = conj(α) Y` by `scal!` on each column, which `α == 1` skips; for
   `Z`, `scal!` by `α` and then the conjugate.

Each step has the bits of its kernel, and conjugation is exact. With
`α == 0`, `trsm!` reads neither `A` nor `B`: `X̄` is set to zero without
being read, `A` and `X` are not read, and the triangle of `Ā` is `β`
times itself. With `β == 0`, `Ā` is not read.

The workspace `ws`, of at least [`trsm_pullback_workspace_size`](@ref)`(T,
side, m, n, alg)` bytes, holds the workspaces of `trsm!` and `gemmt!`; it
is required, must be exclusive to the call and must not alias the arrays.
`alg` is an algorithm of `trsm!` and `gemmt!` with the same parameters, as
for [`pocong!`](@ref): `Reference()`, `Widened{F}(Reference())`,
`Unpacked`, `Packed` or `BySize`, and defaults to
[`default_algorithm(trsm_pullback!, A, X, X̄, Ā)`](@ref default_algorithm),
that of `gemm!`. Every algorithm of `trsm!` gives the bits of its
reference, so only the association of `gemmt!` depends on `alg`. `X̄` and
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
    check_pullback_algorithm(kernel, alg, A, X, X̄, Ā)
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
        # gemmt! with α == 0 reads neither factor.
        pullback_triangle!(u, lower, unit, 'N', 'C', zero(real(T)), X̄, X̄, βT, Ā, k, ws, alg,
                           false)
        return X̄
    end
    # 1. Y, or Z = conj(Y), on X̄.
    tconj && conj_matrix!(X̄, m, n)
    trsm!(left ? 'L' : 'R', u, ta == 'N' ? 'C' : 'N', unit ? 'U' : 'N', one(real(T)), A, X̄, ws,
          alg)
    # 2. The triangle of Ā.
    q = tconj ? 'T' : 'C'
    if left
        ta == 'N' ?
        pullback_triangle!(u, lower, unit, 'N', 'C', -one(real(T)), X̄, X, βT, Ā, k, ws, alg,
                           false) :
        pullback_triangle!(u, lower, unit, 'N', q, -one(real(T)), X, X̄, βT, Ā, k, ws, alg,
                           tconj)
    else
        ta == 'N' ?
        pullback_triangle!(u, lower, unit, 'C', 'N', -one(real(T)), X, X̄, βT, Ā, k, ws, alg,
                           false) :
        pullback_triangle!(u, lower, unit, q, 'N', -one(real(T)), X̄, X, βT, Ā, k, ws, alg,
                           tconj)
    end
    # 3. The cotangent of B.
    if tconj
        exact_one(αT) || scale_columns_by!(αT, X̄, n)
        conj_matrix!(X̄, m, n)
    else
        exact_one(αT) || scale_columns_by!(conj(αT), X̄, n)
    end
    return X̄
end

# The triangle `u` of Ā, or its strict triangle for a unit diagonal, plus
# s op(P) op(Q) by gemmt!, within the conjugate of Ā for `conj_out`. The
# blocks are views of the same type in both cases.
function pullback_triangle!(u::Char, lower::Bool, unit::Bool, fp::Char, fq::Char, s::Real,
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
function scale_columns_by!(a::Number, X::AbstractMatrix, n::Int)
    for j in 1:n
        scal!(a, view(X, :, j))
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
    check_pullback_algorithm(:trsm_pullback!, alg, NoElements{T}())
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
