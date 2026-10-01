# Experimental blocked iamax with vector index recovery. The maximum scan is
# shared with the original prototype; production iamax methods are unchanged.
module VectorIamaxRecovery

import InnerBLAS
import ..BlockIamaxPrototype
const IB = InnerBLAS

# Called only for a mask with at least one true lane. The minimum selects the
# first matching lane without extracting every component of a floating vector.
@inline function first_lane(mask::IB.Vec{W,Bool}, ::Val{:minimum}) where {W}
    lanes = IB.Vec{W,Int32}(ntuple(identity, Val(W)))
    absent = IB.Vec{W,Int32}(W + 1)
    return Int(IB.hmin(IB.SIMD.vifelse(mask, lanes, absent)))
end

# SIMD.bitmask is available in the bench environment's SIMD 3.7.2. The
# minimum variant also works with the package's minimum SIMD version.
@inline function first_lane(mask::IB.Vec{W,Bool}, ::Val{:bits}) where {W}
    if W > 128
        lo, hi = IB.split_halves(mask)
        return any(lo) ? first_lane(lo, Val(:bits)) : W ÷ 2 + first_lane(hi, Val(:bits))
    end
    return trailing_zeros(IB.SIMD.bitmask(mask)) + 1
end

@inline first_lane(mask, ::Val{:hybrid}) = first_lane(mask, Val(:minimum))

@inline use_indexed(::Val, index, hi, records) = false
# A maximum at a block's end or four improving blocks in a row makes repeated
# recovery likely. Finish with one indexed pass instead of reading every
# remaining block twice. The choice depends only on the input data.
@inline use_indexed(::Val{:hybrid}, index, hi, records) = index == hi || records >= 4

@inline matches(key, target, ::Val{false}) = key == target
@inline matches(key, target, ::Val{true}) = key != key

function recover_first(::Val{W}, lay, x, lo::Int, hi::Int, largest,
                       nan::Val, method::Val) where {W}
    target = IB.Vec{W,typeof(largest)}(largest)
    i = lo
    @inbounds while i + W - 1 <= hi
        key = IB.iamax_keys(Val(W), lay, x, i)
        mask = matches(key, target, nan)
        any(mask) && return i - 1 + first_lane(mask, method)
        i += W
    end
    @inbounds while i <= hi
        key = IB.iamax_key(x[i])
        matches(key, largest, nan) && return i
        i += 1
    end
    return 0
end

function scan_blocks(x, lay, ::Val{B}, ::IB.Vectorized{W,U}, n::Int,
                     method::Val) where {B,W,U}
    best = -one(real(eltype(x)))
    index = 0
    records = 0
    lo = 1
    while lo <= n
        hi = lo - 1 + min(B, n - lo + 1)
        largest, has_nan = BlockIamaxPrototype.block_scan(Val(W), Val(U), lay, x, lo, hi)
        has_nan && return recover_first(Val(W), lay, x, lo, hi, largest, Val(true), method)
        if largest > best
            index = recover_first(Val(W), lay, x, lo, hi, largest, Val(false), method)
            best = largest
            records += 1
            if use_indexed(method, index, hi, records)
                return finish_indexed(Val(W), Val(U), lay, x, hi + 1, n, best, index)
            end
        else
            records = 0
        end
        lo = hi + 1
    end
    return index
end

# Continue the production indexed scan from lo, retaining an earlier maximum
# on ties. NaNs still take precedence over every finite or infinite maximum.
function finish_indexed(::Val{W}, ::Val{U}, lay, x, lo::Int, n::Int,
                        best, index::Int) where {W,U}
    R = real(eltype(x))
    I = IB.iamax_lane_type(R)
    step = U * W
    chunk = IB.iamax_chunk(Val(W), Val(U), R)
    while n - lo + 1 >= step
        hi = lo - 1 + min(chunk, step * ((n - lo + 1) ÷ step))
        top = n - hi < step ? n : hi
        largest, j, has_nan = IB.iamax_vectors(Val(W), Val(U), I, lay, x, lo, hi, top)
        has_nan && return recover_first(Val(W), lay, x, lo, top, largest,
                                        Val(true), Val(:minimum))
        if largest > best
            best = largest
            index = j
        end
        lo = top + 1
    end
    @inbounds while lo <= n
        key = IB.iamax_key(x[lo])
        isnan(key) && return lo
        if key > best
            best = key
            index = lo
        end
        lo += 1
    end
    return index
end

function block_iamax(x::AbstractVector, block::Val{B}, alg::IB.Vectorized,
                     method::Val=Val(:minimum)) where {B}
    B isa Int && B > 0 || throw(ArgumentError("block size must be a positive Int"))
    IB.check_one_based(:iamax, x)
    IB.check_algorithm(:iamax, alg, x)
    n = IB.vector_length(x)
    n == 0 && return 0
    IB.check_vectorized_length(:iamax, n)
    lay = IB.layout(x)
    if lay isa IB.NonUnitStride
        return GC.@preserve x scan_blocks(IB.Strided(x), lay, block, alg, n, method)
    end
    return scan_blocks(x, lay, block, alg, n, method)
end

end
