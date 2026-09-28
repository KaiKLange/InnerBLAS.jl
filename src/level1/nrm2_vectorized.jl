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
# the scaling, so that the other accumulators add exact zeros. A NaN lane goes
# to `a_med`, as in the reference kernel. The remaining full vectors go to
# accumulators 1, 2, ... in order.
#
# Moves: after every `nrm2_lane_block` iterations and after the last vector,
# lanes of `a_sml` above the lane threshold `h_L = 2^(e_max - c)`, with
# `2^c >= 2 U L`, are moved to `a_med`, and then lanes of `a_med` above `h_L`
# to `a_big`, each by the scaling of the reference kernel applied to the
# selected lanes; `nrm2_lane_block` keeps every lane below `1.65 h_L` between
# checks. The moves are checked once per block and under a branch: computed
# for every lane, a move of a small `a_med` would give a subnormal product,
# which x86 processors handle in microcode.
#
# Combination: the `U` vectors of each kind are summed by `tree_sum` and the
# lanes by `hsum`. Every lane is at most `h_L`, so the sums stay below `h`.
# The scalar accumulators are then moved as in the reference kernel, the
# components of the tail of fewer than `W` elements are added one at a time by
# the reference kernel's update, the accumulators are moved again, and
# `nrm2_combine` gives the result.
#
# Rounding depth, with `k = ⌈m/(U L)⌉` for `m` real components: as in the
# reference kernel, each accumulator of a lane holds its exact sum of squares
# times at most one rounding factor per square and per move of the lane,
# `k + t_L`, where `t_L` bounds the moves of a lane (`nrm2_lane_moves`); adding
# an exact zero does not round. The trees add `⌈log₂ U⌉ + log₂ L` factors, the
# scalar moves 2 before and 2 after the tail, and the tail at most `L - 1`.
# The combination adds 5 as in the reference kernel:
#
#     D = k + t_L + ⌈log₂ U⌉ + log₂ L + L + 3 + 5.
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
    R = real(T)
    V = raw_type(Val(W), T)
    L = length(V)
    tsml, tbig, ssml, sbig = nrm2_constants(R)
    h = nrm2_move_threshold(R)
    hl = nrm2_lane_threshold(R, U * L)
    ssml_inv = inv(ssml)
    B = nrm2_lane_block(R, U * L)
    consts = (V(tsml), V(tbig), V(ssml), V(sbig))
    # Fewer than W elements: the tail alone, with no vector.
    n < W && return nrm2_tail(zero(R), zero(R), zero(R), x, 1, n, consts_scalar(R)...)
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
        # i + (u - 1) W if it exists.
        ss, ms, gs = nrm2_block(Val(W), ss, ms, gs, lay, x, i, n, consts)
        i += W * ((n - i + 1) ÷ W)
        ss, ms, gs = unzip3(map(move, zip3(ss, ms, gs)))
        asml = hsum(tree_sum(ss))
        amed = hsum(tree_sum(ms))
        abig = hsum(tree_sum(gs))
        asml, amed, abig = nrm2_move(asml, amed, abig, h, ssml_inv, sbig)
    end
    return nrm2_tail(asml, amed, abig, x, i, n, consts_scalar(R)...)
end

consts_scalar(::Type{R}) where {R} = (nrm2_constants(R)..., nrm2_move_threshold(R))

# Add the components of x[i:n], fewer than W elements, one at a time by the
# reference kernel's update, move the accumulators and combine them.
@inline function nrm2_tail(asml::R, amed::R, abig::R, x, i::Int, n::Int, tsml::R, tbig::R,
                           ssml::R, sbig::R, h::R) where {R}
    @inbounds while i <= n
        for a in real_components(x[i])
            asml, amed, abig = nrm2_add(asml, amed, abig, abs(a), tsml, tbig, ssml, sbig)
        end
        i += 1
    end
    asml, amed, abig = nrm2_move(asml, amed, abig, h, inv(ssml), sbig)
    return nrm2_combine(asml, amed, abig, ssml, sbig)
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
    tsml, tbig, ssml, sbig = consts
    s, m, g = acc
    v = abs(rget(lay, Val(W), x, j))
    if all((v >= tsml) & (v <= tbig))
        m = fma(v, v, m)
    else
        big = v > tbig
        sml = v < tsml
        z = zero(V)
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
    k = cld(T <: Complex ? 2 * Int(n) : Int(n), U * L)
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(L)
    return k + nrm2_lane_moves(R, U * L, k) + trees + L + 3 + 5
end

underflow_weight(f::typeof(nrm2), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)
