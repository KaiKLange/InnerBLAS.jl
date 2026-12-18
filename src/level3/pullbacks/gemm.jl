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
copy, and the copy is transposed back into the output. The last store
rounds if the output has lower precision than the workspace.

The workspace `ws`, of at least [`gemm_pullback_workspace_size`](@ref)`(T,
m, n, k, alg)` bytes, holds that copy and the workspace of `gemm!`; it is
required, must be exclusive to the call and must not alias the arrays. `alg`
is an algorithm of `gemm!`: `Reference()`, `Widened{F}(Reference())`,
`Vectorized`, `Unpacked`, `Packed`, `BySize`, and [`Fast`](@ref).
For arrays of one supported storage type, `Widened{F}` also accepts
`Unpacked`, `Packed` and `BySize`. These algorithms use compute precision
for intermediate arrays. `Widened{F}(Fast())` selects widened tiles when
supported and the widened reference otherwise. The algorithm defaults to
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
            W, rest = workspace_buffer(T, ws, c, r)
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

"""
    gemm_pullback_workspace_size(T, m, n, k[, alg]) -> Int

The bytes of workspace of `gemm_pullback_a!` and `gemm_pullback_b!` for
`op(A)` of size `m × k`, `op(B)` of size `k × n` and the compute type `T`:
for a complex `T`, a matrix of `max(m k, k n)` elements of `T` at a 64-byte
boundary for the transposed output, and after it the largest workspace of
`gemm!` (`gemm_workspace_size`) for the four shapes of the calls, an output
of `m × k` or `k × m` with inner dimension `n` and one of `k × n` or `n × k`
with inner dimension `m`. `alg` defaults to the default algorithm for
arrays of element type `T`. With a widened algorithm, the query accepts the common storage type and
counts intermediate elements in the compute precision. Negative dimensions, a byte count above
`typemax(Int)` and an algorithm that the kernels reject raise an
`ArgumentError`.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function gemm_pullback_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0 && k >= 0) || throw_gemm_pullback_workspace_dims(m, n, k)
    check_gemm_pullback_algorithm(:gemm_pullback_a!, alg, NoElements{T}())
    S = widened(alg, T)
    inner = max(gemm_workspace_size(S, m, k, n, alg), gemm_workspace_size(S, k, m, n, alg),
                gemm_workspace_size(S, k, n, m, alg), gemm_workspace_size(S, n, k, m, alg))
    total = Int128(inner)
    S <: Complex && (total += intermediate_bytes(S, max(m, n), k))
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

default_algorithm(::GemmPullbackKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::GemmPullbackKernel, ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::GemmPullbackKernel) = (:matrix, :matrix, :matrix)

