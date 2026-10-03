# The Vectorized kernel of `nrm2`.
#
# Evaluation: the algorithm of the reference kernel in every lane. The vectors
# hold the real components of `W` elements (`rget`: `L = W` lanes for a real
# and `L = 2W` for a complex type). `U` medium accumulators `a_med` and one
# small and one large accumulator, `a_sml` and `a_big`, shared by all, are
# vectors that start at zero. Each main-loop iteration takes `U` consecutive
# vectors in order, vector `u` with medium accumulator `u`. If every lane of a
# vector is medium (`t_sml <= |x| <= t_big`), `a_med = fma(v, v, a_med)`;
# otherwise each lane's square goes to the accumulator of its magnitude as in
# the reference kernel, by selecting the lane or zero for each accumulator
# before the scaling, so that the other accumulators add exact zeros. A zero
# lane counts as medium, and a NaN lane goes to `a_med`, as in the reference
# kernel. The remaining full vectors go to medium accumulators 1, 2, ... in
# order, and the elements after them, fewer than `W`, to medium accumulator 1
# as one vector whose other lanes are zero (`rget_partial`). A single real
# element gives its absolute value, which is exact.
#
# Groups: the main loop takes groups of up to 16 iterations first on the
# assumption that every lane is medium or zero, adding the squares to the
# medium accumulators and keeping the largest and the smallest absolute value
# of each lane (`nrm2_medium_group`). A group whose largest value exceeds
# `t_big`, or whose smallest lies below `t_sml` and which has a component
# strictly between zero and `t_sml` (`nrm2_has_small`), is taken again from
# its start with the classification of every vector. In a group of medium and
# zero lanes both give the same bits, since the classification then also only
# adds the squares to the medium accumulators. Classifying every vector took
# about a dozen instructions per fused multiply-add.
#
# Small data: after a group that is taken again, the next groups of the same
# block are classified at once while a lane of a medium accumulator lies
# below floatmin and each of these groups has a vector with a small or large
# lane. The optimistic fused multiply-add of a small component into such a
# lane gives a subnormal result, which x86 processors complete in microcode;
# for data whose components are all small the medium accumulators stay zero,
# so every optimistic operation would be such a case. On a Xeon W-2145 these
# data took 0.30-0.54 of the time at 1024 elements and 0.07 at 65536. The
# classified groups run inside the branch that takes a group again, so the
# loop of the optimistic groups keeps its registers: with a mode carried
# through that loop, other data took 4-10% longer on an M1. A group of medium
# and zero lanes returns to the optimistic groups. The groups and the order
# of the squares are those of the optimistic groups, so the choice changes
# only the speed.
#
# Zeros: a zero makes the smallest value of its group zero, and the search for
# small components reads the group a second time. After the first group whose
# smallest value is a zero, the groups instead record whether a lane lies
# strictly between zero and `t_sml` (`nonzero_key`), which needs no second
# reading but three more instructions per vector. On a Xeon W-2145 such a
# group took about 30% longer than one that keeps the smallest values, and
# data with zeros from 1024 elements on 0.55 to 0.7 times as long as with the
# second reading. The choice changes only the speed, not the squares that are
# added.
#
# Moves: after every `max(1, nrm2_lane_block(R, U L) ÷ U)` iterations, lanes of
# `a_sml` above the lane threshold `h_L = 2^(e_max - c)`, with `2^c >= 2 U L`,
# are moved to medium accumulator 1, and then lanes of each medium
# accumulator above `h_L` to `a_big`, each by the scaling of the reference
# kernel applied to the selected lanes. `a_sml` takes up to `U` squares per
# lane and iteration, so the block keeps every lane below `1.65 h_L` between
# checks and after the last check, and no move follows the last vectors. For
# the parameters that `Vectorized` accepts, `U <= nrm2_lane_block(R, U L)`, so
# the lower bound of one iteration never applies. The
# moves are checked once per block and under a branch: computed for every
# lane, a move of a small `a_med` would give a subnormal product, which x86
# processors handle in microcode.
#
# Combination: the medium accumulators are summed by `tree_sum` and the lanes
# of each kind by `hsum`. Every lane is below `1.65 h_L`, so the sums stay
# below `0.83 h`, and `nrm2_combine` gives the result; if every lane of `a_sml`
# and `a_big` is zero, which it gives as `sqrt(a_med)`, only `a_med` is
# summed.
#
# Rounding depth, with `k = ⌈m/(U L)⌉ + 1` for `m` real components, the
# vectors a medium accumulator can take including the last partial one: as in
# the reference kernel, each accumulator holds its exact sum of squares times
# at most one rounding factor per operation on it. The squares of lane `l`
# of all `U k` vectors go to lane `l` of `a_sml`, of their own `a_med` or of
# `a_big`, one each, and the others add exact zeros, so a term passes through
# at most `U k + t_L` operations of its lane, where `t_L` bounds the moves of
# a lane (`nrm2_lane_moves`). The trees add `⌈log₂ U⌉ + log₂ L` factors, and
# the combination 5 as in the reference kernel:
#
#     D = U k + t_L + ⌈log₂ U⌉ + log₂ L + 5.
#
# The underflow weight is 1, as in the reference kernel.
#
# The default: two medium accumulators, which with the largest and smallest
# values of a group and the two operands take 384 bytes at 64 bytes per
# vector, the budget of the rule of `dot`; with the 16 registers of AVX2, the
# loop of groups keeps its values in registers. For a complex type the vectors
# hold `2W` lanes, so the default width is 32 bytes (`narrow_width`), for
# 64-byte vectors of components.

default_algorithm(::typeof(nrm2), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}()

@inline nrm2_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                    n::Int) where {W,U,T} =
    nrm2_simd_kernel(Val(false), Val(W), Val(U), lay, x, n)
@inline nrm2_kernel(::Nrm2Sequential{W,U}, lay::Layout, x::AbstractVector{T},
                    n::Int) where {W,U,T} =
    nrm2_simd_kernel(Val(true), Val(W), Val(U), lay, x, n)

function nrm2_simd_kernel(serial::Val, ::Val{W}, ::Val{U}, lay::Layout,
                          x::AbstractVector{T}, n::Int) where {W,U,T}
    check_vectorized(:nrm2, x)
    check_vectorized_length(:nrm2, n)
    # Fewer than W elements take the narrower vectors of `nrm2_short` here,
    # outside `vnrm2`, whose loop then compiles as without them; inside, they
    # made the loop on an M1 2-3% slower. A strided vector takes them too:
    # on a Xeon W-2145 and an Apple M1 the narrower vectors took 0.69 to 0.78
    # of the time of the vector of W elements for 2 to 7 elements at stride 2
    # (`doc/measurements/m1_open_items_20261002`, `nrm2_short.csv`).
    short = n < W && !(T <: Real && n == 1)
    if lay isa NonUnitStride
        GC.@preserve x begin
            short && return @inbounds nrm2_short(Val(W), Val(U), lay, Strided(x), n)
            return vnrm2(Val(W), Val(U), lay, Strided(x), n, serial)
        end
    end
    short && return @inbounds nrm2_short(Val(W), Val(U), lay, x, n)
    return vnrm2(Val(W), Val(U), lay, x, n, serial)
end

"""
    nrm2_lane_threshold(R, lanes) -> R

`h_L = 2^(e_max - c)` with `c = ⌈log₂ lanes⌉ + 1`: the threshold above which
a lane of a vectorized accumulator is moved, so that the sum of `lanes` lanes
stays below `h = 2^e_max`. Raises an error if the moves of lanes at the
threshold would not be exact.
"""
function nrm2_lane_threshold(::Type{R}, lanes::Int) where {R<:AbstractFloat}
    _, _, ssml, sbig = nrm2_constants(R)
    c = (lanes == 1 ? 0 : ceil(Int, log2(lanes))) + 1
    hl = ldexp(one(R), exponent(nrm2_move_threshold(R)) - c)
    (hl * sbig * sbig >= floatmin(R) && hl * inv(ssml) * inv(ssml) >= floatmin(R)) ||
        error("nrm2: the lane moves of $R are not exact for $lanes lanes")
    return hl
end

"""
    nrm2_lane_block(R, lanes) -> Int

The number of squares that one lane of an accumulator may take between two
checks for lane moves: the largest power of two `B` with
`B * t_big² <= h_L / 4`, `B * (t_sml * s_sml)² <= h_L / 4` and `B <= 2^(p-2)`,
as `nrm2_block` with the lane threshold `h_L`. A medium accumulator takes one
square per lane and main-loop iteration, the shared `a_sml` and `a_big` take
`U`, so `vnrm2` checks after every `B ÷ U` iterations.
"""
function nrm2_lane_block(::Type{R}, lanes::Int) where {R<:AbstractFloat}
    tsml, tbig, ssml, _ = nrm2_constants(R)
    e = exponent(nrm2_lane_threshold(R, lanes)) - 2
    k = min(e - 2 * exponent(tbig), e - 2 * exponent(tsml * ssml), precision(R) - 2,
            max_shift(Int))
    k >= 0 || error("nrm2: the exponent range of $R is too narrow for $lanes lanes")
    return 1 << k
end

"""
    nrm2_lane_moves(R, lanes, k) -> Int

An upper bound of the number of moves of one lane that takes `k` squares, as
`nrm2_moves` with the lane threshold `h_L`.
"""
function nrm2_lane_moves(::Type{R}, lanes::Int, k::Integer) where {R<:AbstractFloat}
    tsml, tbig, ssml, _ = nrm2_constants(R)
    e = exponent(nrm2_lane_threshold(R, lanes))
    return fld_pow2(Int(k), e - 2 * exponent(tbig)) +
           fld_pow2(Int(k), e - 2 * exponent(tsml * ssml))
end

# End a block of B iterations, each with step elements, starting at i <= n.
# Compare iteration counts before multiplying: B fits in I, but B * step
# can overflow even when the input vector is short, notably with Int32.
@inline function nrm2_block_end(i::I, n::I, B::I, step::I) where {I<:Signed}
    B > (n - i) ÷ step && return n
    return (i - one(I)) + B * step
end

function vnrm2(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int,
               ::Val{S}=Val(false)) where {W,U,T,S}
    # One real element: its absolute value, exact.
    T <: Real && n == 1 && return @inbounds abs(x[1])
    R = real(T)
    V = raw_type(Val(W), T)
    L = length(V)
    tsml, tbig, ssml, sbig = nrm2_constants(R)
    hl = nrm2_lane_threshold(R, U * L)
    ssml_inv = inv(ssml)
    # The shared small and large accumulators take up to U squares per lane
    # and iteration.
    B = max(1, nrm2_lane_block(R, U * L) ÷ U)
    consts = (V(tsml), V(tbig), V(ssml), V(sbig))
    sm = zero(V)
    ms = ntuple(_ -> zero(V), Val(U))
    bg = zero(V)
    i = 1
    # Whether a group had a zero; the groups then keep the smallest nonzero
    # values.
    zeros = false
    @inbounds begin
        # Blocks of at most B main-loop iterations, each followed by the moves.
        while i + U * W - 1 <= n
            last = nrm2_block_end(i, n, B, U * W)
            while i + U * W - 1 <= last
                # A group of up to 16 iterations, first on the assumption that
                # every lane is medium; if one is not, the group again with
                # the classification of every vector.
                stop = min(last, i + 16 * U * W - 1)
                ms0 = ms
                i0 = i
                if zeros
                    ms, hi, small, i = nrm2_group(Val(S), Val(true), Val(W), ms, lay, x,
                                                  i, stop, V(tsml))
                    medium = all(hi <= V(tbig)) && all(small == zero(small))
                else
                    ms, hi, lo, i = nrm2_group(Val(S), Val(false), Val(W), ms, lay, x,
                                               i, stop, V(tsml))
                    medium = all(hi <= V(tbig)) && all(lo >= V(tsml))
                    if all(hi <= V(tbig)) && !medium
                        # A small component or a zero.
                        medium = zeros = !nrm2_has_small(Val(W), lay, x, i0, stop, V(tsml))
                    end
                end
                if !medium
                    ms = ms0
                    i = i0
                    while i + U * W - 1 <= stop
                        sm, ms, bg, _ = nrm2_fold(Val(W), sm, ms, bg, lay, x, i,
                                                  typemax(Int), consts)
                        i += U * W
                    end
                    # Small data: the next groups of the block are classified
                    # at once until one of medium and zero lanes.
                    while nrm2_tiny_lane(ms) && i + U * W - 1 <= last
                        next = min(last, i + 16 * U * W - 1)
                        clean = true
                        while i + U * W - 1 <= next
                            sm, ms, bg, ok = nrm2_fold(Val(W), sm, ms, bg, lay, x, i,
                                                       typemax(Int), consts)
                            clean &= ok
                            i += U * W
                        end
                        clean && break
                    end
                end
            end
            sm, ms, bg = nrm2_lane_move(sm, ms, bg, V(hl), V(ssml_inv), V(sbig))
        end
        # Fewer than U full vectors remain: medium accumulator u takes the one
        # at i + (u - 1) W if it exists. The elements after them go to
        # medium accumulator 1 as one vector with zeros in its other lanes.
        sm, ms, bg, _ = nrm2_fold(Val(W), sm, ms, bg, lay, x, i, n, consts)
        i += W * ((n - i + 1) ÷ W)
        if i <= n
            v = abs(rget_partial(lay, Val(W), x, i, n - i + 1))
            sm, m1, bg = nrm2_update((sm, ms[1], bg), v, consts)
            ms = Base.setindex(ms, m1, 1)
        end
    end
    amed = hsum(tree_sum(ms))
    # Without a small or large component only the medium sum is needed.
    (any(sm != zero(V)) || any(bg != zero(V))) || return sqrt(amed)
    depth = () -> rounding_depth(nrm2, Vectorized{W,U}(), T, n)
    return nrm2_combine(hsum(sm), amed, hsum(bg), ssml, sbig, depth)
end

# The norm of 1 <= n < W elements: the vector of the kernel's last elements,
# which holds them in its lowest lanes and zeros above, narrowed to W/8, W/4
# or W/2 elements if they fit. `hsum` adds the halves of a vector first and
# the other accumulators hold zeros, so the result is the same bit for bit;
# the narrower loads took 0.61-0.88 of the time. At most three levels are
# dropped, which bounds the number of compiled widths.
@inline function nrm2_short(::Val{W}, ::Val{U}, lay::Layout, x, n::Int) where {W,U}
    W >= 8 && n <= W ÷ 8 && return nrm2_partial(Val(W ÷ 8), Val(W), Val(U), lay, x, n)
    W >= 4 && n <= W ÷ 4 && return nrm2_partial(Val(W ÷ 4), Val(W), Val(U), lay, x, n)
    W >= 2 && n <= W ÷ 2 && return nrm2_partial(Val(W ÷ 2), Val(W), Val(U), lay, x, n)
    return nrm2_partial(Val(W), Val(W), Val(U), lay, x, n)
end
@inline function nrm2_partial(::Val{Wn}, ::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T},
                              n::Int) where {Wn,W,U,T}
    V = raw_type(Val(Wn), T)
    tsml, tbig, ssml, sbig = nrm2_constants(real(T))
    consts = (V(tsml), V(tbig), V(ssml), V(sbig))
    v = n == Wn ? abs(rget(lay, Val(Wn), x, 1)) : abs(rget_partial(lay, Val(Wn), x, 1, n))
    sm, m, bg = nrm2_update((zero(V), zero(V), zero(V)), v, consts)
    amed = hsum(m)
    (any(sm != zero(V)) || any(bg != zero(V))) || return sqrt(amed)
    depth = () -> rounding_depth(nrm2, Vectorized{W,U}(), T, n)
    return nrm2_combine(hsum(sm), amed, hsum(bg), ssml, sbig, depth)
end

# Add the squares of the vectors at i, i + W, ... to medium accumulators 1, 2,
# ... and to the shared small and large accumulators, each vector only if all
# its elements are within 1:n. The main loop passes n = typemax(Int), for
# which the compiler removes the tests. The vectors go in order, so that the
# shared accumulators pass from one to the next; a vector of medium lanes
# changes only its own medium accumulator. The fourth result is whether every
# lane was medium or zero.
@inline nrm2_fold(::Val{W}, sm::Vec, ms::Tuple{}, bg::Vec, lay::Layout, x, i::Int, n::Int,
                  consts::Tuple) where {W} = (sm, (), bg, true)
@inline function nrm2_fold(::Val{W}, sm::Vec, ms::Tuple, bg::Vec, lay::Layout, x, i::Int,
                           n::Int, consts::Tuple) where {W}
    (sm, m1, bg), ok = nrm2_step(Val(W), (sm, first(ms), bg), lay, x, i, n, consts)
    sm, rest, bg, oks = nrm2_fold(Val(W), sm, Base.tail(ms), bg, lay, x, i + W, n, consts)
    return (sm, (m1, rest...), bg, ok & oks)
end

# Whether a lane of a medium accumulator lies below floatmin, where adding a
# square below floatmin can give a subnormal result.
@inline nrm2_tiny_lane(ms::Tuple{V,Vararg{V}}) where {V<:Vec} =
    any(reduce(|, map(m -> m < V(floatmin(eltype(V))), ms)))

# Whether a vector of x[lo:hi], whole vectors of W elements, has a component
# strictly between zero and `t_sml`. Not inlined: inlined into `vnrm2`, it
# made the loop of the groups of every vector 4-5% slower on a Xeon W-2145,
# although it runs only for groups with a zero or a small component.
function nrm2_has_small(::Val{W}, lay::Layout, x, lo::Int, hi::Int,
                        tsml::V) where {W,V<:Vec}
    z = zero(V)
    i = lo
    @inbounds while i + W - 1 <= hi
        v = abs(rget(lay, Val(W), x, i))
        any((v < tsml) & (v != z)) && return true
        i += W
    end
    return false
end

# The iterations from i to stop on the assumption that every lane is medium or
# zero (`nrm2_medium`), the largest absolute values of their lanes, and the
# smallest ones, or with `nonzero = Val(true)` whether a lane lies strictly
# between zero and `t_sml`. This loop is the main loop of the kernel for data
# of medium magnitudes; the loop that classifies every vector runs only for a
# group with a small, large or not finite component.
@inline function nrm2_medium_group(nonzero::Val, ::Val{W}, ms::Tuple{V,Vararg{V}},
                                   lay::Layout, x, i::Int, stop::Int,
                                   tsml::V) where {W,V<:Vec}
    U = length(ms)
    hi = zero(V)
    lo = low_start(nonzero, V)
    while i + U * W - 1 <= stop
        ms, hi, lo = nrm2_medium(nonzero, Val(W), ms, hi, lo, lay, x, i, tsml)
        i += U * W
    end
    return (ms, hi, lo, i)
end

@inline nrm2_group(::Val{false}, args...) = nrm2_medium_group(args...)
@inline nrm2_group(::Val{true}, args...) = nrm2_sequential_group(args...)

@inline function nrm2_sequential_group(nonzero::Val, ::Val{W},
                                       ms::Tuple{V,Vararg{V}}, lay::Layout, x,
                                       i::Int, stop::Int, tsml::V) where {W,V<:Vec}
    U = length(ms)
    hi = zero(V)
    lo = low_start(nonzero, V)
    while i + U * W - 1 <= stop
        ms, hi, lo = nrm2_sequential_medium(nonzero, Val(W), ms, hi, lo, lay, x, i,
                                             tsml)
        i += U * W
    end
    return (ms, hi, lo, i)
end

# The accumulator for each vector has the same sequence of additions as the
# default group. Only the order of loads and updates between vectors changes.
@generated function nrm2_sequential_medium(nonzero::Val, ::Val{W},
                                           ms::NTuple{U,V}, hi::V, lo::V,
                                           lay::Layout, x, i::Int,
                                           tsml::V) where {W,U,V<:Vec}
    steps = Expr(:block)
    for u in 1:U
        push!(steps.args, :(v = abs(rget(lay, Val(W), x, i + $(u - 1) * W))))
        push!(steps.args, :(ms = Base.setindex(ms, fma(v, v, ms[$u]), $u)))
        push!(steps.args, :(hi = select(>, hi, v)))
        push!(steps.args, :(lo = low_update(nonzero, lo, (v,), tsml)))
    end
    push!(steps.args, :(return (ms, hi, lo)))
    return quote
        $(Expr(:meta, :inline))
        $steps
    end
end

# The squares of the vectors at i, i + W, ..., added to medium accumulators
# 1, 2, ... as for vectors of medium lanes, the lane-wise largest `hi` of their
# absolute values, and `lo`: every lane is medium if `hi <= t_big` and `lo`,
# the lane-wise smallest absolute value, is at least `t_sml`; with
# `nonzero = Val(true)`, every lane is medium or zero if `hi <= t_big` and no
# lane of `lo`, which records the lanes strictly between zero and `t_sml`, is
# set. The largest and smallest are selections `a > b ? a : b` and
# `a < b ? a : b`, one instruction each on x86, where Julia's `max` and `min`
# also test for NaN, with the running value first. An infinite lane makes `hi`
# exceed `t_big`; a NaN lane can be selected or not, and either the group is
# taken again or its medium sum becomes NaN, as the reference kernel's.
@inline function nrm2_medium(nonzero::Val, ::Val{W}, ms::Tuple, hi::V, lo::Vec, lay::Layout,
                             x, i::Int, tsml::V) where {W,V<:Vec}
    U = length(ms)
    vs = ntuple(@inline(u -> abs(rget(lay, Val(W), x, i + (u - 1) * W))), Val(U))
    new = ntuple(@inline(u -> fma(vs[u], vs[u], ms[u])), Val(U))
    # The vectors are combined first, so that the running values take one
    # operation per iteration.
    return (new, select(>, hi, tree_select(>, vs)), low_update(nonzero, lo, vs, tsml))
end

# The starting value and the update of `lo`. The lanes strictly between zero
# and `t_sml` are recorded as integers of the width of a lane, all bits set,
# the form of the comparison's result; a vector of `Bool` would be packed to
# bytes in every iteration.
@inline low_start(::Val{false}, ::Type{V}) where {V<:Vec} = V(Inf)
@inline low_start(::Val{true}, ::Type{Vec{N,R}}) where {N,R} = zero(Vec{N,Base.inttype(R)})
@inline low_update(::Val{false}, lo::V, vs::Tuple, tsml::V) where {V<:Vec} =
    select(<, lo, tree_select(<, vs))
@inline function low_update(::Val{true}, lo::Vec{N,I}, vs::Tuple, tsml::Vec) where {N,I}
    bound = nonzero_key(tsml)
    flags = map(@inline(v -> SIMD.vifelse(nonzero_key(v) < bound, Vec{N,I}(-one(I)),
                                          zero(Vec{N,I}))), vs)
    return lo | reduce(|, flags)
end

# A signed integer key of each lane of `v`, a vector of nonnegative numbers or
# NaN, whose order is that of the lanes, except that zero has the largest key:
# the bits `b` of a lane plus `2^(k-1) - 1` in the `k`-bit integers, which is
# `b - 1 - 2^(k-1)` for `b >= 1` and the largest integer for `b = 0`. A lane
# lies strictly between zero and `t_sml` if and only if its key is below that
# of `t_sml`: one addition and one comparison, where the two comparisons with
# zero and with `t_sml` would take three instructions.
@inline function nonzero_key(v::Vec{N,R}) where {N,R}
    I = Base.inttype(R)
    return reinterpret(Vec{N,I}, v) + Vec{N,I}(typemax(I))
end

# `cmp(a, b) ? a : b` lane by lane, and the same over the vectors of a tuple by
# a balanced tree.
@inline select(cmp::F, a::Vec, b::Vec) where {F} = SIMD.vifelse(cmp(a, b), a, b)
@inline tree_select(cmp::F, vs::Tuple{Vec}) where {F} = vs[1]
@inline function tree_select(cmp::F, vs::Tuple) where {F}
    h = cld(length(vs), 2)
    return select(cmp, tree_select(cmp, ntuple(k -> vs[k], Val(h))),
                  tree_select(cmp, ntuple(k -> vs[h + k], Val(length(vs) - h))))
end

@inline function nrm2_step(::Val{W}, acc::NTuple{3,V}, lay::Layout, x, j::Int, n::Int,
                           consts::NTuple{4,V}) where {W,V<:Vec}
    j + W - 1 <= n || return (acc, true)
    return nrm2_classify(acc, abs(rget(lay, Val(W), x, j)), consts)
end

# Add the squares of the absolute components `v` to the accumulators of their
# magnitudes. Zero lanes count as medium: their squares are exact zeros.
@inline nrm2_update(acc::NTuple{3,V}, v::V, consts::NTuple{4,V}) where {V<:Vec} =
    first(nrm2_classify(acc, v, consts))

# `nrm2_update`, and whether every lane of `v` was medium or zero.
@inline function nrm2_classify(acc::NTuple{3,V}, v::V, consts::NTuple{4,V}) where {V<:Vec}
    tsml, tbig, ssml, sbig = consts
    s, m, g = acc
    z = zero(V)
    medium = all(((v >= tsml) | (v == z)) & (v <= tbig))
    if medium
        m = fma(v, v, m)
    else
        big = v > tbig
        sml = v < tsml
        vm = SIMD.vifelse(big | sml, z, v)
        vb = SIMD.vifelse(big, v, z) * sbig
        vs = SIMD.vifelse(sml, v, z) * ssml
        s = fma(vs, vs, s)
        m = fma(vm, vm, m)
        g = fma(vb, vb, g)
    end
    return ((s, m, g), medium)
end

# Move the lanes of `a_sml` above `h_L` to medium accumulator 1, then those of
# each medium accumulator to `a_big`. Unselected lanes are scaled as zeros,
# which gives no subnormal.
@inline function nrm2_lane_move(sm::V, ms::Tuple, bg::V, hl::V, ssml_inv::V,
                                sbig::V) where {V<:Vec}
    z = zero(V)
    over = sm > hl
    if any(over)
        m1 = fma(SIMD.vifelse(over, sm, z) * ssml_inv, ssml_inv, ms[1])
        ms = Base.setindex(ms, m1, 1)
        sm = SIMD.vifelse(over, z, sm)
    end
    for u in 1:length(ms)
        over = ms[u] > hl
        if any(over)
            bg = fma(SIMD.vifelse(over, ms[u], z) * sbig, sbig, bg)
            ms = Base.setindex(ms, SIMD.vifelse(over, z, ms[u]), u)
        end
    end
    return (sm, ms, bg)
end

function rounding_depth(::typeof(nrm2), ::Vectorized{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    R = typeof(sqrt(abs2(zero(T))))
    L = T <: Complex ? 2W : W
    k = cld(T <: Complex ? 2 * Int(n) : Int(n), U * L) + 1
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(L)
    return U * k + nrm2_lane_moves(R, U * L, U * k) + trees + 5
end

underflow_weight(f::typeof(nrm2), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)

rounding_depth(f::typeof(nrm2), ::Nrm2Sequential{W,U}, ::Type{T},
               n::Integer) where {W,U,T<:Number} =
    rounding_depth(f, Vectorized{W,U}(), T, n)

underflow_weight(f::typeof(nrm2), ::Nrm2Sequential, ::Type{T},
                 n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)
