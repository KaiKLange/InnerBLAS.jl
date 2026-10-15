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
