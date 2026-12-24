"""
    Layout

How a kernel may access the memory of its array arguments: [`UnitStride`](@ref),
[`NonUnitStride`](@ref) or [`GenericLayout`](@ref). An entry point computes the
layout once from the run-time strides and passes it on as a type, so the loops
of each path contain no stride tests.

The type of an array does not always determine its stride: `view(x, 1:1:n)` and
`view(x, 1:2:n)` have the same type and strides 1 and 2. The layout is therefore
a run-time property.
"""
abstract type Layout end

"""
    UnitStride() <: Layout

Strided storage with a first stride of 1 and aligned components
([`components_aligned`](@ref)); the element type is in [`BlasFloat`](@ref)
for [`layout`](@ref) and in [`StorageType`](@ref) for
[`storage_layout`](@ref). A
vector is contiguous; a matrix has contiguous columns and any column stride
(the leading dimension). This is the layout of the fast paths.
"""
struct UnitStride <: Layout end

"""
    NonUnitStride() <: Layout

Strided storage with aligned components and a first stride other than 1,
including negative strides, with the element types of [`UnitStride`](@ref).
Elements are loaded one at a time through their addresses.
"""
struct NonUnitStride <: Layout end

"""
    GenericLayout() <: Layout

Any other array: element types outside [`BlasFloat`](@ref) for
[`layout`](@ref), or outside [`StorageType`](@ref) for
[`storage_layout`](@ref), such as `BigFloat`, arrays without strided storage,
and strided arrays whose components are not aligned. Elements are accessed by indexing only.
"""
struct GenericLayout <: Layout end

"""
    BlasFloat

The element types with strided and unit-stride paths: `Float32`, `Float64`,
`ComplexF32` and `ComplexF64`. Complex data is stored interleaved and is loaded
as vectors of its real type.
"""
const BlasFloat = Union{Float32,Float64,ComplexF32,ComplexF64}
is_blas_type(::Type{T}) where {T} = isconcretetype(T) && T <: BlasFloat

"""
    layout(A::AbstractArray) -> Layout

The layout of one array. An array is strided if it is a `Base.StridedArray`,
the union of dense arrays and strided views, reshapes and reinterpretations of
them. A strided array whose components are not aligned takes the generic
layout ([`components_aligned`](@ref)). An empty array has the layout its type,
strides and address give; kernels return before they access it.
"""
function layout(A::StridedArray{<:BlasFloat})
    is_blas_type(eltype(A)) || return GenericLayout()
    return storage_layout(A)
end
layout(A::AbstractArray) = GenericLayout()

"""
    StorageType

The element types whose storage a vectorized path can address: the IEEE
floating-point types, `Core.BFloat16`, the bit integer types and the complex
types of the IEEE and integer types. Every
component is a primitive of a fixed size, loaded and stored by its address
and converted to the compute type of the path in registers. Which of these
types a path computes on is decided by its algorithm, not by this set.
"""
const StorageType = Union{Base.IEEEFloat,Core.BFloat16,Base.BitInteger,
                          Complex{<:Base.IEEEFloat},Complex{<:Base.BitInteger}}

"""
    storage_layout(A::AbstractArray) -> Layout

The layout of the storage of `A`, independent of the arithmetic of its
element type: `UnitStride()` or `NonUnitStride()` for a strided array with
a concrete element type in [`StorageType`](@ref) and aligned components
([`components_aligned`](@ref)), and `GenericLayout()` otherwise. [`layout`](@ref)
is this layout for the four BLAS types and `GenericLayout()` for every other
type, and gates native vector paths; a path that computes in a
type other than the element type selects its storage access with
`storage_layout`.
"""
function storage_layout(A::StridedArray{T}) where {T<:StorageType}
    isconcretetype(T) || return GenericLayout()
    components_aligned(A) || return GenericLayout()
    return stride(A, 1) == 1 ? UnitStride() : NonUnitStride()
end
storage_layout(A::AbstractArray) = GenericLayout()

"""
    storage_layout(A, B) -> Layout
    storage_layout(A, B, C) -> Layout

The common storage layout of two or three arrays, by the rules of
[`layout`](@ref)`(A, B[, C])`: arrays with different element types take the
generic layout.
"""
function storage_layout(A::AbstractArray, B::AbstractArray)
    eltype(A) === eltype(B) || return GenericLayout()
    return common_layout(storage_layout(A), storage_layout(B))
end
function storage_layout(A::AbstractArray, B::AbstractArray, C::AbstractArray)
    eltype(A) === eltype(B) === eltype(C) || return GenericLayout()
    return common_layout(storage_layout(A), storage_layout(B), storage_layout(C))
end

"""
    kernel_layout(alg, arrays...) -> Layout

The layout that an entry point passes to the kernel of `alg`: [`layout`](@ref)
of the arrays for every algorithm except a widening algorithm over a
vectorized one, `Widened{F}(Vectorized{W,U}())` or over `Streaming`, whose
body computes in `F` and reads the storage of the arrays by
[`storage_layout`](@ref).
"""
@inline kernel_layout(::Algorithm, arrays::AbstractArray...) = layout(arrays...)
@inline kernel_layout(::WidenedVectorized, arrays::AbstractArray...) = storage_layout(arrays...)

"""
    PointerMatrix{T}(p, (ld, n))

The `ld × n` matrix of `T` stored by columns from the address `p`: element
`(i, j)` is at `p + ((i - 1) + (j - 1) ld) sizeof(T)`. It is a dense array of
bits, so a view of it is a strided array with the methods of Base, and it
owns no memory: the caller keeps the memory alive with `GC.@preserve` while
the matrix or a view of it is used. `p` is aligned to the size of the real
components of `T`, so the matrix and its views have aligned components
(`aligned_by_type`). `CanonicalMatrix` is its view of the operand of
a kernel.
"""
struct PointerMatrix{T} <: DenseMatrix{T}
    p::Ptr{T}
    dims::NTuple{2,Int}
end
Base.size(A::PointerMatrix) = A.dims
Base.IndexStyle(::Type{<:PointerMatrix}) = IndexLinear()
# The loads and stores declare the alignment of `T`, as those of an Array.
@inline function Base.getindex(A::PointerMatrix{T}, i::Int) where {T}
    @boundscheck checkbounds(A, i)
    return Core.Intrinsics.pointerref(A.p, i, Base.datatype_alignment(T))
end
@inline function Base.setindex!(A::PointerMatrix{T}, v, i::Int) where {T}
    @boundscheck checkbounds(A, i)
    Core.Intrinsics.pointerset(A.p, convert(T, v)::T, i, Base.datatype_alignment(T))
    return A
end
Base.unsafe_convert(::Type{Ptr{T}}, A::PointerMatrix{T}) where {T} = A.p
Base.elsize(::Type{PointerMatrix{T}}) where {T} = sizeof(T)
Base.strides(A::PointerMatrix) = (1, A.dims[1])
# The address identifies the memory, as the array object does for an Array.
Base.dataids(A::PointerMatrix) = (UInt(A.p),)

"""
    CanonicalMatrix{T}

The strided matrix operand that the Level 3 drivers and the compositions
receive for every operand of one BLAS element type with columns of unit
stride and a column stride of at least the number of rows: a `Matrix`, a view
of one by ranges of step one, the transpose or adjoint wrapper of either
after the flag is taken, and a matrix in a byte workspace
(`workspace_matrix`). It is the view by `Base.OneTo(m)` and `Base.OneTo(n)`
of a `PointerMatrix` of the leading dimension of the operand, from the
operand's first element, so that it has the operand's address, strides and
elements and the arithmetic and its bits are those of the operand; its first
element is the address of the parent, and its size is that of its ranges,
which the drivers read at the cost of those of a `Matrix`. One type for all
of them makes a driver compile once per element type and flags, not once per
array type (`canonical_matrix`). A view of it by unit ranges or whole
dimensions has its type again. The caller keeps the memory alive with
`GC.@preserve`.
"""
const CanonicalMatrix{T} = SubArray{T,2,PointerMatrix{T},
                                     Tuple{Base.OneTo{Int},Base.OneTo{Int}},false}
# The strides of the type: the rows of step one and the leading dimension,
# so that inference sees the unit stride of the rows.
Base.strides(A::CanonicalMatrix) = (1, A.parent.dims[1])
@inline Base.stride(A::CanonicalMatrix, d::Integer) =
    d == 1 ? 1 : d == 2 ? A.parent.dims[1] : A.parent.dims[1] * size(A, 2)
# A view by unit ranges or whole dimensions is a canonical matrix again, from
# the address of its first element, so that the blocks that the drivers and
# the compositions take of a canonical matrix have its type.
const CanonicalIndex = Union{UnitRange{Int},Base.OneTo{Int},Base.Slice{Base.OneTo{Int}},
                             Colon}
@inline function Base.view(A::CanonicalMatrix{T}, I::CanonicalIndex,
                           J::CanonicalIndex) where {T}
    @boundscheck checkbounds(A, I, J)
    rows = I isa Colon ? axes(A, 1) : I
    cols = J isa Colon ? axes(A, 2) : J
    ld = A.parent.dims[1]
    p = A.parent.p + ((first(rows) - 1) + (first(cols) - 1) * ld) * sizeof(T)
    return canonical_matrix(p, length(rows), length(cols), ld)
end

# The arrays of a BLAS element type that `canonical_matrix` converts: their
# rows have stride one by type, their columns a stride of at least the
# number of rows, and their components are aligned by type.
const UnitRangeIndex = Union{UnitRange{Int},Base.OneTo{Int},
                             Base.Slice{Base.OneTo{Int}}}
const CanonicalSource = Union{Matrix{<:BlasFloat},
                              SubArray{<:BlasFloat,2,<:Union{Matrix,PointerMatrix},
                                       <:Tuple{UnitRangeIndex,UnitRangeIndex}}}

# With stepped rows the product drivers already handle signed strides.
# Give the columns an explicit step too, so that a unit range and a step
# range share a driver. Keep the original parent and both index offsets.
@inline product_view(A::AbstractMatrix) = A
@inline function product_view(A::SubArray{T,2,Matrix{T},I}) where {
    T<:BlasFloat,I<:Tuple{StepRange{Int,Int},UnitRangeIndex}}
    rows, cols = parentindices(A)
    return @inbounds view(parent(A), rows, first(cols):1:last(cols))
end

"""
    canonical_matrix(A) -> AbstractMatrix
    canonical_matrix(p::Ptr{T}, m, n, ld) -> CanonicalMatrix{T}

The `CanonicalMatrix` of `A` with its address, size and strides when `A` is
a `Matrix` of a BLAS element type or a view of one or of a canonical matrix
by ranges of step one, `A` itself when it is a canonical matrix, and `A`
itself otherwise: arrays without strides, other element types, and strided
arrays whose layout their type does not fix, such as views by step ranges or
reinterpreted bytes, keep their own types and paths. The caller keeps `A`
alive with `GC.@preserve` while the result is used. The second form is the
`m × n` matrix at `p` with the leading dimension `ld >= m`, `p` aligned to
the size of the real components of `T`.
"""
@inline canonical_matrix(p::Ptr{T}, m::Int, n::Int, ld::Int) where {T} =
    SubArray(PointerMatrix{T}(p, (ld, n)), (Base.OneTo(m), Base.OneTo(n)))
@inline canonical_matrix(A::AbstractMatrix) = A
@inline canonical_matrix(A::CanonicalSource) =
    canonical_matrix(first_address(A), size(A, 1), size(A, 2), stride(A, 2))
@inline canonical_matrix(A::CanonicalMatrix) = A

"""
    runs_canonical(A, B[, C]) -> Bool

Whether a Level 3 entry runs its driver on the `canonical_matrix` of each
operand: when one operand is a view by ranges of step one of a `Matrix` of a
BLAS element type or of a canonical matrix, or a canonical matrix itself,
such as a view that a caller or a driver takes, a wrapper after its flag is
taken or a matrix in a workspace. These calls and mixtures of them with
matrices then share the driver of `CanonicalMatrix`. Operands that are all
plain matrices or arrays that do not convert, such as the symmetric view of
`symm!`, keep their own driver, so that a call on matrices pays no
conversion. The result depends on the types alone.
"""
@inline runs_canonical(A::AbstractMatrix, B::AbstractMatrix) =
    canonical_view(A) | canonical_view(B)
@inline runs_canonical(A::AbstractMatrix, B::AbstractMatrix, C::AbstractMatrix) =
    canonical_view(A) | canonical_view(B) | canonical_view(C)
@inline canonical_view(::AbstractMatrix) = false
@inline canonical_view(::SubArray{<:BlasFloat,2,<:Union{Matrix,PointerMatrix},
                                  <:Tuple{UnitRangeIndex,UnitRangeIndex}}) = true

"""
    components_aligned(A::StridedArray) -> Bool

Whether the first element of `A` lies at an address that is a multiple of the
size of its real components. The strides count whole elements, so then every
component of `A` is aligned. A reinterpretation of bytes at an odd offset is
strided without this alignment. The vector loads and stores of the unit-stride
paths declare this alignment to the compiler, and the unordered loads of
`Strided` lanes (`gather_vec`) require it, so an array without it takes the
generic layout. An `Array` or a view of one is always aligned, because Julia
allocates arrays at addresses aligned to at least 16 bytes and the elements of
the view are elements of the array; for these the test is decided by the type
(`aligned_by_type`), which spares the entry point of a level 1 call computing
the address. Otherwise the address is that of the first index in every
dimension, which exists also for an empty array; it is compared, not read.
"""
components_aligned(A::StridedArray{T}) where {T} =
    aligned_by_type(A) || UInt(first_address(A)) % UInt(sizeof(real(T))) == 0
aligned_by_type(::Array) = true
aligned_by_type(::SubArray{T,N,<:Array}) where {T,N} = true
aligned_by_type(::PointerMatrix) = true
aligned_by_type(::SubArray{T,N,<:PointerMatrix}) where {T,N} = true
aligned_by_type(::AbstractArray) = false

"""
    rows_contiguous_by_type(A) -> Bool

Whether the type of the strided matrix `A` fixes the stride of its rows at
one: an `Array` or a `PointerMatrix`, a view of one whose first index is a
range of step one or a whole dimension, such as a matrix in a workspace
(`CanonicalMatrix`), and a reshape of a contiguous vector. The drivers of the products compile the path of an output with
strided rows (`OutputPanel`) only for the other types, since the layout of
an array is decided at run time and both paths would otherwise be compiled
for every output type.
"""
@inline rows_contiguous_by_type(A::AbstractArray) = rows_contiguous_type(typeof(A))
rows_contiguous_type(::Type{<:Array}) = true
rows_contiguous_type(::Type{<:PointerMatrix}) = true
rows_contiguous_type(::Type{SubArray{T,N,P,I,L}}) where {T,N,P,I,L} =
    rows_contiguous_type(P) && fieldtype(I, 1) <: Union{Base.Slice,UnitRange,Base.OneTo}
rows_contiguous_type(::Type{Base.ReshapedArray{T,N,P,Tuple{}}}) where {T,N,P<:AbstractVector} =
    contiguous_vector_type(P)
rows_contiguous_type(::Type) = false
contiguous_vector_type(::Type{<:Vector}) = true
contiguous_vector_type(::Type{SubArray{T,1,P,Tuple{UnitRange{Int}},true}}) where {T,P} =
    contiguous_vector_type(P)
contiguous_vector_type(::Type{Base.ReinterpretArray{T,1,S,A,false}}) where {T,S,A} =
    contiguous_vector_type(A)
contiguous_vector_type(::Type) = false

# `pointer(x, 1)` for a vector: for a view with a step range, the address of
# `unsafe_convert` goes through the view's linear indices, whose length
# checks for a zero step. A matrix is converted as a whole, which also works
# when it is empty.
first_address(A::StridedVector) = pointer(A, 1)
first_address(A::StridedArray{T}) where {T} = Base.unsafe_convert(Ptr{T}, A)

"""
    layout(A, B) -> Layout
    layout(A, B, C) -> Layout

The common layout of two or three arrays: `UnitStride()` if all are unit-stride,
`NonUnitStride()` if all are strided, and `GenericLayout()` otherwise. Arrays
with different element types always take the generic path, because the strided
paths load all operands with the same type.
"""
function layout(A::AbstractArray, B::AbstractArray)
    eltype(A) === eltype(B) || return GenericLayout()
    return common_layout(layout(A), layout(B))
end

function layout(A::AbstractArray, B::AbstractArray, C::AbstractArray)
    eltype(A) === eltype(B) === eltype(C) || return GenericLayout()
    return common_layout(layout(A), layout(B), layout(C))
end

# The common layout is the least of the layouts in the order generic,
# strided, unit stride. It is computed on integers: the layout of an array
# whose alignment its type does not fix, such as a view of a
# reinterpretation, has three outcomes, and a method table over the nine
# pairs of two such layouts would be a dynamic call, which allocates.
@inline layout_rank(::UnitStride) = 2
@inline layout_rank(::NonUnitStride) = 1
@inline layout_rank(::Layout) = 0
@inline ranked_layout(r::Int) =
    r == 2 ? UnitStride() : r == 1 ? NonUnitStride() : GenericLayout()
@inline common_layout(a::Layout, b::Layout) =
    ranked_layout(min(layout_rank(a), layout_rank(b)))
@inline common_layout(a::Layout, b::Layout, c::Layout) =
    ranked_layout(min(layout_rank(a), layout_rank(b), layout_rank(c)))

"""
    strided_layout(A) -> Union{UnitStride,NonUnitStride}
    settled_layout(A) -> Layout
    settled_storage_layout(A) -> Layout

The layout of one array of a call whose common layout is known, for a
kernel that accesses each array by its own layout. `strided_layout` is the
layout of an array of a call whose common layout is not generic, by its
first stride. `settled_layout` is the layout of an array of a call whose
common layout is generic: [`layout`](@ref) for an array whose type fixes
the alignment of its components (`aligned_by_type`), and the generic layout
for every other array, such as a view of a reinterpretation, also when its
address is aligned; `settled_storage_layout` is the same with
[`storage_layout`](@ref). Each has at most two outcomes for one array type,
so that a kernel compiled for the layouts of two or three arrays selects
its loops without a dynamic call, which allocates: the layout of an array
whose alignment is a run-time test has three.
"""
@inline strided_layout(A::AbstractArray) = stride(A, 1) == 1 ? UnitStride() : NonUnitStride()
@inline settled_layout(A::AbstractArray) = aligned_by_type(A) ? layout(A) : GenericLayout()
@inline settled_storage_layout(A::AbstractArray) =
    aligned_by_type(A) ? storage_layout(A) : GenericLayout()
