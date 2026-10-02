# The Vectorized kernel of `ger!`, `geru!` and `gerc!`.
#
# Evaluation: column by column, the loop of `foreach_vector` over the rows,
# each element by the operations of the reference kernel lane by lane: the
# product `scale(t, x[i])` with `t = op(y[j])` as `raw_scale`, then
# `fma_axpy(α, ·, A[i, j])` as `raw_axpy`, on the real components of `W`
# elements in storage order (`rget`, `rput!`). No element depends on another,
# so the results equal the reference kernel's bit for bit for every `W`, `U`
# and layout, except for the sign and payload of NaN results (`Vectorized`),
# and the depth and underflow weight are the reference kernel's. A column of
# at least `ALIGN_HEAD_BYTES` whose first element is not at a multiple of 64
# bytes stores a head of elements first (`align_head`), as the elementwise
# kernels do; a strided or generic matrix takes one element per step.
#
# The default: two vectors per iteration, as for `axpy!`, of 64 bytes for a
# real and 32 bytes for a complex type, whose scalar broadcasts, the parts
# of `t` and of `α`, leave room for the operands at the narrower width, as
# for `axpby!`.

default_algorithm(::typeof(ger!), x::AbstractVector{T}, y::AbstractVector{T},
                  A::AbstractMatrix{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}()

@noinline function ger_kernel!(alg::Vectorized, lay::Layout, conj_y::Val, α::Number,
                               x::AbstractVector{T}, y::AbstractVector, A::AbstractMatrix,
                               m::Int, n::Int) where {T}
    check_vectorized(:ger!, x, y, A)
    check_vectorized_length(:ger!, m)
    check_vectorized_length(:ger!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x y A begin
        xa = address(lay, x)
        a = matrix_address(lay, A)
        @inbounds for j in 1:n
            t = conj_y === Val(true) ? conj(y[j]) : y[j]
            ger_column!(shape, lay, α, t, xa, column_address(lay, a, j, m), m)
        end
    end
    return nothing
end

# One column. The loop's closure captures `t` and `col` here, where each is
# assigned once: captured in the loop over columns, where they are
# reassigned, they would be boxed.
@inline function ger_column!(shape::Vectorized, lay::Layout, α::Number, t::Number, x, col,
                             m::Int)
    h = align_head(shape, lay, col, m)
    foreach_vector(@inline((v, i) -> ger_step!(lay, v, α, t, x, col, i)), shape, m, h)
    return nothing
end

# Column j of the matrix operand as a vector operand of the layout.
@inline column_address(::UnitStride, A::ColumnAddress{T}, j::Int, m::Int) where {T} =
    Contiguous{T}(pointer(A, 1, j))
@inline column_address(::NonUnitStride, A::ColumnAddress{T}, j::Int, m::Int) where {T} =
    Strided{T}(pointer(A, 1, j), A.rs)
@inline column_address(::GenericLayout, A::AbstractMatrix, j::Int, m::Int) =
    view(A, 1:m, j)

# One vector of w elements at row i of the column, or one element for w = 1.
@inline function ger_step!(lay::Layout, ::Val{w}, α::Number, t::Number, x, col,
                           i::Int) where {w}
    if w == 1
        @inbounds col[i] = fma_axpy(α, scale(t, x[i]), col[i])
    else
        xv = rget(lay, Val(w), x, i)
        av = rget(lay, Val(w), col, i)
        rput!(lay, col, i, raw_axpy(α, raw_scale(t, xv), av))
    end
    return nothing
end

rounding_depth(f::GerKernel, ::Vectorized, ::Type{T}, m::Integer,
               n::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, m, n)
underflow_weight(f::GerKernel, ::Vectorized, ::Type{T}, α::Number, m::Integer,
                 n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n)
