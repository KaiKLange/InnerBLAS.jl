"""
    InnerBLAS.symm!(side, uplo, α, A, B, β, C[, ws][, alg]) -> C
    InnerBLAS.hemm!(side, uplo, α, A, B, β, C[, ws][, alg]) -> C

Overwrite `C` with `α*A*B + β*C` for `side == 'L'` or `α*B*A + β*C` for
`side == 'R'`, where `A` is symmetric (`symm!`, the `symm` of the BLAS) or
Hermitian (`hemm!`, the `hemm`) and given by its triangle `uplo`, `'U'` for
the upper triangle and `'L'` for the lower one. `A` has the order of the
rows (`'L'`) or the columns (`'R'`) of `B` and `C`, which are `m × n`. The
other triangle is not read, and `hemm!` reads only the real part of the
diagonal. `hemm!` for a real element type is `symm!`. `A` must not alias
`B` or `C`.

The product is [`gemm!`](@ref)`('N', 'N', α, M, B, β, C)` or
`gemm!('N', 'N', α, B, M, β, C)` on the dense matrix `M` of the stored
triangle, whose other triangle is the transpose, or the conjugate
transpose with a real diagonal for `hemm!`, with the same algorithm, the
same workspace and the same bits: `M` is a view of `A` that mirrors the
stored triangle in its element access, which the drivers of `gemm!` read
by indexing when they pack it, and the reference kernel of `gemm!` reads
directly. The contract of `gemm!` holds in every other respect: the
compute type, the scalars, `β == 0` without reading `C`, the empty and the
zero quick paths, the reference loops for a `C` without unit-stride
columns, and the algorithms, with [`Packed`](@ref) and the packed driver
of [`BySize`](@ref) needing a workspace of [`symm_workspace_size`](@ref)
bytes, the query of `gemm!` for the product's shape.

Raises a `DimensionMismatch` if `A` is not square of the order of the
side or `B` and `C` differ in size, and an `ArgumentError` for an invalid
`side` or `uplo`, for arrays with offset axes or with element types that
are not concrete, for a complex scalar with a nonzero imaginary part when
`T` is real, for a `C` that cannot hold values of `T`, for an algorithm
that `gemm!` does not accept, and for a workspace of fewer bytes than the
query. `alg` defaults to [`default_algorithm(symm!, A, B, C)`](@ref
default_algorithm), that of `gemm!`.
"""
function symm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix,
               alg::Algorithm=default_algorithm(symm!, A, B, C))
    return symm_checked!(:symm!, Val(false), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         nothing, alg)
end
function symm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm=default_algorithm(symm!, A, B, C))
    return symm_checked!(:symm!, Val(false), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         ws, alg)
end
function hemm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix,
               alg::Algorithm=default_algorithm(hemm!, A, B, C))
    return symm_checked!(:hemm!, Val(true), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         nothing, alg)
end
function hemm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm=default_algorithm(hemm!, A, B, C))
    return symm_checked!(:hemm!, Val(true), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         ws, alg)
end

@doc (@doc symm!) hemm!

const SymmKernel = Union{typeof(symm!),typeof(hemm!)}

"""
    SymmetricView{T,H}(A, upper) <: AbstractMatrix{T}

The dense symmetric (`H == false`) or Hermitian (`H == true`) matrix of the
stored triangle of `A`, `upper` or lower, as a read-only view: an element
of the stored triangle is the element of `A`, an element of the other
triangle the stored element at the transposed position, conjugated for a
Hermitian view, and the diagonal of a Hermitian view is the real part of
the diagonal of `A`. The view has the generic layout, so the drivers of
`gemm!` read it by indexing, and the other triangle of `A` is never read.
"""
struct SymmetricView{T,H,M<:AbstractMatrix{T}} <: AbstractMatrix{T}
    data::M
    upper::Bool
    SymmetricView{T,H}(A::M, upper::Bool) where {T,H,M<:AbstractMatrix{T}} = new{T,H,M}(A, upper)
end
Base.size(S::SymmetricView) = size(S.data)
Base.IndexStyle(::Type{<:SymmetricView}) = IndexCartesian()
Base.@propagate_inbounds function Base.getindex(S::SymmetricView{T,H}, i::Int,
                                                j::Int) where {T,H}
    @boundscheck checkbounds(S, i, j)
    stored = S.upper ? i <= j : i >= j
    a = @inbounds stored ? S.data[i, j] : S.data[j, i]
    H || return a
    i == j && return T(real(a))
    return stored ? a : conj(a)
end

function symm_checked!(kernel::Symbol, herm::Val, left::Bool, uplo::UpLo, α::Number,
                       A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(kernel, A, B, C)
    m, n = size(C)
    k = left ? m : n
    (size(A) == (k, k) && size(B) == (m, n)) || throw_symm_dims(kernel, left, size(A), size(B), size(C))
    check_symm_algorithm(kernel, alg, A, B, C)
    T = compute_type(alg, A, B, C)
    check_result_type(kernel, T, C, :C)
    convert_scalar(kernel, :α, T, α)
    convert_scalar(kernel, :β, T, β)
    alg isa Packed && ws === nothing && throw_symm_workspace(kernel, alg)
    ws === nothing || check_workspace(kernel, ws, gemm_workspace_size(T, m, n, k, alg))
    E = eltype(A)
    h = E <: Real ? Val(false) : herm
    M = SymmetricView{E,h === Val(true)}(A, uplo isa Upper)
    if left
        gemm_checked!(NoTrans(), NoTrans(), α, M, B, β, C, ws, alg)
    else
        gemm_checked!(NoTrans(), NoTrans(), α, B, M, β, C, ws, alg)
    end
    return C
end

@noinline throw_symm_dims(kernel::Symbol, left::Bool, sa, sb, sc) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]), C has size $(sc[1]) × $(sc[2]); A must be " *
                            "square with the " * (left ? "rows" : "columns") *
                            " of B and C, and B and C must have the same size"))
@noinline throw_symm_workspace(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: $(nameof(typeof(alg))) needs a workspace of symm_workspace_size bytes"))

# The algorithms of gemm!, checked under the kernel's name; `Tuned` resolves
# in gemm!.
check_symm_algorithm(::Symbol, ::ReferenceAlgorithm, arrays::AbstractArray...) = nothing
check_symm_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                     arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_symm_algorithm(::Symbol, ::Tuned, arrays::AbstractArray...) = nothing
check_symm_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

"""
    symm_workspace_size(T, side, m, n[, alg]) -> Int

The number of bytes of workspace that `symm!` and `hemm!` with the
algorithm `alg` can use for `B` and `C` of size `m × n` and `A` of the
order of the side `'L'` or `'R'` in the compute type `T`:
[`gemm_workspace_size`](@ref)`(T, m, n, k, alg)` with `k` the order of `A`.
"""
function symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    return gemm_workspace_size(T, m, n, left ? m : n, alg)
end

default_algorithm(::SymmKernel, ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) =
    Reference()
default_algorithm(::SymmKernel, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The depth and the underflow weight of gemm! with the order of A as the
# inner dimension.
rounding_depth(::SymmKernel, alg::Algorithm, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(gemm!, alg, T, m, n, k)
underflow_weight(::SymmKernel, alg::Algorithm, ::Type{T}, α::Number, m::Integer, n::Integer,
                 k::Integer) where {T<:Number} = underflow_weight(gemm!, alg, T, α, m, n, k)
