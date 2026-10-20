"""
    InnerBLAS.hegst!(itype, uplo, A, B, ws[, alg]) -> A
    InnerBLAS.sygst!(itype, uplo, A, B, ws[, alg]) -> A

The reduction of the generalized eigenproblem with the Hermitian `A` and
the Cholesky factor in `B` of a positive definite matrix, as
[`potrf!`](@ref) leaves it in the triangle `uplo` (`B = L*Lᴴ` for `'L'`,
`B = Uᴴ*U` for `'U'`), to a standard one, as the LAPACK `hegst`: the
triangle `uplo` of `A` is overwritten with `inv(L)*A*inv(Lᴴ)` or
`inv(Uᴴ)*A*inv(U)` for `itype == 1` (`A x = λ B x`), and with `Lᴴ*A*L` or
`U*A*Uᴴ` for `itype == 2` or `3` (`A B x = λ x`, `B A x = λ x`). `A` is
given by its triangle `uplo` and the other triangle is not read or written;
`hegst!` writes a real diagonal.

`sygst!` takes transposes in place of adjoints, for a real or a complex
symmetric `A`. Its factor represents `B = L*Lᵀ` or `B = Uᵀ*U`, so that the
same reduction of the problem with that `B` results: for a real type this is
the factor of `potrf!` and the two kernels are the same, but for a complex
type it is a factorization with transposes, which `potrf!`, whose factor
gives `L*Lᴴ`, does not compute; with the factor of `potrf!` the complex
`sygst!` does not reduce the problem with that `B`. The diagonal of the
complex result is not made real.

The reduction copies the full matrix of the triangle of `A` into an `n × n`
matrix `Y` of the compute type in the workspace, applies the two
triangular solves of [`trsm!`](@ref) (`itype == 1`: from the left, then
from the right) or the two products of [`trmm!`](@ref) (from the right,
then from the left) to `Y`, and stores the triangle `uplo` of `Y` into `A`
with one rounding. The result has the bits of these calls; it costs twice
the multiplications of the LAPACK reduction, which uses the symmetry of the
intermediate. `alg` is, for `itype == 1`, an algorithm of `trsm!` with the
parameters of `gemm!`: `Reference()`, `Widened{F}(Reference())`,
`Unpacked`, `Packed` or `BySize`; for `itype == 2` and `3`, an algorithm
of `trmm!`, `Reference()`, `Widened{F}(Reference())` or `Vectorized`,
where `Unpacked`, `Packed` and `BySize` select the default algorithm of
`trmm!` for the compute type. `alg` defaults to
[`default_algorithm(hegst!, A, B)`](@ref default_algorithm), that of
`gemm!`. The workspace, of at least
[`hegst_workspace_size`](@ref)`(T, itype, n, alg)` bytes, holds `Y` and the
workspace of `trsm!`; it is required and must be exclusive to the call.
The depth is that of the two calls
([`rounding_depth`](@ref)`(hegst!, alg, T, itype, n)`).

Raises an `ArgumentError` for an `itype` other than 1, 2 or 3, an invalid
flag or algorithm, or a workspace of fewer bytes than the query, a
`DimensionMismatch` unless `A` and `B` are square of one order, and the
errors of `trsm!` and `trmm!`.

A compute type that is not a bits type, such as `BigFloat`, raises an
`ArgumentError` before any write, since the intermediate is kept in the
byte workspace.
"""
function hegst!(itype::Integer, uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix,
                ws::Workspace, alg::Algorithm=default_algorithm(hegst!, A, B))
    return reduce_generalized!(:hegst!, Val(true), itype, uplo_flag(uplo), A, B, ws, alg)
end
function sygst!(itype::Integer, uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix,
                ws::Workspace, alg::Algorithm=default_algorithm(sygst!, A, B))
    return reduce_generalized!(:sygst!, Val(false), itype, uplo_flag(uplo), A, B, ws, alg)
end

@doc (@doc hegst!) sygst!

const GeneralizedKernel = Union{typeof(sygst!),typeof(hegst!)}

function reduce_generalized!(kernel::Symbol, herm::Val, itype::Integer, uplo::UpLo,
                             A::AbstractMatrix, B::AbstractMatrix, ws::Workspace,
                             alg::Algorithm)
    solve = check_itype(kernel, itype)
    check_arrays(kernel, A, B)
    n = size(A, 1)
    (size(A) == (n, n) && size(B) == (n, n)) || throw_generalized_dims(kernel, size(A), size(B))
    check_generalized_algorithm(kernel, solve, alg, A, B)
    T = compute_type(alg, A, B)
    check_result_type(kernel, T, A, :A)
    check_bits_intermediate(kernel, T)
    check_workspace(kernel, ws, hegst_workspace_size(T, itype, n, alg))
    n == 0 && return A
    h = T <: Real ? Val(false) : herm
    lower = uplo isa Lower
    u = lower ? 'L' : 'U'
    t = h === Val(true) ? 'C' : 'T'
    o = one(real(T))
    GC.@preserve ws begin
        Y, rest = gemm3_buffers(T, ws, n, n)
        full_triangle!(Y, A, lower, h, n)
        if solve
            # inv(L)*A*inv(Lᴴ) or inv(Uᴴ)*A*inv(U).
            trsm!('L', u, lower ? 'N' : t, 'N', o, B, Y, rest, alg)
            trsm!('R', u, lower ? t : 'N', 'N', o, B, Y, rest, alg)
        else
            # Lᴴ*A*L or U*A*Uᴴ.
            p = generalized_product_algorithm(alg, T)
            trmm!('R', u, lower ? 'N' : t, 'N', o, B, Y, p)
            trmm!('L', u, lower ? t : 'N', 'N', o, B, Y, p)
        end
        store_triangle!(A, Y, lower, h, n)
    end
    return A
end

# `true` for itype 1, the solves, and `false` for 2 and 3, the products.
function check_itype(kernel::Symbol, itype::Integer)
    itype == 1 && return true
    (itype == 2 || itype == 3) && return false
    throw_itype(kernel, itype)
end

@noinline throw_itype(kernel::Symbol, itype) =
    throw(ArgumentError("$kernel: itype must be 1, 2 or 3, got $itype"))
@noinline throw_generalized_dims(kernel::Symbol, sa, sb) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); both must be square of one order"))

check_generalized_algorithm(kernel::Symbol, ::Bool, ::ReferenceAlgorithm,
                            arrays::AbstractArray...) = nothing
check_generalized_algorithm(kernel::Symbol, ::Bool, ::Union{Unpacked,Packed,BySize},
                            arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
function check_generalized_algorithm(kernel::Symbol, solve::Bool, alg::Vectorized,
                                     arrays::AbstractArray...)
    solve && throw_algorithm(kernel, alg)
    return check_vectorized(kernel, arrays...)
end
check_generalized_algorithm(kernel::Symbol, ::Bool, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

# The algorithm of trmm! for itype 2 and 3.
generalized_product_algorithm(alg::Union{ReferenceAlgorithm,Vectorized}, ::Type) = alg
generalized_product_algorithm(::Union{Unpacked,Packed,BySize}, ::Type{T}) where {T} =
    default_triangular(T)

# Y = the full matrix of the triangle of A, Hermitian with a real diagonal
# for Val(true) and symmetric otherwise, converted to the compute type.
function full_triangle!(Y::AbstractMatrix{T}, A::AbstractMatrix, lower::Bool, herm::Val,
                        n::Int) where {T}
    @inbounds for j in 1:n, i in 1:n
        stored = lower ? i >= j : i <= j
        a = convert(T, stored ? A[i, j] : A[j, i])
        Y[i, j] = stored ? a : herm === Val(true) ? conj(a) : a
    end
    herm === Val(true) && real_diagonal!(Y, n)
    return nothing
end

# The triangle of Y into A, each element rounded once, with a real diagonal
# for Val(true).
function store_triangle!(A::AbstractMatrix, Y::AbstractMatrix, lower::Bool, herm::Val,
                         n::Int)
    S = eltype(A)
    @inbounds for j in 1:n, i in (lower ? (j:n) : (1:j))
        y = Y[i, j]
        A[i, j] = convert(S, i == j && herm === Val(true) ? real(y) : y)
    end
    return nothing
end

"""
    hegst_workspace_size(T, itype, n[, alg]) -> Int

The bytes of workspace of `hegst!` and `sygst!` for order `n` in the
compute type `T`: the full matrix `Y`, `n²` elements of `T` at a 64-byte
boundary, and for `itype == 1` after it the larger of the workspaces of
`trsm!` from the left and from the right (`trsm_workspace_size`). `alg`
defaults to the default algorithm for arrays of element type `T`.
Negative dimensions, a byte count above `typemax(Int)`, an invalid
`itype` and an algorithm that the kernels reject raise an `ArgumentError`.
"""
function hegst_workspace_size(::Type{T}, itype::Integer, n::Integer,
                              alg::Algorithm=default_gemm(T)) where {T}
    solve = check_itype(:hegst!, itype)
    n >= 0 || throw_workspace_dims(:hegst_workspace_size, n, n)
    check_generalized_algorithm(:hegst!, solve, alg, NoElements{T}())
    inner = solve ? max(trsm_workspace_size(T, 'L', n, n, alg),
                        trsm_workspace_size(T, 'R', n, n, alg)) : 0
    total = Int128(n) * n * sizeof(T) + 63 + inner
    total <= typemax(Int) || throw_workspace_dims(:hegst_workspace_size, n, n)
    return Int(total)
end

default_algorithm(::GeneralizedKernel, ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::GeneralizedKernel, A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::GeneralizedKernel) = (:matrix, :matrix)

# The depth: that of the two solves or products of order n.
function rounding_depth(::GeneralizedKernel, alg::Algorithm, ::Type{T}, itype::Integer,
                        n::Integer) where {T<:Number}
    solve = check_itype(:rounding_depth, itype)
    check_dims(n)
    n == 0 && return 0
    solve && return 2 * rounding_depth(trsm!, alg, T, n)
    return 2 * rounding_depth(trmm!, generalized_product_algorithm(alg, T), T, n)
end
