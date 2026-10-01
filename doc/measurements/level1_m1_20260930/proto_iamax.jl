# Experimental blocked iamax for the local level-1 measurements.
# The first pass keeps maxima and NaN sums. Only a block that improves the
# maximum needs a second scan to locate its first occurrence. This module
# adds no methods to InnerBLAS.
module BlockIamaxPrototype

import InnerBLAS
const IB = InnerBLAS

@inline function block_scan(::Val{W}, ::Val{U}, lay, x, lo::Int,
                            hi::Int) where {W,U}
    R = real(eltype(x))
    V = IB.Vec{W,R}
    ms = ntuple(_ -> V(-one(R)), Val(U))
    ss = ntuple(_ -> zero(V), Val(U))
    i = lo
    @inbounds begin
        while i + U * W - 1 <= hi
            keys = let start = i
                ntuple(@inline(u -> IB.iamax_keys(Val(W), lay, x, start + (u - 1) * W)), Val(U))
            end
            ms = map(max, ms, keys)
            ss = map(+, ss, keys)
            i += U * W
        end
        while i + W - 1 <= hi
            key = IB.iamax_keys(Val(W), lay, x, i)
            ms = Base.setindex(ms, max(ms[1], key), 1)
            ss = Base.setindex(ss, ss[1] + key, 1)
            i += W
        end
        largest = IB.hmax(IB.tree_max(ms))
        sums = IB.tree_sum(ss)
        has_nan = any(sums != sums)
        while i <= hi
            key = IB.iamax_key(x[i])
            has_nan |= isnan(key)
            key > largest && (largest = key)
            i += 1
        end
    end
    return largest, has_nan
end

function scan_blocks(x, lay, ::Val{B}, ::IB.Vectorized{W,U}, n::Int) where {B,W,U}
    R = real(eltype(x))
    best = -one(R)
    index = 0
    lo = 1
    @inbounds while lo <= n
        hi = lo - 1 + min(B, n - lo + 1)
        largest, has_nan = block_scan(Val(W), Val(U), lay, x, lo, hi)
        if has_nan
            for j in lo:hi
                isnan(IB.iamax_key(x[j])) && return j
            end
        end
        if largest > best
            for j in lo:hi
                if IB.iamax_key(x[j]) == largest
                    index = j
                    break
                end
            end
            best = largest
        end
        lo = hi + 1
    end
    return index
end

function block_iamax(x::AbstractVector, block::Val{B}=Val(1024),
                     alg::IB.Vectorized=IB.default_algorithm(IB.iamax, x)) where {B}
    B isa Int && B > 0 || throw(ArgumentError("block size must be a positive Int"))
    IB.check_one_based(:iamax, x)
    IB.check_algorithm(:iamax, alg, x)
    n = IB.vector_length(x)
    n == 0 && return 0
    IB.check_vectorized_length(:iamax, n)
    lay = IB.layout(x)
    if lay isa IB.NonUnitStride
        return GC.@preserve x scan_blocks(IB.Strided(x), lay, block, alg, n)
    end
    return scan_blocks(x, lay, block, alg, n)
end

export block_iamax

end
