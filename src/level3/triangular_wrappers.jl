# The triangular kernels with the flags taken from the wrappers of
# LinearAlgebra: `UpperTriangular`, `LowerTriangular`, `UnitUpperTriangular`
# and `UnitLowerTriangular`, of a matrix or of its transpose or adjoint, and
# the transpose or adjoint of such a wrapper.

const TriangularWrapper = Union{LinearAlgebra.UpperTriangular,LinearAlgebra.LowerTriangular,
                                LinearAlgebra.UnitUpperTriangular,
                                LinearAlgebra.UnitLowerTriangular}
const TriangularOperand = Union{TriangularWrapper,Transpose{<:Any,<:TriangularWrapper},
                                Adjoint{<:Any,<:TriangularWrapper}}

"""
    unwrap_triangle(A) -> (upper::Bool, flag::OpFlag, unit::Bool, parent)

The flags of a triangular wrapper `A` as arguments of the triangular kernels:
whether the triangle stored in `parent` is the upper one, the operation on
`parent`, and whether the diagonal is a unit one. A wrapper of a transposed
or adjoint matrix stores the other triangle of that matrix. A transpose of
an adjoint, or an adjoint of a transpose, of a complex matrix is the
conjugate without transposition, which the flags do not express; it raises
an `ArgumentError`, as in [`unwrap_op`](@ref).
"""
unwrap_triangle(A::LinearAlgebra.UpperTriangular) = stored_triangle(true, false, parent(A))
unwrap_triangle(A::LinearAlgebra.UnitUpperTriangular) = stored_triangle(true, true, parent(A))
unwrap_triangle(A::LinearAlgebra.LowerTriangular) = stored_triangle(false, false, parent(A))
unwrap_triangle(A::LinearAlgebra.UnitLowerTriangular) = stored_triangle(false, true, parent(A))
function unwrap_triangle(A::Transpose{<:Any,<:TriangularWrapper})
    upper, f, unit, P = unwrap_triangle(parent(A))
    return (upper, compose_op(Trans(), f, eltype(A)), unit, P)
end
function unwrap_triangle(A::Adjoint{T,<:TriangularWrapper}) where {T}
    upper, f, unit, P = unwrap_triangle(parent(A))
    return (upper, compose_op(T <: Real ? Trans() : ConjTrans(), f, T), unit, P)
end

function stored_triangle(upper::Bool, unit::Bool, P::AbstractMatrix)
    f, Q = unwrap_op(P)
    return (f isa NoTrans ? upper : !upper, f, unit, Q)
end

# The operation `outer` applied to `op(Q)`: two equal operations cancel, and
# a transpose of an adjoint of a complex matrix is the conjugate alone.
compose_op(outer::OpFlag, ::NoTrans, ::Type) = outer
compose_op(::Trans, ::Trans, ::Type) = NoTrans()
compose_op(::ConjTrans, ::ConjTrans, ::Type) = NoTrans()
compose_op(::OpFlag, ::OpFlag, ::Type{T}) where {T} =
    T <: Real ? NoTrans() : throw_conjugate_only()

@noinline throw_conjugate_only() =
    throw(ArgumentError("conjugation without transposition is not supported; " *
                        "pass the conjugated matrix instead"))

"""
    InnerBLAS.trsv!(A, x[, ws][, alg]) -> x

The form of [`trsv!`](@ref)`(uplo, trans, diag, A, x[, ws][, alg])` whose flags
come from a triangular wrapper `A` of LinearAlgebra: `UpperTriangular`,
`LowerTriangular`, `UnitUpperTriangular` or `UnitLowerTriangular` of a
matrix `P`, of `transpose(P)` or of `adjoint(P)`, or the transpose or
adjoint of such a wrapper. The call is that of the flag form on `P` with the
triangle that the wrapper stores in `P`, the operation on `P` and the unit
diagonal of the `Unit` wrappers, and gives its bits, with the fast paths of
`P`. A wrapper passed as the matrix of the flag form is an ordinary matrix
instead: its zeros are read as stored, and it takes the loops of
[`Reference`](@ref). A conjugate without transposition, a transpose of an
adjoint of a complex matrix, raises an `ArgumentError`. A call without `alg` runs [`Fast`](@ref). The reproducible default is
the default of the flag form.
"""
function trsv!(A::TriangularOperand, x::AbstractVector,
               alg::Algorithm=plain_algorithm(trsv!, A, x))
    upper, fa, unit, P = unwrap_triangle(A)
    return triangular_checked!(trsv!, upper, fa, unit, P, x, nothing, alg)
end
function trsv!(A::TriangularOperand, x::AbstractVector, ws::Workspace,
               alg::Algorithm=plain_algorithm(trsv!, A, x))
    upper, fa, unit, P = unwrap_triangle(A)
    return triangular_checked!(trsv!, upper, fa, unit, P, x, ws, alg)
end

"""
    InnerBLAS.trmv!(A, x[, ws][, alg]) -> x

Overwrite `x` with `A*x`, taking the triangle, transpose or adjoint, and
unit-diagonal convention from the triangular wrapper `A`. Supported wrappers
and conjugate-only restrictions are the same as [`trsv!`](@ref)`(A, x)`.
Arithmetic, workspace requirements and aliasing follow the flag form of
[`trmv!`](@ref) on the underlying matrix.
"""
function trmv!(A::TriangularOperand, x::AbstractVector,
               alg::Algorithm=plain_algorithm(trmv!, A, x))
    upper, fa, unit, P = unwrap_triangle(A)
    return triangular_checked!(trmv!, upper, fa, unit, P, x, nothing, alg)
end
function trmv!(A::TriangularOperand, x::AbstractVector, ws::Workspace,
               alg::Algorithm=plain_algorithm(trmv!, A, x))
    upper, fa, unit, P = unwrap_triangle(A)
    return triangular_checked!(trmv!, upper, fa, unit, P, x, ws, alg)
end

"""
    InnerBLAS.trsm!(side, α, A, B[, ws][, alg]) -> B

Solve `A*X = α*B` on the left or `X*A = α*B` on the right, overwriting
`B`. The triangular wrapper `A` supplies the stored triangle, operation and
unit-diagonal convention as in [`trsv!`](@ref)`(A, x)`. Arithmetic,
workspace requirements and aliasing follow the flag form of [`trsm!`](@ref)
on the underlying matrix.
"""
function trsm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix)
    a = plain_scalar(:trsm!, :α, α, A, B)
    return trsm!(side, a, A, B, plain_algorithm(trsm!, A, B))
end
function trsm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix,
               alg::Algorithm)
    upper, fa, unit, P = unwrap_triangle(A)
    # The workspace of the task, as in the flag form.
    fast = task_algorithm(alg, P, B)
    if fast isa Fast
        dims = (side, size(B)...)
        takes_task_workspace(trsm!, fast, dims, P, B) &&
            return with_task_workspace(trsm!, fast, eltype(B), dims, side, α, A, B)
    end
    return trsm_checked!(side_flag(side), upper, fa, unit, α, P, B, nothing, alg)
end
function trsm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:trsm!, :α, α, A, B)
    return trsm!(side, a, A, B, ws, plain_algorithm(trsm!, A, B))
end
function trsm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm)
    upper, fa, unit, P = unwrap_triangle(A)
    return trsm_checked!(side_flag(side), upper, fa, unit, α, P, B, ws, alg)
end

"""
    InnerBLAS.trmm!(side, α, A, B[, ws][, alg]) -> B

Overwrite `B` with `α*A*B` on the left or `α*B*A` on the right. The
triangular wrapper `A` supplies the stored triangle, operation and
unit-diagonal convention as in [`trsv!`](@ref)`(A, x)`. Arithmetic,
workspace requirements and aliasing follow the flag form of [`trmm!`](@ref)
on the underlying matrix.
"""
function trmm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix)
    a = plain_scalar(:trmm!, :α, α, A, B)
    return trmm!(side, a, A, B, plain_algorithm(trmm!, A, B))
end
function trmm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix,
               alg::Algorithm)
    upper, fa, unit, P = unwrap_triangle(A)
    # The workspace of the task, as in the flag form.
    fast = task_algorithm(alg, P, B)
    if fast isa Fast
        dims = (side, size(B)...)
        takes_task_workspace(trmm!, fast, dims, P, B) &&
            return with_task_workspace(trmm!, fast, eltype(B), dims, side, α, A, B)
    end
    return trmm_checked!(side_flag(side), upper, fa, unit, α, P, B, nothing, alg)
end
function trmm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:trmm!, :α, α, A, B)
    return trmm!(side, a, A, B, ws, plain_algorithm(trmm!, A, B))
end
function trmm!(side::AbstractChar, α::Number, A::TriangularOperand, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm)
    upper, fa, unit, P = unwrap_triangle(A)
    return trmm_checked!(side_flag(side), upper, fa, unit, α, P, B, ws, alg)
end
