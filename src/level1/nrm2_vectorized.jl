# The Vectorized kernel of `nrm2`.
#
# Evaluation: the algorithm of the reference kernel in every lane. The vectors
# hold the real components of `W` elements (`rget`: `L = W` lanes for a real
# and `L = 2W` for a complex type). `U` accumulators, each a triple of vectors
# `(a_sml, a_med, a_big)`, start at zero. Each main-loop iteration takes `U`
# consecutive vectors, vector `u` to accumulator `u`. If every lane of a vector
# is medium (`t_sml <= |x| <= t_big`), `a_med = fma(v, v, a_med)`; otherwise
# each lane's square goes to the accumulator of its magnitude as in the
# reference kernel, by selecting the lane or zero for each accumulator before
# the scaling, so that the other accumulators add exact zeros. A zero lane
# counts as medium, and a NaN lane goes to `a_med`, as in the reference kernel.
# The remaining full vectors go to accumulators 1, 2, ... in order, and the
# elements after them, fewer than `W`, to accumulator 1 as one vector whose
# other lanes are zero (`rget_partial`). A single real element gives its
# absolute value, which is exact.
#
# Moves: after every `nrm2_lane_block` iterations, lanes of `a_sml` above the
# lane threshold `h_L = 2^(e_max - c)`, with `2^c >= 2 U L`, are moved to
# `a_med`, and then lanes of `a_med` above `h_L` to `a_big`, each by the
# scaling of the reference kernel applied to the selected lanes;
# `nrm2_lane_block` keeps every lane below `1.65 h_L` between checks, and
# after the last check, so no move follows the last vectors. The moves are checked once per block and under a branch: computed
# for every lane, a move of a small `a_med` would give a subnormal product,
# which x86 processors handle in microcode.
#
# Combination: the `U` vectors of each kind are summed by `tree_sum` and the
# lanes by `hsum`. Every lane is below `1.65 h_L`, so the sums stay below
# `0.83 h`, and
# `nrm2_combine` gives the result; if every lane of `a_sml` and `a_big` is zero,
# which it gives as `sqrt(a_med)`, only `a_med` is summed.
#
# Rounding depth, with `k = ⌈m/(U L)⌉ + 1` for `m` real components, the
# vectors a lane can take including the last partial one: as in the reference
# kernel, each accumulator of a lane holds its exact sum of squares times at
# most one rounding factor per square and per move of the lane, `k + t_L`,
# where `t_L` bounds the moves of a lane (`nrm2_lane_moves`); adding an exact
# zero does not round. The trees add `⌈log₂ U⌉ + log₂ L` factors, and the
# combination 5 as in the reference kernel:
#
#     D = k + t_L + ⌈log₂ U⌉ + log₂ L + 5.
#
# The underflow weight is 1, as in the reference kernel.
#
# The default: one accumulator, whose three vectors and the operand take 256
# bytes at 64 bytes per vector, within the budget of 384 bytes of the rule of
# `dot`; two would take 448. For a complex type the vectors hold `2W` lanes, so
# the default width is 32 bytes (`narrow_width`), for 64-byte vectors of
# components.

default_algorithm(::typeof(nrm2), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),1}()

function nrm2_kernel(::Vectorized{W,U}, lay::Layout, x::AbstractVector{T},
                     n::Int) where {W,U,T}
    check_vectorized(:nrm2, x)
    lay isa NonUnitStride && return GC.@preserve x vnrm2(Val(W), Val(U), lay, Strided(x), n)
    return vnrm2(Val(W), Val(U), lay, x, n)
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

The number of main-loop iterations between two checks for lane moves: the
largest power of two `B` with `B * t_big² <= h_L / 4`,
`B * (t_sml * s_sml)² <= h_L / 4` and `B <= 2^(p-2)`, as `nrm2_block` with the
lane threshold `h_L`. Each iteration adds at most one square to a lane.
"""
function nrm2_lane_block(::Type{R}, lanes::Int) where {R<:AbstractFloat}
    tsml, tbig, ssml, _ = nrm2_constants(R)
    e = exponent(nrm2_lane_threshold(R, lanes)) - 2
    k = min(e - 2 * exponent(tbig), e - 2 * exponent(tsml * ssml), precision(R) - 2, 62)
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
    moves(per) = per >= 62 ? 0 : fld(Int(k), 1 << per)
    return moves(e - 2 * exponent(tbig)) + moves(e - 2 * exponent(tsml * ssml))
end

function vnrm2(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int) where {W,U,T}
    # One real element: its absolute value, exact.
    T <: Real && n == 1 && return @inbounds abs(x[1])
    R = real(T)
    V = raw_type(Val(W), T)
    L = length(V)
    tsml, tbig, ssml, sbig = nrm2_constants(R)
    hl = nrm2_lane_threshold(R, U * L)
    ssml_inv = inv(ssml)
    B = nrm2_lane_block(R, U * L)
    consts = (V(tsml), V(tbig), V(ssml), V(sbig))
    ss = ntuple(_ -> zero(V), Val(U))
    ms = ss
    gs = ss
    move = @inline(a -> nrm2_lane_move(a, V(hl), V(ssml_inv), V(sbig)))
    i = 1
    @inbounds begin
        # Blocks of at most B main-loop iterations, each followed by the moves.
        while i + U * W - 1 <= n
            last = min(n, i + B * U * W - 1)
            while i + U * W - 1 <= last
                ss, ms, gs = nrm2_block(Val(W), ss, ms, gs, lay, x, i, typemax(Int), consts)
                i += U * W
            end
            ss, ms, gs = unzip3(map(move, zip3(ss, ms, gs)))
        end
        # Fewer than U full vectors remain: accumulator u takes the one at
        # i + (u - 1) W if it exists. The elements after them go to
        # accumulator 1 as one vector with zeros in its other lanes.
        ss, ms, gs = nrm2_block(Val(W), ss, ms, gs, lay, x, i, n, consts)
        i += W * ((n - i + 1) ÷ W)
        if i <= n
            v = abs(rget_partial(lay, Val(W), x, i, n - i + 1))
            s1, m1, g1 = nrm2_update((ss[1], ms[1], gs[1]), v, consts)
            ss = Base.setindex(ss, s1, 1)
            ms = Base.setindex(ms, m1, 1)
            gs = Base.setindex(gs, g1, 1)
        end
    end
    amed = hsum(tree_sum(ms))
    # Without a small or large component only the medium sum is needed.
    scaled = any(map(@inline(v -> any(v != zero(V))), (ss..., gs...)))
    scaled || return sqrt(amed)
    return nrm2_combine(hsum(tree_sum(ss)), amed, hsum(tree_sum(gs)), ssml, sbig)
end

# Add the squares of the vectors at i, i + W, ... to accumulators 1, 2, ...,
# each vector only if all its elements are within 1:n. The main loop passes
# n = typemax(Int), for which the compiler removes the tests. The small,
# medium and large vectors of the accumulators are separate tuples, which
# the compiler keeps in registers.
@inline function nrm2_block(::Val{W}, ss::Tuple, ms::Tuple, gs::Tuple, lay::Layout, x,
                            i::Int, n::Int, consts::Tuple) where {W}
    triples = ntuple(@inline(u -> nrm2_step(Val(W), (ss[u], ms[u], gs[u]), lay, x,
                                             i + (u - 1) * W, n, consts)),
                     Val(length(ss)))
    return unzip3(triples)
end
@inline zip3(a::Tuple, b::Tuple, c::Tuple) = ntuple(@inline(u -> (a[u], b[u], c[u])), Val(length(a)))
@inline unzip3(t::Tuple) = (map(first, t), map(@inline(p -> p[2]), t), map(last, t))
@inline function nrm2_step(::Val{W}, acc::NTuple{3,V}, lay::Layout, x, j::Int, n::Int,
                           consts::NTuple{4,V}) where {W,V<:Vec}
    j + W - 1 <= n || return acc
    return nrm2_update(acc, abs(rget(lay, Val(W), x, j)), consts)
end

# Add the squares of the absolute components `v` to the accumulators of their
# magnitudes. Zero lanes count as medium: their squares are exact zeros.
@inline function nrm2_update(acc::NTuple{3,V}, v::V, consts::NTuple{4,V}) where {V<:Vec}
    tsml, tbig, ssml, sbig = consts
    s, m, g = acc
    z = zero(V)
    if all(((v >= tsml) | (v == z)) & (v <= tbig))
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
    return (s, m, g)
end

# Move the lanes of `a_sml` above `h_L` to `a_med`, then those of `a_med` to
# `a_big`. Unselected lanes are scaled as zeros, which gives no subnormal.
@inline function nrm2_lane_move(acc::NTuple{3,V}, hl::V, ssml_inv::V, sbig::V) where {V<:Vec}
    s, m, g = acc
    z = zero(V)
    over = s > hl
    if any(over)
        m = fma(SIMD.vifelse(over, s, z) * ssml_inv, ssml_inv, m)
        s = SIMD.vifelse(over, z, s)
    end
    over = m > hl
    if any(over)
        g = fma(SIMD.vifelse(over, m, z) * sbig, sbig, g)
        m = SIMD.vifelse(over, z, m)
    end
    return (s, m, g)
end

function rounding_depth(::typeof(nrm2), ::Vectorized{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    R = typeof(sqrt(abs2(zero(T))))
    L = T <: Complex ? 2W : W
    k = cld(T <: Complex ? 2 * Int(n) : Int(n), U * L) + 1
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(L)
    return k + nrm2_lane_moves(R, U * L, k) + trees + 5
end

underflow_weight(f::typeof(nrm2), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)
