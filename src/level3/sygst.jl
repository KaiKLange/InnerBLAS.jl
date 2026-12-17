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
`trmm!` for the compute type. `Fast()` resolves the existing default for
the array types for every `itype`, and for arrays of one BLAS element type
from order `HEGST_FAST_ORDER` (96) takes the blocked reduction below,
`Blocked(64, d, d)` with `d` that default or the `bysize` of the policy's
profile; `Widened{F}(Fast())` selects the widened reference composition.
A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(hegst!, A, B)`](@ref default_algorithm), that of
`gemm!`. The workspace, of at least
[`hegst_workspace_size`](@ref)`(T, itype, n, alg)` bytes, holds `Y` and the
workspace of `trsm!` or `trmm!`; it is required and must be exclusive to
the call.
The depth is that of the two calls
([`rounding_depth`](@ref)`(hegst!, alg, T, itype, n)`).

`alg = Blocked(nb, update, solve)` is the blocked reduction of LAPACK's
`hegst`, an explicit choice with other bits, about half the
multiplications and an intermediate of `nb × nb` elements: the triangle of
`A` is taken in blocks of `nb` columns (`'L'`) or rows (`'U'`) in
increasing order, each diagonal block reduced by the composition above with
the algorithm `solve`, with its bits and its `Y` in the compute type of
`solve`, and the block beside it, for `itype == 1` the rows or
columns after it, by [`trsm!`](@ref) with its diagonal block of the factor
and `solve`, [`hemm!`](@ref) with `-1/2` and the reduced diagonal block,
[`her2k!`](@ref) with `-1` into the trailing triangle, `hemm!` again and
`trsm!` with the trailing factor, each with the algorithm `update` for
`hemm!` and `her2k!`; for `itype == 2` and `3` the block's rows or columns
before it take the products of LAPACK with [`trmm!`](@ref) and `1/2` before
the reduction of the diagonal block. `sygst!` takes transposes, `symm!`
and `syr2k!`. The other calls work in place on `A`, so each of their
stores rounds to the element type of `A`, and the bits are those of the
composition; `panel` is ignored. An integer compute type, which cannot hold
the halves, raises an `ArgumentError` before any write. The depth adds those of the calls along
the path of an element, including one `her2k!` per earlier block.

Raises an `ArgumentError` for an `itype` other than 1, 2 or 3, an invalid
flag or algorithm, or a workspace of fewer bytes than the query, a
`DimensionMismatch` unless `A` and `B` are square of one order, and the
errors of `trsm!` and `trmm!`.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function hegst!(itype::Integer, uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix,
                ws::Workspace, alg::Algorithm=plain_algorithm(hegst!, A, B))
    return reduce_generalized!(:hegst!, Val(true), itype, uplo_flag(uplo), A, B, ws, alg)
end
function sygst!(itype::Integer, uplo::AbstractChar, A::AbstractMatrix, B::AbstractMatrix,
                ws::Workspace, alg::Algorithm=plain_algorithm(sygst!, A, B))
    return reduce_generalized!(:sygst!, Val(false), itype, uplo_flag(uplo), A, B, ws, alg)
end

@doc (@doc hegst!) sygst!

const GeneralizedKernel = Union{typeof(sygst!),typeof(hegst!)}

function reduce_generalized!(kernel::Symbol, herm::Val, itype::Integer, uplo::UpLo,
                             A::AbstractMatrix, B::AbstractMatrix, ws::Workspace,
                             alg::Algorithm)
    alg = reference_precision(alg)
    solve = check_itype(kernel, itype)
    check_arrays(kernel, A, B)
    n = check_generalized_dims(kernel, A, B)
    alg = resolve_factorization(hegst!, alg, compute_type(alg, A, B))
    check_generalized_algorithm(kernel, solve, alg, A, B)
    T = compute_type(alg, A, B)
    alg isa Blocked && real(T) <: Union{Integer,ArithmeticInt} && throw_blocked_integer(kernel, T)
    check_result_type(kernel, T, A, :A)
    check_workspace(kernel, ws, hegst_workspace_size(T, itype, n, alg))
    n == 0 && return A
    h = T <: Real ? Val(false) : herm
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve A B ws begin
        a, b = canonical_matrix(A), canonical_matrix(B)
        if alg isa Blocked
            reduce_blocked!(T, solve, h, uplo isa Lower, a, b, ws, n, alg)
        else
            reduce_whole!(T, solve, h, uplo isa Lower, a, b, ws, n, alg)
        end
    end
    return A
end

# The reduction of A of order n by the full matrix Y of its triangle in the
# workspace, two solves or products with the algorithm `alg` on Y, and the
# store of the triangle of Y.
function reduce_whole!(::Type{T}, solve::Bool, h::Val, lower::Bool, A::AbstractMatrix,
                       B::AbstractMatrix, ws::Workspace, n::Int, alg::Algorithm) where {T}
    u = lower ? 'L' : 'U'
    t = h === Val(true) ? 'C' : 'T'
    o = one(real(T))
    Y, rest = workspace_buffer(T, ws, n, n)
    full_triangle!(Y, A, lower, h, n)
    if solve
        # inv(L)*A*inv(Lᴴ) or inv(Uᴴ)*A*inv(U).
        trsm!('L', u, lower ? 'N' : t, 'N', o, B, Y, rest, alg)
        trsm!('R', u, lower ? t : 'N', 'N', o, B, Y, rest, alg)
    else
        # Lᴴ*A*L or U*A*Uᴴ, with the workspace after Y for the packed
        # driver of `trmm!`, which gives the same bits.
        p = triangular_product_algorithm(alg, T)
        trmm!('R', u, lower ? 'N' : t, 'N', o, B, Y, rest, p)
        trmm!('L', u, lower ? t : 'N', 'N', o, B, Y, rest, p)
    end
    store_triangle!(A, Y, lower, h, n)
    return nothing
end

# The blocked reduction of LAPACK's `hegst` in place on the triangle of A,
# by blocks of `nb` columns (lower) or rows (upper) in increasing order. For
# itype 1 and the lower triangle, with the block K and the rows R after it:
# A[K, K] reduced by `reduce_whole!`, A[R, K] = A[R, K] inv(L[K, K])ᴴ,
# A[R, K] -= A[K, K]-products of L[R, K] with -1/2 (`hemm!`), A[R, R] -=
# A[R, K] L[R, K]ᴴ + L[R, K] A[R, K]ᴴ (`her2k!`), the `hemm!` again, and
# A[R, K] = inv(L[R, R]) A[R, K]; the upper triangle takes the transposed
# operations. For itype 2 and 3 the block takes the products with the
# columns P before it first, with 1/2 and the `trmm!` of LAPACK, and then the
# reduction of A[K, K]. `sygst!` takes transposes and `symm!` and `syr2k!`.
function reduce_blocked!(::Type{T}, solve::Bool, h::Val, lower::Bool, A::AbstractMatrix,
                         B::AbstractMatrix, ws::Workspace, n::Int, alg::Blocked) where {T}
    t = h === Val(true) ? 'C' : 'T'
    product = h === Val(true) ? hemm! : symm!
    rank_2k = h === Val(true) ? her2k! : syr2k!
    o = one(real(T))
    half = o / 2
    up, sv = alg.update, alg.solve
    p = solve ? sv : triangular_product_algorithm(sv, T)
    # The diagonal blocks are reduced as by `hegst!` with `sv`, whose
    # intermediate is in the compute type of `sv`.
    D = widened(sv, T)
    for k in 1:alg.nb:n
        kb = min(alg.nb, n - k + 1)
        K = k:(k + kb - 1)
        AK, BK = view(A, K, K), view(B, K, K)
        if solve
            reduce_whole!(D, true, h, lower, AK, BK, ws, kb, sv)
            k + kb <= n || continue
            R = (k + kb):n
            BR = view(B, R, R)
            if lower
                X, L = view(A, R, K), view(B, R, K)
                trsm!('R', 'L', t, 'N', o, BK, X, ws, sv)
                product('R', 'L', -half, AK, L, o, X, ws, up)
                rank_2k('L', 'N', -o, X, L, o, view(A, R, R), ws, up)
                product('R', 'L', -half, AK, L, o, X, ws, up)
                trsm!('L', 'L', 'N', 'N', o, BR, X, ws, sv)
            else
                X, U = view(A, K, R), view(B, K, R)
                trsm!('L', 'U', t, 'N', o, BK, X, ws, sv)
                product('L', 'U', -half, AK, U, o, X, ws, up)
                rank_2k('U', t, -o, X, U, o, view(A, R, R), ws, up)
                product('L', 'U', -half, AK, U, o, X, ws, up)
                trsm!('R', 'U', 'N', 'N', o, BR, X, ws, sv)
            end
        else
            if k > 1
                P = 1:(k - 1)
                BP = view(B, P, P)
                if lower
                    X, L = view(A, K, P), view(B, K, P)
                    trmm!('R', 'L', 'N', 'N', o, BP, X, ws, p)
                    product('L', 'L', half, AK, L, o, X, ws, up)
                    rank_2k('L', t, o, X, L, o, view(A, P, P), ws, up)
                    product('L', 'L', half, AK, L, o, X, ws, up)
                    trmm!('L', 'L', t, 'N', o, BK, X, ws, p)
                else
                    X, U = view(A, P, K), view(B, P, K)
                    trmm!('L', 'U', 'N', 'N', o, BP, X, ws, p)
                    product('R', 'U', half, AK, U, o, X, ws, up)
                    rank_2k('U', 'N', o, X, U, o, view(A, P, P), ws, up)
                    product('R', 'U', half, AK, U, o, X, ws, up)
                    trmm!('R', 'U', t, 'N', o, BK, X, ws, p)
                end
            end
            reduce_whole!(D, false, h, lower, AK, BK, ws, kb, sv)
        end
    end
    return nothing
end

# `true` for itype 1, the solves, and `false` for 2 and 3, the products.
function check_itype(kernel::Symbol, itype::Integer)
    itype == 1 && return true
    (itype == 2 || itype == 3) && return false
    throw_itype(kernel, itype)
end

@noinline throw_blocked_integer(kernel::Symbol, T::Type) =
    throw(ArgumentError("$kernel: Blocked scales its blocks by 1/2, which the integer compute " *
                        "type $T cannot hold; use the default composition"))
@noinline throw_itype(kernel::Symbol, itype) =
    throw(ArgumentError("$kernel: itype must be 1, 2 or 3, got $itype"))
# The order of the square A and B.
function check_generalized_dims(kernel::Symbol, A::AbstractMatrix, B::AbstractMatrix)
    n = size(A, 1)
    (size(A) == (n, n) && size(B) == (n, n)) ||
        throw_generalized_dims(kernel, size(A), size(B))
    return n
end
@noinline throw_generalized_dims(kernel::Symbol, sa, sb) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); both must be square of one order"))

check_generalized_algorithm(kernel::Symbol, ::Bool, alg::ReferenceAlgorithm,
                            arrays::AbstractArray...) = check_reference_elements(alg, arrays...)
check_generalized_algorithm(kernel::Symbol, ::Bool, ::Union{Unpacked,Packed,BySize},
                            arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
function check_generalized_algorithm(kernel::Symbol, solve::Bool, alg::Vectorized,
                                     arrays::AbstractArray...)
    solve && throw_algorithm(kernel, alg)
    return check_vectorized(kernel, arrays...)
end
function check_generalized_algorithm(kernel::Symbol, solve::Bool, alg::Blocked,
                                     arrays::AbstractArray...)
    check_crossover(kernel, alg)
    check_generalized_algorithm(kernel, solve, alg.solve, arrays...)
    alg.solve isa Blocked && throw_algorithm(kernel, alg.solve)
    return check_congruence_algorithm(kernel, alg.update, arrays...)
end
check_generalized_algorithm(kernel::Symbol, ::Bool, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

# Y = the full matrix of the triangle of A, Hermitian with a real diagonal
# for Val(true) and symmetric otherwise, converted to the compute type. Each
# column takes its stored part, contiguous in A, and then its mirrored part
# from a row of A, one element at a time: vectorized, the loads of a row
# were gathers, twice as slow on matrices of `CanonicalMatrix` type.
@eval function full_triangle!(Y::AbstractMatrix{T}, A::AbstractMatrix, lower::Bool,
                              herm::Val, n::Int) where {T}
    @inbounds for j in 1:n
        for i in (lower ? (j:n) : (1:j))
            Y[i, j] = convert(T, A[i, j])
        end
        for i in (lower ? (1:(j - 1)) : ((j + 1):n))
            a = convert(T, A[j, i])
            Y[i, j] = herm === Val(true) ? conj(a) : a
            $(Expr(:loopinfo, (Symbol("llvm.loop.vectorize.enable"), false)))
        end
    end
    herm === Val(true) && real_diagonal!(Y, n)
    return nothing
end

# The triangle of Y into A, each element rounded once, with a real diagonal
# for Val(true), one element at a time: the vectorized loop was slower for
# columns of a few elements.
@eval function store_triangle!(A::AbstractMatrix, Y::AbstractMatrix, lower::Bool,
                               herm::Val, n::Int)
    S = eltype(A)
    @inbounds for j in 1:n
        for i in (lower ? (j:n) : (1:j))
            y = Y[i, j]
            v = i == j && herm === Val(true) ? real(y) : y
            A[i, j] = convert(S, store_value(S, v))
            $(Expr(:loopinfo, (Symbol("llvm.loop.vectorize.enable"), false)))
        end
    end
    return nothing
end

"""
    hegst_workspace_size(T, itype, n[, alg]) -> Int

The bytes of workspace of `hegst!` and `sygst!` for order `n` in the
compute type `T`: the full matrix `Y`, `n²` elements of `T` at a 64-byte
boundary, and after it the larger of the workspaces from the left and from
the right of `trsm!` (`trsm_workspace_size`) for `itype == 1` and of
`trmm!` (`trmm_workspace_size`) for `itype == 2` and `3`. For
[`Blocked`](@ref) there is no `n × n` intermediate: the workspace holds the
reduction of an `nb × nb` diagonal block, with its `Y` in the compute type
of `solve`, and the largest workspace of the
`trsm!` or `trmm!`, `symm!` or `hemm!` and rank-2k calls beside it. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element type `T`.
Negative dimensions, a byte count above `typemax(Int)`, an invalid
`itype` and an algorithm that the kernels reject raise an `ArgumentError`.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function hegst_workspace_size(::Type{T}, itype::Integer, n::Integer,
                              alg::Algorithm=plain_algorithm()) where {T}
    alg = resolve_factorization(hegst!, alg, T)
    alg isa Blocked && return blocked_hegst_workspace_size(T, itype, n, alg)
    solve = check_itype(:hegst!, itype)
    n >= 0 || throw_named_workspace_dims(:hegst_workspace_size, :n => n)
    check_generalized_algorithm(:hegst!, solve, alg, NoElements{T}())
    p = solve ? alg : triangular_product_algorithm(alg, T)
    inner = solve ? max(trsm_workspace_size(T, 'L', n, n, alg),
                        trsm_workspace_size(T, 'R', n, n, alg)) :
            max(trmm_workspace_size(T, 'L', n, n, p), trmm_workspace_size(T, 'R', n, n, p))
    total = intermediate_bytes(T, n, n) + inner
    total <= typemax(Int) || throw_named_workspace_dims(:hegst_workspace_size, :n => n)
    return Int(total)
end

# The blocked reduction: the largest of the workspaces of the diagonal blocks
# and of the calls beside them, at the largest shapes, which bound the
# others.
function blocked_hegst_workspace_size(::Type{T}, itype::Integer, n::Integer,
                                      alg::Blocked) where {T}
    real(T) <: Union{Integer,ArithmeticInt} && throw_blocked_integer(:hegst!, T)
    solve = check_itype(:hegst!, itype)
    n >= 0 || throw_named_workspace_dims(:hegst_workspace_size, :n => n)
    check_generalized_algorithm(:hegst!, solve, alg, NoElements{T}())
    nb = min(alg.nb, n)
    bytes = hegst_workspace_size(widened(alg.solve, T), itype, nb, alg.solve)
    p = solve ? alg.solve : triangular_product_algorithm(alg.solve, T)
    for s in ('L', 'R'), (r, c) in ((n, nb), (nb, n))
        bytes = max(bytes, solve ? trsm_workspace_size(T, s, r, c, p) :
                           trmm_workspace_size(T, s, r, c, p))
    end
    # The products multiply by the diagonal block, of order nb at most: an
    # nb × n block from the left and an n × nb block from the right.
    bytes = max(bytes, symm_workspace_size(T, 'L', nb, n, alg.update),
                symm_workspace_size(T, 'R', n, nb, alg.update))
    return max(bytes, gemmt_workspace_size(T, n, nb, alg.update))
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
    alg = resolve_factorization(hegst!, alg, T)
    alg isa Blocked && return blocked_hegst_depth(alg, T, itype, Int(n))
    side = solve ? rounding_depth(trsm!, alg, T, n) :
           rounding_depth(trmm!, triangular_product_algorithm(alg, T), T, n)
    return checked_depth_sum(side, side)
end

# The blocked reduction: the depths of the calls along the path of an
# element, the reduction of a diagonal block, the two solves or products and
# the two `hemm!` of its block beside the diagonal, and the `her2k!` of every
# block before it.
function blocked_hegst_depth(alg::Blocked, ::Type{T}, itype::Integer, n::Int) where {T}
    solve = itype == 1
    nb = min(alg.nb, n)
    sv = solve ? alg.solve : triangular_product_algorithm(alg.solve, T)
    side = solve ? rounding_depth(trsm!, sv, T, n) : rounding_depth(trmm!, sv, T, n)
    diagonal = rounding_depth(hegst!, alg.solve, T, itype, nb)
    panel = rounding_depth(symm!, alg.update, T, n, nb, nb)
    update = rounding_depth(syr2k!, alg.update, T, n, nb)
    return checked_depth(diagonal + 2 * (Int128(side) + panel) + Int128(cld(n, nb)) * update)
end
