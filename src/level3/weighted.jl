"""
    InnerBLAS.gemmw!(transA, transB, α, A, d, B, β, C, ws[, alg]) -> C

The diagonal-weighted product `C = α*op(A)*Diagonal(d)*op(B) + β*C`, where
`op(A)` is `m × k`, `d` has length `k`, `op(B)` is `k × n` and `C` is
`m × n`, for weighted least squares, quadrature and weighted overlaps. The
weights may be negative or complex; no square roots are taken. The compute
type `T` is the promotion of the element types of `A`, `d`, `B` and `C`, as
for every array argument, and each weight converts to it, a real weight to
`real(T)`.

The product is the weighted copy `W[p, j] = d[p]*op(B)[p, j]`, each element
the product `scale(d[p], op(B)[p, j])` of the compute type rounded once, in
a `k × n` matrix of the compute type in the workspace, followed by
[`gemm!`](@ref)`(transA, 'N', α, A, W, β, C)` with the algorithm `alg`: each
element of `C` has the bits of these operations, and the error bound of
`gemm!` with one more rounding for the weights, two for a complex type
([`rounding_depth`](@ref)`(gemmw!, alg, T, m, n, k)`). The contract of
`gemm!` holds otherwise: `β == 0` does not read `C`, `α == 0` or `k == 0`
reads neither `A`, `d` nor `B`. Where `gemm!` would run its packed driver
on `W`, with `Packed` and with a `BySize` that packs, the packed blocks are
filled with the elements of `W` as they are computed, so `W` is not formed
and the bits do not change. The workspace `ws`, of at least
[`gemmw_workspace_size`](@ref)`(T, m, n, k, alg)` bytes, holds `W` and the
workspace of `gemm!`; it is required, must be exclusive to the call and
must not alias the arrays. `alg` is an algorithm of `gemm!`: `Reference()`,
`Widened{F}(Reference())`, `Widened{F}(Fast())`, `Unpacked`,
`Packed`, `BySize` or [`Fast`](@ref), a call without it runs [`Fast`](@ref), and the reproducible default is
[`default_algorithm(gemmw!, A, d, B, C)`](@ref default_algorithm); the
tiled algorithms compute in the element type of the matrices and raise an
`ArgumentError` for weights whose type would widen it.

Raises a `DimensionMismatch` unless the sizes fit, and the errors of
`gemm!`, with a workspace of fewer bytes than the query.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function gemmw!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
                d::AbstractVector, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                ws::Workspace)
    a = plain_scalar(:gemmw!, :α, α, A, d, B, C)
    b = plain_scalar(:gemmw!, :β, β, A, d, B, C)
    return gemmw!(transA, transB, a, A, d, B, b, C, ws, plain_algorithm(gemmw!, A, d, B, C))
end
function gemmw!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
                d::AbstractVector, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                ws::Workspace, alg::Algorithm)
    policy = reference_precision(alg)
    check_arrays(:gemmw!, A, d, B, C)
    fa = op_flag(transA, eltype(A))
    fb = op_flag(transB, eltype(B))
    m, n, k = check_gemmw_dims(fa, fb, A, d, B, C)
    T = compute_type(policy, A, d, B, C)
    alg = policy isa Fast ? fast_tiles(policy, default_algorithm(gemmw!, A, d, B, C), T) : policy
    check_weighted_algorithm(:gemmw!, alg, d, A, B, C)
    check_weight_type(:gemmw!, alg, T, A, d)
    check_weights(:gemmw!, T, d)
    check_result_type(:gemmw!, T, C, :C)
    αT = convert_scalar(:gemmw!, :α, T, α)
    βT = convert_scalar(:gemmw!, :β, T, β)
    # Fast promises the type-only workspace size even when mixed operands select Reference.
    check_workspace(:gemmw!, ws, gemmw_workspace_size(T, m, n, k, policy))
    (m == 0 || n == 0) && return C
    if k == 0 || exact_zero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve A B C ws begin
        a, b, c = canonical_matrix(A), canonical_matrix(B), canonical_matrix(C)
        if alg isa Packed
            weighted_gemm!(T, fb, transA, αT, a, d, b, k, n, βT, c, ws, alg)
        else
            W, rest = workspace_buffer(T, ws, k, n)
            if alg isa BySize && (packs(alg, fa, NoTrans(), m, n, k) ||
                                  packs_strided(alg, rest, a, W, c, m, n, k))
                # The packed driver that gemm! would take on W packs the
                # weighted elements directly.
                weighted_gemm!(T, fb, transA, αT, a, d, b, k, n, βT, c, rest, alg.packed)
            else
                weighted_copy!(W, d, fb, b, k, n)
                gemm!(transA, 'N', αT, a, W, βT, c, rest, alg)
            end
        end
    end
    return C
end

"""
    InnerBLAS.syrkw!(uplo, trans, α, A, d, β, C, ws[, alg]) -> C
    InnerBLAS.herkw!(uplo, trans, α, A, d, β, C, ws[, alg]) -> C

The diagonal-weighted rank-k updates of the triangle `uplo` of `C`:
`α*A*Diagonal(d)*transpose(A) + β*C` for `trans = 'N'` and
`α*transpose(A)*Diagonal(d)*A + β*C` for `trans = 'T'` with `syrkw!`, and
the same with adjoints, `'N'` and `'C'`, with `herkw!`, whose weights `d`,
`α` and `β` are real and which writes a real diagonal. `op(A)` is `n × k`,
`d` has length `k` and `C` is `n × n`; a real element type accepts `'T'` and
`'C'` for both kernels. The compute type `T` is the promotion of the
element types of `A`, `d` and `C`; a real weight converts to `real(T)` and
a complex weight, which `syrkw!` accepts for a complex `T`, to `T`.

The update is the weighted copy `W = Diagonal(d)*op(A)ᵀ` (`op(A)ᴴ` for
`herkw!`), each element `scale(d[p], a)` rounded once, in the workspace,
followed by [`gemmt!`](@ref)`(uplo, ·, 'N', α, A, W, β, C)` with the
algorithm `alg`, with the bits of these operations and the error bound of
`gemmt!` with one more rounding, two for a complex type
([`rounding_depth`](@ref)`(syrkw!, alg, T, n, k)`). Only the triangle is
written; `β == 0` does not read `C`, `α == 0` or `k == 0` reads neither
`A` nor `d`. With `Packed` and with a `BySize` that packs, the packed blocks
are filled with the elements of `W` as they are computed, with the same
bits, and `W` is not formed. The workspace, of at least
[`syrkw_workspace_size`](@ref)`(T, n, k, alg)` bytes, is required. `alg`
is `Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`,
`Unpacked`, `Packed`, `BySize` or [`Fast`](@ref); the widened tiled
algorithms of `gemmt!` raise an `ArgumentError`. A call without it runs [`Fast`](@ref), and the reproducible default is
[`default_algorithm(syrkw!, A, d, C)`](@ref default_algorithm); the tiled
algorithms compute in the element type of the matrices and raise an
`ArgumentError` for weights whose type would widen it.

Raises a `DimensionMismatch` unless the sizes fit, an `ArgumentError` for
complex weights of `herkw!` or of a real compute type, and the errors of `gemmt!`.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function syrkw!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                d::AbstractVector, β::Number, C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:syrkw!, :α, α, A, d, C)
    b = plain_scalar(:syrkw!, :β, β, A, d, C)
    return syrkw!(uplo, trans, a, A, d, b, C, ws, plain_algorithm(syrkw!, A, d, C))
end
function syrkw!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                d::AbstractVector, β::Number, C::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
    return weighted_rank_k!(:syrkw!, Val(false), uplo_flag(uplo), trans, α, A, d, β, C, ws,
                            alg)
end
function herkw!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                d::AbstractVector, β::Number, C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:herkw!, :α, α, A, d, C)
    b = plain_scalar(:herkw!, :β, β, A, d, C)
    return herkw!(uplo, trans, a, A, d, b, C, ws, plain_algorithm(herkw!, A, d, C))
end
function herkw!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                d::AbstractVector, β::Number, C::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
    return weighted_rank_k!(:herkw!, Val(true), uplo_flag(uplo), trans, α, A, d, β, C, ws,
                            alg)
end

@doc (@doc syrkw!) herkw!

const WeightedRankKKernel = Union{typeof(syrkw!),typeof(herkw!)}

function weighted_rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, trans::AbstractChar,
                          α::Number, A::AbstractMatrix, d::AbstractVector, β::Number,
                          C::AbstractMatrix, ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    check_arrays(kernel, A, d, C)
    fa = rank_k_flag(kernel, herm, trans, eltype(A))
    n, k = check_weighted_rank_k_dims(kernel, fa, A, d, C)
    herm === Val(true) && eltype(d) <: Complex && throw_complex_weights(kernel)
    check_weighted_algorithm(kernel, alg, d, A, C)
    T = compute_type(alg, A, d, C)
    check_weight_type(kernel, alg, T, A, d)
    check_weights(kernel, T, d)
    check_result_type(kernel, T, C, :C)
    αT = product_scalar(kernel, :α, T, α, herm)
    βT = product_scalar(kernel, :β, T, β, herm)
    check_workspace(kernel, ws, syrkw_workspace_size(T, n, k, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if k == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uplo, C, βT, n)
        return C
    end
    # The second factor op(A)ᵀ or op(A)ᴴ, k × n, weighted by rows; for
    # op(A) = Aᴴ it is A itself.
    fw = h === Val(true) ? (fa isa NoTrans ? ConjTrans() : NoTrans()) :
         (fa isa NoTrans ? Trans() : NoTrans())
    uc = uplo isa Upper ? 'U' : 'L'
    ta = fa isa NoTrans ? 'N' : (h === Val(true) ? 'C' : 'T')
    GC.@preserve A C ws begin
        a, c = canonical_matrix(A), canonical_matrix(C)
        if alg isa Packed
            weighted_gemmt!(T, fw, uc, ta, αT, a, d, k, n, βT, c, ws, alg)
        else
            W, rest = workspace_buffer(T, ws, k, n)
            if alg isa BySize && rank_k_packs(alg, fa, n, k)
                # The packed driver that gemmt! would take on W packs the
                # weighted elements directly.
                weighted_gemmt!(T, fw, uc, ta, αT, a, d, k, n, βT, c, rest, alg.packed)
            else
                weighted_copy!(W, d, fw, a, k, n)
                gemmt!(uc, ta, 'N', αT, a, W, βT, c, rest, alg)
            end
        end
        h === Val(true) && real_diagonal!(c, n)
    end
    return C
end

# The dimensions of the weighted products, checked.
function check_gemmw_dims(fa::OpFlag, fb::OpFlag, A::AbstractMatrix, d::AbstractVector,
                          B::AbstractMatrix, C::AbstractMatrix)
    m, k = op_size(fa, A)
    kb, n = op_size(fb, B)
    (kb == k && vector_length(d) == k && size(C) == (m, n)) ||
        throw_weighted_dims(:gemmw!, (m, k), vector_length(d), (kb, n), size(C))
    return m, n, k
end
function check_weighted_rank_k_dims(kernel::Symbol, fa::OpFlag, A::AbstractMatrix,
                                    d::AbstractVector, C::AbstractMatrix)
    n, k = op_size(fa, A)
    vector_length(d) == k || throw(DimensionMismatch(
        "$kernel: d has length $(vector_length(d)), expected $k"))
    size(C) == (n, n) || throw(DimensionMismatch(
        "$kernel: C has size $(size(C)), expected ($n, $n)"))
    return n, k
end
@noinline throw_weighted_dims(kernel::Symbol, sa, nd, sb, sc) =
    throw(DimensionMismatch("$kernel: op(A) has size $(sa[1]) × $(sa[2]), d has length " *
                            "$nd, op(B) has size $(sb[1]) × $(sb[2]), C has size " *
                            "$(sc[1]) × $(sc[2])"))
# The weights take part in the promotion that gives the compute type T, as
# every array argument does, and each converts to T, a real weight to
# real(T). A complex weight needs a complex T.
function check_weights(kernel::Symbol, ::Type{T}, d::AbstractVector) where {T}
    T <: Real && eltype(d) <: Complex && throw_complex_weights(kernel)
    return nothing
end
# The tiled algorithms compute in the element type of the matrices, so their
# weights must not widen it: weights of that type, of its real type or of a
# narrower one.
check_weight_type(kernel::Symbol, ::Algorithm, ::Type{T}, A::AbstractMatrix,
                  d::AbstractVector) where {T} = nothing
function check_weight_type(kernel::Symbol, ::Union{Unpacked,Packed,BySize}, ::Type{T},
                           A::AbstractMatrix, d::AbstractVector) where {T}
    T === eltype(A) || throw_weight_type(kernel, eltype(d), eltype(A))
    return nothing
end
@noinline throw_weight_type(kernel::Symbol, D::Type, M::Type) =
    throw(ArgumentError("$kernel: weights of element type $D widen the compute type of " *
                        "matrices of element type $M, in which the tiled algorithms compute; " *
                        "use Reference() or Widened"))

@noinline throw_complex_weights(kernel::Symbol) =
    throw(ArgumentError("$kernel: the weights must be real for a Hermitian update or a " *
                        "real compute type"))

# The algorithms of the composed products.
check_weighted_algorithm(kernel::Symbol, alg::ReferenceAlgorithm, arrays::AbstractArray...) =
    check_reference_elements(alg, arrays...)
check_weighted_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                         arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_weighted_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize}, d::AbstractVector,
                         A::AbstractMatrix, rest::AbstractMatrix...) = check_vectorized(kernel, A, rest...)
check_weighted_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

# W[p, j] = d[p] * op(M)[p, j], op of the flag, each in the compute type of W
# and rounded once by `scale`.
function weighted_copy!(W::AbstractMatrix{T}, d::AbstractVector, flag::OpFlag,
                        M::AbstractMatrix, k::Int, n::Int) where {T}
    @inbounds for j in 1:n, p in 1:k
        W[p, j] = weighted_element(T, d, flag, M, p, j)
    end
    return nothing
end
Base.@propagate_inbounds function weighted_element(::Type{T}, d::AbstractVector,
                                                   flag::OpFlag, M::AbstractMatrix, p::Int,
                                                   j::Int) where {T}
    # Convert before conjugating: a narrow signed integer cannot negate its
    # smallest value, which the compute type holds.
    b = flag isa NoTrans ? convert(T, M[p, j]) : op_conj(flag, convert(T, M[j, p]))
    return scale(convert_weight(T, d[p]), b)
end

# The weighted copy as a matrix whose elements are computed when they are
# read, by `weighted_element`, for the packed drivers, which pack it element
# by element: the packed blocks hold the elements of the copy, so the bits do
# not change, and the copy is not made.
struct WeightedOperand{T,F<:OpFlag,D<:AbstractVector,M<:AbstractMatrix} <: AbstractMatrix{T}
    d::D
    flag::F
    M::M
    k::Int
    n::Int
end
WeightedOperand{T}(d::D, flag::F, M::X, k::Int, n::Int) where {T,F,D,X} =
    WeightedOperand{T,F,D,X}(d, flag, M, k, n)
Base.size(W::WeightedOperand) = (W.k, W.n)
# The products on the weighted operand, built here from a flag of a concrete
# type: a caller whose flag is a union of flag types splits the call on it,
# where a union of operands built before the call would be boxed.
@noinline weighted_gemm!(::Type{T}, fb::OpFlag, transA::AbstractChar, α, A::AbstractMatrix,
                         d::AbstractVector, B::AbstractMatrix, k::Int, n::Int, β,
                         C::AbstractMatrix, ws::Workspace, alg::Algorithm) where {T} =
    gemm!(transA, 'N', α, A, WeightedOperand{T}(d, fb, B, k, n), β, C, ws, alg)
@noinline weighted_gemmt!(::Type{T}, fw::OpFlag, uc::Char, ta::Char, α, A::AbstractMatrix,
                          d::AbstractVector, k::Int, n::Int, β, C::AbstractMatrix,
                          ws::Workspace, alg::Algorithm) where {T} =
    gemmt!(uc, ta, 'N', α, A, WeightedOperand{T}(d, fw, A, k, n), β, C, ws, alg)
Base.@propagate_inbounds Base.getindex(W::WeightedOperand{T}, p::Int, j::Int) where {T} =
    weighted_element(T, W.d, W.flag, W.M, p, j)
@inline convert_weight(::Type{T}, w::Real) where {T} = convert(real(T), w)
@inline convert_weight(::Type{T}, w::Complex) where {T} = convert(T, w)

"""
    gemmw_workspace_size(T, m, n, k[, alg]) -> Int
    syrkw_workspace_size(T, n, k[, alg]) -> Int

The bytes of workspace of `gemmw!`, and of `syrkw!` and `herkw!`, in the
compute type `T`: the weighted copy of `k n` elements of `T` at a 64-byte
boundary, and after it the workspace of `gemm!` for `m × n` with inner
dimension `k` (`gemm_workspace_size`), or of `gemmt!` for order `n` and
inner dimension `k` (`gemmt_workspace_size`); for `Packed`, which forms no
copy, the workspace of `gemm!` or `gemmt!` alone. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default
algorithm for arrays of element type `T`. With a widened reference algorithm, passing the common storage type sizes
the intermediate in the promoted compute type. Negative dimensions, a byte count
above `typemax(Int)` and an algorithm that the kernel rejects raise an
`ArgumentError`.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function gemmw_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                              alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0 && k >= 0) ||
        throw_named_workspace_dims(:gemmw_workspace_size, :m => m, :n => n, :k => k)
    check_weighted_algorithm(:gemmw!, alg, NoElements{T}())
    S = widened(alg, T)
    alg isa Packed && return gemm_workspace_size(S, m, n, k, alg)
    total = intermediate_bytes(S, k, n) + gemm_workspace_size(S, m, n, k, alg)
    total <= typemax(Int) ||
        throw_named_workspace_dims(:gemmw_workspace_size, :m => m, :n => n, :k => k)
    return Int(total)
end
function syrkw_workspace_size(::Type{T}, n::Integer, k::Integer,
                              alg::Algorithm=plain_algorithm()) where {T}
    (n >= 0 && k >= 0) ||
        throw_named_workspace_dims(:syrkw_workspace_size, :n => n, :k => k)
    check_weighted_algorithm(:syrkw!, alg, NoElements{T}())
    S = widened(alg, T)
    alg isa Packed && return gemmt_workspace_size(S, n, k, alg)
    total = intermediate_bytes(S, k, n) + gemmt_workspace_size(S, n, k, alg)
    total <= typemax(Int) ||
        throw_named_workspace_dims(:syrkw_workspace_size, :n => n, :k => k)
    return Int(total)
end
@doc (@doc gemmw_workspace_size) syrkw_workspace_size

default_algorithm(::typeof(gemmw!), ::AbstractMatrix, ::AbstractVector, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
# The default of gemm! for matrices of one BLAS type with weights of that
# type or of its real type, and the reference otherwise.
default_algorithm(::typeof(gemmw!), A::AbstractMatrix{T}, d::AbstractVector,
                  B::AbstractMatrix{T}, C::AbstractMatrix{T}) where {T<:BlasFloat} =
    eltype(d) === T || eltype(d) === real(T) ? default_gemm(T) : Reference()
default_algorithm(::WeightedRankKKernel, ::AbstractMatrix, ::AbstractVector,
                  ::AbstractMatrix) = Reference()
default_algorithm(::WeightedRankKKernel, A::AbstractMatrix{T}, d::AbstractVector,
                  C::AbstractMatrix{T}) where {T<:BlasFloat} =
    eltype(d) === T || eltype(d) === real(T) ? default_gemm(T) : Reference()
array_kinds(::typeof(gemmw!)) = (:matrix, :vector, :matrix, :matrix)
array_kinds(::WeightedRankKKernel) = (:matrix, :real_vector, :matrix)

# The depth: that of the product with one more rounding, of the weights.
rounding_depth(::typeof(gemmw!), alg::Algorithm, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} =
    rounding_depth(gemm!, alg, T, m, n, k) + (k == 0 ? 0 : T <: Complex ? 2 : 1)
rounding_depth(::WeightedRankKKernel, alg::Algorithm, ::Type{T}, n::Integer,
               k::Integer) where {T<:Number} =
    rounding_depth(gemmt!, alg, T, n, k) + (k == 0 ? 0 : T <: Complex ? 2 : 1)
