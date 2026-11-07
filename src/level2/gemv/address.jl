# The matrix operand of the Vectorized `gemv!`, which loads the matrix by its
# own layout, and the stores of a block of `y`.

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
    # Load each ComplexF64 element as its two adjacent components when the
    # vector loop gathers. This changes data access, not accumulation order.
    loadlay = R === Float64 && A.layout isa UnitStride && !(lay isa UnitStride) ?
        NonUnitStride() : A.layout
    return asget(loadlay, Vec{w,R}, A.data, i, j)
end
@inline aget_partial(w::Val, A::GemvMatrix, i::Int, j::Int, rows::Int) =
    aget_partial(w, A.data, i, j, rows)
@inline aget_partial(::Type{V}, A::GemvMatrix, i::Int, j::Int, rows::Int) where {V<:Vec} =
    aget_partial(V, A.data, i, j, rows)
@inline asget_partial(w::Val, A::GemvMatrix, i::Int, j::Int, rows::Int) =
    asget_partial(w, A.data, i, j, rows)

# The store of a block: the output finish (`finish`) of the elements
# `y[i], ...` by their layout, lane by lane.
@inline function store_block!(lay::Layout, ::Val{w}, α::Real, β::Real, y, i::Int,
                              acc::Vec{w,T}) where {w,T}
    yput!(lay, y, i, finish(α, β, acc, LayoutLoad(lay, y, i)))
    return nothing
end
@inline function store_block!(lay::Layout, ::Val{w}, α::Number, β::Number, y, i::Int,
                              sr::Vec{w,R}, si::Vec{w,R}) where {w,R}
    ysput!(lay, y, i, finish(α, β, (sr, si), LayoutLoad(lay, y, i))...)
    return nothing
end
