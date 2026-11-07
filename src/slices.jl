# Internal slices keep index ranges separate from the parent. Base.view of a
# vector-indexed SubArray can copy its index vector when composing the views.
# These wrappers retain the parent and perform indexing without that copy.
struct MatrixSlice{T,A<:AbstractMatrix{T},R,C} <: AbstractMatrix{T}
    parent::A
    rows::R
    cols::C
end
struct ColumnSlice{T,A<:AbstractMatrix{T},R} <: AbstractVector{T}
    parent::A
    rows::R
    column::Int
end
Base.size(A::MatrixSlice) = (length(A.rows), length(A.cols))
Base.size(x::ColumnSlice) = (length(x.rows),)
Base.IndexStyle(::Type{<:ColumnSlice}) = IndexLinear()
@inline function Base.getindex(A::MatrixSlice, i::Int, j::Int)
    @boundscheck checkbounds(A, i, j)
    @inbounds return A.parent[A.rows[i], A.cols[j]]
end
@inline function Base.setindex!(A::MatrixSlice, value, i::Int, j::Int)
    @boundscheck checkbounds(A, i, j)
    @inbounds A.parent[A.rows[i], A.cols[j]] = value
    return A
end
@inline function Base.getindex(x::ColumnSlice, i::Int)
    @boundscheck checkbounds(x, i)
    @inbounds return x.parent[x.rows[i], x.column]
end
@inline function Base.setindex!(x::ColumnSlice, value, i::Int)
    @boundscheck checkbounds(x, i)
    @inbounds x.parent[x.rows[i], x.column] = value
    return x
end
# These internal slices expose local one-based axes; the retained selectors
# translate each local index to the parent without composing index arrays.
slice_rows(A, rows) = rows
slice_rows(A, ::Colon) = Base.OneTo(size(A, 1))
slice_cols(A, cols) = cols
slice_cols(A, ::Colon) = Base.OneTo(size(A, 2))
@inline kernel_view(A::StridedMatrix, rows, cols) = view(A, rows, cols)
@inline kernel_view(A::AbstractMatrix, rows, cols) =
    MatrixSlice(A, slice_rows(A, rows), slice_cols(A, cols))
@inline kernel_view(A::AbstractMatrix, rows, col::Integer) =
    ColumnSlice(A, slice_rows(A, rows), Int(col))
@inline kernel_view(A::StridedMatrix, rows, col::Integer) = view(A, rows, col)
