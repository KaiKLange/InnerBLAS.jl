# The Vectorized kernel of `ger!`, `geru!` and `gerc!`.
#
# Evaluation: each element by the operations of the reference kernel lane by
# lane: the product `scale(t, x[i])` with `t = op(y[j])` as `raw_scale`, then
# `fma_axpy(α, ·, A[i, j])` as `raw_axpy`, on the real components of `W`
# elements in storage order (`rget`, `rput!`). No element depends on another,
# so the results equal the reference kernel's bit for bit for every `W`, `U`,
# layout and traversal, except for the sign and payload of NaN results
# (`Vectorized`), and the depth and underflow weight are the reference
# kernel's.
#
# Traversal: a unit-stride matrix in groups of `ger_group(T)` columns, then
# in groups of half as many, down to one. A group loads each vector of `x` once
# for all its columns, forms the broadcasts of its elements of `y` before the
# loop over rows (`scale_broadcasts`), and loads a vector of every column
# before it stores any, avoiding load/store address conflicts within a group.
# Grouping reuses x and amortizes loop setup. Complex groups use two columns
# to limit the registers needed for scalar broadcasts. Columns shorter
# than a vector take only the narrower steps, without broadcasts.
#
# A column of at least `ALIGN_HEAD_BYTES` whose first element is not at a
# multiple of 64 bytes stores a head of elements first (`align_head`), as the
# elementwise kernels do. The columns of a group share the head of their
# first column when the column stride is a multiple of 64 bytes, so that
# every column has the same offset. Long columns with different offsets take
# one column per pass, each with its own head. A strided or generic matrix takes one
# element per step, one column at a time.
#
# Layouts: the matrix and `x` are loaded by their own layouts (`ger_layouts`),
# so a unit-stride matrix keeps vector loads and stores with a strided or
# reversed `x` or `y`; the vectors of a strided `x` are loaded one element at
# a time, once per group. Operands of different element types take the
# generic layout. `y` is read one element per column in every layout, so a
# generic `y` leaves the matrix and `x` their own layouts.
#
# The default: two vectors per iteration, as for `axpy!`, of 64 bytes for a
# real and 32 bytes for a complex type, whose scalar broadcasts, the parts
# of `t` and of `α`, leave room for the operands at the narrower width, as
# for `axpby!`.
#
# The compute element type `C` of the body is the type that the algorithm
# gives (`compute_type`), the element type for every default call: the
# elements of `y` are converted to it where they are read, the loads convert
# the lanes to it and the stores back (`rget`, `rput!`, `lanes`), and the
# scalar steps convert each element (`widen_to`).

default_algorithm(::GerKernel, x::AbstractVector{T}, y::AbstractVector{T},
                  A::AbstractMatrix{T}) where {T<:BlasFloat} = default_ger(T)
default_ger(::Type{T}) where {T} =
    is_blas_type(T) ? Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}() : Reference()

# The layouts select the method: `layout` of one strided array is known only
# at run time, and this call splits on it.
@inline function ger_kernel!(alg::Vectorized, lay::Layout, conj_y::Val, α::Number,
                             x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
                             m::Int, n::Int)
    alay, xlay = ger_layouts(lay, x, y, A)
    ger_layout_kernel!(alg, alay, xlay, conj_y, α, x, y, A, m, n)
    return nothing
end

"""
    ger_layouts(layout, x, A) -> (alayout, xlayout)
    ger_layouts(layout, x, y, A) -> (alayout, xlayout)

The layouts by which the Vectorized `ger!` loads and stores `A` and loads
`x`, given the common layout of `x`, `y` and `A`, or of `x` and `A`: each
array's own layout if all are strided with one element type, and the common
layout otherwise. With `y`, which is read one element at a time, a generic
common layout gives the layouts of `x` and `A` alone when `y` has their
element type.
"""
ger_layouts(lay::Layout, x::AbstractVector, A::AbstractMatrix) = (lay, lay)
ger_layouts(::NonUnitStride, x::AbstractVector, A::AbstractMatrix) = (layout(A), layout(x))
ger_layouts(lay::Layout, x::AbstractVector, y::AbstractVector, A::AbstractMatrix) =
    ger_layouts(lay, x, A)
ger_layouts(lay::GenericLayout, x::AbstractVector, y::AbstractVector, A::AbstractMatrix) =
    eltype(y) === eltype(A) ? ger_layouts(layout(x, A), x, A) : (lay, lay)

@noinline function ger_layout_kernel!(alg::Vectorized, alay::Layout, xlay::Layout,
                                      conj_y::Val, α::Number, x::AbstractVector{T},
                                      y::AbstractVector, A::AbstractMatrix, m::Int,
                                      n::Int) where {T}
    check_vectorized(:ger!, x, y, A)
    check_vectorized_length(:ger!, m)
    check_vectorized_length(:ger!, n)
    shape = element_loop(alay, alg)
    C = compute_type(alg, x, y, A)
    GC.@preserve x y A begin
        xa = address(xlay, x)
        a = matrix_address(alay, A)
        start = ger_groups!(shape, alay, xlay, C, conj_y, α, xa, y, a, m, n)
        @inbounds for j in start:n
            t = ger_scalar(C, conj_y, y[j])
            ger_column!(shape, alay, xlay, C, α, t, xa, column_address(alay, a, j, m), m)
        end
    end
    return nothing
end

# An element of y as the scalar of its column: converted to the compute
# type, then conjugated for `gerc!`.
@inline function ger_scalar(::Type{C}, conj_y::Val, t::Number) where {C}
    tc = widen_to(real(C), t)
    return conj_y === Val(true) ? conj(tc) : tc
end

"""
    ger_group(T) -> Int

The number of columns of a group of the Vectorized `ger!` on a unit-stride
matrix: 4 for a real and 2 for a complex element type `T`. It changes the
traversal, not the results.
"""
ger_group(::Type{<:Real}) = 4
ger_group(::Type{<:Complex}) = 2

# The groups of columns of a unit-stride matrix: groups of `ger_group(T)`
# columns, then of half as many, ..., then of one. Returns the first column
# left to the loop over single columns: all of them for other layouts, and
# for long columns that need heads of different lengths, since the columns
# of a group share the head of the first. The remaining columns also go
# through groups so the short-column step selection can stay outside the loop.

@inline ger_groups!(::Vectorized, ::Layout, ::Layout, ::Type, conj_y::Val, α, x, y, a,
                    m::Int, n::Int) = 1
@inline function ger_groups!(alg::Vectorized, ::UnitStride, xlay::Layout, ::Type{C},
                             conj_y::Val, α::Number, x, y::AbstractVector,
                             a::ColumnAddress{T}, m::Int, n::Int) where {C,T}
    (a.cs * sizeof(T)) % 64 == 0 || m * sizeof(T) < ALIGN_HEAD_BYTES || return 1
    return ger_group_sizes!(alg, Val(ger_group(T)), xlay, C, conj_y, α, x, y, a, m, 1, n)
end
@inline ger_group_sizes!(::Vectorized, ::Val{0}, xlay::Layout, ::Type, conj_y::Val,
                         α::Number, x, y::AbstractVector, a::ColumnAddress, m::Int, j::Int,
                         n::Int) = j
@inline function ger_group_sizes!(alg::Vectorized, ::Val{G}, xlay::Layout, ::Type{C},
                                  conj_y::Val, α::Number, x, y::AbstractVector,
                                  a::ColumnAddress, m::Int, j::Int, n::Int) where {G,C}
    while j + G - 1 <= n
        ger_group!(alg, Val(G), xlay, C, conj_y, α, x, y, a, j, m)
        j += G
    end
    return ger_group_sizes!(alg, Val(G ÷ 2), xlay, C, conj_y, α, x, y, a, m, j, n)
end

# Columns j, ..., j + G - 1. The elements of `y` and the column addresses
# are formed here, where they are assigned once (see `ger_column!`).
# Columns shorter than a vector take the narrower steps only.
@inline function ger_group!(alg::Vectorized{W}, ::Val{G}, xlay::Layout, ::Type{C},
                            conj_y::Val, α::Number, x, y::AbstractVector,
                            a::ColumnAddress{T}, j::Int, m::Int) where {W,G,C,T}
    ts = ntuple(g -> ger_scalar(C, conj_y, @inbounds(y[j + g - 1])), Val(G))
    cols = ntuple(g -> Contiguous{T}(pointer(a, 1, j + g - 1)), Val(G))
    if m < W
        foreach_tail(@inline((v, i) -> ger_group_step!(xlay, v, C, α, ts, x, cols, i)),
                     Val(W), 1, m)
    else
        ger_group_rows!(alg, xlay, C, α, ts, x, cols, m)
    end
    return nothing
end

# The m >= W rows of the columns `cols`, with the elements `ts` of `y`: the
# head, the vectors, and the tail.
@inline function ger_group_rows!(alg::Vectorized{W,U}, xlay::Layout, ::Type{C}, α::Number,
                                 ts::Tuple{S,Vararg{S}}, x,
                                 cols::Tuple{Contiguous{T},Vararg{Contiguous{T}}},
                                 m::Int) where {W,U,C,S,T}
    narrow = @inline((v, i) -> ger_group_step!(xlay, v, C, α, ts, x, cols, i))
    bs = map(t -> scale_broadcasts(raw_type(Val(W), C), t), ts)
    h = align_head(alg, UnitStride(), cols[1], m)
    h > 0 && foreach_tail(narrow, Val(W), 1, h)
    i = h + 1
    while i + U * W - 1 <= m
        for u in 0:(U - 1)
            ger_group_vector!(xlay, Val(W), C, α, bs, x, cols, i + u * W)
        end
        i += U * W
    end
    while i + W - 1 <= m
        ger_group_vector!(xlay, Val(W), C, α, bs, x, cols, i)
        i += W
    end
    foreach_tail(narrow, Val(W), i, m)
    return nothing
end

# A vector of W rows of every column of the group: x once, the columns loaded
# before any is stored.
@inline function ger_group_vector!(xlay::Layout, ::Val{W}, ::Type{C}, α::Number, bs::Tuple,
                                   x, cols::Tuple, i::Int) where {W,C}
    xv = rget(xlay, Val(W), C, x, i)
    avs = map(col -> rget(UnitStride(), Val(W), C, col, i), cols)
    for g in 1:length(cols)
        rput!(UnitStride(), cols[g], i, raw_axpy(α, raw_scale(bs[g], xv), avs[g]))
    end
    return nothing
end

# The head and the tail: narrower vectors, or one element for w = 1, in the
# order of `ger_group_vector!`.
@inline function ger_group_step!(xlay::Layout, ::Val{w}, ::Type{C}, α::Number, ts::Tuple,
                                 x, cols::Tuple, i::Int) where {w,C}
    if w == 1
        F = real(C)
        xi = widen_to(F, x[i])
        as = map(col -> widen_to(F, col[i]), cols)
        for g in 1:length(cols)
            cols[g][i] = fma_axpy(α, scale(ts[g], xi), as[g])
        end
    else
        xv = rget(xlay, Val(w), C, x, i)
        avs = map(col -> rget(UnitStride(), Val(w), C, col, i), cols)
        for g in 1:length(cols)
            rput!(UnitStride(), cols[g], i, raw_axpy(α, raw_scale(ts[g], xv), avs[g]))
        end
    end
    return nothing
end

# One column. The loop's closure captures `t` and `col` here, where each is
# assigned once: captured in the loop over columns, where they are
# reassigned, they would be boxed.
@inline function ger_column!(shape::Vectorized, lay::Layout, xlay::Layout, ::Type{C},
                             α::Number, t::Number, x, col, m::Int) where {C}
    h = align_head(shape, lay, col, m)
    foreach_vector(@inline((v, i) -> ger_step!(lay, xlay, v, C, α, t, x, col, i)), shape, m,
                   h)
    return nothing
end

# Column j of the matrix operand as a vector operand of the layout.
@inline column_address(::UnitStride, A::ColumnAddress{T}, j::Int, m::Int) where {T} =
    Contiguous{T}(pointer(A, 1, j))
@inline column_address(::NonUnitStride, A::ColumnAddress{T}, j::Int, m::Int) where {T} =
    Strided{T}(pointer(A, 1, j), A.rs)
@inline column_address(::GenericLayout, A::AbstractMatrix, j::Int, m::Int) =
    kernel_view(A, 1:m, j)

# One vector of w elements at row i of the column, or one element for w = 1.
@inline function ger_step!(lay::Layout, xlay::Layout, ::Val{w}, ::Type{C}, α::Number,
                           t::Number, x, col, i::Int) where {w,C}
    if w == 1
        F = real(C)
        @inbounds col[i] = fma_axpy(α, scale(t, widen_to(F, x[i])), widen_to(F, col[i]))
    else
        xv = rget(xlay, Val(w), C, x, i)
        av = rget(lay, Val(w), C, col, i)
        rput!(lay, col, i, raw_axpy(α, raw_scale(t, xv), av))
    end
    return nothing
end

rounding_depth(f::GerKernel, ::Vectorized, ::Type{T}, m::Integer,
               n::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, m, n)
underflow_weight(f::GerKernel, ::Vectorized, ::Type{T}, α::Number, m::Integer,
                 n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n)
