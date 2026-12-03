# Reference defaults for valid public signatures. Optimized methods specialize
# these signatures on one concrete BLAS element type.
default_algorithm(::Union{typeof(asum),typeof(iamax),typeof(nrm2),typeof(scal!),typeof(fill!)},
                  ::AbstractVector) = Reference()
default_algorithm(::Union{DotKernel,typeof(axpy!),typeof(axpby!),typeof(rot!),typeof(copy!),
                           typeof(swap!)}, ::AbstractVector, ::AbstractVector) = Reference()
default_algorithm(::Union{typeof(trsv!),typeof(trmv!)}, ::AbstractMatrix,
                  ::AbstractVector) = Reference()
default_algorithm(::typeof(gemv!), ::AbstractMatrix, ::AbstractVector,
                  ::AbstractVector) = Reference()
default_algorithm(::GerKernel, ::AbstractVector, ::AbstractVector,
                  ::AbstractMatrix) = Reference()
default_algorithm(::SyrKernel, ::AbstractVector, ::AbstractMatrix) = Reference()
default_algorithm(::Syr2Kernel, ::AbstractVector, ::AbstractVector, ::AbstractMatrix) =
    Reference()
default_algorithm(::SymvKernel, ::AbstractMatrix, ::AbstractVector, ::AbstractVector) =
    Reference()
default_algorithm(::Union{typeof(gemm!),typeof(gemmt!),typeof(syr2k!),typeof(her2k!)},
                  ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::Union{typeof(syrk!),typeof(herk!),typeof(trsm!)}, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::typeof(rotg), ::Number, ::Number) = Reference()

"""
    default_algorithm(kernel, T::Type...) -> Algorithm

The default algorithm of `kernel` for arrays of the element types `T...`,
one per array argument in the order of the kernel's arguments, or one type
for all of them, in which form the pivot vector of `getrf!` and `getrs!`
takes `Int` and the norms of `nrm2_batch!` the real type of `T`. The result
is that of `default_algorithm(kernel, arrays...)` for arrays of these
element types, which depends on the types alone, so a caller can choose an
algorithm, or size a workspace with the default, before it has the arrays:
`default_algorithm(gemm!, Float64)`. A number of types
other than one or the number of array arguments raises an `ArgumentError`,
as does a function without a default algorithm. `rotg`, whose arguments are
numbers, returns `Reference()`.
"""
function default_algorithm(kernel, T::Type, Ts::Type...)
    kinds = array_kinds(kernel)
    # Empty operands exercise ordinary dispatch without allocating matrices
    # or reading data; pivots and real-valued outputs keep their own types.
    types = isempty(Ts) ? map(k -> kind_type(k, T), kinds) : (T, Ts...)
    length(types) == length(kinds) || throw_default_types(kernel, length(kinds), length(types))
    return default_algorithm(kernel, map(no_elements, kinds, types)...)
end

default_algorithm(::typeof(rotg), ::Type, ::Type...) = Reference()

# The kinds of the array arguments of each kernel, in the order of its
# arguments.
array_kinds(kernel) = throw_no_default(kernel)
@noinline throw_no_default(kernel) =
    throw(ArgumentError("default_algorithm: $kernel has no default algorithm"))
array_kinds(::Union{typeof(asum),typeof(iamax),typeof(nrm2),typeof(sumsq),typeof(scal!),
                    typeof(fill!)}) = (:vector,)
array_kinds(::Union{DotKernel,typeof(axpy!),typeof(axpby!),typeof(rot!),typeof(copy!),
                    typeof(swap!)}) = (:vector, :vector)
array_kinds(::Union{typeof(gemv!),SymvKernel}) = (:matrix, :vector, :vector)
array_kinds(::Union{GerKernel,Syr2Kernel}) = (:vector, :vector, :matrix)
array_kinds(::SyrKernel) = (:vector, :matrix)
array_kinds(::Union{typeof(trsv!),typeof(trmv!)}) = (:matrix, :vector)
array_kinds(::Union{typeof(gemm!),SymmKernel,typeof(gemmt!),Rank2kKernel}) =
    (:matrix, :matrix, :matrix)
array_kinds(::Union{typeof(syrk!),typeof(herk!),typeof(trsm!),typeof(trmm!),typeof(potrs!)}) =
    (:matrix, :matrix)
array_kinds(::Union{typeof(potrf!),typeof(trtri!),typeof(potri!)}) = (:matrix,)
array_kinds(::typeof(getrf!)) = (:matrix, :pivots)
array_kinds(::typeof(geqrf!)) = (:matrix, :vector)
array_kinds(::typeof(getrs!)) = (:matrix, :pivots, :matrix)

# A vector of element type T with no elements, the vector form of
# `NoElements`.
struct NoElementsVector{T} <: AbstractVector{T} end
Base.size(::NoElementsVector) = (0,)
Base.getindex(::NoElementsVector, ::Int) = throw(BoundsError())

# The three-dimensional form, for the batches.
struct NoElementsArray3{T} <: AbstractArray{T,3} end
Base.size(::NoElementsArray3) = (0, 0, 0)
Base.getindex(::NoElementsArray3, ::Int, ::Int, ::Int) = throw(BoundsError())

# The element type of an array of the kind `kind` in a call with element
# type `T`: `Int` for pivots and `real(T)` for norms.
kind_type(kind::Symbol, ::Type{T}) where {T} =
    kind === :pivots ? Int : kind === :real_vector ? real(T) : T

no_elements(kind::Symbol, ::Type{T}) where {T} =
    kind === :matrix ? NoElements{T}() :
    kind === :array3 ? NoElementsArray3{T}() : NoElementsVector{T}()

@noinline throw_default_types(kernel, n::Int, k::Int) =
    throw(ArgumentError("default_algorithm: $kernel takes $n arrays; pass one element " *
                        "type for all of them or $n types, got $k"))
