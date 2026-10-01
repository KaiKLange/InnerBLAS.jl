# The Vectorized kernels of `asum` and `iamax`.
#
# `asum` evaluation, as for `dot`: `U` vector accumulators start at zero; each
# main-loop iteration adds the absolute values of the real components of `U`
# consecutive vectors of `W` elements (`rget`: `W` lanes for a real, `2W`
# lanes with the real and imaginary parts interleaved for a complex type),
# vector `u` to accumulator `u`; the remaining full vectors go to accumulators
# 1, 2, ... in order; the accumulators are summed by `tree_sum` and the lanes
# by `hsum`; the tail of fewer than `W` elements is summed serially into `t`
# from zero, as in the reference kernel, and the result is `s + t`.
#
# Rounding depth, with `k = ⌈n/(U W)⌉`: a term is rounded by at most `k`
# additions of its lane, `⌈log₂ U⌉` of the accumulator tree, `log₂ L` of the
# lane tree for `L = W` or `2W` lanes, and the final addition. A tail term is
# rounded by at most `W - 1` (`2(W - 1)`) additions and the final addition:
#
#     D = max(k + ⌈log₂ U⌉ + log₂ W + 1, W)          for a real type,
#     D = max(k + ⌈log₂ U⌉ + log₂ W + 2, 2W - 1)     for a complex type.
#
# `iamax` evaluation, in one pass over the full main-loop iterations of `U`
# vectors of `W` elements: `U` accumulators, each a vector `m` of lane-wise
# largest keys and a vector `t` of the offsets, from the start `lo` of the
# chunk, of the vectors in which they were found, start at `m = -1` and
# `t = 0`. In each iteration vector `u` goes to accumulator `u`, and a lane
# takes its key `k` and the vector's offset only if `k > m`, so each lane keeps
# the first of its equal maxima. A vector of sums of the keys,
# shared by the accumulators, is NaN exactly when a key is NaN, because keys
# are nonnegative. After the loop, the largest key `M` of all lanes is found by
# a tree of maxima, and the result of the vectors is the smallest element index
# `lo - 1 + t + l` among the lanes `l` whose maximum is `M`; this also holds
# for the vectors of accumulator 1 described next. The
# remaining elements, fewer than `U W`, take single iterations of one vector,
# the last of which ends at `n` and can overlap elements already compared;
# these are not larger than the maximum so far, and a vector's maximum
# replaces it only if larger, so the overlap does not change the result. A NaN
# sum makes the vectors be scanned from the start of the range for the first
# NaN key, which is the result, since no earlier range has one. `t` has the
# width of a lane, `Int32` for 32-bit and `Int64` for 64-bit parts, so the loop
# runs in chunks of fewer than `typemax(Int32)` elements for 32-bit parts
# (`iamax_chunk`), whose results are combined in order with strict `>`, as
# the iterations of one chunk are. Maxima and comparisons are exact and do not
# depend on the grouping (theory, proposition on iamax), so the result equals
# the reference kernel's for every `W` and `U`; `W` and `U` change only the
# speed. A vector shorter than one iteration of `U W` elements takes the loop
# over single elements, the fastest for such lengths.

# The defaults follow the rule of `dot`: the accumulators and the operands of
# one iteration take at most 384 bytes. `asum` holds one accumulator and one
# operand per vector, 64 bytes each with three accumulators (`U = 3`). Its
# vectors hold the components of the elements, so a complex type takes
# 32-byte vectors (`narrow_width`), which hold 64 bytes of components, and the
# same three accumulators; with 64-byte vectors of complex elements one
# accumulator would fit, and its chain of additions took 60% longer than
# OpenBLAS on a Xeon W-2145. `iamax` holds per accumulator a vector of
# maxima, one of vector offsets and its operands, and one vector of sums of keys:
# 256 bytes with one accumulator for a real type and 320 for a complex type,
# whose keys need the real and imaginary parts; two accumulators would take
# 448 and 576 bytes (`U = 1`).

default_algorithm(::typeof(asum), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),3}()
default_algorithm(::typeof(iamax), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),1}()

function asum_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                     n::Int) where {W,U,T}
    check_vectorized(:asum, x)
    check_vectorized_length(:asum, n)
    lay isa NonUnitStride &&
        return GC.@preserve x vasum(Val(W), Val(U), lay, Strided(x), n)
    return vasum(Val(W), Val(U), lay, x, n)
end

function vasum(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int) where {W,U,T}
    V = raw_type(Val(W), T)
    accs = ntuple(_ -> zero(V), Val(U))
    i = 1
    @inbounds begin
        while i + U * W - 1 <= n
            accs = asum_block(Val(W), accs, lay, x, i, typemax(Int))
            i += U * W
        end
        # Fewer than U full vectors remain: accumulator u takes the one at
        # i + (u - 1) W if it exists.
        accs = asum_block(Val(W), accs, lay, x, i, n)
        i += W * ((n - i + 1) ÷ W)
        s = hsum(tree_sum(accs))
        t = zero(real(T))
        while i <= n
            t = asum_add(t, x[i])
            i += 1
        end
    end
    return s + t
end

# Add the absolute components of the vectors at i, i + W, ... to accumulators
# 1, 2, ..., each vector only if all its elements are within 1:n. The main
# loop passes n = typemax(Int), for which the compiler removes the tests.
@inline function asum_block(::Val{W}, accs::Tuple{V,Vararg{V}}, lay::Layout, x, i::Int,
                            n::Int) where {W,V<:Vec}
    return ntuple(@inline(u -> asum_step(Val(W), accs[u], lay, x, i + (u - 1) * W, n)),
                  Val(length(accs)))
end
@inline function asum_step(::Val{W}, acc::Vec, lay::Layout, x, j::Int, n::Int) where {W}
    j + W - 1 <= n || return acc
    return acc + abs(rget(lay, Val(W), x, j))
end

function rounding_depth(::typeof(asum), ::Vectorized{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    k = cld(Int(n), U * W)
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(W) + 1
    return T <: Complex ? max(k + trees + 1, 2W - 1) : max(k + trees, W)
end

function iamax_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                      n::Int) where {W,U,T}
    check_vectorized(:iamax, x)
    check_vectorized_length(:iamax, n)
    chunk = iamax_chunk(Val(W), Val(U), real(T))
    lay isa NonUnitStride &&
        return GC.@preserve x viamax(Val(W), Val(U), lay, Strided(x), n, chunk)
    return viamax(Val(W), Val(U), lay, x, n, chunk)
end

"""
    iamax_lane_type(R) -> Type

The integer type of the lanes that record vector offsets for keys of the real
type `R`: `Int32` for 32-bit and `Int64` for 64-bit parts, the width of a lane.
"""
iamax_lane_type(::Type{R}) where {R} = sizeof(R) == 4 ? Int32 : Int64

"""
    iamax_chunk(Val(W), Val(U), R) -> Int

The elements per chunk of the vectorized `iamax`: the largest multiple of
`U W` that is at most `typemax(I) - 2 U W` for `I = iamax_lane_type(R)`. The
last chunk also takes the fewer than `U W` remaining elements, as vectors of
accumulator 1 whose offsets are below `chunk + U W`, so every offset fits in
`I` with a margin of one iteration.
"""
function iamax_chunk(::Val{W}, ::Val{U}, ::Type{R}) where {W,U,R}
    step = U * W
    top = min(typemax(iamax_lane_type(R)) - 2 * step, typemax(Int) - 2 * step)
    return step * (Int(top) ÷ step)
end

# The index for chunks of `chunk` elements, a positive multiple of `U W` no
# larger than `iamax_chunk`; `iamax` passes that, and the tests smaller ones,
# for the combination of chunks without a vector of 2^31 elements.
function viamax(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int,
                chunk::Int) where {W,U,T}
    R = real(T)
    I = iamax_lane_type(R)
    step = U * W
    # Keys are nonnegative or NaN, so -1 is below every key that is compared.
    best = -one(R)
    k = 0
    lo = 1
    @inbounds while n - lo + 1 >= step
        hi = lo - 1 + min(chunk, step * ((n - lo + 1) ÷ step))
        # The last chunk also takes the remaining elements, as vectors of
        # accumulator 1, the last of which ends at n.
        top = n - hi < step ? n : hi
        m, j, nan = iamax_vectors(Val(W), Val(U), I, lay, x, lo, hi, top)
        if nan
            for i in lo:top
                isnan(iamax_key(x[i])) && return i
            end
        end
        if m > best
            best = m
            k = j
        end
        lo = top + 1
    end
    lo > n && return k
    # Fewer than U W elements in all: one element at a time.
    @inbounds for i in lo:n
        key = iamax_key(x[i])
        isnan(key) && return i
        if key > best
            best = key
            k = i
        end
    end
    return k
end

# The largest key of x[lo:top], the first index of it, and whether a key is
# NaN: the full iterations in x[lo:hi], then vectors of accumulator 1 up to
# `top`, the last of which ends at `top` and can overlap the elements before
# it. The lanes record the offsets from `lo` of the vectors that gave their
# maxima.
@inline function iamax_vectors(::Val{W}, ::Val{U}, ::Type{I}, lay::Layout, x::VecLike{T},
                               lo::Int, hi::Int, top::Int) where {W,U,I,T}
    R = real(T)
    V = Vec{W,R}
    ms = ntuple(_ -> V(-one(R)), Val(U))
    ts = ntuple(_ -> zero(Vec{W,I}), Val(U))
    sums = zero(V)
    i = lo
    @inbounds while i <= hi
        ms, ts, sums = iamax_block(Val(W), ms, ts, sums, lay, x, i, lo)
        i += U * W
    end
    m1, t1 = ms[1], ts[1]
    @inbounds while i <= top
        j = min(i, top - W + 1)
        m1, t1, sums = iamax_step(Val(W), m1, t1, sums, lay, x, j, lo)
        i = j + W
    end
    ms = Base.setindex(ms, m1, 1)
    ts = Base.setindex(ts, t1, 1)
    M = hmax(tree_max(ms))
    return (M, first_index(Val(W), ms, ts, M, lo), any(sums != sums))
end

# The smallest element index, in Int, among the lanes whose maximum is M.
@inline function first_index(::Val{W}, ms::Tuple, ts::Tuple, M, lo::Int) where {W}
    lane = Vec{W,Int}(ntuple(identity, Val(W)))
    big = Vec{W,Int}(typemax(Int))
    idx = ntuple(@inline(u -> lane_index(Val(W), ms[u], ts[u], M, lo, lane, big)),
                 Val(length(ms)))
    return hmin(tree_min(idx))
end
@inline function lane_index(::Val{W}, m::Vec, t::Vec, M, lo::Int, lane::Vec,
                            big::Vec) where {W}
    e = convert(Vec{W,Int}, t) + (lo - 1) + lane
    return SIMD.vifelse(m == typeof(m)(M), e, big)
end

# Accumulator u takes the vector at i + (u - 1) W.
@inline function iamax_block(::Val{W}, ms::Tuple, ts::Tuple, sums::Vec, lay::Layout, x,
                             i::Int, lo::Int) where {W}
    U = length(ms)
    steps = ntuple(@inline(u -> iamax_step(Val(W), ms[u], ts[u], zero(sums), lay, x,
                                           i + (u - 1) * W, lo)), Val(U))
    return (map(first, steps), map(@inline(p -> p[2]), steps),
            sums + tree_sum(map(last, steps)))
end

# A lane takes the key of the vector at j and the vector's offset from lo
# where the key is larger than its maximum; `s` adds the keys.
@inline function iamax_step(::Val{W}, m::Vec, t::Vec{W,I}, s::Vec, lay::Layout, x, j::Int,
                            lo::Int) where {W,I}
    key = iamax_keys(Val(W), lay, x, j)
    gt = key > m
    return (SIMD.vifelse(gt, key, m), SIMD.vifelse(gt, Vec{W,I}(I(j - lo)), t), s + key)
end

# The keys of x[j], ..., x[j + W - 1], by the formula of `iamax_key`.
@inline iamax_keys(::Val{W}, lay::Layout, x::VecLike{T}, j::Int) where {W,T<:Real} =
    abs(vget(lay, Vec{W,T}, x, j))
@inline function iamax_keys(::Val{W}, lay::Layout, x::VecLike{Complex{R}},
                            j::Int) where {W,R}
    re, im = sget(lay, Vec{W,R}, x, j)
    return abs(re) + abs(im)
end
