# Shuffles of vector lanes: between interleaved and split complex components,
# halves and concatenations of vectors, and register transposes. Each is a
# generated function whose body carries the inline hint, so that the loops
# that depend on it inline it.

"""
    deinterleave(v::Vec{N,R}) -> (re::Vec{N÷2,R}, im::Vec{N÷2,R})

The lanes `1, 3, ...` and `2, 4, ...` of `v`: the real and imaginary parts of
`N ÷ 2` interleaved complex numbers.
"""
@generated function deinterleave(v::Vec{N,R}) where {N,R}
    return :($(Expr(:meta, :inline));
             (shufflevector(v, Val($(Tuple(0:2:(N - 1))))),
              shufflevector(v, Val($(Tuple(1:2:(N - 1)))))))
end

"""
    interleave(re::Vec{W,R}, im::Vec{W,R}) -> Vec{2W,R}

The lanes `re[1], im[1], re[2], im[2], ...`: the inverse of `deinterleave`.
"""
@generated function interleave(re::Vec{W,R}, im::Vec{W,R}) where {W,R}
    order = Tuple(vcat([[k, W + k] for k in 0:(W - 1)]...))
    return :($(Expr(:meta, :inline)); shufflevector(re, im, Val($order)))
end

"""
    swap_components(v::Vec{N,R}) -> Vec{N,R}

Swap the real and imaginary components in each adjacent pair of lanes of an
interleaved complex vector. `N` is even.
"""
@generated function swap_components(v::Vec{N,R}) where {N,R}
    order = ntuple(j -> (j - 1) ⊻ 1, N)
    return :($(Expr(:meta, :inline)); shufflevector(v, Val($order)))
end

"""
    split_halves(v::Vec{W,T}) -> (lo, hi)

The lanes `1:W÷2` and `W÷2+1:W` of `v` as two vectors, by shuffles.
"""
@generated function split_halves(v::Vec{W,T}) where {W,T}
    h = W ÷ 2
    return :($(Expr(:meta, :inline));
             (shufflevector(v, Val($(Tuple(0:(h - 1))))),
              shufflevector(v, Val($(Tuple(h:(W - 1)))))))
end

@generated concat2(a::Vec{M,R}, b::Vec{M,R}) where {M,R} =
    :($(Expr(:meta, :inline)); shufflevector(a, b, Val($(Tuple(0:(2M - 1))))))


# The transpose of the PW × PW matrix whose columns are `v`: log2(PW) stages,
# each of which exchanges the off-diagonal h × h blocks of the 2h × 2h blocks
# on the diagonal, for h = PW/2, ..., 1. With `Val(E)`, an element is E
# adjacent lanes, such as the interleaved parts of a complex number. Vectors
# of more than PW × E lanes hold several such matrices, one after the other,
# each transposed on its own.
@inline transpose_square(::Val{PW}, v::Tuple) where {PW} = transpose_square(Val(PW), Val(1), v)
@generated function transpose_square(::Val{PW}, ::Val{E}, v::Tuple) where {PW,E}
    names = [:(v[$j]) for j in 1:PW]
    body = Expr[]
    h = PW ÷ 2
    stage = 0
    N = fieldtype(v, 1).parameters[1]
    lane(b, l, e, second) = b * PW * E + l * E + e + (second ? N : 0)
    while h >= 1
        stage += 1
        next = Vector{Symbol}(undef, PW)
        for j in 0:(PW - 1)
            j & h == 0 || continue
            lo = Tuple(l & h == 0 ? lane(b, l, e, false) : lane(b, l - h, e, true)
                       for b in 0:(N ÷ (PW * E) - 1) for l in 0:(PW - 1) for e in 0:(E - 1))
            hi = Tuple(l & h == 0 ? lane(b, l + h, e, false) : lane(b, l, e, true)
                       for b in 0:(N ÷ (PW * E) - 1) for l in 0:(PW - 1) for e in 0:(E - 1))
            next[j + 1] = Symbol(:t, stage, :_, j)
            next[j + h + 1] = Symbol(:t, stage, :_, j + h)
            a, b = names[j + 1], names[j + h + 1]
            push!(body, :($(next[j + 1]) = shufflevector($a, $b, Val($lo))))
            push!(body, :($(next[j + h + 1]) = shufflevector($a, $b, Val($hi))))
        end
        names = next
        h ÷= 2
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(names...),)
    end
end
