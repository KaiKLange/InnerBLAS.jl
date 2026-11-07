# Lane reductions by explicit shuffles: sums, maxima and minima of the lanes
# of one vector, and the trees over accumulators.

"""
    hsum(v::Vec{W,T}) -> T

The sum of the lanes of `v` by a fixed balanced tree of depth `log₂ W`: the
vector is split into its halves, which are added lane by lane, until one lane
remains. For `W = 4` this is `(v1 + v3) + (v2 + v4)`.
"""
@inline hsum(v::Vec{1,T}) where {T} = v[1]
@inline function hsum(v::Vec{W,T}) where {W,T}
    lo, hi = split_halves(v)
    return hsum(lo + hi)
end

"""
    hsums(vs::NTuple{N,Vec{W,T}}) -> NTuple{N,T}

The lane sums of the vectors `vs`, each by the tree of `hsum`, with
the same additions in the same order. Two vectors of `L` lanes whose elements
have partial sums of `w` lanes each combine into one: two shuffles gather
the lower and the upper halves of every partial sum and one addition adds
them, so that a level costs about half the shuffles and additions of
separate trees. A vector without a partner at its width halves alone, as in
`hsum`.
"""
@generated function hsums(vs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T}
    N = fieldcount(vs)
    body = Expr[]
    # Each item: the name of a vector, its lanes, the lanes of the partial
    # sum of each of its elements, and the indices of these elements.
    items = [(Symbol(:v_, j), W, W, [j]) for j in 1:N]
    append!(body, [:($(Symbol(:v_, j)) = vs[$j]) for j in 1:N])
    count = 0
    w = W
    while w > 1
        h = w ÷ 2
        next = []
        used = falses(length(items))
        for a in eachindex(items)
            used[a] && continue
            used[a] = true
            name, L, _, elements = items[a]
            # Pair independent reductions only at equal vector widths. Their
            # original addition trees remain separate within the shuffled lanes.
            b = findfirst(q -> !used[q] && items[q][2] == L, eachindex(items))
            count += 1
            lo, hi, sum = Symbol(:lo_, count), Symbol(:hi_, count), Symbol(:s_, count)
            parts = 0:(L ÷ w - 1)
            if b === nothing
                push!(body, :($lo = shufflevector($name,
                                                 Val($(Tuple(p * w + t for p in parts
                                                             for t in 0:(h - 1)))))))
                push!(body, :($hi = shufflevector($name,
                                                 Val($(Tuple(p * w + h + t for p in parts
                                                             for t in 0:(h - 1)))))))
                push!(next, (sum, L ÷ 2, h, elements))
            else
                used[b] = true
                other = items[b]
                push!(body, :($lo = shufflevector($name, $(other[1]),
                                                 Val($(Tuple(o + p * w + t for o in (0, L)
                                                             for p in parts
                                                             for t in 0:(h - 1)))))))
                push!(body, :($hi = shufflevector($name, $(other[1]),
                                                 Val($(Tuple(o + p * w + h + t
                                                             for o in (0, L) for p in parts
                                                             for t in 0:(h - 1)))))))
                push!(next, (sum, L, h, [elements; other[4]]))
            end
            push!(body, :($sum = $lo + $hi))
        end
        items = next
        w = h
    end
    lanes = Vector{Any}(undef, N)
    for (name, _, _, elements) in items, (l, e) in enumerate(elements)
        lanes[e] = :($name[$l])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(lanes...),)
    end
end

"""
    hmax(v::Vec) -> element
    hmin(v::Vec) -> element

The largest and the smallest lane of `v` by the tree of `hsum`, with `max` and
`min` in place of the addition. On vectors these are SIMD.jl's lane-wise
`maxnum` and `minnum`, not Julia's scalar `max` and `min`: a NaN lane is
ignored, and of a `+0.0` and a `-0.0` either may be returned, depending on the
lane order and the target. The result is independent of the order for lanes
that are neither NaN nor zeros of both signs, which holds for the keys and
indices of `iamax`, their only use.
"""
@inline hmax(v::Vec{1}) = v[1]
@inline function hmax(v::Vec)
    lo, hi = split_halves(v)
    return hmax(max(lo, hi))
end
@inline hmin(v::Vec{1}) = v[1]
@inline function hmin(v::Vec)
    lo, hi = split_halves(v)
    return hmin(min(lo, hi))
end

"""
    tree_max(accs::Tuple) -> Vec
    tree_min(accs::Tuple) -> Vec

The lane-wise largest and smallest of the vectors in `accs`.
"""
@inline tree_max(accs::Tuple) = reduce(max, accs)
@inline tree_min(accs::Tuple) = reduce(min, accs)

"""
    tree_sum(accs::Tuple) -> Vec or number

The sum of the accumulators in `accs` by a fixed balanced tree: the tuple is
split into its first `⌈n/2⌉` and its last `⌊n/2⌋` elements, each half is
summed in the same way, and the two sums are added. For four accumulators
this is `(a1 + a2) + (a3 + a4)`; the depth is `⌈log₂ n⌉`.
"""
@inline tree_sum(accs::Tuple{Any}) = accs[1]
@inline function tree_sum(accs::Tuple)
    h = cld(length(accs), 2)
    return tree_sum(ntuple(k -> accs[k], Val(h))) +
           tree_sum(ntuple(k -> accs[h + k], Val(length(accs) - h)))
end
