# Vector primitives shared by the optimized kernels (implementation plan,
# section 3.3). The vector width `W` is a type parameter of every primitive;
# widths are powers of two. SIMD.jl emits LLVM vector operations, and LLVM
# splits a vector wider than the hardware's into the vectors it has without
# changing any lane's arithmetic, so every width can be compiled and tested on
# any machine. The primitives use lane-wise operations and explicit shuffles
# only: a reduction with a reassociation flag, such as SIMD.jl's `sum`, has no
# fixed order, and none is used.

"""
    load_vec(Vec{W,T}, x, i) -> Vec{W,T}

The `W` elements `x[i], ..., x[i + W - 1]` of a unit-stride array `x` as one
vector, by an unaligned load from memory. The caller ensures that the elements
exist.
"""
@inline function load_vec(::Type{Vec{W,T}}, x::AbstractArray{T}, i::Integer) where {W,T}
    return GC.@preserve x vload(Vec{W,T}, pointer(x, i))
end

"""
    store_vec!(x, i, v::Vec{W,T})

Store the lanes of `v` to `x[i], ..., x[i + W - 1]` of a unit-stride array.
"""
@inline function store_vec!(x::AbstractArray{T}, i::Integer, v::Vec{W,T}) where {W,T}
    GC.@preserve x vstore(v, pointer(x, i))
    return nothing
end

"""
    gather_vec(Vec{W,T}, x, i) -> Vec{W,T}

The elements `x[i], ..., x[i + W - 1]` of any indexable vector, loaded one at
a time: the path for non-unit strides, where the view's indexing applies the
stride. The lanes are the same as those of `load_vec` on unit-stride storage.
"""
@inline function gather_vec(::Type{Vec{W,T}}, x::AbstractVector, i::Integer) where {W,T}
    return Vec{W,T}(ntuple(k -> @inbounds(T(x[i + k - 1])), Val(W)))
end

"""
    scatter_vec!(x, i, v::Vec{W,T})

Store the lanes of `v` one at a time to `x[i], ..., x[i + W - 1]`.
"""
@inline function scatter_vec!(x::AbstractVector, i::Integer, v::Vec{W,T}) where {W,T}
    for k in 1:W
        @inbounds x[i + k - 1] = v[k]
    end
    return nothing
end

"""
    split_halves(v::Vec{W,T}) -> (lo, hi)

The lanes `1:W÷2` and `W÷2+1:W` of `v` as two vectors, by shuffles.
"""
@generated function split_halves(v::Vec{W,T}) where {W,T}
    h = W ÷ 2
    return :((shufflevector(v, Val($(Tuple(0:(h - 1))))),
              shufflevector(v, Val($(Tuple(h:(W - 1)))))))
end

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
    tree_sum(accs::Tuple) -> Vec or number

The sum of the accumulators in `accs` by a fixed balanced tree: the tuple is
split into its first `⌈n/2⌉` and its last `⌊n/2⌋` elements, each half is
summed in the same way, and the two sums are added. For four accumulators
this is `(a1 + a2) + (a3 + a4)`; the depth is `⌈log₂ n⌉`.
"""
@inline tree_sum(accs::Tuple{Any}) = accs[1]
@inline function tree_sum(accs::Tuple)
    h = cld(length(accs), 2)
    return tree_sum(ntuple(k -> accs[k], h)) +
           tree_sum(ntuple(k -> accs[h + k], length(accs) - h))
end

"""
    deinterleave(v::Vec{N,R}) -> (re::Vec{N÷2,R}, im::Vec{N÷2,R})

The even and odd lanes of `v`: the real and imaginary parts of `N ÷ 2`
interleaved complex numbers.
"""
@generated function deinterleave(v::Vec{N,R}) where {N,R}
    return :((shufflevector(v, Val($(Tuple(0:2:(N - 1))))),
              shufflevector(v, Val($(Tuple(1:2:(N - 1)))))))
end

"""
    interleave(re::Vec{W,R}, im::Vec{W,R}) -> Vec{2W,R}

The lanes `re[1], im[1], re[2], im[2], ...`: the inverse of `deinterleave`.
"""
@generated function interleave(re::Vec{W,R}, im::Vec{W,R}) where {W,R}
    order = Tuple(vcat([[k, W + k] for k in 0:(W - 1)]...))
    return :(shufflevector(re, im, Val($order)))
end

"""
    load_split(Vec{W,R}, x, i) -> (re, im)

The complex elements `x[i], ..., x[i + W - 1]` of a unit-stride array with
element type `Complex{R}`, loaded as `2W` real lanes and separated into the
vectors of their real and imaginary parts.
"""
@inline function load_split(::Type{Vec{W,R}}, x::AbstractArray{Complex{R}},
                            i::Integer) where {W,R}
    v = GC.@preserve x vload(Vec{2W,R}, Ptr{R}(pointer(x, i)))
    return deinterleave(v)
end

"""
    store_split!(x, i, re::Vec{W,R}, im::Vec{W,R})

Store `W` complex numbers with the given parts to `x[i], ..., x[i + W - 1]` of
a unit-stride array with element type `Complex{R}`.
"""
@inline function store_split!(x::AbstractArray{Complex{R}}, i::Integer, re::Vec{W,R},
                              im::Vec{W,R}) where {W,R}
    GC.@preserve x vstore(interleave(re, im), Ptr{R}(pointer(x, i)))
    return nothing
end

"""
    gather_split(Vec{W,R}, x, i) -> (re, im)

The real and imaginary parts of `x[i], ..., x[i + W - 1]` of any indexable
complex vector, loaded one element at a time.
"""
@inline function gather_split(::Type{Vec{W,R}}, x::AbstractVector, i::Integer) where {W,R}
    re = Vec{W,R}(ntuple(k -> @inbounds(R(real(x[i + k - 1]))), Val(W)))
    im = Vec{W,R}(ntuple(k -> @inbounds(R(imag(x[i + k - 1]))), Val(W)))
    return (re, im)
end

"""
    split_fma(conj, sr, si, ar, ai, br, bi) -> (sr, si)

The split complex multiply-add `s + op(a) b` on vectors of real and imaginary
parts, lane by lane, where `op(a)` is `conj(a)` if `conj` is `Val(true)` and
`a` otherwise. The operations are those of the scalar `fma_dot`, in the same
order, so each lane gives the bits of the reference kernel's update:

    sr = fma(∓ai, bi, fma(ar, br, sr))
    si = fma(±ai, br, fma(ar, bi, si))

with the upper signs for `a` and the lower ones for `conj(a)`.
"""
@inline function split_fma(::Val{false}, sr::V, si::V, ar::V, ai::V, br::V, bi::V) where {V<:Vec}
    return (fma(-ai, bi, fma(ar, br, sr)), fma(ai, br, fma(ar, bi, si)))
end
@inline function split_fma(::Val{true}, sr::V, si::V, ar::V, ai::V, br::V, bi::V) where {V<:Vec}
    return (fma(ai, bi, fma(ar, br, sr)), fma(-ai, br, fma(ar, bi, si)))
end

"""
    foreach_tail(f, Val(W), i, n)

Process the tail `i:n` of fewer than `W` elements with vector steps of halving
width and then at most one scalar step: for `w = W/2, W/4, ..., 1`, if at
least `w` elements remain, call `f(Val(w), i)` and advance `i` by `w`. The
widths used are the binary digits of the tail length, each at most once, in
decreasing order. NEON has no masked loads, and LLVM emulates masked
operations there with scalar code, so the tail uses narrower full vectors
instead.
"""
@inline foreach_tail(f::F, ::Val{1}, i::Int, n::Int) where {F} = nothing
@inline function foreach_tail(f::F, ::Val{W}, i::Int, n::Int) where {F,W}
    w = W ÷ 2
    if n - i + 1 >= w
        f(Val(w), i)
        i += w
    end
    return foreach_tail(f, Val(w), i, n)
end
