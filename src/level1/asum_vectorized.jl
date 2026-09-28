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
# `iamax` evaluation, in blocks of `32 U W` elements: the largest key of a
# block and whether it has a NaN key come from `U` accumulators of lane-wise
# maxima and sums of keys, which take the vectors as in `asum`, and from the
# remaining elements one at a time. The first block with a NaN key is scanned for its first NaN
# key, which is the result. Otherwise a block replaces the running maximum
# only if its maximum is larger, so the kept block is the first that holds the
# overall maximum, and a scan of that block returns the first index of the
# maximum. Maxima and comparisons are exact and do not depend on the grouping
# (theory, proposition on iamax), so the result equals the reference kernel's
# for every `W` and `U`; the block length changes only the speed.
#
# The defaults follow the rule of `dot`: the accumulators and the operands of
# one iteration take at most 384 bytes. `asum` holds one accumulator and one
# operand of `64` bytes per vector for a real type (`U = 3`), and `128` bytes
# each for a complex type (`U = 1`). `iamax` holds a vector of maxima, one of
# sums of keys and an operand per accumulator: 192 bytes for a real type
# (`U = 2`) and 256 bytes for a complex type (`U = 1`).

default_algorithm(::typeof(asum), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),T <: Complex ? 1 : 3}()
default_algorithm(::typeof(iamax), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),T <: Complex ? 1 : 2}()

function asum_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                     n::Int) where {W,U,T}
    check_vectorized(:asum, x)
    lay isa NonUnitStride && return GC.@preserve x vasum(Val(W), Val(U), lay, Strided(x), n)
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
    lay isa NonUnitStride &&
        return GC.@preserve x viamax(Val(W), Val(U), lay, Strided(x), n)
    return viamax(Val(W), Val(U), lay, x, n)
end

function viamax(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int) where {W,U,T}
    B = 32 * U * W
    # Keys are nonnegative or NaN, so -1 is below every key that is compared.
    best = -one(real(T))
    start = 1
    lo = 1
    @inbounds while lo <= n
        hi = min(lo + B - 1, n)
        m, nan = block_max(Val(W), Val(U), lay, x, lo, hi)
        if nan
            # No earlier block has a NaN key, so the first NaN key is here.
            for j in lo:hi
                isnan(iamax_key(x[j])) && return j
            end
        end
        if m > best
            best = m
            start = lo
        end
        lo = hi + 1
    end
    return first_equal(Val(W), lay, x, start, min(start + B - 1, n), best)
end

# The largest key of x[lo:hi], and whether a key is NaN. The vectors go to U
# accumulators as in `asum`, each a pair of lane-wise maxima by `max`, which
# ignores NaN, and lane-wise sums of the keys, which are NaN exactly when a
# key is NaN because the keys are nonnegative. The remaining elements are
# compared one at a time.
@inline function block_max(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, lo::Int,
                           hi::Int) where {W,U,T}
    R = real(T)
    init = (Vec{W,R}(-one(R)), Vec{W,R}(zero(R)))
    states = ntuple(_ -> init, Val(U))
    i = lo
    @inbounds begin
        while i + U * W - 1 <= hi
            states = max_block(Val(W), states, lay, x, i, typemax(Int))
            i += U * W
        end
        states = max_block(Val(W), states, lay, x, i, hi)
        i += W * ((hi - i + 1) ÷ W)
        m = -one(R)
        nan = false
        for (acc, sums) in states
            nan |= any(sums != sums)
            for l in 1:W
                acc[l] > m && (m = acc[l])
            end
        end
        while i <= hi
            key = iamax_key(x[i])
            nan |= isnan(key)
            key > m && (m = key)
            i += 1
        end
    end
    return (m, nan)
end

@inline function max_block(::Val{W}, states::Tuple{S,Vararg{S}}, lay::Layout, x, i::Int,
                           n::Int) where {W,S}
    return ntuple(@inline(u -> max_step(Val(W), states[u], lay, x, i + (u - 1) * W, n)),
                  Val(length(states)))
end
@inline function max_step(::Val{W}, state::Tuple, lay::Layout, x, j::Int, n::Int) where {W}
    j + W - 1 <= n || return state
    acc, sums = state
    key = iamax_keys(Val(W), lay, x, j)
    return (max(acc, key), sums + key)
end

# The first index in lo:hi whose key equals `best`, which one of them does.
@inline function first_equal(::Val{W}, lay::Layout, x::VecLike{T}, lo::Int, hi::Int,
                             best) where {W,T}
    i = lo
    @inbounds begin
        while i + W - 1 <= hi
            any(iamax_keys(Val(W), lay, x, i) == best) && break
            i += W
        end
        while iamax_key(x[i]) != best
            i += 1
        end
    end
    return i
end

# The keys of x[j], ..., x[j + W - 1], by the formula of `iamax_key`.
@inline iamax_keys(::Val{W}, lay::Layout, x::VecLike{T}, j::Int) where {W,T<:Real} =
    abs(vget(lay, Vec{W,T}, x, j))
@inline function iamax_keys(::Val{W}, lay::Layout, x::VecLike{Complex{R}},
                            j::Int) where {W,R}
    re, im = sget(lay, Vec{W,R}, x, j)
    return abs(re) + abs(im)
end
