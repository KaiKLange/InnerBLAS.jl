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
`Reference()`, `Widened{F}(Reference())`, `Unpacked`, `Packed`, `BySize`, and [`Fast`](@ref).
For arrays of one supported storage type, `Widened{F}` also accepts
`Unpacked`, `Packed` and `BySize`. These algorithms use compute precision
for intermediate arrays. `Widened{F}(Fast())` selects widened tiles when
supported and the widened reference otherwise. The algorithm defaults to
that of `gemm!`. With `α == 0`, `A` and `C̄` are not read.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for an
invalid flag, an `α` with a nonzero imaginary part for `herk_pullback!`, an algorithm that the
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
    αT = product_scalar(kernel, :α, T, α, herm)
    βT = convert_scalar(kernel, :β, T, β)
    check_workspace(kernel, ws, syrk_pullback_workspace_size(T, n, k, alg))
    (n == 0 || k == 0) && return Ā
    u = lower ? 'L' : 'U'
    s = fa isa NoTrans ? 'L' : 'R'
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve A Ā ws let A = canonical_matrix(A), Ā = canonical_matrix(Ā)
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
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function syrk_pullback_workspace_size(::Type{T}, n::Integer, k::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    (n >= 0 && k >= 0) ||
        throw_named_workspace_dims(:syrk_pullback_workspace_size, :n => n, :k => k)
    check_product_pullback_algorithm(:syrk_pullback!, alg, NoElements{T}())
    S = widened(alg, T)
    kernels = max(symm_workspace_size(S, 'L', n, k, alg), symm_workspace_size(S, 'R', k, n, alg))
    total = intermediate_bytes(S, n, n) + kernels
    total <= typemax(Int) ||
        throw_named_workspace_dims(:syrk_pullback_workspace_size, :n => n, :k => k)
    return Int(total)
end

@noinline throw_rank_k_pullback_dims(kernel::Symbol, so, sc, sg, sa) =
    throw(DimensionMismatch("$kernel: op(A) has size $(so[1]) × $(so[2]), C̄ has size " *
                            "$(sc[1]) × $(sc[2]), Ā has size $(sg[1]) × $(sg[2]); C̄ must be " *
                            "square of the rows of op(A), and Ā of the size of A, " *
                            "$(sa[1]) × $(sa[2])"))

default_algorithm(::RankKPullbackKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::RankKPullbackKernel, ::AbstractMatrix{T}, ::AbstractMatrix{T},
                  ::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::RankKPullbackKernel) = (:matrix, :matrix, :matrix)

