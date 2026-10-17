# The Vectorized kernel of `syr!` and `her!`.
#
# Evaluation: each column of the triangle is one column update of `ger!`
# (`ger_column!`) on the rows of the column in the triangle, with the
# addresses of the column and of `x` offset to its first row: rows 1 to j
# for the upper triangle and j to n for the lower one. Each element thus
# receives the operations of the reference kernel, lane by lane, and the
# bits of `ger!` on the triangle for every `W`, `U` and layout, except for
# the sign and payload of NaN results (`Vectorized`); the depth and
# underflow weight are the reference kernel's. For a complex `her!` the
# diagonal is then made real, as in the reference kernel. The columns are
# taken one at a time; groups of columns follow with a measurement.
#
# Layouts: the matrix and `x` are loaded by their own layouts, as in
# `ger!` (`ger_layouts`); a strided or generic matrix takes one element per
# step. The default algorithm is that of `ger!`.

default_algorithm(f::SyrKernel, x::AbstractVector{T}, A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_algorithm(ger!, x, x, A)

@inline function syr_kernel!(alg::Vectorized, lay::Layout, uplo::UpLo, herm::Val, α::Number,
                             x::AbstractVector, A::AbstractMatrix, n::Int)
    alay, xlay = ger_layouts(lay, x, A)
    syr_layout_kernel!(alg, alay, xlay, uplo, herm, α, x, A, n)
    return nothing
end

@noinline function syr_layout_kernel!(alg::Vectorized, alay::Layout, xlay::Layout,
                                      uplo::UpLo, herm::Val, α::Number,
                                      x::AbstractVector{T}, A::AbstractMatrix,
                                      n::Int) where {T}
    check_vectorized(:syr!, x, A)
    check_vectorized_length(:syr!, n)
    shape = element_loop(alay, alg)
    C = compute_type(alg, x, A)
    lower = uplo isa Lower
    GC.@preserve x A begin
        xa = address(xlay, x)
        a = matrix_address(alay, A)
        @inbounds for j in 1:n
            t = ger_scalar(C, herm, x[j])
            range = triangle_rows(lower, j, n)
            first, rows = range.start, length(range)
            ger_column!(shape, alay, xlay, C, α, t, vector_from(xlay, xa, first),
                        triangle_column(alay, a, j, first, rows), rows)
        end
    end
    herm === Val(true) && T <: Complex && real_diagonal!(A, n)
    return nothing
end

# The rows from `first` on of a vector operand, and of column j of the matrix
# operand, with `rows` rows, as operands of their layouts.
@inline vector_from(::UnitStride, x::Contiguous{T}, first::Int) where {T} =
    Contiguous{T}(pointer(x, first))
@inline vector_from(::NonUnitStride, x::Strided{T}, first::Int) where {T} =
    Strided{T}(pointer(x, first), x.s)
@inline vector_from(::GenericLayout, x::AbstractVector, first::Int) =
    view(x, first:length(x))
@inline triangle_column(::UnitStride, A::ColumnAddress{T}, j::Int, first::Int,
                        rows::Int) where {T} = Contiguous{T}(pointer(A, first, j))
@inline triangle_column(::NonUnitStride, A::ColumnAddress{T}, j::Int, first::Int,
                        rows::Int) where {T} = Strided{T}(pointer(A, first, j), A.rs)
@inline triangle_column(::GenericLayout, A::AbstractMatrix, j::Int, first::Int, rows::Int) =
    kernel_view(A, first:(first + rows - 1), j)
