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
# before it stores any: with a column stride that is a multiple of 4 KiB, a
# load of the next column after the store of the previous one at the same
# address bits was slower. One column per pass reloads `x` for every column
# and pays the setup of its loop per column. On a Xeon W-2145
# (`doc/measurements/ger_groups_skylake-avx512_20261003`), the groups take
# about half its time for matrices of 8 to 64 rows and columns, 0.2-1 for
# wide matrices of few rows and 0.6-0.85 for tall matrices from memory, with
# AVX-512 and AVX2 code. Matrices of 256 KB to 1 MB with columns of 8 to 16
# KB, held in L2, take up to 1.1 times as long, and Float64 matrices of up to
# 7 rows and columns up to 1.3 times, against a loop over single columns
# that LLVM specialized for each number of rows. In prototypes, groups of
# two real columns kept the L2 matrices near 1 but lost much of the other
# gains. Complex groups take two columns: with four, their broadcasts exceed
# the register budget, and the loop spilled with AVX2 code. Columns shorter
# than a vector take only the narrower steps, without broadcasts.
#
# A column of at least `ALIGN_HEAD_BYTES` whose first element is not at a
# multiple of 64 bytes stores a head of elements first (`align_head`), as the
# elementwise kernels do. The columns of a group share the head of their
# first column when the column stride is a multiple of 64 bytes, so that
# every column has the same offset. Long columns with different offsets take
# one column per pass, each with its own head: without the heads, the groups
# lost their gain on such matrices. A strided or generic matrix takes one
# element per step, one column at a time.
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
        start = ger_groups!(shape, lay, conj_y, α, xa, y, a, m, n)
        @inbounds for j in start:n
            t = conj_y === Val(true) ? conj(y[j]) : y[j]
            ger_column!(shape, lay, α, t, xa, column_address(lay, a, j, m), m)
        end
    end
    return nothing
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
# through groups: in the loop over single columns after the groups, LLVM no
# longer moved the choice of a short column's steps out of the loop, and a
# column of 2-7 rows of Float64 took several times as long on a Xeon W-2145.
@inline ger_groups!(::Vectorized, ::Layout, conj_y::Val, α, x, y, a, m::Int, n::Int) = 1
@inline function ger_groups!(alg::Vectorized, lay::UnitStride, conj_y::Val, α::Number,
                             x::Contiguous, y::AbstractVector, a::ColumnAddress{T}, m::Int,
                             n::Int) where {T}
    (a.cs * sizeof(T)) % 64 == 0 || m * sizeof(T) < ALIGN_HEAD_BYTES || return 1
    return ger_group_sizes!(alg, Val(ger_group(T)), conj_y, α, x, y, a, m, 1, n)
end
@inline ger_group_sizes!(::Vectorized, ::Val{0}, conj_y::Val, α::Number, x::Contiguous,
                         y::AbstractVector, a::ColumnAddress, m::Int, j::Int, n::Int) = j
@inline function ger_group_sizes!(alg::Vectorized, ::Val{G}, conj_y::Val, α::Number,
                                  x::Contiguous, y::AbstractVector, a::ColumnAddress,
                                  m::Int, j::Int, n::Int) where {G}
    while j + G - 1 <= n
        ger_group!(alg, Val(G), conj_y, α, x, y, a, j, m)
        j += G
    end
    return ger_group_sizes!(alg, Val(G ÷ 2), conj_y, α, x, y, a, m, j, n)
end

# Columns j, ..., j + G - 1. The elements of `y` and the column addresses
# are formed here, where they are assigned once (see `ger_column!`).
# Columns shorter than a vector take the narrower steps only.
@inline function ger_group!(alg::Vectorized{W}, ::Val{G}, conj_y::Val, α::Number,
                            x::Contiguous, y::AbstractVector, a::ColumnAddress{T}, j::Int,
                            m::Int) where {W,G,T}
    ts = ntuple(g -> (t = @inbounds(y[j + g - 1]); conj_y === Val(true) ? conj(t) : t),
                Val(G))
    cols = ntuple(g -> Contiguous{T}(pointer(a, 1, j + g - 1)), Val(G))
    if m < W
        foreach_tail(@inline((v, i) -> ger_group_step!(v, α, ts, x, cols, i)), Val(W), 1,
                     m)
    else
        ger_group_rows!(alg, α, ts, x, cols, m)
    end
    return nothing
end

# The m >= W rows of the columns `cols`, with the elements `ts` of `y`: the
# head, the vectors, and the tail.
@inline function ger_group_rows!(alg::Vectorized{W,U}, α::Number, ts::Tuple{T,Vararg{T}},
                                 x::Contiguous, cols::Tuple{Vararg{Contiguous{T}}},
                                 m::Int) where {W,U,T}
    narrow = @inline((v, i) -> ger_group_step!(v, α, ts, x, cols, i))
    bs = map(t -> scale_broadcasts(raw_type(Val(W), T), t), ts)
    h = align_head(alg, UnitStride(), cols[1], m)
    h > 0 && foreach_tail(narrow, Val(W), 1, h)
    i = h + 1
    while i + U * W - 1 <= m
        for u in 0:(U - 1)
            ger_group_vector!(Val(W), α, bs, x, cols, i + u * W)
        end
        i += U * W
    end
    while i + W - 1 <= m
        ger_group_vector!(Val(W), α, bs, x, cols, i)
        i += W
    end
    foreach_tail(narrow, Val(W), i, m)
    return nothing
end

# A vector of W rows of every column of the group: x once, the columns loaded
# before any is stored.
@inline function ger_group_vector!(::Val{W}, α::Number, bs::Tuple, x, cols::Tuple,
                                   i::Int) where {W}
    xv = rget(UnitStride(), Val(W), x, i)
    avs = map(col -> rget(UnitStride(), Val(W), col, i), cols)
    for g in 1:length(cols)
        rput!(UnitStride(), cols[g], i, raw_axpy(α, raw_scale(bs[g], xv), avs[g]))
    end
    return nothing
end

# The head and the tail: narrower vectors, or one element for w = 1, in the
# order of `ger_group_vector!`.
@inline function ger_group_step!(::Val{w}, α::Number, ts::Tuple, x, cols::Tuple,
                                 i::Int) where {w}
    if w == 1
        xi = x[i]
        as = map(col -> col[i], cols)
        for g in 1:length(cols)
            cols[g][i] = fma_axpy(α, scale(ts[g], xi), as[g])
        end
    else
        xv = rget(UnitStride(), Val(w), x, i)
        avs = map(col -> rget(UnitStride(), Val(w), col, i), cols)
        for g in 1:length(cols)
            rput!(UnitStride(), cols[g], i, raw_axpy(α, raw_scale(ts[g], xv), avs[g]))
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
