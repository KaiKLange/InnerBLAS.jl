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

Strided storage with a first stride of 1, an element type in
[`BlasFloat`](@ref) and aligned components ([`components_aligned`](@ref)). A
vector is contiguous; a matrix has contiguous columns and any column stride
(the leading dimension). This is the layout of the fast paths.
"""
struct UnitStride <: Layout end

"""
    NonUnitStride() <: Layout

Strided storage with an element type in [`BlasFloat`](@ref), aligned
components and a first stride other than 1, including negative strides.
Elements are loaded one at a time through their addresses.
"""
struct NonUnitStride <: Layout end

"""
    GenericLayout() <: Layout

Any other array: element types outside [`BlasFloat`](@ref), such as `BigFloat`,
arrays without strided storage, and strided arrays whose components are not
aligned. Elements are accessed by indexing only.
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
type, and remains the gate of the vector paths; a path that computes in a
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
    return _combine(storage_layout(A), storage_layout(B))
end
function storage_layout(A::AbstractArray, B::AbstractArray, C::AbstractArray)
    eltype(A) === eltype(B) === eltype(C) || return GenericLayout()
    return _combine(_combine(storage_layout(A), storage_layout(B)), storage_layout(C))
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
aligned_by_type(::AbstractArray) = false

"""
    rows_contiguous_by_type(A) -> Bool

Whether the type of the strided matrix `A` fixes the stride of its rows at
one: an `Array`, a view of one whose first index is a range of step one or a
whole dimension, and a reshape of a contiguous vector, such as a matrix in a
workspace. The drivers of the products compile the path of an output with
strided rows (`OutputPanel`) only for the other types, since the layout of
an array is decided at run time and both paths would otherwise be compiled
for every output type.
"""
@inline rows_contiguous_by_type(A::AbstractArray) = rows_contiguous_type(typeof(A))
rows_contiguous_type(::Type{<:Array}) = true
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
    return _combine(layout(A), layout(B))
end

function layout(A::AbstractArray, B::AbstractArray, C::AbstractArray)
    eltype(A) === eltype(B) === eltype(C) || return GenericLayout()
    return _combine(_combine(layout(A), layout(B)), layout(C))
end

_combine(::UnitStride, ::UnitStride) = UnitStride()
_combine(::Union{UnitStride,NonUnitStride}, ::Union{UnitStride,NonUnitStride}) =
    NonUnitStride()
_combine(::Layout, ::Layout) = GenericLayout()
