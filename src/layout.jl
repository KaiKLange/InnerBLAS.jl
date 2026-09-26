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

Strided storage with a first stride of 1 and an element type in
[`BlasFloat`](@ref). A vector is contiguous; a matrix has contiguous columns and
any column stride (the leading dimension). This is the layout of the fast paths.
"""
struct UnitStride <: Layout end

"""
    NonUnitStride() <: Layout

Strided storage with an element type in [`BlasFloat`](@ref) and a first stride
other than 1, including negative strides. Elements are loaded one at a time
through their addresses.
"""
struct NonUnitStride <: Layout end

"""
    GenericLayout() <: Layout

Any other array: element types outside [`BlasFloat`](@ref), such as `BigFloat`,
and arrays without strided storage. Elements are accessed by indexing only.
"""
struct GenericLayout <: Layout end

"""
    BlasFloat

The element types with strided and unit-stride paths: `Float32`, `Float64`,
`ComplexF32` and `ComplexF64`. Complex data is stored interleaved and is loaded
as vectors of its real type.
"""
const BlasFloat = Union{Float32,Float64,ComplexF32,ComplexF64}

"""
    layout(A::AbstractArray) -> Layout

The layout of one array. An array is strided if it is a `Base.StridedArray`,
the union of dense arrays and strided views, reshapes and reinterpretations of
them. An empty array has the layout its type and strides give; kernels return
before they access it.
"""
layout(A::StridedArray{<:BlasFloat}) = stride(A, 1) == 1 ? UnitStride() : NonUnitStride()
layout(A::AbstractArray) = GenericLayout()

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
_combine(::Union{UnitStride,NonUnitStride}, ::Union{UnitStride,NonUnitStride}) = NonUnitStride()
_combine(::Layout, ::Layout) = GenericLayout()
