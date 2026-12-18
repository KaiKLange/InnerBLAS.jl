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
`Widened{F}(Reference())`, `Unpacked`, `Packed`, `BySize`, and [`Fast`](@ref).
For arrays of one supported storage type, `Widened{F}` also accepts
`Unpacked`, `Packed` and `BySize`. These algorithms use compute precision
for intermediate arrays. `Widened{F}(Fast())` selects widened tiles when
supported and the widened reference otherwise. The algorithm defaults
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
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve B C̄ ws let B = canonical_matrix(B), C̄ = canonical_matrix(C̄)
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
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve A B̄ ws let A = canonical_matrix(A), B̄ = canonical_matrix(B̄)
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
    return workspace_buffer(T, ws, r, c)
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
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function symm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                                      alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    (m >= 0 && n >= 0) || throw_workspace_dims(:symm_pullback_workspace_size, m, n)
    check_product_pullback_algorithm(:symm_pullback_a!, alg, NoElements{T}())
    S = widened(alg, T)
    k, inner = left ? (m, n) : (n, m)
    kernels = max(gemm_workspace_size(S, k, k, inner, alg),
                  symm_workspace_size(S, side, m, n, alg))
    total = max(intermediate_bytes(S, k, k), intermediate_bytes(S, m, n)) + kernels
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

