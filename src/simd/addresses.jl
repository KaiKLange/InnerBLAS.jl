# Address wrappers: the pointer-and-stride forms of the arrays, which the
# loops index without bounds checks, and the layout dispatch to them.

"""
    Contiguous(x)

The first element's address of a unit-stride array. Kernels that load from one
array and store to another keep this address in a register, avoiding repeated
loads of array metadata after stores. It supports scalar indexing and
`pointer` for vector loads and stores. The caller keeps `x` alive with
`GC.@preserve` while the address is used.
"""
struct Contiguous{T}
    p::Ptr{T}
end
# `pointer(x, 1)` rather than `pointer(x)`: for a view the latter goes through
# the array's linear indices, whose length costs a division for a step range,
# while the indexed form uses the view's stored offset and stride.
Contiguous(x::AbstractArray{T}) where {T} = Contiguous{T}(pointer(x, 1))
Base.eltype(::Type{Contiguous{T}}) where {T} = T
@inline Base.pointer(c::Contiguous{T}, i::Integer) where {T} = c.p + (i - 1) * sizeof(T)
@inline Base.getindex(c::Contiguous, i::Integer) = unsafe_load(c.p, i)
@inline function Base.setindex!(c::Contiguous{T}, v, i::Integer) where {T}
    unsafe_store!(c.p, convert(T, store_value(T, v)), i)
    return c
end

"""
    Strided(x)

The first element's address and the stride in elements of a strided vector
whose stride is not 1, including a negative stride: element `i` is at
`p + (i - 1) s`. The reductions load the lanes of their vectors from these two
values (`gather_vec`, `gather_split`): one scalar load per real lane or one
two-component load per complex element. The elementwise
kernels index it one element at a time (`element_loop`). The caller keeps `x`
alive with `GC.@preserve` while the address is used.
"""
struct Strided{T}
    p::Ptr{T}
    s::Int
end
Strided(x::AbstractVector{T}) where {T} = Strided{T}(pointer(x, 1), stride(x, 1))
Base.eltype(::Type{Strided{T}}) where {T} = T
@inline Base.pointer(c::Strided{T}, i::Integer) where {T} = c.p + (i - 1) * c.s * sizeof(T)
@inline Base.getindex(c::Strided, i::Integer) = unsafe_load(pointer(c, i))
@inline function Base.setindex!(c::Strided{T}, v, i::Integer) where {T}
    unsafe_store!(pointer(c, i), convert(T, store_value(T, v)))
    return c
end

"""
    StrideTwo{T,F}(p)

The first element's address of a real vector of stride 2 (`F = true`) or -2
(`F = false`), for the strided dot. Vector gathers load only these elements,
using unordered atomic scalar loads to prevent the compiler from widening
reads across the interleaved elements. The direction is a type parameter,
so each lane's displacement is constant. This does not permit concurrent
writes to the operand elements themselves.
"""
struct StrideTwo{T,F}
    p::Ptr{T}
end
Base.eltype(::Type{StrideTwo{T,F}}) where {T,F} = T
@inline Base.pointer(c::StrideTwo{T,F}, i::Integer) where {T,F} =
    c.p + (i - 1) * (F ? 2 : -2) * sizeof(T)
@inline Base.getindex(c::StrideTwo, i::Integer) = unsafe_load(pointer(c, i))

"""
    address(layout, x)

The operand of a vectorized loop for an array of the given layout:
`Contiguous(x)` for unit stride, `Strided(x)` for another stride, and `x`
itself for the generic layout. The caller keeps `x` alive with `GC.@preserve`.
"""
@inline address(::UnitStride, x::AbstractVector) = Contiguous(x)
@inline address(::NonUnitStride, x::AbstractVector) = Strided(x)
@inline address(::GenericLayout, x::AbstractVector) = x

# The layout of the operand of a vectorized loop, from its address type: the
# loops that load a matrix and a vector by their own layouts take the
# vector's from its address.
@inline address_layout(::Contiguous) = UnitStride()
@inline address_layout(::Strided) = NonUnitStride()
@inline address_layout(::AbstractVector) = GenericLayout()

"""
    VecLike{T}

A vector or a `Contiguous`, `Strided` or `StrideTwo` address with element type `T`: the
operands of the vectorized loops.
"""
const VecLike{T} = Union{AbstractVector{T},Contiguous{T},Strided{T},StrideTwo{T}}
