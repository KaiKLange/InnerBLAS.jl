# The Vectorized kernel of `iamax`.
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
# overlapping narrower vectors or scalar steps according to `iamax_short`.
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
#
# The default follows the rule of `dot`: the accumulators and the operands of
# one iteration take at most 384 bytes. `iamax` holds per accumulator a vector of
# maxima, one of vector offsets and its operands, and one vector of sums of keys:
# 256 bytes with one accumulator for a real type and 320 for a complex type,
# whose keys need the real and imaginary parts; two accumulators would take
# 448 and 576 bytes. The search loop holds one vector of maxima, one of
# offsets, the `U` vectors of keys of an iteration and, for 64-bit parts,
# the vector of sums that detects NaN, so `U = 4` for `Float32`, `U = 3` for
# `Float64` and `U = 2` for a complex type, whose keys need both parts, take
# at most 384 bytes except for ComplexF64, whose NaN-sum vector raises the
# estimate to 448 bytes. The loop with its own accumulators runs with
# U = 1 below iamax_search_length, independently of the algorithm's U.
#
# The form of the maxima (`IAMAX_FORM`) depends on the architecture and
# changes the instructions, not the result. `Val(:select)`, on x86, takes
# `a > b ? a : b`, one `vmaxps`/`vmaxpd` there, and detects NaN with the
# vector of sums of keys described above. `Val(:maximum)`, on AArch64, where
# that select is a compare and a bitwise select, takes the maxima with
# `llvm.maximum`, one NaN-propagating `FMAX`, so a lane of maxima is NaN
# exactly when one of its keys was, and NaN is detected from the maxima
# without the vector of sums; complex keys of every layout are formed as
# absolute values of the components followed by the sums of adjacent pairs,
# which NEON does with one pairwise `FADDP`, in element order. Keys are `+0`
# or larger, so the two maxima agree on every key that is not NaN, and the
# offsets, which only `>` sets, are the same.
#
# The keys are computed in the compute element type `S` that the algorithm
# gives (`compute_type`), the element type for every default call: the loads
# convert the lanes to its real type and the elements compared one at a time
# are converted (`widen_to`).

default_algorithm(::typeof(iamax), x::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Vectorized{default_width(T),T === Float64 ? 3 : T <: Complex ? 2 : 4}() : Reference()

"""
    iamax_search_length(T) -> Int

The length from which the vectorized `iamax` uses its search loop: 256 for
`Float32`, 512 for `Float64` and `ComplexF32`, and 1024 for `ComplexF64`.
Short vectors avoid the search loop's setup and final scan. These explicit
thresholds change traversal, not the first-maximum or first-NaN result.
"""
iamax_search_length(::Type{T}) where {T} =
    T === Float32 ? 256 : T === ComplexF64 ? 1024 : 512

"""
    IAMAX_FORM

The form of the maxima and of the NaN detection of the vectorized `iamax`
for this architecture: `Val(:maximum)` on AArch64 and `Val(:select)`
otherwise. Both give the same index for every input; the form is chosen at
compile time by `Sys.ARCH`, not by detecting the machine, and both forms run
on every architecture, so tests check them against each other.
"""
const IAMAX_FORM = @static Sys.ARCH === :aarch64 ? Val(:maximum) : Val(:select)

function iamax_kernel(alg::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                      n::Int) where {W,U,T}
    check_vectorized(:iamax, x)
    check_vectorized_length(:iamax, n)
    S = compute_type(alg, x)
    if n < iamax_search_length(T)
        chunk = iamax_chunk(Val(W), Val(1), real(S))
        lay isa NonUnitStride &&
            return GC.@preserve x viamax(Val(W), Val(1), lay, S, Strided(x), n, chunk,
                                         IAMAX_FORM)
        return viamax(Val(W), Val(1), lay, S, x, n, chunk, IAMAX_FORM)
    end
    chunk = iamax_chunk(Val(W), Val(U), real(S))
    lay isa NonUnitStride &&
        return GC.@preserve x viamax_search(Val(W), Val(U), lay, S, Strided(x), n, chunk,
                                            IAMAX_FORM)
    return viamax_search(Val(W), Val(U), lay, S, x, n, chunk, IAMAX_FORM)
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

# Reduce bounded chunks so offsets fit the SIMD integer lanes. `chunk` must
# be a positive multiple of U W no larger than iamax_chunk; reducing it keeps
# the same first-maximum and first-NaN rules across chunk boundaries. `form`
# is `Val(:select)` or `Val(:maximum)` (`IAMAX_FORM`).
function viamax(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, x::VecLike{T}, n::Int,
                chunk::Int, form::Val=IAMAX_FORM) where {W,U,S,T}
    R = real(S)
    I = iamax_lane_type(R)
    step = U * W
    # Keys are nonnegative or NaN, so -1 is below every key that is compared.
    best = -one(R)
    k = 0
    lo = 1
    # One to two vectors of elements: the two overlapping vectors of
    # `iamax_two`, which give the same index in about half the time of the
    # chunk loop (the pivot searches of small factorizations).
    if U == 1 && 4 <= W <= 16 && W <= n <= 2W
        return iamax_two(Val(W), lay, S, x, n, form)
    end
    @inbounds while n - lo + 1 >= step
        hi = lo - 1 + min(chunk, step * ((n - lo + 1) ÷ step))
        # The last chunk also takes the remaining elements, as vectors of
        # accumulator 1, the last of which ends at n.
        top = n - hi < step ? n : hi
        m, j, nan = iamax_vectors(Val(W), Val(U), I, lay, S, x, lo, hi, top, form)
        if nan
            for i in lo:top
                isnan(iamax_key(widen_to(R, x[i]))) && return i
            end
        end
        # A strict comparison retains the earlier chunk on an equal key.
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
        j = iamax_short(Val(W), lay, S, x, n, form)
        j > 0 && return j
    end
    @inbounds for i in lo:n
        key = iamax_key(widen_to(R, x[i]))
        isnan(key) && return i
        if key > best
            best = key
            k = i
        end
    end
    return k
end

# For 1 <= n < U W, use overlapping vectors x[1:w] and x[n-w+1:n] when
# w < n <= 2w, w is 4, 8, or 16, and w < W. Return 0 when this short-vector
# path does not apply. The two vectors cover every candidate index.
@inline function iamax_short(::Val{W}, lay::Layout, ::Type{S}, x, n::Int,
                             form::Val) where {W,S}
    W > 16 && 16 < n <= 32 && return iamax_two(Val(16), lay, S, x, n, form)
    W > 8 && 8 < n <= 16 && return iamax_two(Val(8), lay, S, x, n, form)
    W > 4 && 4 < n <= 8 && return iamax_two(Val(4), lay, S, x, n, form)
    return 0
end

# Lane l keeps the larger key of x[l] and x[n-w+l], the first on equality,
# with its index; an element in both vectors has the same key in both, so the
# overlap does not change the result. The index is the smallest among the
# lanes whose key is the largest. The sum of the keys, or with
# `Val(:maximum)` their maximum, is NaN exactly when a key is NaN, and the
# first NaN is then found one element at a time.
@inline function iamax_two(::Val{w}, lay::Layout, ::Type{S}, x::VecLike{T},
                           n::Int, form::Val) where {w,S,T}
    R = real(S)
    k1 = iamax_keys(Val(w), lay, S, x, 1, form)
    k2 = iamax_keys(Val(w), lay, S, x, n - w + 1, form)
    gt = k2 > k1
    m = iamax_max(form, gt, k2, k1)
    s = iamax_add_keys(form, k1, k2, m)
    if any(s != s)
        @inbounds for i in 1:n
            isnan(iamax_key(widen_to(R, x[i]))) && return i
        end
    end
    lane = Vec{w,Int}(ntuple(identity, Val(w)))
    e = SIMD.vifelse(gt, lane + (n - w), lane)
    return hmin(SIMD.vifelse(m == Vec{w,R}(hmax(m)), e, Vec{w,Int}(typemax(Int))))
end

# The largest key of x[lo:top], the first index of it, and whether a key is
# NaN: the full iterations in x[lo:hi], then vectors of accumulator 1 up to
# `top`, the last of which ends at `top` and can overlap the elements before
# it. The lanes record the offsets from `lo` of the vectors that gave their
# maxima.
@inline function iamax_vectors(::Val{W}, ::Val{U}, ::Type{I}, lay::Layout, ::Type{S},
                               x::VecLike{T}, lo::Int, hi::Int, top::Int,
                               form::Val) where {W,U,I,S,T}
    R = real(S)
    V = Vec{W,R}
    ms = ntuple(_ -> V(-one(R)), Val(U))
    ts = ntuple(_ -> zero(Vec{W,I}), Val(U))
    sums = zero(V)
    i = lo
    @inbounds while i <= hi
        ms, ts, sums = iamax_block(Val(W), ms, ts, sums, lay, S, x, i, lo, form)
        i += U * W
    end
    m1, t1 = ms[1], ts[1]
    @inbounds while i <= top
        j = min(i, top - W + 1)
        m1, t1, sums = iamax_step(Val(W), m1, t1, sums, lay, S, x, j, lo, form)
        i = j + W
    end
    ms = tuple_replace(ms, m1, 1)
    ts = tuple_replace(ts, t1, 1)
    iamax_has_nan(form, ms, sums) && return (zero(R), 0, true)
    M = hmax(tree_max(ms))
    return (M, first_index(Val(W), ms, ts, M, lo), false)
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
@inline function iamax_block(::Val{W}, ms::Tuple, ts::Tuple, sums::Vec, lay::Layout,
                             ::Type{S}, x, i::Int, lo::Int, form::Val) where {W,S}
    U = length(ms)
    steps = ntuple(@inline(u -> iamax_step(Val(W), ms[u], ts[u], zero(sums), lay, S, x,
                                           i + (u - 1) * W, lo, form)), Val(U))
    return (map(first, steps), map(@inline(p -> p[2]), steps),
            iamax_add_keys(form, sums, tree_sum(map(last, steps)), sums))
end

# A lane takes the key of the vector at j and the vector's offset from lo
# where the key is larger than its maximum; `s` adds the keys with
# `Val(:select)`.
@inline function iamax_step(::Val{W}, m::Vec, t::Vec{W,I}, s::Vec, lay::Layout, ::Type{S}, x,
                            j::Int, lo::Int, form::Val) where {W,I,S}
    key = iamax_keys(Val(W), lay, S, x, j, form)
    gt = key > m
    return (iamax_max(form, gt, key, m), SIMD.vifelse(gt, Vec{W,I}(I(j - lo)), t),
            iamax_add_keys(form, s, key, s))
end

# With `Val(:select)`, the sum `a + b` of the keys or sums of keys, whose NaN
# detects a NaN key; with `Val(:maximum)`, which detects NaN from the maxima,
# `c` unchanged.
@inline iamax_add_keys(::Val{:select}, a::V, b::V, c::V) where {V<:Vec} = a + b
@inline iamax_add_keys(::Val{:maximum}, a::V, b::V, c::V) where {V<:Vec} = c

# Whether a key was NaN: from the sums of keys, or from the maxima.
@inline iamax_has_nan(::Val{:select}, ms::Tuple, sums::Vec) = any(sums != sums)
@inline iamax_has_nan(::Val{:maximum}, ms::Tuple, sums::Vec) =
    any(reduce(|, map(@inline(m -> m != m), ms)))

# The larger of `a` and `b`, where `gt = a > b`: the select, or the
# NaN-propagating `llvm.maximum`, which agree on keys that are not NaN.
@inline iamax_max(::Val{:select}, gt, a::Vec, b::Vec) = SIMD.vifelse(gt, a, b)
@inline iamax_max(::Val{:maximum}, gt, a::V, b::V) where {V<:Vec} =
    V(SIMD.Intrinsics.maximum(a.data, b.data))

# The keys of x[j], ..., x[j + W - 1], by the formula of `iamax_key`, in the
# real type of the compute type `S`, in element order. With `Val(:maximum)`,
# a complex key adds the absolute values of adjacent components, which NEON
# does with pairwise additions; the sum is the same.
@inline iamax_keys(::Val{W}, lay::Layout, ::Type{S}, x::VecLike{<:Real}, j::Int,
                   form::Val=Val(:select)) where {W,S} =
    abs(vget(lay, Vec{W,real(S)}, x, j))
@inline function iamax_keys(::Val{W}, lay::Layout, ::Type{S}, x::VecLike{<:Complex},
                            j::Int, form::Val=Val(:select)) where {W,S}
    if form === Val(:maximum)
        re, im = deinterleave(abs(rget(lay, Val(W), S, x, j)))
        return re + im
    end
    re, im = sget(lay, Vec{W,real(S)}, x, j)
    return abs(re) + abs(im)
end

# The search loop: chunks as in `viamax`; the elements after the last full
# iteration are iterations of one vector, and fewer than W elements in all are
# compared one at a time.
function viamax_search(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, x::VecLike{T}, n::Int,
                       chunk::Int, form::Val=IAMAX_FORM) where {W,U,S,T}
    R = real(S)
    I = iamax_lane_type(R)
    mode = Val(sizeof(R) == 4 ? :int : form === Val(:maximum) ? :maximum : :fp)
    step = U * W
    best = -one(R)
    k = 0
    lo = 1
    @inbounds while n - lo + 1 >= W
        hi = lo - 1 + min(chunk, step * ((n - lo + 1) ÷ step))
        top = n - hi < step ? n : hi
        M, j, nan = iamax_search(mode, form, Val(W), Val(U), I, lay, S, x, lo, hi, top)
        nan && return iamax_scan(Val(W), lay, S, x, lo, top, zero(R), true)
        if M > best
            best = M
            k = j
        end
        lo = top + 1
    end
    @inbounds for i in lo:n
        key = iamax_key(widen_to(R, x[i]))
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
@inline function iamax_search(mode::Val, form::Val, ::Val{W}, ::Val{U}, ::Type{I},
                              lay::Layout, ::Type{S}, x::VecLike{T}, lo::Int, hi::Int,
                              top::Int) where {W,U,I,S,T}
    R = real(S)
    m = search_init(mode, Val(W), R)
    t = zero(Vec{W,I})
    s = zero(Vec{W,R})
    i = lo
    @inbounds while i <= hi
        m, t, s = search_step(mode, form, Val(W), Val(U), I, lay, S, x, i, lo, m, t, s)
        i += U * W
    end
    @inbounds while i <= top
        j = min(i, top - W + 1)
        m, t, s = search_step(mode, form, Val(W), Val(1), I, lay, S, x, j, lo, m, t, s)
        i = j + W
    end
    nan = mode === Val(:maximum) ? any(m != m) : mode === Val(:fp) ? any(s != s) : false
    nan && return (zero(R), 0, true)
    M = hmax(m)
    mode === Val(:int) && M > reinterpret(unsigned_type(R), R(Inf)) && return (zero(R), 0, true)
    tstar = hmin(SIMD.vifelse(m == typeof(m)(M), t, Vec{W,I}(typemax(I))))
    key = mode === Val(:int) ? reinterpret(R, M) : M
    # With flush-to-zero the comparisons of the scan treat subnormal keys as
    # zero, while the bit patterns order them: a largest key below floatmin
    # is searched from lo, where the scan finds the first key equal to it in
    # that environment, as the reference kernel does.
    start = mode === Val(:int) && key < floatmin(R) ? lo : lo + Int(tstar)
    return (key, iamax_scan(Val(W), lay, S, x, start, top, key, false), false)
end

unsigned_type(::Type{Float32}) = UInt32
unsigned_type(::Type{Float64}) = UInt64

@inline search_init(::Val{:int}, ::Val{W}, ::Type{R}) where {W,R} =
    zero(Vec{W,unsigned_type(R)})
@inline search_init(::Union{Val{:fp},Val{:maximum}}, ::Val{W}, ::Type{R}) where {W,R} =
    Vec{W,R}(-one(R))
@inline search_rep(::Val{:int}, k::Vec{W,R}) where {W,R} =
    reinterpret(Vec{W,unsigned_type(R)}, k)
@inline search_rep(::Union{Val{:fp},Val{:maximum}}, k::Vec) = k
@inline search_max(::Union{Val{:int},Val{:fp}}, a::V, b::V) where {V<:Vec} =
    SIMD.vifelse(a > b, a, b)
@inline search_max(::Val{:maximum}, a::V, b::V) where {V<:Vec} =
    iamax_max(Val(:maximum), nothing, a, b)
@inline search_tree(mode::Val, r::Tuple{Any}) = r[1]
@inline function search_tree(mode::Val, r::Tuple)
    h = cld(length(r), 2)
    return search_max(mode, search_tree(mode, ntuple(k -> r[k], Val(h))),
                      search_tree(mode, ntuple(k -> r[h + k], Val(length(r) - h))))
end

# One iteration of u vectors at i; s adds the keys for floating-point maxima
# by selects (`Val(:fp)`).
@inline function search_step(mode::Val, form::Val, ::Val{W}, ::Val{u}, ::Type{I},
                             lay::Layout, ::Type{S}, x, i::Int, lo::Int, m, t,
                             s) where {W,u,I,S}
    keys = ntuple(@inline(v -> search_keys(Val(W), lay, S, x, i + (v - 1) * W, form)),
                  Val(u))
    mi = search_tree(mode, map(@inline(k -> search_rep(mode, k)), keys))
    gt = mi > m
    m = mode === Val(:maximum) ? search_max(mode, mi, m) : SIMD.vifelse(gt, mi, m)
    t = SIMD.vifelse(gt, Vec{W,I}((i - lo) % I), t)
    if mode === Val(:fp)
        s = s + tree_sum(keys)
    end
    return m, t, s
end

# The keys of the W elements at j, for a complex unit-stride array with
# `Val(:select)` in the lane order of in-lane shuffles of the two halves of
# the loaded components.
@inline search_keys(::Val{W}, lay::Layout, ::Type{S}, x::VecLike, j::Int,
                    form::Val) where {W,S} = iamax_keys(Val(W), lay, S, x, j, form)
@inline function search_keys(::Val{W}, lay::UnitStride, ::Type{S}, x::VecLike{<:Complex},
                             j::Int, form::Val) where {W,S}
    form === Val(:maximum) && return iamax_keys(Val(W), lay, S, x, j, form)
    re, im = halves_parts(rget(lay, Val(W), S, x, j))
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
@inline function iamax_scan(::Val{W}, lay::Layout, ::Type{S}, x::VecLike{T}, i::Int,
                            top::Int, target, nan::Bool) where {W,S,T}
    R = real(S)
    lane = Vec{W,Int}(ntuple(identity, Val(W)))
    absent = Vec{W,Int}(W + 1)
    tv = Vec{W,R}(target)
    @inbounds while i <= top
        j = min(i, top - W + 1)
        k = iamax_keys(Val(W), lay, S, x, j)
        mask = nan ? (k != k) : (k == tv)
        any(mask) && return j - 1 + hmin(SIMD.vifelse(mask, lane, absent))
        i = j + W
    end
    return 0
end
