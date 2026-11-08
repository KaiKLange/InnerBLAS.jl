# The 'N' form of the Vectorized `gemv!` that streams the columns, with the
# accumulators in `y` or in a workspace.

"""
    GEMV_COLUMNS_BYTES = 2^20

The size of the stored matrix from which the `'N'` form of the vectorized
`gemv!` takes the column form, which streams the columns of `A` and keeps
the accumulators in `y` or in a workspace: 1 MiB. Column streaming improves
sequential access for large matrices; register blocks avoid intermediate
accumulator traffic for small matrices. The choice changes speed only.
"""
const GEMV_COLUMNS_BYTES = 2^20

"""
    GEMV_COLUMNS_MIN = 32

The number of columns from which the `'N'` form of the vectorized `gemv!`
takes the column form: with fewer columns the blocks read as many
sequential streams as columns, which the hardware prefetches, and the
register blocks can reuse the output accumulators without repeatedly writing
them. The choice changes speed only.
"""
const GEMV_COLUMNS_MIN = 32

"""
    workspace_address(T, ws::Workspace) -> Contiguous{T}

The first address at a 64-byte boundary in `ws` as a unit-stride vector of
elements of type `T`, which the caller keeps alive with `GC.@preserve`. The
checked size of `gemv_workspace_size` leaves room for the elements after it.
"""
@inline function workspace_address(::Type{T}, ws::Workspace) where {T}
    p = pointer(ws, firstindex(ws))
    return Contiguous{T}(Ptr{T}(p + aligned_offset(UInt(p), 64)))
end

# The column form: the accumulators `acc`, which are y itself with β == 0
# and the compute type, and a workspace of the compute type `S` otherwise,
# zeroed; groups of C columns added to all of them, single columns after
# the last group; then y = fma_axpy(α, acc, scale(β, y)), with -0.0 in
# place of β*y when the accumulators are y. Unit-stride layout only.
@inline function gemv_n_columns!(::Val{W}, ::Val{C}, lay::UnitStride, ::Type{S}, α::Number,
                                 A, x, acc, m::Int, n::Int, β::Number=false,
                                 y=acc) where {W,C,S}
    foreach_vector(@inline((v, i) -> fill_step!(lay, v, zero(S), acc, i)),
                   Vectorized{W,C}(), m)
    j = 1
    while j + C - 1 <= n
        gemv_columns_group!(Val(W), Val(C), lay, S, A, x, acc, m, j)
        j += C
    end
    while j <= n
        gemv_columns_group!(Val(W), Val(1), lay, S, A, x, acc, m, j)
        j += 1
    end
    foreach_vector(@inline((v, i) -> gemv_store_step!(lay, v, α, acc, β, y, i)),
                   Vectorized{W,C}(), m)
    return nothing
end
# The store of the w elements at i: y[i] = fma_axpy(α, acc[i], scale(β, y[i]))
# with -0.0 in place of β*y[i] when β == 0.
@inline function gemv_store_step!(lay::Layout, ::Val{w}, α::Number, acc::VecLike{T},
                                  β::Number, y, i::Int) where {w,T}
    if w == 1
        @inbounds y[i] = finish(α, β, acc[i], ElementLoad(y, i))
    elseif T <: Real
        store_block!(lay, Val(w), α, β, y, i, vget(lay, Vec{w,T}, acc, i))
    else
        store_block!(lay, Val(w), α, β, y, i, sget(lay, Vec{w,real(T)}, acc, i)...)
    end
    return nothing
end
# Columns j, ..., j + C - 1 added to y, each vector of y by the C columns in
# order, then the elements after the last full vector one at a time.
@inline function gemv_columns_group!(::Val{W}, ::Val{C}, lay::UnitStride, ::Type{S}, A,
                                     x::VecLike{T}, y, m::Int, j::Int) where {W,C,S,T<:Real}
    V = Vec{W,S}
    xs = ntuple(@inline(c -> V(widen_to(S, @inbounds(x[j + c - 1])))), Val(C))
    i = 1
    @inbounds while i + W - 1 <= m
        yput!(lay, y, i, gemv_columns_step(vget(lay, V, y, i), lay, A, xs, i, j))
        i += W
    end
    # Scalar loads that LLVM cannot combine into a hardware gather
    # (`tail_element`); the rows are fewer than W.
    @inbounds while i <= m
        yi = widen_to(S, y[i])
        for c in 1:C
            yi = fma_dot(yi, widen_to(S, tail_element(A, i, j + c - 1)),
                         widen_to(S, x[j + c - 1]))
        end
        y[i] = yi
        i += 1
    end
    return nothing
end
@inline function gemv_columns_step(yv::V, lay::Layout, A, xs::NTuple{C,V}, i::Int,
                                   j::Int) where {C,V<:Vec}
    for c in 1:C
        yv = fma(aget(lay, V, A, i, j + c - 1), xs[c], yv)
    end
    return yv
end
@inline function gemv_columns_group!(::Val{W}, ::Val{C}, lay::UnitStride, ::Type{S}, A,
                                     x::VecLike{<:Complex}, y, m::Int,
                                     j::Int) where {W,C,S}
    F = real(S)
    V = Vec{W,F}
    xrs = ntuple(@inline(c -> V(real(widen_to(F, @inbounds(x[j + c - 1]))))), Val(C))
    xis = ntuple(@inline(c -> V(imag(widen_to(F, @inbounds(x[j + c - 1]))))), Val(C))
    i = 1
    @inbounds while i + W - 1 <= m
        yr, yi = sget(lay, V, y, i)
        ysput!(lay, y, i, gemv_columns_step(yr, yi, lay, A, xrs, xis, i, j)...)
        i += W
    end
    @inbounds while i <= m
        yi = widen_to(F, y[i])
        for c in 1:C
            yi = fma_dot(yi, widen_to(F, A[i, j + c - 1]), widen_to(F, x[j + c - 1]))
        end
        y[i] = yi
        i += 1
    end
    return nothing
end
@inline function gemv_columns_step(yr::V, yi::V, lay::Layout, A, xrs::NTuple{C,V},
                                   xis::NTuple{C,V}, i::Int, j::Int) where {C,V<:Vec}
    for c in 1:C
        ar, ai = asget(lay, V, A, i, j + c - 1)
        yr, yi = split_fma(Val(false), yr, yi, ar, ai, xrs[c], xis[c])
    end
    return (yr, yi)
end

rounding_depth(f::typeof(gemv!), alg::Streaming, ::Type{T}, m::Integer,
               k::Integer) where {T<:Number} =
    rounding_depth(f, loop_algorithm(alg), T, m, k)
underflow_weight(f::typeof(gemv!), alg::Streaming, ::Type{T}, α::Number, m::Integer,
                 k::Integer) where {T<:Number} =
    underflow_weight(f, loop_algorithm(alg), T, α, m, k)
