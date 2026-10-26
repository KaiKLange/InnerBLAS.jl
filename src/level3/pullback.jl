# The pullbacks of reverse-mode differentiation (guide, "Derivatives"):
# compositions of existing kernels with a stated order. The cotangent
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
`Vectorized`, `Unpacked`, `Packed`, `BySize`, `Widened{F}` of the last three on arrays of one storage type, whose intermediates are in the compute type, [`Fast`](@ref) or `Widened{F}(Fast())`, which selects that widened tiled algorithm, or the widened reference for other arrays, and defaults to
[`default_algorithm(gemm_pullback_a!, B, C̄, Ā)`](@ref default_algorithm),
that of `gemm!`. The output must not alias the other arguments.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for an algorithm that `gemm!` does not accept and for a
workspace of fewer bytes than the query, and the errors of `gemm!`.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the transposed copy that the
cotangent of some flags needs in an array that the call allocates, since the
byte workspace holds bits types only.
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
    alg = reference_precision(alg)
    check_gemm_pullback_algorithm(kernel, alg, M, C̄, out)
    T = compute_type(alg, M, C̄, out)
    check_result_type(kernel, T, out, cot_a ? :Ā : :B̄)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    conj_α, cbar_first, f1, f2, transposed = gemm_pullback_call(cot_a, ta, tb, T <: Complex)
    check_workspace(kernel, ws, gemm_pullback_workspace_size(T, m, n, k, alg))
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
    check_gemm_pullback_algorithm(:gemm_pullback_a!, alg, NoElements{T}())
    inner = max(gemm_workspace_size(T, m, k, n, alg), gemm_workspace_size(T, k, m, n, alg),
                gemm_workspace_size(T, k, n, m, alg), gemm_workspace_size(T, n, k, m, alg))
    total = Int128(inner)
    T <: Complex && (total += bytes_product(max(m, n), k, sizeof(T)) + 63)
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
# The pullbacks of the products (`gemm!`, `symm!`, `hemm!`, the rank-k
# products, `trsm!` and `trmm!`) also take the widened tiled algorithms, on
# arrays of one storage type; the intermediates of their compositions are in
# the compute type (`check_tiled`).
check_product_pullback_algorithm(kernel::Symbol, alg::WidenedTiled, arrays::AbstractArray...) =
    check_vectorized(kernel, compute_type(alg, arrays...), arrays...)
check_product_pullback_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    check_pullback_algorithm(kernel, alg, arrays...)
# The pullbacks of `gemm!`, one call of `gemm!` each, also take `Vectorized`.
check_gemm_pullback_algorithm(kernel::Symbol, ::Vectorized, arrays::AbstractArray...) =
    check_vectorized(kernel, arrays...)
check_gemm_pullback_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    check_product_pullback_algorithm(kernel, alg, arrays...)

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
`Unpacked`, `Packed`, `BySize`, `Widened{F}` of the last three on arrays of one storage type, whose intermediates are in the compute type, [`Fast`](@ref) or `Widened{F}(Fast())`, which selects that widened tiled algorithm, or the widened reference for other arrays, and defaults to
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
    sa = step_algorithm(alg, T, A, X, X̄, Ā)
    # 1. Y, or Z = conj(Y), on X̄.
    tconj && conj_matrix!(X̄, m, n)
    trsm!(left ? 'L' : 'R', u, ta == 'N' ? 'C' : 'N', unit ? 'U' : 'N', one(real(T)), A, X̄, ws,
          sa)
    # 2. The triangle of Ā.
    q = tconj ? 'T' : 'C'
    if left
        ta == 'N' ?
        pullback_triangle!(u, lower, unit, 'N', 'C', -one(real(T)), X̄, X, βT, Ā, k, ws, sa,
                           false) :
        pullback_triangle!(u, lower, unit, 'N', q, -one(real(T)), X, X̄, βT, Ā, k, ws, sa,
                           tconj)
    else
        ta == 'N' ?
        pullback_triangle!(u, lower, unit, 'C', 'N', -one(real(T)), X, X̄, βT, Ā, k, ws, sa,
                           false) :
        pullback_triangle!(u, lower, unit, q, 'N', -one(real(T)), X̄, X, βT, Ā, k, ws, sa,
                           tconj)
    end
    # 3. The cotangent of B, conj(α) Y in the compute type.
    tconj && conj_matrix!(X̄, m, n)
    exact_one(αT) || scale_into!(T, conj(αT), X̄, m, n)
    return X̄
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

# The algorithm of the steps of a pullback whose kernels read only some of
# its arrays: for arrays of more than one element type or a widened reference
# algorithm, the reference algorithm widened to the compute type `T` of the
# pullback, so that every step computes in `T` and rounds once into its
# output; the algorithm itself otherwise, which then has one element type.
@inline step_algorithm(alg::Algorithm, ::Type{T}, arrays::AbstractArray...) where {T} = alg
@inline function step_algorithm(alg::ReferenceAlgorithm, ::Type{T},
                                arrays::AbstractArray...) where {T}
    real(T) <: AbstractFloat || return alg
    (alg isa Widened || !same_eltype(T, arrays...)) && return Widened{real(T)}(Reference())
    return alg
end
@inline same_eltype(::Type{T}) where {T} = true
@inline same_eltype(::Type{T}, a::AbstractArray, rest::AbstractArray...) where {T} =
    eltype(a) === T && same_eltype(T, rest...)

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

"""
    InnerBLAS.symm_pullback_a!(side, uplo, α, B, C̄, β, Ā, ws[, alg]) -> Ā
    InnerBLAS.hemm_pullback_a!(side, uplo, α, B, C̄, β, Ā, ws[, alg]) -> Ā
    InnerBLAS.symm_pullback_b!(side, uplo, α, A, C̄, β, B̄, ws[, alg]) -> B̄
    InnerBLAS.hemm_pullback_b!(side, uplo, α, A, C̄, β, B̄, ws[, alg]) -> B̄

The pullbacks of [`symm!`](@ref) and [`hemm!`](@ref)`(side, uplo, α, A, B, β,
C)` for reverse-mode differentiation, with the convention of the
cotangents of [`gemm_pullback_a!`](@ref): given the cotangent `C̄` of the
result, the `_a` forms overwrite the triangle `uplo` of `Ā` with `β` times
itself plus the cotangent of the stored triangle of `A`, and the `_b` forms
overwrite `B̄` with `β*B̄` plus the cotangent of `B`. `B`, `C̄` and `B̄` are
`m × n`, and `A` and `Ā` are `m × m` for `side = 'L'` and `n × n` for
`'R'`. The other triangle of `Ā` is not written. A real element type takes
the symmetric forms for both kernels.

The cotangent of the dense matrix `M` of `A` is `G = conj(α)*C̄*Bᴴ` (`'L'`)
or `conj(α)*Bᴴ*C̄` (`'R'`), computed by `gemm!` into a matrix of the compute
type in the workspace. A stored element off the diagonal appears twice in
`M`, so its cotangent is `G[i, j] + G[j, i]`, or `G[i, j] + conj(G[j, i])`
for `hemm!`; a diagonal element is `G[i, i]`, of which `hemm!` takes the
real part, since it reads only the real part of the diagonal. Each element
of the triangle is then `scale(β, Ā[i, j])` plus that sum, two roundings,
or the sum alone without reading `Ā` for `β == 0`; for the diagonal of
`hemm!` the real part of `G[i, i]` is added to the real part.

The cotangent of `B` is `conj(α)*Mᴴ*C̄` (`'L'`) or `conj(α)*C̄*Mᴴ` (`'R'`):
`hemm!(side, uplo, conj(α), A, C̄, β, B̄)`, and for `symm!` with a real type
`symm!(side, uplo, α, A, C̄, β, B̄)`. For `symm!` with a complex type, `Mᴴ`
is the conjugate of `M`: the conjugate of `C̄` is copied into the
workspace, `B̄` is conjugated in place unless `β == 0`, updated by
`symm!(side, uplo, α, A, conj(C̄), conj(β), B̄)` and conjugated again, which
is exact. Each call has the bits of its kernel with the algorithm `alg`.

The workspace `ws`, of at least
[`symm_pullback_workspace_size`](@ref)`(T, side, m, n, alg)` bytes, holds
`G` or the copy of `C̄` and the workspace of the kernels; it is required,
must be exclusive to the call and must not alias the arrays. `alg` is an
algorithm of `gemm!` and `symm!`: `Reference()`,
`Widened{F}(Reference())`, `Unpacked`, `Packed`, `BySize`, `Widened{F}` of the last three on arrays of one storage type, whose intermediates are in the compute type, [`Fast`](@ref) or `Widened{F}(Fast())`, which selects that widened tiled algorithm, or the widened reference for other arrays, and defaults
to that of `gemm!`. With `α == 0` the operands are not read.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for an algorithm that the kernels do not accept and for a
workspace of fewer bytes than the query, and the errors of the kernels.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function symm_pullback_a!(side::AbstractChar, uplo::AbstractChar, α::Number,
                          B::AbstractMatrix, C̄::AbstractMatrix, β::Number, Ā::AbstractMatrix,
                          ws::Workspace,
                          alg::Algorithm=default_algorithm(symm_pullback_a!, B, C̄, Ā))
    return symm_pullback_a_checked!(:symm_pullback_a!, false, side, uplo, α, B, C̄, β, Ā, ws,
                                    alg)
end
function hemm_pullback_a!(side::AbstractChar, uplo::AbstractChar, α::Number,
                          B::AbstractMatrix, C̄::AbstractMatrix, β::Number, Ā::AbstractMatrix,
                          ws::Workspace,
                          alg::Algorithm=default_algorithm(hemm_pullback_a!, B, C̄, Ā))
    return symm_pullback_a_checked!(:hemm_pullback_a!, true, side, uplo, α, B, C̄, β, Ā, ws,
                                    alg)
end
function symm_pullback_b!(side::AbstractChar, uplo::AbstractChar, α::Number,
                          A::AbstractMatrix, C̄::AbstractMatrix, β::Number, B̄::AbstractMatrix,
                          ws::Workspace,
                          alg::Algorithm=default_algorithm(symm_pullback_b!, A, C̄, B̄))
    return symm_pullback_b_checked!(:symm_pullback_b!, false, side, uplo, α, A, C̄, β, B̄, ws,
                                    alg)
end
function hemm_pullback_b!(side::AbstractChar, uplo::AbstractChar, α::Number,
                          A::AbstractMatrix, C̄::AbstractMatrix, β::Number, B̄::AbstractMatrix,
                          ws::Workspace,
                          alg::Algorithm=default_algorithm(hemm_pullback_b!, A, C̄, B̄))
    return symm_pullback_b_checked!(:hemm_pullback_b!, true, side, uplo, α, A, C̄, β, B̄, ws,
                                    alg)
end

@doc (@doc symm_pullback_a!) hemm_pullback_a!
@doc (@doc symm_pullback_a!) symm_pullback_b!
@doc (@doc symm_pullback_a!) hemm_pullback_b!

const SymmPullbackKernel = Union{typeof(symm_pullback_a!),typeof(hemm_pullback_a!),
                                 typeof(symm_pullback_b!),typeof(hemm_pullback_b!)}

function symm_pullback_a_checked!(kernel::Symbol, herm::Bool, side::AbstractChar,
                                  uplo::AbstractChar, α::Number, B::AbstractMatrix,
                                  C̄::AbstractMatrix, β::Number, Ā::AbstractMatrix,
                                  ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    left = side_flag(side)
    lower = uplo_flag(uplo) isa Lower
    check_arrays(kernel, B, C̄, Ā)
    m, n = size(C̄)
    k = left ? m : n
    (size(B) == (m, n) && size(Ā) == (k, k)) ||
        throw_symm_pullback_dims(kernel, left, size(B), size(C̄), :Ā, size(Ā))
    check_product_pullback_algorithm(kernel, alg, B, C̄, Ā)
    T = compute_type(alg, B, C̄, Ā)
    check_result_type(kernel, T, Ā, :Ā)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, symm_pullback_workspace_size(T, side, m, n, alg))
    k == 0 && return Ā
    GC.@preserve ws begin
        G, rest = pullback_buffer(T, ws, k, k)
        if left
            gemm!('N', 'C', conj(αT), C̄, B, zero(T), G, rest, alg)
        else
            gemm!('C', 'N', conj(αT), B, C̄, zero(T), G, rest, alg)
        end
        symmetric_cotangent!(Ā, G, βT, lower, herm && T <: Complex, k)
    end
    return Ā
end

function symm_pullback_b_checked!(kernel::Symbol, herm::Bool, side::AbstractChar,
                                  uplo::AbstractChar, α::Number, A::AbstractMatrix,
                                  C̄::AbstractMatrix, β::Number, B̄::AbstractMatrix,
                                  ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    left = side_flag(side)
    u = uplo_flag(uplo) isa Lower ? 'L' : 'U'
    check_arrays(kernel, A, C̄, B̄)
    m, n = size(C̄)
    k = left ? m : n
    (size(A) == (k, k) && size(B̄) == (m, n)) ||
        throw_symm_pullback_dims(kernel, left, size(A), size(C̄), :B̄, size(B̄))
    check_product_pullback_algorithm(kernel, alg, A, C̄, B̄)
    T = compute_type(alg, A, C̄, B̄)
    check_result_type(kernel, T, B̄, :B̄)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, symm_pullback_workspace_size(T, side, m, n, alg))
    s = left ? 'L' : 'R'
    if herm || T <: Real
        (herm ? hemm! : symm!)(s, u, conj(αT), A, C̄, βT, B̄, ws, alg)
        return B̄
    end
    (m == 0 || n == 0) && return B̄
    GC.@preserve ws begin
        Cc, rest = pullback_buffer(T, ws, m, n)
        # With α == 0, symm! reads neither A nor the copy.
        exact_zero(αT) || @inbounds for j in 1:n, i in 1:m
            Cc[i, j] = conj(convert(T, C̄[i, j]))
        end
        exact_zero(βT) || conj_matrix!(B̄, m, n)
        symm!(s, u, αT, A, Cc, conj(βT), B̄, rest, alg)
        conj_matrix!(B̄, m, n)
    end
    return B̄
end

# The triangle of the cotangent of the stored triangle of a symmetric or
# Hermitian matrix from the cotangent G of its dense matrix.
function symmetric_cotangent!(Ā::AbstractMatrix, G::AbstractMatrix, β::Number, lower::Bool,
                              herm::Bool, k::Int)
    @inbounds for j in 1:k, i in (lower ? (j:k) : (1:j))
        if i == j && herm
            r = real(G[i, i])
            if exact_zero(β)
                Ā[i, i] = complex(r, zero(r))
            else
                t = scale(β, Ā[i, i])
                Ā[i, i] = complex(real(t) + r, imag(t))
            end
            continue
        end
        g = i == j ? G[i, i] : G[i, j] + (herm ? conj(G[j, i]) : G[j, i])
        Ā[i, j] = exact_zero(β) ? g : scale(β, Ā[i, j]) + g
    end
    return nothing
end

# A matrix of r × c elements of T at the first 64-byte boundary of the
# workspace, and the rest of the workspace after it.
@inline function pullback_buffer(::Type{T}, ws::Workspace, r::Int, c::Int) where {T}
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    return (workspace_matrix(T, ws, offset, r, c),
            view(ws, (offset + r * c * sizeof(T) + 1):lastindex(ws)))
end

"""
    symm_pullback_workspace_size(T, side, m, n[, alg]) -> Int

The bytes of workspace of `symm_pullback_a!`, `hemm_pullback_a!`,
`symm_pullback_b!` and `hemm_pullback_b!` for `B` of size `m × n`, the side
`'L'` or `'R'` and the compute type `T`: a matrix of `max(k², m n)`
elements of `T`, `k` the order of `A`, at a 64-byte boundary, and after it
the larger of the workspaces of `gemm!` for `G` (`gemm_workspace_size`) and
of `symm!` (`symm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
function symm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    (m >= 0 && n >= 0) || throw_workspace_dims(:symm_pullback_workspace_size, m, n)
    check_product_pullback_algorithm(:symm_pullback_a!, alg, NoElements{T}())
    k, inner = left ? (m, n) : (n, m)
    kernels = max(gemm_workspace_size(T, k, k, inner, alg),
                  symm_workspace_size(T, side, m, n, alg))
    total = max(bytes_product(k, k, sizeof(T)), bytes_product(m, n, sizeof(T))) + 63 + kernels
    total <= typemax(Int) || throw_workspace_dims(:symm_pullback_workspace_size, m, n)
    return Int(total)
end

@noinline throw_symm_pullback_dims(kernel::Symbol, left::Bool, so, sc, oname::Symbol, sg) =
    throw(DimensionMismatch("$kernel: the operand has size $(so[1]) × $(so[2]), C̄ has size " *
                            "$(sc[1]) × $(sc[2]), $oname has size $(sg[1]) × $(sg[2]); B and " *
                            "C̄ must have one size, and A and Ā the order of its " *
                            (left ? "rows" : "columns")))

default_algorithm(::SymmPullbackKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::SymmPullbackKernel, ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::SymmPullbackKernel) = (:matrix, :matrix, :matrix)

"""
    InnerBLAS.syrk_pullback!(uplo, trans, α, A, C̄, β, Ā, ws[, alg]) -> Ā
    InnerBLAS.herk_pullback!(uplo, trans, α, A, C̄, β, Ā, ws[, alg]) -> Ā

The pullbacks of [`syrk!`](@ref) and [`herk!`](@ref)`(uplo, trans, α, A, β,
C)` for reverse-mode differentiation, with the convention of the
cotangents of [`gemm_pullback_a!`](@ref): given the cotangent `C̄` of the
result, of which only the triangle `uplo` is read, since only it is
written, `Ā` is overwritten with `β*Ā` plus the cotangent of `A`. `op(A)`
is `n × k` and `C̄` is `n × n`, and `Ā` has the size of `A`; the flags are
those of the forward call, `'N'` or `'T'` for `syrk!` and `'N'` or `'C'`
for `herk!` with a complex type, whose `α` is real. A real element type
takes the symmetric form for both kernels.

The cotangent of `op(A)` is `α*H*op(A)` for `herk!`, with `H` the
Hermitian matrix of the triangle of `C̄` whose diagonal is doubled, `H =
C̄ₜ + C̄ₜᴴ` for the triangle `C̄ₜ`; for `syrk!` it is `conj(α)*S*conj(op(A))`
with `S = C̄ₜ + C̄ₜᵀ`. The triangle of `C̄` is copied into a matrix of the
compute type in the workspace with its diagonal doubled, which is exact,
conjugated for `syrk!` with a complex type, and the cotangent is one call
of [`hemm!`](@ref) or [`symm!`](@ref) with that copy: `hemm!('L', uplo, α,
H, A, β, Ā)` for `trans = 'N'` and `hemm!('R', uplo, α, H, A, β, Ā)`
otherwise, and `symm!` for a real type. For `syrk!` with a complex type the
conjugate of `Ā` is updated: `Ā` is conjugated in place unless `β == 0`,
updated by `symm!` with `α`, `conj(β)` and the conjugated copy, and
conjugated again. The bits are those of these calls with the algorithm
`alg`.

The workspace `ws`, of at least
[`syrk_pullback_workspace_size`](@ref)`(T, n, k, alg)` bytes, holds the copy
and the workspace of `symm!`; it is required, must be exclusive to the call
and must not alias the arrays. `alg` is an algorithm of `symm!`:
`Reference()`, `Widened{F}(Reference())`, `Unpacked`, `Packed`, `BySize`,
`Widened{F}` of the last three on arrays of one storage type, whose intermediates are in the compute type, [`Fast`](@ref) or `Widened{F}(Fast())`, which selects that widened tiled algorithm, or the widened reference for other arrays, and defaults to that of `gemm!`. With `α == 0`, `A` and `C̄` are not read.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, a complex `α` of `herk_pullback!`, an algorithm that the
kernels do not accept and a workspace of fewer bytes than the query, and
the errors of `symm!` and `hemm!`.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function syrk_pullback!(uplo::AbstractChar, trans::AbstractChar, α::Number,
                        A::AbstractMatrix, C̄::AbstractMatrix, β::Number, Ā::AbstractMatrix,
                        ws::Workspace,
                        alg::Algorithm=default_algorithm(syrk_pullback!, A, C̄, Ā))
    return rank_k_pullback!(:syrk_pullback!, Val(false), uplo, trans, α, A, C̄, β, Ā, ws, alg)
end
function herk_pullback!(uplo::AbstractChar, trans::AbstractChar, α::Number,
                        A::AbstractMatrix, C̄::AbstractMatrix, β::Number, Ā::AbstractMatrix,
                        ws::Workspace,
                        alg::Algorithm=default_algorithm(herk_pullback!, A, C̄, Ā))
    return rank_k_pullback!(:herk_pullback!, Val(true), uplo, trans, α, A, C̄, β, Ā, ws, alg)
end

@doc (@doc syrk_pullback!) herk_pullback!

const RankKPullbackKernel = Union{typeof(syrk_pullback!),typeof(herk_pullback!)}

function rank_k_pullback!(kernel::Symbol, herm::Val, uplo::AbstractChar, trans::AbstractChar,
                          α::Number, A::AbstractMatrix, C̄::AbstractMatrix, β::Number,
                          Ā::AbstractMatrix, ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    lower = uplo_flag(uplo) isa Lower
    check_arrays(kernel, A, C̄, Ā)
    fa = rank_k_flag(kernel, herm, trans, eltype(A))
    n, k = op_size(fa, A)
    (size(C̄) == (n, n) && size(Ā) == size(A)) ||
        throw_rank_k_pullback_dims(kernel, (n, k), size(C̄), size(Ā), size(A))
    check_product_pullback_algorithm(kernel, alg, A, C̄, Ā)
    T = compute_type(alg, A, C̄, Ā)
    check_result_type(kernel, T, Ā, :Ā)
    h = herm === Val(true) || T <: Real
    herm === Val(true) && T <: Complex && α isa Complex && throw_herk_pullback_alpha(kernel)
    αT = convert_scalar(kernel, :α, h ? real(T) : T, α)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, syrk_pullback_workspace_size(T, n, k, alg))
    (n == 0 || k == 0) && return Ā
    u = lower ? 'L' : 'U'
    s = fa isa NoTrans ? 'L' : 'R'
    GC.@preserve ws begin
        S, rest = pullback_buffer(T, ws, n, n)
        # With α == 0, symm! reads neither A nor S, so C̄ is not copied.
        exact_zero(αT) || doubled_triangle!(S, C̄, lower, !h, n)
        if h
            (T <: Complex ? hemm! : symm!)(s, u, αT, S, A, βT, Ā, rest, alg)
        else
            exact_zero(βT) || conj_matrix!(Ā, size(Ā)...)
            symm!(s, u, αT, S, A, conj(βT), Ā, rest, alg)
            conj_matrix!(Ā, size(Ā)...)
        end
    end
    return Ā
end

# The triangle of C̄ with its diagonal doubled, conjugated for `conj`, in S.
function doubled_triangle!(S::AbstractMatrix{T}, C̄::AbstractMatrix, lower::Bool, conj_::Bool,
                           n::Int) where {T}
    @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
        c = convert(T, C̄[i, j])
        c = conj_ ? conj(c) : c
        S[i, j] = i == j ? c + c : c
    end
    return nothing
end

"""
    syrk_pullback_workspace_size(T, n, k[, alg]) -> Int

The bytes of workspace of `syrk_pullback!` and `herk_pullback!` for
`op(A)` of size `n × k` and the compute type `T`: the copy of the triangle
of `C̄`, `n²` elements of `T` at a 64-byte boundary, and after it the larger
workspace of `symm!` for the two sides (`symm_workspace_size`). The rules
of [`gemm_pullback_workspace_size`](@ref) apply.
"""
function syrk_pullback_workspace_size(::Type{T}, n::Integer, k::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    (n >= 0 && k >= 0) || throw_workspace_dims(:syrk_pullback_workspace_size, n, k)
    check_product_pullback_algorithm(:syrk_pullback!, alg, NoElements{T}())
    kernels = max(symm_workspace_size(T, 'L', n, k, alg), symm_workspace_size(T, 'R', k, n, alg))
    total = bytes_product(n, n, sizeof(T)) + 63 + kernels
    total <= typemax(Int) || throw_workspace_dims(:syrk_pullback_workspace_size, n, k)
    return Int(total)
end

@noinline throw_rank_k_pullback_dims(kernel::Symbol, so, sc, sg, sa) =
    throw(DimensionMismatch("$kernel: op(A) has size $(so[1]) × $(so[2]), C̄ has size " *
                            "$(sc[1]) × $(sc[2]), Ā has size $(sg[1]) × $(sg[2]); C̄ must be " *
                            "square of the rows of op(A), and Ā of the size of A, " *
                            "$(sa[1]) × $(sa[2])"))
@noinline throw_herk_pullback_alpha(kernel::Symbol) =
    throw(ArgumentError("$kernel: α must be real for a complex type"))

default_algorithm(::RankKPullbackKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::RankKPullbackKernel, ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::RankKPullbackKernel) = (:matrix, :matrix, :matrix)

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
    return X̄
end

"""
    trmm_pullback_workspace_size(T, side, m, n[, alg]) -> Int

The bytes of workspace of `trmm_pullback!` for `B` of size `m × n`, the
side `'L'` or `'R'` and the compute type `T`: that of `gemmt!` for the order
of `A` with the other dimension of `B` as the inner one
(`gemmt_workspace_size`). The rules of
[`trsm_pullback_workspace_size`](@ref) apply.
"""
function trmm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    (m >= 0 && n >= 0) || throw_workspace_dims(:trmm_pullback_workspace_size, m, n)
    check_product_pullback_algorithm(:trmm_pullback!, alg, NoElements{T}())
    bytes = gemmt_workspace_size(T, left ? m : n, left ? n : m, alg)
    p = pullback_product_algorithm(alg, T)
    p isa WidenedTriangular && (bytes = max(bytes, trmm_workspace_size(T, side, m, n, p)))
    return bytes
end

# The algorithm of the product of step 2 of `trmm_pullback!`: that of
# `sygst!` (`generalized_product_algorithm`), and for a widened tiled
# algorithm the widened vectorized `trmm!` of the compute type, which copies
# `A` and `X̄` into the workspace after the step that used it for `gemmt!`.
pullback_product_algorithm(alg::Algorithm, ::Type{T}) where {T} =
    generalized_product_algorithm(alg, T)
pullback_product_algorithm(::WidenedTiled, ::Type{T}) where {T} =
    Widened{real(T)}(default_triangular(T))

@noinline throw_triangular_pullback_dims(kernel::Symbol, sa, sb, sxb, sab, left::Bool) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]), X̄ has size $(sxb[1]) × $(sxb[2]), Ā has " *
                            "size $(sab[1]) × $(sab[2]); X̄ must have the size of B, and A " *
                            "and Ā must be square of the order of the " *
                            (left ? "rows" : "columns") * " of B"))

default_algorithm(::typeof(trmm_pullback!), ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trmm_pullback!), ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}, ::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::typeof(trmm_pullback!)) = (:matrix, :matrix, :matrix, :matrix)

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
otherwise, as [`sygst!`](@ref) does. `F̄` must not alias `F`.

Raises a `DimensionMismatch` unless `F` and `F̄` are square of one order, an
`ArgumentError` for an invalid flag, a compute type whose components are
not floating-point numbers, an algorithm that the kernels do not accept and
a workspace of fewer bytes than the query, all before any write, and the
errors of `trmm!` and `trsm!`.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
function potrf_pullback!(uplo::AbstractChar, F::AbstractMatrix, F̄::AbstractMatrix,
                         ws::Workspace, alg::Algorithm=default_algorithm(potrf_pullback!, F, F̄))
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
    check_workspace(kernel, ws, potrf_pullback_workspace_size(T, n, alg))
    n == 0 && return F̄
    u = lower ? 'L' : 'U'
    GC.@preserve ws begin
        W, rest = pullback_buffer(T, ws, n, n)
        # 1. The triangle of F̄, the real part of its diagonal, zeros elsewhere.
        @inbounds for j in 1:n, i in 1:n
            stored = lower ? i >= j : i <= j
            W[i, j] = !stored ? zero(T) : i == j ? T(real(F̄[i, i])) : convert(T, F̄[i, j])
        end
        # 2. Lᴴ L̄ or Ū Uᴴ.
        trmm!(lower ? 'L' : 'R', u, 'C', 'N', one(real(T)), F, W,
              generalized_product_algorithm(alg, T))
        # 3. H from the triangle, with the real part of the diagonal.
        @inbounds for j in 1:n
            W[j, j] = T(real(W[j, j]))
            for i in (j + 1):n
                if lower
                    W[j, i] = conj(W[i, j])
                else
                    W[i, j] = conj(W[j, i])
                end
            end
        end
        # 4. L⁻ᴴ H L⁻¹ or U⁻¹ H U⁻ᴴ.
        trsm!('L', u, lower ? 'C' : 'N', 'N', one(real(T)), F, W, rest, alg)
        trsm!('R', u, lower ? 'N' : 'C', 'N', one(real(T)), F, W, rest, alg)
        # 5. The triangle, the diagonal halved.
        half = real(T)(0.5)
        @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
            F̄[i, j] = i == j ? T(half * real(W[i, i])) : W[i, j]
        end
    end
    return F̄
end

"""
    potrf_pullback_workspace_size(T, n[, alg]) -> Int

The bytes of workspace of `potrf_pullback!` for a factor of order `n` and
the compute type `T`: the matrix `W` of `n²` elements of `T` at a 64-byte
boundary, and after it the workspace of `trsm!` for an `n × n` right-hand
side on the larger of the two sides (`trsm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
function potrf_pullback_workspace_size(::Type{T}, n::Integer,
                                       alg::Algorithm=default_gemm(T)) where {T}
    n >= 0 || throw_workspace_dims(:potrf_pullback_workspace_size, n, 0)
    check_pullback_algorithm(:potrf_pullback!, alg, NoElements{T}())
    kernels = max(trsm_workspace_size(T, 'L', n, n, alg), trsm_workspace_size(T, 'R', n, n, alg))
    total = bytes_product(n, n, sizeof(T)) + 63 + kernels
    total <= typemax(Int) || throw_workspace_dims(:potrf_pullback_workspace_size, n, n)
    return Int(total)
end

@noinline throw_potrf_pullback_dims(sf, sfb) =
    throw(DimensionMismatch("potrf_pullback!: F has size $(sf[1]) × $(sf[2]) and F̄ has size " *
                            "$(sfb[1]) × $(sfb[2]); both must be square of one order"))

default_algorithm(::typeof(potrf_pullback!), ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(potrf_pullback!), ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::typeof(potrf_pullback!)) = (:matrix, :matrix)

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
otherwise. As `potrs!`, the pullback takes arrays of one element type,
which `potrs!` accepts, and computes in it; it does not widen. `X̄` and `F̄`
must not alias each other or the other arrays.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, for arrays of more than one element type or of a type that
`potrs!` does not take, for a widened or other algorithm that the kernels
do not accept and for a workspace of fewer bytes than the query, all before
any write.
"""
function potrs_pullback!(uplo::AbstractChar, F::AbstractMatrix, X::AbstractMatrix,
                         X̄::AbstractMatrix, β::Number, F̄::AbstractMatrix, ws::Workspace,
                         alg::Algorithm=default_algorithm(potrs_pullback!, F, X, X̄, F̄))
    kernel = :potrs_pullback!
    lower = uplo_flag(uplo) isa Lower
    check_arrays(kernel, F, X, X̄, F̄)
    n, r = size(X)
    (size(X̄) == (n, r) && size(F) == (n, n) && size(F̄) == (n, n)) ||
        throw_triangular_pullback_dims(kernel, size(F), size(X), size(X̄), size(F̄), true)
    check_solve_pullback_types(kernel, alg, F, X, X̄, F̄)
    check_pullback_algorithm(kernel, alg, F, X, X̄, F̄)
    T = eltype(F)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, potrs_pullback_workspace_size(T, n, r, alg))
    n == 0 && return X̄
    u = lower ? 'L' : 'U'
    GC.@preserve ws begin
        V, rest = pullback_buffer(T, ws, n, r)
        # 1. B̄ = A⁻¹ X̄.
        potrs!(u, F, X̄, rest, alg)
        # 2. The triangle of the cotangent of the factor.
        p = generalized_product_algorithm(alg, T)
        one_ = one(real(T))
        if lower
            copy_converted!(V, X, n, r)
            trmm!('L', 'L', 'C', 'N', one_, F, V, p)
            gemmt!('L', 'N', 'C', -one_, X̄, V, βT, F̄, rest, alg)
            copy_converted!(V, X̄, n, r)
            trmm!('L', 'L', 'C', 'N', one_, F, V, p)
            gemmt!('L', 'N', 'C', -one_, X, V, one(T), F̄, rest, alg)
        else
            copy_converted!(V, X̄, n, r)
            trmm!('L', 'U', 'N', 'N', one_, F, V, p)
            gemmt!('U', 'N', 'C', -one_, V, X, βT, F̄, rest, alg)
            copy_converted!(V, X, n, r)
            trmm!('L', 'U', 'N', 'N', one_, F, V, p)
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
`potrs!` (`potrs_workspace_size`) and of `gemmt!` of order `n` with inner
dimension `r` (`gemmt_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
function potrs_pullback_workspace_size(::Type{T}, n::Integer, r::Integer,
                                       alg::Algorithm=default_gemm(T)) where {T}
    (n >= 0 && r >= 0) || throw_workspace_dims(:potrs_pullback_workspace_size, n, r)
    check_pullback_algorithm(:potrs_pullback!, alg, NoElements{T}())
    kernels = max(potrs_workspace_size(T, n, r, alg), gemmt_workspace_size(T, n, r, alg))
    total = bytes_product(n, r, sizeof(T)) + 63 + kernels
    total <= typemax(Int) || throw_workspace_dims(:potrs_pullback_workspace_size, n, r)
    return Int(total)
end

default_algorithm(::typeof(potrs_pullback!), ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(potrs_pullback!), ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}, ::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::typeof(potrs_pullback!)) = (:matrix, :matrix, :matrix, :matrix)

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
its default algorithm otherwise. `F̄` must not alias `F` or `ipiv`.

Raises a `DimensionMismatch` unless `F̄` has the size of `F` and `ipiv`
`min(m, n)` elements, and an `ArgumentError` for pivots that are not `Int`
row indices from 1 to `m`, a compute type whose components are not
floating-point numbers, an algorithm that the kernels do not accept and a
workspace of fewer bytes than the query, all before any write.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
function getrf_pullback!(F::AbstractMatrix, ipiv::AbstractVector, F̄::AbstractMatrix,
                         ws::Workspace,
                         alg::Algorithm=default_algorithm(getrf_pullback!, F, ipiv, F̄))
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
    check_workspace(kernel, ws, getrf_pullback_workspace_size(T, m, n, alg))
    k == 0 && return F̄
    one_ = one(real(T))
    p = generalized_product_algorithm(alg, T)
    tall = m >= n
    br, bc = tall ? (m - k, n) : (m, n - k)
    GC.@preserve ws begin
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
        trmm!('R', 'U', 'C', 'N', one_, U1, W, p)
        tall || gemm!('N', 'C', one_, B, U2, one_, W, rest, alg)
        # 2. Lᴴ L̄, whose strictly lower triangle replaces that of W.
        @inbounds for j in 1:k, i in 1:k
            V[i, j] = i > j ? convert(T, F̄[i, j]) : zero(T)
        end
        trmm!('L', 'L', 'C', 'U', one_, L1, V, p)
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
`gemm!` calls (`trsm_workspace_size`, `gemm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
function getrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer,
                                       alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:getrf_pullback_workspace_size, m, n)
    check_pullback_algorithm(:getrf_pullback!, alg, NoElements{T}())
    k = min(Int(m), Int(n))
    br, bc = m >= n ? (Int(m) - k, Int(n)) : (Int(m), Int(n) - k)
    kernels = max(trsm_workspace_size(T, 'L', k, k, alg), trsm_workspace_size(T, 'R', k, k, alg),
                  trsm_workspace_size(T, m >= n ? 'R' : 'L', br, bc, alg),
                  gemm_workspace_size(T, k, k, m >= n ? br : bc, alg))
    total = 2 * (bytes_product(k, k, sizeof(T)) + 63) + (bytes_product(br, bc, sizeof(T)) + 63) + kernels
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
default algorithm otherwise. As `getrs!`, the pullback takes arrays of one
element type, which `getrs!` accepts, and computes in it; it does not
widen. `X̄` and `F̄` must not alias each other or the other arrays.

Raises a `DimensionMismatch` unless the sizes fit, and an `ArgumentError`
for an invalid flag, pivots that are not `Int` row indices from 1 to `n`,
arrays of more than one element type or of a type that `getrs!` does not
take, a widened or other algorithm that the kernels do not accept and a
workspace of fewer bytes than the query, all before any write.
"""
function getrs_pullback!(trans::AbstractChar, F::AbstractMatrix, ipiv::AbstractVector,
                         X::AbstractMatrix, X̄::AbstractMatrix, β::Number, F̄::AbstractMatrix,
                         ws::Workspace,
                         alg::Algorithm=default_algorithm(getrs_pullback!, F, ipiv, X, X̄, F̄))
    kernel = :getrs_pullback!
    check_arrays(kernel, F, ipiv, X, X̄, F̄)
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
    check_workspace(kernel, ws, getrs_pullback_workspace_size(T, n, r, alg))
    n == 0 && return X̄
    tconj = T <: Complex && tr == 'T'
    GC.@preserve ws begin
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
    p = generalized_product_algorithm(alg, T)
    # 1. B̄ on X̄.
    getrs!(solve, F, ipiv, X̄, ws, alg)
    # 2. The strictly lower triangle: P times the first factor of M̄ and U
    # times the second.
    copy_converted!(V, first_, n, r)
    swap_pivot_rows!(V, ipiv, 1:n)
    copy_converted!(Y, second, n, r)
    trmm!('L', 'U', 'N', 'N', one_, F, Y, p)
    gemmt!('L', 'N', 'C', -one_, view(V, 2:n, 1:r), view(Y, 1:(n - 1), 1:r), β,
           view(F̄, 2:n, 1:(n - 1)), ws, alg)
    # 3. The upper triangle.
    trmm!('L', 'L', 'C', 'U', one_, F, V, p)
    gemmt!('U', 'N', 'C', -one_, V, second, β, F̄, ws, alg)
    return nothing
end

"""
    getrs_pullback_workspace_size(T, n, r[, alg]) -> Int

The bytes of workspace of `getrs_pullback!` for factors of order `n`, `r`
right-hand sides and the compute type `T`: three matrices of `n r` elements
of `T`, each at a 64-byte boundary, and after them the larger of the
workspaces of `getrs!` (`getrs_workspace_size`) and of `gemmt!` of order
`n` with inner dimension `r` (`gemmt_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
function getrs_pullback_workspace_size(::Type{T}, n::Integer, r::Integer,
                                       alg::Algorithm=default_gemm(T)) where {T}
    (n >= 0 && r >= 0) || throw_workspace_dims(:getrs_pullback_workspace_size, n, r)
    check_pullback_algorithm(:getrs_pullback!, alg, NoElements{T}())
    kernels = max(getrs_workspace_size(T, n, r, alg), gemmt_workspace_size(T, n, r, alg))
    total = 3 * (bytes_product(n, r, sizeof(T)) + 63) + kernels
    total <= typemax(Int) || throw_workspace_dims(:getrs_pullback_workspace_size, n, r)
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
    p = generalized_product_algorithm(alg, T)
    GC.@preserve ws begin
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
    n >= 0 || throw_workspace_dims(:trtri_pullback_workspace_size, n, 0)
    check_pullback_algorithm(:trtri_pullback!, alg, NoElements{T}())
    total = bytes_product(n, n, sizeof(T)) + 63
    total <= typemax(Int) || throw_workspace_dims(:trtri_pullback_workspace_size, n, n)
    return Int(total)
end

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
there. The doubling and the negation are exact. The pullback is defined for
a factor with a nonzero diagonal, `info == 0`; it does not check `F`.

The workspace `ws`, of at least [`potri_pullback_workspace_size`](@ref)`(T,
n, alg)` bytes, holds `W` and the workspace of `trsm!`; it is required,
must be exclusive to the call and must not alias `F` or `C̄`. `alg` is the
algorithm of `trsm!`: `Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`,
`Unpacked`, `Packed`, `BySize` or [`Fast`](@ref), defaulting to that of `gemm!`. `C̄` must
not alias `F`.

Raises a `DimensionMismatch` unless `F` and `C̄` are square of one order,
and an `ArgumentError` for an invalid flag, a compute type whose components
are not floating-point numbers, an algorithm that the kernels do not accept
and a workspace of fewer bytes than the query, all before any write.

The compute type must be one that the factorizations take
([`factorization_supported`](@ref)); another raises an `ArgumentError`
before any write.
"""
function potri_pullback!(uplo::AbstractChar, F::AbstractMatrix, C̄::AbstractMatrix,
                         ws::Workspace, alg::Algorithm=default_algorithm(potri_pullback!, F, C̄))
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
    check_workspace(kernel, ws, potri_pullback_workspace_size(T, n, alg))
    n == 0 && return C̄
    one_ = one(real(T))
    GC.@preserve ws begin
        W, rest = pullback_buffer(T, ws, n, n)
        # H = C̄ₜ + C̄ₜᴴ, with the real part of the diagonal doubled.
        @inbounds for j in 1:n, i in 1:n
            if i == j
                # Converted before the doubling, which can leave the range
                # of a narrower storage type.
                c = convert(real(T), real(C̄[i, i]))
                W[i, i] = T(c + c)
            elseif lower ? i > j : i < j
                W[i, j] = convert(T, C̄[i, j])
            else
                W[i, j] = conj(convert(T, C̄[j, i]))
            end
        end
        if lower
            trsm!('L', 'L', 'N', 'N', one_, F, W, rest, alg)
            trsm!('L', 'L', 'C', 'N', one_, F, W, rest, alg)
            trsm!('R', 'L', 'C', 'N', one_, F, W, rest, alg)
        else
            trsm!('L', 'U', 'C', 'N', one_, F, W, rest, alg)
            trsm!('R', 'U', 'N', 'N', one_, F, W, rest, alg)
            trsm!('R', 'U', 'C', 'N', one_, F, W, rest, alg)
        end
        @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
            C̄[i, j] = -W[i, j]
        end
    end
    return C̄
end

"""
    potri_pullback_workspace_size(T, n[, alg]) -> Int

The bytes of workspace of `potri_pullback!` for order `n` and the compute
type `T`: the matrix `W` of `n²` elements of `T` at a 64-byte boundary, and
after it the workspace of `trsm!` for an `n × n` right-hand side on the
larger of the two sides (`trsm_workspace_size`). The rules of
[`gemm_pullback_workspace_size`](@ref) apply.
"""
function potri_pullback_workspace_size(::Type{T}, n::Integer,
                                       alg::Algorithm=default_gemm(T)) where {T}
    n >= 0 || throw_workspace_dims(:potri_pullback_workspace_size, n, 0)
    check_pullback_algorithm(:potri_pullback!, alg, NoElements{T}())
    kernels = max(trsm_workspace_size(T, 'L', n, n, alg), trsm_workspace_size(T, 'R', n, n, alg))
    total = bytes_product(n, n, sizeof(T)) + 63 + kernels
    total <= typemax(Int) || throw_workspace_dims(:potri_pullback_workspace_size, n, n)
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

"""
    InnerBLAS.geqrf_pullback!(F, tau, F̄, τ̄, ws[, alg]) -> F̄

The pullback of [`geqrf!`](@ref)`(A, tau)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` and `tau` hold the factors of a call, `R`
on and above the diagonal of `F` and the reflectors below it, `F̄` is the
cotangent of `F` in the same layout and `τ̄` that of `tau`, and `F̄` is
overwritten with the cotangent of `A`, so that `F̄` can be the cotangent of
the array that the factors overwrote. `F` and `F̄` are `m × n`, and `tau`
and `τ̄` have `k = min(m, n)` elements. `τ̄` is not written; the cotangent
of the `tau` of before the call is zero, since `geqrf!` does not read it.

The pullback reverses the column steps of `geqrf!`, `j = k, ..., 1`, as
dual numbers would differentiate them, with the reflector `H_j = I - τ_j
u uᴴ`, `u = [1; v]` and `v` the stored tail of column `j`. It keeps two
matrices of the compute type in the workspace: `G`, which starts as `F̄`
and holds the cotangent of the state of `A` after step `j`, and `S`, which
starts as the upper trapezoid of `F` and holds that state, reconstructed
by applying `H_j`, since `A = H_1 ⋯ H_k R`. For a nonzero `τ_j`, with `β =
real(F[j, j])` and the columns `j+1:n` of rows `j:m` of `S` and `G`:

1. `z = Sᴴ u` and `y = Gᴴ u` by `gemv!('C')`, and `S = S - τ_j u zᴴ` by
   `gerc!`, the state before step `j`; `w = conj(1 - τ_j uᴴu) z`, the
   product with that state, and `τ̄_j = τ̄[j] - dotc(w, y)`.
2. The rows `j+1:m` of column `j` of `G`, the cotangent of `v`, take
   `-τ_j G w - conj(τ_j) S y` on those rows by two `gemv!('N')` calls,
   and `G = G - τ_j u yᴴ` by `gerc!`.
3. The reflector of the column, `α = β (1 - τ_j)`, `x = -β τ_j v`, with
   `γ = -β τ_j` and `v̄` the cotangent of `v`: `c = -dotc(v̄, v) / γ`,
   `β̄ = real(G[j, j]) - real(c) + real(conj(τ̄_j) (1 - τ_j)) / β`,
   `G[j, j] = conj(c) - τ̄_j / β + β̄ (1 - τ_j)` and
   `G[i, j] = v̄_i / conj(γ) - (β̄ τ_j) v_i` below it; `α` and `x` replace
   column `j` of `S`.

A zero `τ_j`, the branch of `geqrf!` that leaves the column unchanged,
keeps column `j` of `G` and takes no step. The imaginary part of the
cotangent of a diagonal element of `R` is not read for a nonzero `τ_j`,
since `geqrf!` stores a real diagonal there. Finally `F̄ = G`. The
products run with the algorithms of `alg`, the dot products with the
reference `dotc`, and the scalar steps in the compute type, so the bits
are those of this composition.

With a [`Blocked`](@ref) algorithm of `geqrf!`, the steps run first on the
trailing matrix that the panel factors below the crossover, its columns to
the right ending at `n`, and then by blocks of `nb` columns from the last,
`J = j0:j1`, the block that `geqrf!` with `Blocked(nb, ...)` factors: the block's reflectors act on the columns
`K = j1+1:n` as `Q = I - V T Vᴴ`, with `V` the unit lower trapezoidal
matrix of the reflectors of rows `j0:m` and `T` their triangular factor,
and the steps above run on the panel `J` alone, its columns to the right
ending at `j1`. Before the panel, for nonempty `K`, with the rows `j0:m` of
`S` and `G` in the columns `K`, `V` copied in the compute type and `T`
formed as by `geqrf!`, by `gemm!` with `update`, `trmm!` with `solve`,
`gemv!`, `trmv!` and `gerc!` with the inner algorithms of `panel`:

1. `X = Sᴴ V`, `X = X Tᴴ`, `S = S - V Xᴴ`, the state before the block;
   then `X = Sᴴ V` and `Y = Gᴴ V`.
2. `T̄ = -Xᴴ Y`, the cotangent of `T` on its upper triangle; `X = X T`,
   `Y = Y Tᴴ`; `V̄ = -G X - S Y`, the cotangent of `V`, added to `G` below
   the diagonal of the block; and `G = G - V Yᴴ`, the cotangent of the
   state before the block.
3. The cotangents of `V` and `τ` through `T`, for `i = kb, ..., 1` with
   nonzero `τ_i`: `τ̄_i` takes `T̄[i, i]`, and with `c` the product of
   `geqrf!` for column `i` of `T` (`T[1:i-1, i] = -τ_i T₁₁ c`) and `q =
   T₁₁ c`, `τ̄_i` takes `-dotc(q, T̄[1:i-1, i])`, `q̄ = -conj(τ_i) T̄[1:i-1,
   i]` adds `q̄ cᴴ` to the upper triangle of `T̄₁₁`, `c̄ = T₁₁ᴴ q̄`, and `V
   c̄` and `u_i c̄ᴴ` add to the cotangents of `v_i` and of the reflectors
   before it.

The bits are those of this composition; with `nb` at least `min(m, n)` and
`m >= n` there is one block without columns to its right, and they are
those of `panel`.

The workspace `ws`, of at least [`geqrf_pullback_workspace_size`](@ref)`(T,
m, n, alg)` bytes, holds `S`, `G`, `u`, `z`, `y` and the buffers of a
block; it is required, must be exclusive to the call and must not alias
the arrays. `alg` is `Reference()`, for the reference `gemv!` and `gerc!`,
an [`Unblocked`](@ref) algorithm of `geqrf!`, whose `product` runs `gemv!`
and whose `update` runs `gerc!`, or a `Blocked` algorithm of `geqrf!`; it
defaults to `default_algorithm(geqrf!, F, tau)`. `F̄` must not alias `F`,
`tau` or `τ̄`. With [`Fast`](@ref), specify `primal_workspace=true` if
the primal `geqrf!` call received workspace, or `false` otherwise. The same
keyword is required for `geqrf_pullback_workspace_size`. Use the same Fast
policy as the primal, including its crossover; all factors and cotangents
must have the same element type. The pullback workspace itself is always
required and does not reveal the primal schedule.

Raises a `DimensionMismatch` unless `F̄` has the size of `F` and `tau` and
`τ̄` have `min(m, n)` elements, and an `ArgumentError` for a compute type
that `geqrf!` does not take, an algorithm other than these and a workspace
of fewer bytes than the query, all before any write.
"""
function geqrf_pullback!(F::AbstractMatrix, tau::AbstractVector, F̄::AbstractMatrix,
                         τ̄::AbstractVector, ws::Workspace,
                         alg::Algorithm=default_algorithm(geqrf_pullback!, F, tau, F̄, τ̄))
    kernel = :geqrf_pullback!
    check_arrays(kernel, F, tau, F̄, τ̄)
    m, n = size(F)
    k = min(m, n)
    (size(F̄) == (m, n) && vector_length(tau) == k && vector_length(τ̄) == k) ||
        throw_geqrf_pullback_dims(size(F), vector_length(tau), size(F̄), vector_length(τ̄))
    T = compute_type(F, tau, F̄, τ̄)
    (factorization_supported(T) && norm_supported(T)) || throw_factorization_type(kernel, T)
    alg = resolve_factorization(geqrf!, alg, T)
    check_geqrf_pullback_algorithm(alg, NoElements{T}())
    check_result_type(kernel, T, F̄, :F̄)
    check_workspace(kernel, ws, geqrf_pullback_workspace_size(T, m, n, alg))
    k == 0 && return F̄
    GC.@preserve ws begin
        S, rest1 = pullback_buffer(T, ws, m, n)
        G, rest2 = pullback_buffer(T, rest1, m, n)
        u, rest3 = pullback_vector(T, rest2, m)
        z, rest4 = pullback_vector(T, rest3, n)
        y, rest5 = pullback_vector(T, rest4, n)
        @inbounds for c in 1:n
            for i in 1:min(c, m)
                S[i, c] = convert(T, F[i, c])
            end
            for i in 1:m
                G[i, c] = convert(T, F̄[i, c])
            end
        end
        if alg isa Blocked
            qr_reverse_blocks!(F, tau, τ̄, S, G, u, z, y, rest5, m, n, alg)
        else
            qr_reverse_columns!(F, tau, τ̄, 0, S, G, u, z, y, k, 1, n, m, alg)
        end
        @inbounds for c in 1:n, i in 1:m
            F̄[i, c] = G[i, c]
        end
    end
    return F̄
end

# The steps of the unblocked pullback for the columns `last:-1:first`, with
# the columns `j+1:right` as those to the right of column `j`; the
# cotangent of `tau[j]` is `τs[j - offset]`. `alg` is that of the panel.
function qr_reverse_columns!(F::AbstractMatrix, tau::AbstractVector, τs::AbstractVector,
                             offset::Int, S::AbstractMatrix{T}, G::AbstractMatrix{T},
                             u::AbstractVector{T}, z::AbstractVector{T}, y::AbstractVector{T},
                             last::Int, first::Int, right::Int, m::Int,
                             alg::Algorithm) where {T}
    product = alg isa Unblocked ? alg.product : Reference()
    update = alg isa Unblocked ? alg.update : Reference()
    one_ = one(real(T))
    @inbounds for j in last:-1:first
        t = convert(T, tau[j])
        if iszero(t)
            for i in j:m
                S[i, j] = convert(T, F[i, j])
            end
            continue
        end
        rows = m - j + 1
        uv = view(u, 1:rows)
        u[1] = one(T)
        for i in 2:rows
            u[i] = convert(T, F[j + i - 1, j])
        end
        tbar = convert(T, τs[j - offset])
        tail = view(G, (j + 1):m, j)
        if j < right
            Sv = view(S, j:m, (j + 1):right)
            Gv = view(G, j:m, (j + 1):right)
            zv = view(z, 1:(right - j))
            yv = view(y, 1:(right - j))
            # 1. The state before step j and the cotangent of tau.
            gemv!('C', one_, Sv, uv, zero(one_), zv, product)
            gemv!('C', one_, Gv, uv, zero(one_), yv, product)
            gerc!(-t, uv, zv, Sv, update)
            s = conj(one(T) - t * real(dotc(uv, uv, Reference())))
            for c in 1:(right - j)
                z[c] = s * z[c]
            end
            tbar -= dotc(zv, yv, Reference())
            # 2. The cotangent of v from the columns to the right, and the
            # cotangent of the state before step j.
            if m > j
                gemv!('N', -t, view(G, (j + 1):m, (j + 1):right), zv, one_, tail, product)
                gemv!('N', -conj(t), view(S, (j + 1):m, (j + 1):right), yv, one_, tail,
                      product)
            end
            gerc!(-t, uv, yv, Gv, update)
        end
        # 3. The reflector of column j.
        β = real(convert(T, F[j, j]))
        γ = -β * t
        c = m > j ? -dotc(tail, view(u, 2:rows), Reference()) / γ : zero(T)
        βbar = real(G[j, j]) - real(c) + real(conj(tbar) * (one(T) - t)) / β
        G[j, j] = conj(c) - tbar / β + βbar * (one(T) - t)
        S[j, j] = β * (one(T) - t)
        bt = βbar * t
        for i in (j + 1):m
            G[i, j] = G[i, j] / conj(γ) - bt * u[i - j + 1]
            S[i, j] = -(β * t) * u[i - j + 1]
        end
    end
    return nothing
end

# The blocked pullback: the blocks of `alg.nb` reflector columns from the
# last, each with the columns to its right by the compact representation
# and then its panel by `qr_reverse_columns!` (see the docstring).
function qr_reverse_blocks!(F::AbstractMatrix, tau::AbstractVector, τ̄::AbstractVector,
                            S::AbstractMatrix{T}, G::AbstractMatrix{T}, u::AbstractVector{T},
                            z::AbstractVector{T}, y::AbstractVector{T}, ws::Workspace, m::Int,
                            n::Int, alg::Blocked) where {T}
    k = min(m, n)
    nb = alg.nb
    panel = alg.panel
    product = panel isa Unblocked ? panel.product : Reference()
    update = panel isa Unblocked ? panel.update : Reference()
    fc = adjoint_flag(T)
    one_ = one(real(T))
    # The trailing matrix that the panel factors below the crossover, from
    # column jc, and then the blocks before it from the last, at jl.
    jl, jc = 0, 1
    while jc <= k && k - jc + 1 > alg.crossover
        jl, jc = jc, min(jc + nb - 1, k) + 1
    end
    jc <= k && qr_reverse_columns!(F, tau, τ̄, 0, S, G, u, z, y, k, jc, n, m, panel)
    j0 = jl
    @inbounds while j0 >= 1
        j1 = min(j0 + nb - 1, k)
        kb, rows, right = j1 - j0 + 1, m - j0 + 1, n - j1
        V, Tm, T̄, X, Y, V̄, tb, cb, qb, gemm_ws =
            qr_pullback_buffers(T, ws, rows, kb, right)
        for i in 1:kb
            tb[i] = convert(T, τ̄[j0 + i - 1])
        end
        if right > 0
            # The reflectors of the block with their unit diagonal, and
            # their scalars, in the compute type.
            for q in 1:kb
                for r in 1:(q - 1)
                    V[r, q] = zero(T)
                end
                V[q, q] = one(T)
                for r in (q + 1):rows
                    V[r, q] = convert(T, F[j0 + r - 1, j0 + q - 1])
                end
                cb[q] = convert(T, tau[j0 + q - 1])
            end
            reflector_factor!(Tm, V, cb, kb, rows, alg)
            SK = view(S, j0:m, (j1 + 1):n)
            GK = view(G, j0:m, (j1 + 1):n)
            # a. The state before the block, Q S with Q = I - V T Vᴴ.
            block_gemm!(fc, NoTrans(), one_, SK, V, zero(one_), X, gemm_ws, alg.update)
            trmm_checked!(Val(false), true, fc, false, one_, Tm, X, nothing, alg.solve)
            block_gemm!(NoTrans(), fc, -one_, V, X, one_, SK, gemm_ws, alg.update)
            # b. X = Sᴴ V before the block and Y = Gᴴ V after it.
            block_gemm!(fc, NoTrans(), one_, SK, V, zero(one_), X, gemm_ws, alg.update)
            block_gemm!(fc, NoTrans(), one_, GK, V, zero(one_), Y, gemm_ws, alg.update)
            # c. The cotangent of T, -Xᴴ Y on its upper triangle.
            block_gemm!(fc, NoTrans(), -one_, X, Y, zero(one_), T̄, gemm_ws, alg.update)
            # d. X T and Y Tᴴ.
            trmm_checked!(Val(false), true, NoTrans(), false, one_, Tm, X, nothing, alg.solve)
            trmm_checked!(Val(false), true, fc, false, one_, Tm, Y, nothing, alg.solve)
            # e. The cotangent of V from the columns to the right,
            # -G X T - S Y Tᴴ, and f. that of the state before the block,
            # G - V T Vᴴ G.
            block_gemm!(NoTrans(), NoTrans(), -one_, GK, X, zero(one_), V̄, gemm_ws,
                        alg.update)
            block_gemm!(NoTrans(), NoTrans(), -one_, SK, Y, one_, V̄, gemm_ws, alg.update)
            block_gemm!(NoTrans(), fc, -one_, V, Y, one_, GK, gemm_ws, alg.update)
            for q in 1:kb, r in (q + 1):rows
                G[j0 + r - 1, j0 + q - 1] += V̄[r, q]
            end
            # g. The cotangents of V and tau through T, column i of T being
            # tau_i on the diagonal and -tau_i T₁₁ c above it, with
            # c = V[:, 1:i-1]ᴴ v_i and T₁₁ its leading block.
            for i in kb:-1:1
                t = cb[i]
                iszero(t) && continue
                tb[i] += T̄[i, i]
                i == 1 && continue
                h = i - 1
                c = view(cb, (kb + 1):(kb + h))
                q = view(qb, 1:h)
                T11 = view(Tm, 1:h, 1:h)
                for p in 1:h
                    c[p] = conj(V[i, p])
                end
                if rows > i
                    gemv_checked!(fc, one_, view(V, (i + 1):rows, 1:h),
                                  view(V, (i + 1):rows, i), one_, c, nothing, product)
                end
                for p in 1:h
                    q[p] = c[p]
                end
                triangular_checked!(trmv!, true, NoTrans(), false, T11, q, nothing, alg.solve)
                t̄ = view(T̄, 1:h, i)
                tb[i] -= dotc(q, t̄, Reference())
                for p in 1:h
                    q[p] = -conj(t) * t̄[p]
                end
                for col in 1:h, r in 1:col
                    T̄[r, col] += q[r] * conj(c[col])
                end
                triangular_checked!(trmv!, true, fc, false, T11, q, nothing, alg.solve)
                if rows > i
                    gemv_checked!(NoTrans(), one_, view(V, (i + 1):rows, 1:h), q, one_,
                                  view(G, (j0 + i):m, j0 + i - 1), nothing, product)
                end
                ger_checked!(:gerc!, Val(true), one_, view(V, i:rows, i), q,
                             view(G, (j0 + i - 1):m, j0:(j0 + h - 1)), update)
            end
        end
        # h. The panel, its columns to the right ending at j1.
        qr_reverse_columns!(F, tau, tb, j0 - 1, S, G, u, z, y, j1, j0, j1, m, panel)
        j0 -= nb
    end
    return nothing
end

# The buffers of a block of the blocked pullback, each at a 64-byte
# boundary: V (rows × kb), T and its cotangent (kb × kb), X and Y (right ×
# kb), the cotangent of V (rows × kb), the vectors of the cotangents of tau
# (kb), of the scalars of tau and c (2 kb) and of q (kb), and the workspace
# of the products.
@inline function qr_pullback_buffers(::Type{T}, ws::Workspace, rows::Int, kb::Int,
                                     right::Int) where {T}
    V, r1 = pullback_buffer(T, ws, rows, kb)
    Tm, r2 = pullback_buffer(T, r1, kb, kb)
    T̄, r3 = pullback_buffer(T, r2, kb, kb)
    X, r4 = pullback_buffer(T, r3, right, kb)
    Y, r5 = pullback_buffer(T, r4, right, kb)
    V̄, r6 = pullback_buffer(T, r5, rows, kb)
    tb, r7 = pullback_vector(T, r6, kb)
    cb, r8 = pullback_vector(T, r7, 2kb)
    qb, r9 = pullback_vector(T, r8, kb)
    return (V, Tm, T̄, X, Y, V̄, tb, cb, qb, r9)
end

# A vector of `len` elements of T at the first 64-byte boundary of the
# workspace, and the rest of the workspace after it.
@inline function pullback_vector(::Type{T}, ws::Workspace, len::Int) where {T}
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    bytes = view(ws, (offset + 1):(offset + len * sizeof(T)))
    return (view(reinterpret(T, bytes), 1:len),
            view(ws, (offset + len * sizeof(T) + 1):lastindex(ws)))
end

check_geqrf_pullback_algorithm(alg::Union{Reference,Unblocked,Blocked}, A::AbstractMatrix) =
    check_geqrf_algorithm(alg, A)
check_geqrf_pullback_algorithm(alg::Algorithm, ::AbstractMatrix) =
    throw_algorithm(:geqrf_pullback!, alg)

"""
    geqrf_pullback_workspace_size(T, m, n[, alg]) -> Int

The bytes of workspace of `geqrf_pullback!` for `m × n` factors and the
compute type `T`: the matrices `S` and `G` of `m n` elements of `T` and the
vectors `u` of `m` and `z` and `y` of `n` elements, each at a 64-byte
boundary, and for a [`Blocked`](@ref) algorithm the largest buffers of a
block, `V` and `V̄` of `rows × kb`, `T` and `T̄` of `kb × kb`, `X` and `Y`
of `right × kb` and vectors of `4 kb` elements, with the workspace of
its `gemm!` calls. The rules of [`gemm_pullback_workspace_size`](@ref)
apply, with the algorithms of `geqrf_pullback!`.
"""
function geqrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer,
                                       alg::Algorithm=default_geqrf(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:geqrf_pullback_workspace_size, m, n)
    alg = resolve_factorization(geqrf!, alg, T)
    check_geqrf_pullback_algorithm(alg, NoElements{T}())
    total = 2 * (bytes_product(m, n, sizeof(T)) + 63) + (Int128(m) * sizeof(T) + 63) +
            2 * (Int128(n) * sizeof(T) + 63)
    alg isa Blocked && (total += qr_block_bytes(T, Int(m), Int(n), alg))
    total <= typemax(Int) || throw_workspace_dims(:geqrf_pullback_workspace_size, m, n)
    return Int(total)
end

# The largest workspace of a block of the blocked pullback: its buffers
# (`qr_pullback_buffers`) and the workspace of its products.
function qr_block_bytes(::Type{T}, m::Int, n::Int, alg::Blocked) where {T}
    k = min(m, n)
    bytes = Int128(0)
    j0 = 1
    while j0 <= k && k - j0 + 1 > alg.crossover
        j1 = min(j0 + alg.nb - 1, k)
        kb, rows, right = j1 - j0 + 1, m - j0 + 1, n - j1
        elements = 2 * Int128(rows) * kb + 2 * Int128(kb) * kb + 2 * Int128(right) * kb + 4kb
        total = elements * sizeof(T) + 9 * 63
        if right > 0
            u = alg.update
            total += max(gemm_workspace_size(T, right, kb, rows, u),
                         gemm_workspace_size(T, rows, right, kb, u),
                         gemm_workspace_size(T, kb, kb, right, u),
                         gemm_workspace_size(T, rows, kb, right, u))
        end
        bytes = max(bytes, total)
        j0 = j1 + 1
    end
    return bytes
end

@noinline throw_geqrf_pullback_dims(sf, nt, sfb, ntb) =
    throw(DimensionMismatch("geqrf_pullback!: F has size $(sf[1]) × $(sf[2]), tau has " *
                            "length $nt, F̄ has size $(sfb[1]) × $(sfb[2]) and τ̄ has length " *
                            "$ntb; F̄ must have the size of F and tau and τ̄ min(m, n) " *
                            "elements"))

default_algorithm(::typeof(geqrf_pullback!), ::AbstractMatrix, ::AbstractVector,
                  ::AbstractMatrix, ::AbstractVector) = Reference()
default_algorithm(::typeof(geqrf_pullback!), ::AbstractMatrix{T}, ::AbstractVector{T},
                  ::AbstractMatrix{T}, ::AbstractVector{T}) where {T<:BlasFloat} =
    default_geqrf(T)
array_kinds(::typeof(geqrf_pullback!)) = (:matrix, :vector, :matrix, :vector)
