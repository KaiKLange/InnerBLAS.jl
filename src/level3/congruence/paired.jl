"""
    InnerBLAS.sy2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws[, alg]) -> C
    InnerBLAS.he2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws[, alg]) -> C

The paired congruence update of the triangle `uploC` of `C`, the cross
terms of a congruence, such as its tangent `d(Uᴴ A U) = dUᴴ A U + Uᴴ A dU`
for a fixed `A`: for `trans = 'C'` with `he2cong!`,
`α*adjoint(V)*A*U + conj(α)*adjoint(U)*A*V + β*C`, and for `'N'`,
`α*V*A*adjoint(U) + conj(α)*U*A*adjoint(V) + β*C`, with `A` Hermitian and
real `β`; `sy2cong!` takes transposes, `'T'` and `'N'`, and `α` for both
terms, with `A` symmetric. `A` is `m × m` and given by its triangle
`uploA`; `U` and `V` are `m × n` (`'T'`, `'C'`) or `n × m` (`'N'`), and `C`
is `n × n`.

The update is `Y = A*U` (`'T'`, `'C'`) or `X = V*A` (`'N'`) by
[`symm!`](@ref) or [`hemm!`](@ref) into the workspace, and the triangle of
[`syr2k!`](@ref) or [`her2k!`](@ref) on `(V, Y)` or `(X, U)` with the
algorithm `alg`, with the bits of these calls and the sum of their depths;
`he2cong!` writes a real diagonal. The quick paths are those of
`sycong!`. The workspace, of [`sy2cong_workspace_size`](@ref)`(T, trans,
m, n, alg)` bytes, is required. `alg` is an algorithm of `symm!` and
`syr2k!`; a call without it runs [`Fast`](@ref), and the reproducible default is that of `gemm!`.

Raises the errors of `sycong!`, with a `DimensionMismatch` unless `U` and
`V` have the same size.
"""
function sy2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:sy2cong!, :α, α, A, U, V, C)
    b = plain_scalar(:sy2cong!, :β, β, A, U, V, C)
    return sy2cong!(uploC, trans, uploA, a, A, U, V, b, C, ws,
                    plain_algorithm(sy2cong!, A, U, V, C))
end
function sy2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace,
                  alg::Algorithm)
    return paired_congruence!(:sy2cong!, Val(false), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, V, β, C, ws, alg)
end
function he2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:he2cong!, :α, α, A, U, V, C)
    b = plain_scalar(:he2cong!, :β, β, A, U, V, C)
    return he2cong!(uploC, trans, uploA, a, A, U, V, b, C, ws,
                    plain_algorithm(he2cong!, A, U, V, C))
end
function he2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace,
                  alg::Algorithm)
    return paired_congruence!(:he2cong!, Val(true), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, V, β, C, ws, alg)
end

@doc (@doc sy2cong!) he2cong!

const PairedCongruenceKernel = Union{typeof(sy2cong!),typeof(he2cong!)}

function paired_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, α::Number, A::AbstractMatrix, U::AbstractMatrix,
                            V::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Algorithm)
    f = herm === Val(true) ? he2cong! : sy2cong!
    alg, policy = congruence_algorithms(f, alg, A, U, V, C)
    check_arrays(kernel, A, U, V, C)
    fu = congruence_flag(kernel, herm, trans, promote_type(eltype(U), eltype(V)))
    left = !(fu isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C, V)
    check_congruence_algorithm(kernel, alg, A, U, V, C)
    T = compute_type(alg, A, U, V, C)
    check_result_type(kernel, T, C, :C)
    αT = convert_scalar(kernel, :α, T, α)
    βT = product_scalar(kernel, :β, T, β, herm)
    check_workspace(kernel, ws, sy2cong_workspace_size(T, trans, m, n, policy))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uploC, C, βT, n)
        return C
    end
    GC.@preserve A U V C ws begin
        a, u, v, c = canonical_matrix(A), canonical_matrix(U), canonical_matrix(V),
                     canonical_matrix(C)
        Y, rest = congruence_buffers(T, ws, m, n, left)
        ua = uploA isa Upper ? 'U' : 'L'
        uc = uploC isa Upper ? 'U' : 'L'
        product = h === Val(true) ? hemm! : symm!
        rank_2k = h === Val(true) ? her2k! : syr2k!
        o, z = one(real(T)), zero(real(T))
        if left
            product('L', ua, o, a, u, z, Y, rest, alg)
            rank_2k(uc, h === Val(true) ? 'C' : 'T', αT, v, Y, βT, c, rest, alg)
        else
            product('R', ua, o, a, v, z, Y, rest, alg)
            rank_2k(uc, 'N', αT, Y, u, βT, c, rest, alg)
        end
    end
    return C
end

default_algorithm(::PairedCongruenceKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::PairedCongruenceKernel, A::AbstractMatrix{T}, U::AbstractMatrix{T},
                  V::AbstractMatrix{T}, C::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::PairedCongruenceKernel) = (:matrix, :matrix, :matrix, :matrix)

function rounding_depth(f::PairedCongruenceKernel, alg::Algorithm, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return congruence_scale_depth(f, T, n)
    return checked_depth_sum(rounding_depth(symm!, alg, T, m, n, m),
                             rounding_depth(syr2k!, alg, T, n, m))
end

"""
    sy2cong_workspace_size(T, trans, m, n[, alg]) -> Int

The number of bytes of workspace that `sy2cong!` and `he2cong!` with the
algorithm `alg` need for `A` of order `m` and `C` of order `n` in the
compute type `T`: the intermediate of `m n` elements of `T` at a 64-byte
boundary, and after it the larger of the workspaces of the composed `symm!`
(`symm_workspace_size`) and `syr2k!` (`gemmt_workspace_size`). The rules of
[`sycong_workspace_size`](@ref) apply.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                                alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sy2cong_workspace_size, m, n)
    check_congruence_algorithm(:sy2cong!, alg, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    inner = max(symm_workspace_size(T, left ? 'L' : 'R', left ? m : n, left ? n : m, alg),
                gemmt_workspace_size(T, n, m, alg))
    total = intermediate_bytes(T, m, n) + inner
    total <= typemax(Int) || throw_workspace_dims(:sy2cong_workspace_size, m, n)
    return Int(total)
end
