# The matrix and vector access of the Vectorized `gemv!`: the column address,
# the loads of a piece of a column, and the stores of a block of `y`.

"""
    ColumnAddress(A)

The first element's address and the strides in elements of a strided matrix:
element `(i, j)` is at `p + ((i - 1) rs + (j - 1) cs)`. The caller keeps `A`
alive with `GC.@preserve` while the address is used.
"""
struct ColumnAddress{T}
    p::Ptr{T}
    rs::Int
    cs::Int
end
ColumnAddress(A::AbstractMatrix{T}) where {T} =
    ColumnAddress{T}(first_address(A), stride(A, 1), stride(A, 2))
Base.eltype(::Type{ColumnAddress{T}}) where {T} = T
@inline Base.pointer(a::ColumnAddress{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1) * a.cs) * sizeof(T)
@inline Base.getindex(a::ColumnAddress, i::Integer, j::Integer) =
    unsafe_load(pointer(a, i, j))

"""
    matrix_address(layout, A)

The matrix operand of a vectorized loop: `ColumnAddress(A)` for a strided
layout and `A` itself for the generic layout, as `address` for vectors.
"""
@inline matrix_address(::Union{UnitStride,NonUnitStride}, A::AbstractMatrix) =
    ColumnAddress(A)
@inline matrix_address(::GenericLayout, A::AbstractMatrix) = A

# The elements `A[i, j], ..., A[i + w - 1, j]` of column `j` as one vector
# (`aget`), and as vectors of real and imaginary parts (`asget`): a vector
# load for unit stride, loads of one element at a time otherwise, which give
# the same lanes.
@inline function aget(::UnitStride, ::Type{V}, A::ColumnAddress, i::Int,
                      j::Int) where {V<:Vec}
    return vload(V, pointer(A, i, j))
end
@inline function aget_partial(::Val{w}, A::ColumnAddress{T}, i::Int, j::Int,
                              m::Int) where {w,T<:Real}
    V = Vec{w,T}
    mask = Vec{w,Int}(ntuple(identity, Val(w))) <= m
    return vload(V, pointer(A, i, j), mask)
end
@inline function aget(::NonUnitStride, ::Type{Vec{w,T}}, A::ColumnAddress{T}, i::Int,
                      j::Int) where {w,T}
    q = pointer(A, i, j)
    step = A.rs * sizeof(T)
    return Vec{w,T}(ntuple(k -> unsafe_load(q + (k - 1) * step, :unordered), Val(w)))
end
@inline function aget(::GenericLayout, ::Type{Vec{w,T}}, A::AbstractMatrix, i::Int,
                      j::Int) where {w,T}
    return Vec{w,T}(ntuple(k -> @inbounds(T(A[i + k - 1, j])), Val(w)))
end
@inline function asget(::UnitStride, ::Type{Vec{w,R}}, A::ColumnAddress, i::Int,
                       j::Int) where {w,R}
    return deinterleave(vload(Vec{2w,R}, Ptr{R}(pointer(A, i, j))))
end
@inline function asget_partial(::Val{w}, A::ColumnAddress{Complex{R}}, i::Int,
                               j::Int, m::Int) where {w,R}
    V = Vec{2w,R}
    mask = Vec{2w,Int}(ntuple(identity, Val(2w))) <= 2m
    return deinterleave(vload(V, Ptr{R}(pointer(A, i, j)), mask))
end
@inline function asget(::NonUnitStride, ::Type{Vec{w,R}}, A::ColumnAddress{Complex{R}},
                       i::Int, j::Int) where {w,R}
    q = Ptr{R}(pointer(A, i, j))
    step = A.rs * sizeof(Complex{R})
    parts = ntuple(k -> vload(Vec{2,R}, q + (k - 1) * step), Val(w))
    return deinterleave(concat_tree(parts))
end
@inline function asget(::GenericLayout, ::Type{Vec{w,R}}, A::AbstractMatrix, i::Int,
                       j::Int) where {w,R}
    re = Vec{w,R}(ntuple(k -> @inbounds(R(real(A[i + k - 1, j]))), Val(w)))
    im = Vec{w,R}(ntuple(k -> @inbounds(R(imag(A[i + k - 1, j]))), Val(w)))
    return (re, im)
end

# GEMV keeps the matrix load layout independent of its vector operands.
# Real matrix loads remain contiguous when x or y is strided.
struct GemvMatrix{L<:Layout,A}
    layout::L
    data::A
end
Base.eltype(::Type{GemvMatrix{L,A}}) where {L,A} = eltype(A)
@inline Base.getindex(A::GemvMatrix, i::Int, j::Int) = @inbounds A.data[i, j]
@inline aget(::Layout, ::Type{V}, A::GemvMatrix, i::Int, j::Int) where {V<:Vec} =
    aget(A.layout, V, A.data, i, j)
@inline function asget(lay::Layout, ::Type{Vec{w,R}}, A::GemvMatrix,
                       i::Int, j::Int) where {w,R}
    # Two-component loads avoid the measured ComplexF64 regression when the
    # vector loop gathers. This choice changes loads, not arithmetic order.
    loadlay = R === Float64 && A.layout isa UnitStride && !(lay isa UnitStride) ?
        NonUnitStride() : A.layout
    return asget(loadlay, Vec{w,R}, A.data, i, j)
end
@inline aget_partial(w::Val, A::GemvMatrix, i::Int, j::Int, rows::Int) =
    aget_partial(w, A.data, i, j, rows)
@inline asget_partial(w::Val, A::GemvMatrix, i::Int, j::Int, rows::Int) =
    asget_partial(w, A.data, i, j, rows)

# Store the lanes of `v`, or of the parts `re` and `im`, to `y[i], ...`: a
# vector store for unit stride, one element at a time otherwise.
@inline yput!(::UnitStride, y, i::Int, v::Vec) = store_vec!(y, i, v)
@inline function yput!(::Layout, y, i::Int, v::Vec{w}) where {w}
    @inbounds for l in 1:w
        y[i + l - 1] = v[l]
    end
    return nothing
end
@inline ysput!(::UnitStride, y, i::Int, re::Vec, im::Vec) = store_split!(y, i, re, im)
@inline function ysput!(::Layout, y, i::Int, re::Vec{w}, im::Vec{w}) where {w}
    @inbounds for l in 1:w
        y[i + l - 1] = complex(re[l], im[l])
    end
    return nothing
end

# The store of a block: `fma_axpy(α, acc, scale(β, y))` lane by lane, with
# `-0.0` in place of `β*y` when `β == 0`, so that `y` is not read.
@inline function store_block!(lay::Layout, ::Val{w}, α::Real, β::Real, y, i::Int,
                              acc::Vec{w,T}) where {w,T}
    V = Vec{w,T}
    t = iszero(β) ? V(-zero(T)) : V(β) * vget(lay, V, y, i)
    yput!(lay, y, i, fma(V(α), acc, t))
    return nothing
end
@inline function store_block!(lay::Layout, ::Val{w}, α::Number, β::Number, y, i::Int,
                              sr::Vec{w,R}, si::Vec{w,R}) where {w,R}
    V = Vec{w,R}
    if iszero(β)
        tr = ti = V(-zero(R))
    else
        tr, ti = split_scale(β, sget(lay, V, y, i)...)
    end
    ysput!(lay, y, i, split_axpy(α, sr, si, tr, ti)...)
    return nothing
end

# `scale(β, y)` and `fma_axpy(α, x, y)` on vectors of real and imaginary
# parts, lane by lane, in the orders of the scalar functions.
@inline split_scale(β::Real, yr::V, yi::V) where {V<:Vec} = (V(β) * yr, V(β) * yi)
@inline function split_scale(β::Complex, yr::V, yi::V) where {V<:Vec}
    βr, βi = V(real(β)), V(imag(β))
    return (fma(-βi, yi, βr * yr), fma(βi, yr, βr * yi))
end
@inline split_axpy(α::Real, xr::V, xi::V, yr::V, yi::V) where {V<:Vec} =
    (fma(V(α), xr, yr), fma(V(α), xi, yi))
@inline function split_axpy(α::Complex, xr::V, xi::V, yr::V, yi::V) where {V<:Vec}
    αr, αi = V(real(α)), V(imag(α))
    return (fma(αr, xr, fma(-αi, xi, yr)), fma(αr, xi, fma(αi, xr, yi)))
end
