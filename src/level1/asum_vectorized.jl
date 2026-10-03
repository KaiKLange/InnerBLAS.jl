# The Vectorized kernel of `asum`.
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
# The default follows the rule of `dot`: the accumulators and the operands of
# one iteration take at most 384 bytes. `asum` holds one accumulator and one
# operand per vector, 64 bytes each with three accumulators (`U = 3`). Its
# vectors hold the components of the elements, so a complex type takes
# 32-byte vectors (`narrow_width`), which hold 64 bytes of components, and the
# same three accumulators; with 64-byte vectors of complex elements one
# accumulator would fit, and its chain of additions took 60% longer than
# OpenBLAS on a Xeon W-2145.

default_algorithm(::typeof(asum), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),3}()

function asum_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                     n::Int) where {W,U,T}
    check_vectorized(:asum, x)
    check_vectorized_length(:asum, n)
    lay isa NonUnitStride &&
        return GC.@preserve x vasum(Val(W), Val(U), lay, Strided(x), n)
    return vasum(Val(W), Val(U), lay, x, n)
end

# `asum` keeps unaligned loads for misaligned operands (`Realigned`): on an
# Apple M1 the realigned loop took 1.5 times the time of the unaligned
# loads for 32 to 64 KiB of Float64 or Float32, and 1.25 at 256 KiB, where
# on a Xeon W-2145 it took 0.65; a gain on one machine that loses elsewhere
# is a choice for a tuned profile, not a default.
function vasum(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int) where {W,U,T}
    V = raw_type(Val(W), T)
    return vasum_from(Val(W), Val(U), lay, x, n, ntuple(_ -> zero(V), Val(U)), 1)
end
# The loop from index i with the accumulators accs, inlined into the
# methods above, so that each holds its loops.
@inline function vasum_from(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int,
                            accs::Tuple, i::Int) where {W,U,T}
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
