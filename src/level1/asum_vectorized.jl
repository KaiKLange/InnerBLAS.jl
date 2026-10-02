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
# speed. A vector shorter than one iteration of `U W` elements takes two
# overlapping narrower vectors or the loop over single elements, whichever
# was faster for its length (`iamax_short`).
#
# From `iamax_search_length(T)` elements on, a second loop takes its place
# (`viamax_search`), with one vector `m` of lane-wise largest keys and one
# vector `t` of iteration offsets. Each iteration reduces its `U` vectors of
# keys lane by lane by a tree of maxima, and a lane takes the result and the
# offset of the iteration from `lo` only if it is larger than `m`. After the
# loop, the largest key `M` and the smallest offset among the lanes holding
# it give an iteration in which `M` occurs, and before which it does not, and
# the result is the first element from the start of that iteration whose key
# equals `M`, found by a scan of at most `U` vectors. The remaining vectors are
# iterations of one vector, the last of which ends at `n` and can overlap. For
# 32-bit parts the maxima are taken over the bit patterns of the keys as
# unsigned integers: keys are nonnegative or NaN, and the unsigned order of the
# patterns is the order of the values, with every NaN above `+Inf`, so `M` is
# a NaN pattern exactly when a key is; with flush-to-zero of subnormal inputs,
# under which the comparisons of the scan treat subnormal keys as zero, a `M`
# below `floatmin` starts the scan at `lo`. For 64-bit parts, for which NEON
# has no integer maximum, the maxima are `a > b ? a : b` on the keys and a
# vector of sums of the keys detects NaN. Complex keys of a unit-stride array
# take the real and imaginary parts from the two halves of the loaded
# components by in-lane shuffles, which puts the elements of a vector in
# another lane order; the maximum and the iteration offset do not depend on
# it, and the scan reads the keys in element order. The result equals the
# reference kernel's, as for the loop above.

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
# 448 and 576 bytes. The search loop holds one vector of maxima, one of
# offsets, the `U` vectors of keys of an iteration and, for 64-bit parts,
# the vector of sums that detects NaN, so `U = 4` for `Float32`, `U = 3` for
# `Float64` and `U = 2` for a complex type, whose keys need both parts, take
# at most 384 bytes; with `U = 4` the `Float64` loop spilled with the 16
# registers of AVX2, and on a Xeon W-2145 (AVX-512) `U = 3` took 1.04 times
# the time of `U = 4` in L2. The loop over vectors with its own accumulators runs with
# `U = 1` below `iamax_search_length`, whatever the `U` of the algorithm.
# On a Xeon W-2145 the search loop took 0.40 of the time of the loop over
# vectors for real types in L1 and L2 with unsigned maxima, 0.52 with
# floating-point maxima, and 0.78-0.84 for complex types; with AVX2 code the
# floating-point maxima took 0.62 for Float64 and the unsigned ones 0.89.

default_algorithm(::typeof(asum), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),3}()
default_algorithm(::typeof(iamax), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),T === Float64 ? 3 : T <: Complex ? 2 : 4}()

"""
    iamax_search_length(T) -> Int

The length from which the vectorized `iamax` uses its search loop: 256 for
`Float32`, 512 for `Float64` and `ComplexF32`, and 1024 for `ComplexF64`.
Below it the loop over vectors is faster: on a Xeon W-2145 the search loop
took 1.2 to 1.6 times as long at 32 to 128 elements, and from these lengths on
it took at most the time of the loop over vectors, aligned and offset.
"""
iamax_search_length(::Type{T}) where {T} =
    T === Float32 ? 256 : T === ComplexF64 ? 1024 : 512

function asum_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                     n::Int) where {W,U,T}
    check_vectorized(:asum, x)
    check_vectorized_length(:asum, n)
    lay isa NonUnitStride &&
        return GC.@preserve x vasum(Val(W), Val(U), lay, Strided(x), n)
    return vasum(Val(W), Val(U), lay, x, n)
end

# An operand loaded realigned, as in `vdot`: the first block unaligned,
# then blocks of realigned vectors up to `main_length`, then the plain loop.
function vasum(::Val{W}, ::Val{U}, lay::UnitStride, x::Realigned{T},
               n::Int) where {W,U,T<:Real}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    xu = unaligned(x)
    i = 1
    nm = main_length(x, n, W)
    if U * W <= n
        accs = asum_block(Val(W), accs, lay, xu, i, typemax(Int))
        i += U * W
    end
    if i + U * W - 1 <= nm
        prev = aligned_block(V, x, i)
        while i + U * W - 1 <= nm
            accs, prev = realigned_fold(asum_fold, V, accs, x, i, prev, Val(U), Val(U))
            i += U * W
        end
    end
    return vasum_from(Val(W), Val(U), lay, xu, n, accs, i)
end

# The update of accumulator u by one vector, for `realigned_fold`.
@inline asum_fold(accs::Tuple{V,Vararg{V}}, ::Val{u}, v::V) where {V<:Vec,u} =
    Base.setindex(accs, accs[u] + abs(v), u)

function vasum(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int) where {W,U,T}
    # A misaligned unit-stride real operand of REALIGN_BYTES and more is
    # loaded realigned; the test is here, as in `vdot`.
    if lay isa UnitStride && x isa AbstractVector && realigns(x, n, W * sizeof(T))
        return realigned(Val(W), x, n) do xr
            vasum(Val(W), Val(U), lay, xr, n)
        end
    end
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

function iamax_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                      n::Int) where {W,U,T}
    check_vectorized(:iamax, x)
    check_vectorized_length(:iamax, n)
    if n < iamax_search_length(T)
        chunk = iamax_chunk(Val(W), Val(1), real(T))
        lay isa NonUnitStride &&
            return GC.@preserve x viamax(Val(W), Val(1), lay, Strided(x), n, chunk)
        return viamax(Val(W), Val(1), lay, x, n, chunk)
    end
    chunk = iamax_chunk(Val(W), Val(U), real(T))
    lay isa NonUnitStride &&
        return GC.@preserve x viamax_search(Val(W), Val(U), lay, Strided(x), n, chunk)
    return viamax_search(Val(W), Val(U), lay, x, n, chunk)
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
    # Fewer than U W elements in all: two overlapping vectors, or one element
    # at a time.
    if n > 4
        j = iamax_short(Val(W), lay, x, n)
        j > 0 && return j
    end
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

# The index of 1 <= n < U W elements by two vectors of w elements, x[1:w] and
# x[n-w+1:n], which together cover them, for w < n <= 2w with w = 4, 8 or 16
# and w < W (`iamax_two`), and otherwise 0. On a Xeon W-2145 the two vectors
# took 0.54-0.93 of the time of the loop over single elements; for n <= 4 the
# loop was faster.
@inline function iamax_short(::Val{W}, lay::Layout, x, n::Int) where {W}
    W > 16 && 16 < n <= 32 && return iamax_two(Val(16), lay, x, n)
    W > 8 && 8 < n <= 16 && return iamax_two(Val(8), lay, x, n)
    W > 4 && 4 < n <= 8 && return iamax_two(Val(4), lay, x, n)
    return 0
end

# Lane l keeps the larger key of x[l] and x[n-w+l], the first on equality,
# with its index; an element in both vectors has the same key in both, so the
# overlap does not change the result. The index is the smallest among the
# lanes whose key is the largest. The sum of the keys is NaN exactly when a
# key is NaN, and the first NaN is then found one element at a time.
@inline function iamax_two(::Val{w}, lay::Layout, x::VecLike{T}, n::Int) where {w,T}
    R = real(T)
    k1 = iamax_keys(Val(w), lay, x, 1)
    k2 = iamax_keys(Val(w), lay, x, n - w + 1)
    s = k1 + k2
    if any(s != s)
        @inbounds for i in 1:n
            isnan(iamax_key(x[i])) && return i
        end
    end
    gt = k2 > k1
    m = SIMD.vifelse(gt, k2, k1)
    lane = Vec{w,Int}(ntuple(identity, Val(w)))
    e = SIMD.vifelse(gt, lane + (n - w), lane)
    return hmin(SIMD.vifelse(m == Vec{w,R}(hmax(m)), e, Vec{w,Int}(typemax(Int))))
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

# The search loop: chunks as in `viamax`; the elements after the last full
# iteration are iterations of one vector, and fewer than W elements in all are
# compared one at a time.
function viamax_search(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int,
                       chunk::Int) where {W,U,T}
    R = real(T)
    I = iamax_lane_type(R)
    mode = Val(sizeof(R) == 4 ? :int : :fp)
    step = U * W
    best = -one(R)
    k = 0
    lo = 1
    @inbounds while n - lo + 1 >= W
        hi = lo - 1 + min(chunk, step * ((n - lo + 1) ÷ step))
        top = n - hi < step ? n : hi
        M, j, nan = iamax_search(mode, Val(W), Val(U), I, lay, x, lo, hi, top)
        nan && return iamax_scan(Val(W), lay, x, lo, top, zero(R), true)
        if M > best
            best = M
            k = j
        end
        lo = top + 1
    end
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
# NaN: iterations of U vectors in x[lo:hi], then of one vector up to top, the
# last of which ends at top.
@inline function iamax_search(mode::Val, ::Val{W}, ::Val{U}, ::Type{I}, lay::Layout,
                              x::VecLike{T}, lo::Int, hi::Int, top::Int) where {W,U,I,T}
    R = real(T)
    m = search_init(mode, Val(W), R)
    t = zero(Vec{W,I})
    s = zero(Vec{W,R})
    i = lo
    @inbounds while i <= hi
        m, t, s = search_step(mode, Val(W), Val(U), I, lay, x, i, lo, m, t, s)
        i += U * W
    end
    @inbounds while i <= top
        j = min(i, top - W + 1)
        m, t, s = search_step(mode, Val(W), Val(1), I, lay, x, j, lo, m, t, s)
        i = j + W
    end
    M = hmax(m)
    nan = mode === Val(:int) ? M > reinterpret(unsigned_type(R), R(Inf)) : any(s != s)
    nan && return (zero(R), 0, true)
    tstar = hmin(SIMD.vifelse(m == typeof(m)(M), t, Vec{W,I}(typemax(I))))
    key = mode === Val(:int) ? reinterpret(R, M) : M
    # With flush-to-zero the comparisons of the scan treat subnormal keys as
    # zero, while the bit patterns order them: a largest key below floatmin
    # is searched from lo, where the scan finds the first key equal to it in
    # that environment, as the reference kernel does.
    start = mode === Val(:int) && key < floatmin(R) ? lo : lo + Int(tstar)
    return (key, iamax_scan(Val(W), lay, x, start, top, key, false), false)
end

unsigned_type(::Type{Float32}) = UInt32
unsigned_type(::Type{Float64}) = UInt64

@inline search_init(::Val{:int}, ::Val{W}, ::Type{R}) where {W,R} =
    zero(Vec{W,unsigned_type(R)})
@inline search_init(::Val{:fp}, ::Val{W}, ::Type{R}) where {W,R} = Vec{W,R}(-one(R))
@inline search_rep(::Val{:int}, k::Vec{W,R}) where {W,R} =
    reinterpret(Vec{W,unsigned_type(R)}, k)
@inline search_rep(::Val{:fp}, k::Vec) = k
@inline search_max(a::V, b::V) where {V<:Vec} = SIMD.vifelse(a > b, a, b)
@inline search_tree(r::Tuple{Any}) = r[1]
@inline function search_tree(r::Tuple)
    h = cld(length(r), 2)
    return search_max(search_tree(ntuple(k -> r[k], Val(h))),
                      search_tree(ntuple(k -> r[h + k], Val(length(r) - h))))
end

# One iteration of u vectors at i; s adds the keys for floating-point maxima.
@inline function search_step(mode::Val, ::Val{W}, ::Val{u}, ::Type{I}, lay::Layout, x,
                             i::Int, lo::Int, m, t, s) where {W,u,I}
    keys = ntuple(@inline(v -> search_keys(Val(W), lay, x, i + (v - 1) * W)), Val(u))
    mi = search_tree(map(@inline(k -> search_rep(mode, k)), keys))
    gt = mi > m
    m = SIMD.vifelse(gt, mi, m)
    t = SIMD.vifelse(gt, Vec{W,I}((i - lo) % I), t)
    if mode === Val(:fp)
        s = s + tree_sum(keys)
    end
    return m, t, s
end

# The keys of the W elements at j, for a complex unit-stride array in the lane
# order of in-lane shuffles of the two halves of the loaded components.
@inline search_keys(::Val{W}, lay::Layout, x::VecLike{T}, j::Int) where {W,T} =
    iamax_keys(Val(W), lay, x, j)
@inline function search_keys(::Val{W}, lay::UnitStride, x::VecLike{Complex{R}},
                             j::Int) where {W,R}
    re, im = halves_parts(rget(lay, Val(W), x, j))
    return abs(re) + abs(im)
end

# The real and imaginary parts of the components in v: per 16-byte block b of
# a half, the parts of block b of the first half, then of block b of the
# second half; the even and odd lanes when a half is shorter than a block.
@generated function halves_parts(v::Vec{N,R}) where {N,R}
    h = N ÷ 2
    L = 16 ÷ sizeof(R)
    if h < L || h % L != 0
        re = Tuple(0:2:(N - 1))
        im = Tuple(1:2:(N - 1))
    else
        order = [half + b * L + c
                 for b in 0:(h ÷ L - 1) for half in (0, h) for c in 0:2:(L - 1)]
        re = Tuple(order)
        im = Tuple(order .+ 1)
    end
    return :((shufflevector(v, Val($re)), shufflevector(v, Val($im))))
end

# The first index j in i:top whose key is NaN (nan) or equals `target`, by
# vectors in element order, the last of which ends at top; 0 if there is none.
@inline function iamax_scan(::Val{W}, lay::Layout, x::VecLike{T}, i::Int, top::Int, target,
                            nan::Bool) where {W,T}
    R = real(T)
    lane = Vec{W,Int}(ntuple(identity, Val(W)))
    absent = Vec{W,Int}(W + 1)
    tv = Vec{W,R}(target)
    @inbounds while i <= top
        j = min(i, top - W + 1)
        k = iamax_keys(Val(W), lay, x, j)
        mask = nan ? (k != k) : (k == tv)
        any(mask) && return j - 1 + hmin(SIMD.vifelse(mask, lane, absent))
        i = j + W
    end
    return 0
end
