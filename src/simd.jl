# Vector primitives shared by the optimized kernels (implementation plan,
# section 3.3). The vector width `W` is a type parameter of every primitive;
# widths are powers of two. SIMD.jl emits LLVM vector operations, and LLVM
# splits a vector wider than the hardware's into the vectors it has without
# changing any lane's arithmetic, so every width can be compiled and tested on
# any machine. The primitives use lane-wise operations and explicit shuffles
# only: a reduction with a reassociation flag, such as SIMD.jl's `sum`, has no
# fixed order, and none is used.

"""
    Contiguous(x)

The first element's address of a unit-stride array. Kernels that load from one
array and store to another keep this address in a register, avoiding repeated
loads of array metadata after stores. It supports scalar indexing and
`pointer` for vector loads and stores. The caller keeps `x` alive with
`GC.@preserve` while the address is used.
"""
struct Contiguous{T}
    p::Ptr{T}
end
# `pointer(x, 1)` rather than `pointer(x)`: for a view the latter goes through
# the array's linear indices, whose length costs a division for a step range,
# while the indexed form uses the view's stored offset and stride.
Contiguous(x::AbstractArray{T}) where {T} = Contiguous{T}(pointer(x, 1))
Base.eltype(::Type{Contiguous{T}}) where {T} = T
@inline Base.pointer(c::Contiguous{T}, i::Integer) where {T} = c.p + (i - 1) * sizeof(T)
@inline Base.getindex(c::Contiguous, i::Integer) = unsafe_load(c.p, i)
@inline function Base.setindex!(c::Contiguous{T}, v, i::Integer) where {T}
    unsafe_store!(c.p, convert(T, v), i)
    return c
end

"""
    VecLike{T}

A vector or a `Contiguous` address with element type `T`: the operands of the
vectorized loops.
"""
const VecLike{T} = Union{AbstractVector{T},Contiguous{T}}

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

The lanes `1, 3, ...` and `2, 4, ...` of `v`: the real and imaginary parts of
`N ÷ 2` interleaved complex numbers.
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

"""
    scatter_split!(x, i, re::Vec{W,R}, im::Vec{W,R})

Store `W` complex numbers with the given parts one at a time to
`x[i], ..., x[i + W - 1]`.
"""
@inline function scatter_split!(x::AbstractVector, i::Integer, re::Vec{W,R},
                                im::Vec{W,R}) where {W,R}
    for k in 1:W
        @inbounds x[i + k - 1] = complex(re[k], im[k])
    end
    return nothing
end

# Vector access by layout: unit-stride arrays by vector loads and stores, other
# arrays one element at a time. Both give the same lanes.
@inline vget(::UnitStride, ::Type{V}, x, i) where {V<:Vec} = load_vec(V, x, i)
@inline vget(::Layout, ::Type{V}, x, i) where {V<:Vec} = gather_vec(V, x, i)
@inline vput!(::UnitStride, x, i, v::Vec) = store_vec!(x, i, v)
@inline vput!(::Layout, x, i, v::Vec) = scatter_vec!(x, i, v)
@inline sget(::UnitStride, ::Type{V}, x, i) where {V<:Vec} = load_split(V, x, i)
@inline sget(::Layout, ::Type{V}, x, i) where {V<:Vec} = gather_split(V, x, i)
@inline sput!(::UnitStride, x, i, re::Vec, im::Vec) = store_split!(x, i, re, im)
@inline sput!(::Layout, x, i, re::Vec, im::Vec) = scatter_split!(x, i, re, im)

"""
    check_vectorized(kernel::Symbol, arrays...)

Raise an `ArgumentError` unless all arrays have the same element type among
the four BLAS types, as `Vectorized` requires.
"""
function check_vectorized(kernel::Symbol, arrays::AbstractArray...)
    T = eltype(first(arrays))
    (T <: BlasFloat && all(a -> eltype(a) === T, arrays)) && return nothing
    throw(ArgumentError("$kernel: Vectorized needs arrays of one element type among " *
                        "Float32, Float64, ComplexF32 and ComplexF64, got " *
                        join(map(a -> string(eltype(a)), arrays), ", ")))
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

"""
    foreach_vector(f, Vectorized{W,U}(), n)

The loop of an elementwise kernel over the indices `1:n`: `f(Val(W), i)` for
`U` consecutive vectors per main-loop iteration, then for the remaining full
vectors one at a time, then [`foreach_tail`](@ref) for the fewer than `W`
elements left. Each index is passed to exactly one call. `f` handles a vector
of `w` elements at index `i`, and one element at a time for `w = 1`.
"""
@inline function foreach_vector(f::F, ::Vectorized{W,U}, n::Int) where {F,W,U}
    i = 1
    while i + U * W - 1 <= n
        for u in 0:(U - 1)
            f(Val(W), i + u * W)
        end
        i += U * W
    end
    while i + W - 1 <= n
        f(Val(W), i)
        i += W
    end
    foreach_tail(f, Val(W), i, n)
    return nothing
end

"""
    raw_type(Val(w), T) -> Type{<:Vec}

The vector of the real components of `w` elements of type `T` in storage
order: `Vec{w,T}` for a real `T`, and `Vec{2w,R}` for `T = Complex{R}`, with
the real and imaginary parts interleaved. Kernels that do not combine the
parts of an element, such as copies and scaling by a real number, work on
these vectors.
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
@inline gather_raw(::Val{w}, x::AbstractVector{T}, i::Integer) where {w,T<:Real} =
    gather_vec(Vec{w,T}, x, i)
@inline gather_raw(::Val{w}, x::AbstractVector{Complex{R}}, i::Integer) where {w,R} =
    interleave(gather_split(Vec{w,R}, x, i)...)

"""
    rput!(layout, x, i, v::Vec)

Store the components in `v`, in the order of [`raw_type`](@ref), to
`x[i], ...`: the inverse of [`rget`](@ref).
"""
@inline function rput!(::UnitStride, x, i::Integer, v::Vec)
    GC.@preserve x vstore(v, Ptr{eltype(v)}(pointer(x, i)))
    return nothing
end
@inline rput!(::Layout, x, i::Integer, v::Vec) = scatter_raw!(x, i, v)
@inline scatter_raw!(x::AbstractVector{<:Real}, i::Integer, v::Vec) = scatter_vec!(x, i, v)
@inline scatter_raw!(x::AbstractVector{<:Complex}, i::Integer, v::Vec) =
    scatter_split!(x, i, deinterleave(v)...)

"""
    raw_fill(Val(w), a) -> Vec

The vector of [`raw_type`](@ref) that holds `w` copies of `a`.
"""
@inline raw_fill(::Val{w}, a::T) where {w,T<:Real} = Vec{w,T}(a)
@inline raw_fill(::Val{w}, a::Complex{R}) where {w,R} =
    interleave(Vec{w,R}(real(a)), Vec{w,R}(imag(a)))
