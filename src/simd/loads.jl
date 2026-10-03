# Vector loads, stores and gathers by layout, of elements and of their real
# and imaginary parts, and the raw component vectors of elementwise kernels.

"""
    load_vec(Vec{W,T}, x, i) -> Vec{W,T}

The `W` elements `x[i], ..., x[i + W - 1]` of a unit-stride array `x` as one
vector, by an unaligned load from memory. The caller ensures that the elements
exist.
"""
@inline function load_vec(::Type{Vec{W,T}}, x, i::Integer) where {W,T}
    return GC.@preserve x vload(Vec{W,T}, pointer(x, i))
end

"""
    store_vec!(x, i, v::Vec{W,T})

Store the lanes of `v` to `x[i], ..., x[i + W - 1]` of a unit-stride array.
"""
@inline function store_vec!(x, i::Integer, v::Vec{W,T}) where {W,T}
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

# The lanes of a `StrideTwo` address: the loads A of the storage elements 0 to
# W - 1 and B of W - 1 to 2W - 2 from the lowest address, and lane l takes
# storage element 2l (stride 2) or 2(W - 1 - l) (stride -2), which is lane d
# of A for d <= W - 1 and index d + 1 of the concatenation of A and B
# otherwise.
@inline function gather_vec(::Type{Vec{W,T}}, x::StrideTwo{T,F}, i::Integer) where {W,T,F}
    low = F ? pointer(x, i) : pointer(x, i + W - 1)
    a = vload(Vec{W,T}, low)
    b = vload(Vec{W,T}, low + (W - 1) * sizeof(T))
    return select_stride_two(a, b, Val(F))
end
@generated function select_stride_two(a::Vec{W,T}, b::Vec{W,T}, ::Val{F}) where {W,T,F}
    pick(d) = d <= W - 1 ? d : d + 1
    idx = Tuple(pick(F ? 2l : 2(W - 1 - l)) for l in 0:(W - 1))
    return :($(Expr(:meta, :inline)); shufflevector(a, b, Val($idx)))
end

# The lanes of a `Strided` address, one load per lane. The loads are unordered
# atomic loads, which compile to ordinary loads: the compiler does not combine
# them into a gather instruction, as it does with plain loads at a common
# stride, and the gathers, with a vector multiply for their indices, took four
# times as long on x86.
@inline function gather_vec(::Type{Vec{W,T}}, x::Strided{T}, i::Integer) where {W,T}
    q = pointer(x, i)
    step = x.s * sizeof(T)
    return Vec{W,T}(ntuple(k -> unsafe_load(q + (k - 1) * step, :unordered), Val(W)))
end

"""
    load_split(Vec{W,R}, x, i) -> (re, im)

The complex elements `x[i], ..., x[i + W - 1]` of a unit-stride array with
element type `Complex{R}`, loaded as `2W` real lanes and separated into the
vectors of their real and imaginary parts.
"""
@inline function load_split(::Type{Vec{W,R}}, x, i::Integer) where {W,R}
    v = GC.@preserve x vload(Vec{2W,R}, Ptr{R}(pointer(x, i)))
    return deinterleave(v)
end

"""
    store_split!(x, i, re::Vec{W,R}, im::Vec{W,R})

Store `W` complex numbers with the given parts to `x[i], ..., x[i + W - 1]` of
a unit-stride array with element type `Complex{R}`.
"""
@inline function store_split!(x, i::Integer, re::Vec{W,R}, im::Vec{W,R}) where {W,R}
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
# Element `i` of a `Strided` complex vector as a vector of its two components,
# and the store of such a vector.
@inline element_load(x::Strided{Complex{R}}, i::Integer) where {R} =
    vload(Vec{2,R}, Ptr{R}(pointer(x, i)))
@inline function element_store!(x::Strided{Complex{R}}, i::Integer, v::Vec{2,R}) where {R}
    vstore(v, Ptr{R}(pointer(x, i)))
    return nothing
end

# A `Strided` complex vector: its elements as vectors of their two components
# (`gather_raw`), split as on unit-stride storage.
@inline gather_split(::Type{Vec{W,R}}, x::Strided{Complex{R}}, i::Integer) where {W,R} =
    deinterleave(gather_raw(Val(W), x, i))

# Vector access by layout: unit-stride arrays by vector loads and stores, other
# arrays by loads of one element at a time, which give the same lanes. Only
# unit-stride arrays are stored as vectors: an elementwise kernel takes one
# element per step at other layouts (`element_loop`), and a reduction stores
# nothing.
@inline vget(::UnitStride, ::Type{V}, x, i) where {V<:Vec} = load_vec(V, x, i)
@inline vget(::Layout, ::Type{V}, x, i) where {V<:Vec} = gather_vec(V, x, i)
@inline vput!(::UnitStride, x, i, v::Vec) = store_vec!(x, i, v)
@inline sget(::UnitStride, ::Type{V}, x, i) where {V<:Vec} = load_split(V, x, i)
@inline sget(::Layout, ::Type{V}, x, i) where {V<:Vec} = gather_split(V, x, i)
@inline sput!(::UnitStride, x, i, re::Vec, im::Vec) = store_split!(x, i, re, im)

"""
    raw_type(Val(w), T) -> Type{<:Vec}

The vector of the real components of `w` elements of type `T` in storage
order: `Vec{w,T}` for a real `T`, and `Vec{2w,R}` for `T = Complex{R}`, with
the real and imaginary parts interleaved. Elementwise kernels work on these
vectors; complex arithmetic swaps adjacent components when needed.
"""
raw_type(::Val{w}, ::Type{T}) where {w,T<:Real} = Vec{w,T}
raw_type(::Val{w}, ::Type{Complex{R}}) where {w,R} = Vec{2w,R}

"""
    rget(layout, Val(w), x, i) -> Vec

The components of `x[i], ..., x[i + w - 1]` as one vector of
[`raw_type`](@ref): a vector load for unit stride, loads of one element at a
time otherwise.
"""
@inline function rget(::UnitStride, ::Val{w}, x, i::Integer) where {w}
    V = raw_type(Val(w), eltype(x))
    return GC.@preserve x vload(V, Ptr{eltype(V)}(pointer(x, i)))
end
@inline rget(::Layout, ::Val{w}, x, i::Integer) where {w} = gather_raw(Val(w), x, i)
@inline gather_raw(::Val{w}, x::VecLike{T}, i::Integer) where {w,T<:Real} =
    gather_vec(Vec{w,T}, x, i)
@inline gather_raw(::Val{w}, x::VecLike{Complex{R}}, i::Integer) where {w,R} =
    interleave(gather_split(Vec{w,R}, x, i)...)
# The components of a `Strided` complex vector in storage order: one vector load
# of the two components of each element, concatenated by a tree of shuffles.
# One load per component and its assembly lane by lane took about three times
# as many shuffles; a 2-lane load per element also forms no gather.
@inline function gather_raw(::Val{w}, x::Strided{Complex{R}}, i::Integer) where {w,R}
    q = Ptr{R}(pointer(x, i))
    step = x.s * sizeof(Complex{R})
    return concat_tree(ntuple(k -> vload(Vec{2,R}, q + (k - 1) * step), Val(w)))
end

# The lanes of the vectors in `vs`, in order, by a balanced tree of shuffles.
@inline concat_tree(vs::Tuple{Vec}) = vs[1]
@inline function concat_tree(vs::Tuple{Vec{M,R},Vec{M,R},Vararg{Vec{M,R}}}) where {M,R}
    h = length(vs) ÷ 2
    return concat2(concat_tree(ntuple(k -> vs[k], Val(h))),
                   concat_tree(ntuple(k -> vs[h + k], Val(length(vs) - h))))
end
@generated concat2(a::Vec{M,R}, b::Vec{M,R}) where {M,R} =
    :($(Expr(:meta, :inline)); shufflevector(a, b, Val($(Tuple(0:(2M - 1))))))

"""
    rget_partial(layout, Val(w), x, i, m) -> Vec

The components of the `m < w` elements `x[i], ..., x[i + m - 1]` in the
first lanes of a vector of [`raw_type`](@ref), and zeros in the other lanes:
the tail of a reduction as one more vector. Unit-stride arrays are read by a
masked vector load, which reads no memory in the masked lanes; other arrays
one element at a time.
"""
@inline function rget_partial(::UnitStride, ::Val{w}, x, i::Int, m::Int) where {w}
    V = raw_type(Val(w), eltype(x))
    N = length(V)
    per = N ÷ w
    mask = Vec{N,Int}(ntuple(identity, Val(N))) <= per * m
    return GC.@preserve x vload(V, Ptr{eltype(V)}(pointer(x, i)), mask)
end
@inline function rget_partial(::Layout, ::Val{w}, x, i::Int, m::Int) where {w}
    T = eltype(x)
    if T <: Real
        return Vec{w,T}(ntuple(k -> k <= m ? @inbounds(x[i + k - 1]) : zero(T), Val(w)))
    end
    R = real(T)
    part(j) = (e = (j + 1) >> 1; a = @inbounds(x[i + e - 1]); isodd(j) ? real(a) : imag(a))
    return Vec{2w,R}(ntuple(j -> (j + 1) >> 1 <= m ? part(j) : zero(R), Val(2w)))
end

"""
    rput!(UnitStride(), x, i, v::Vec)

Store the components in `v`, in the order of [`raw_type`](@ref), to
`x[i], ...` of a unit-stride array: the inverse of [`rget`](@ref).
"""
@inline function rput!(::UnitStride, x, i::Integer, v::Vec)
    GC.@preserve x vstore(v, Ptr{eltype(v)}(pointer(x, i)))
    return nothing
end

"""
    raw_fill(Val(w), a) -> Vec

The vector of [`raw_type`](@ref) that holds `w` copies of `a`.
"""
@inline raw_fill(::Val{w}, a::T) where {w,T<:Real} = Vec{w,T}(a)
@inline raw_fill(::Val{w}, a::Complex{R}) where {w,R} =
    interleave(Vec{w,R}(real(a)), Vec{w,R}(imag(a)))
