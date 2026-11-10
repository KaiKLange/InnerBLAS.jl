# Vector loads, stores and gathers by layout, of elements and of their real
# and imaginary parts, and the raw component vectors of elementwise kernels.
# A load takes the vector type of the compute type of the path and a store
# the array: the lanes are converted when the compute type differs from the
# element type of the array (`lanes`), and are the loaded or stored lanes
# themselves when it is the same, the case of every default call.

"""
    lanes(Vec{N,F}, v::Vec{N,T}) -> Vec{N,F}

The lanes of `v` converted to `F`: `v` itself for `F === T`, and otherwise
the conversion of each lane, exact from a narrower floating-point type or
an integer of fewer bits than the significand, and rounded to nearest
otherwise, as the scalar conversion rounds (`store_value`). `Float64` lanes
round to `Float16` as `float16_round` rounds a scalar: to odd at the 24
significant bits of `Float32` by integer operations, then by the two
conversions, which are exact and correctly rounded. The direct conversion
is a call of the compiler runtime per lane on x86 without AVX512-FP16, and
rounds some subnormal results twice there.
"""
@inline lanes(::Type{V}, v::V) where {V<:Vec} = v
@inline lanes(::Type{Vec{N,F}}, v::Vec{N,T}) where {N,F,T} = convert(Vec{N,F}, v)
@inline function lanes(::Type{Vec{N,Float16}}, v::Vec{N,Float64}) where {N}
    low = Vec{N,UInt64}((UInt64(1) << 29) - 1)
    u = reinterpret(Vec{N,UInt64}, v)
    # (u & low) + low carries into bit 29 exactly when a low bit is set.
    sticky = ((u & low) + low) & (low + 1)
    odd = reinterpret(Vec{N,Float64}, (u | sticky) & ~low)
    return convert(Vec{N,Float16}, convert(Vec{N,Float32}, odd))
end

"""
    load_lanes(Vec{N,F}, p::Ptr{T}[, mask]) -> Vec{N,F}
    store_lanes(v::Vec{N}, p::Ptr{T}[, mask])

The `N` elements of type `T` at `p` as one vector with the lanes converted
to `F`, and the store of the lanes of `v` converted to `T` (`lanes`), the
lanes of `mask` only when it is given. SIMD.jl has no lanes of
`Core.BFloat16`: its elements load as their 16 bits shifted into the upper
half of Float32 values, which is exact, and store as the upper 16 bits of
Float32 values rounded to nearest even, ties to even, as BFloat16s.jl
converts from Float32; a NaN stores as a quiet NaN of the same sign. The
vectorized paths take BFloat16 storage with a compute type of Float32 only
(`check_vectorized`), so a store from Float64 does not round twice.
"""
@inline load_lanes(::Type{Vec{N,F}}, p::Ptr{T}, mask::Vararg{Vec{N,Bool},M}) where {N,F,T,M} =
    lanes(Vec{N,F}, vload(Vec{N,T}, p, mask...))
@inline load_lanes(::Type{Vec{N,F}}, p::Ptr{Core.BFloat16},
                   mask::Vararg{Vec{N,Bool},M}) where {N,F,M} =
    lanes(Vec{N,F}, bfloat16_widen(vload(Vec{N,UInt16}, Ptr{UInt16}(p), mask...)))
@inline store_lanes(v::Vec{N}, p::Ptr{T}, mask::Vararg{Vec{N,Bool},M}) where {N,T,M} =
    vstore(lanes(Vec{N,T}, v), p, mask...)
@inline store_lanes(v::Vec{N}, p::Ptr{Core.BFloat16}, mask::Vararg{Vec{N,Bool},M}) where {N,M} =
    vstore(bfloat16_round(lanes(Vec{N,Float32}, v)), Ptr{UInt16}(p), mask...)

@inline bfloat16_widen(u::Vec{N,UInt16}) where {N} =
    reinterpret(Vec{N,Float32}, convert(Vec{N,UInt32}, u) << 16)
@inline function bfloat16_round(x::Vec{N,Float32}) where {N}
    b = reinterpret(Vec{N,UInt32}, x)
    rounded = (b + (0x00007fff + ((b >> 16) & 0x00000001))) >> 16
    quiet = (b >> 16) | 0x00000040
    return convert(Vec{N,UInt16}, vifelse(x != x, quiet, rounded))
end

"""
    load_vec(Vec{W,F}, x, i) -> Vec{W,F}

The `W` elements `x[i], ..., x[i + W - 1]` of a unit-stride array `x` as one
vector, by an unaligned load from memory, with the lanes converted to `F`
when it is not the element type of `x` (`lanes`). The caller ensures that
the elements exist.
"""
@inline function load_vec(::Type{Vec{W,F}}, x, i::Integer) where {W,F}
    return GC.@preserve x load_lanes(Vec{W,F}, pointer(x, i))
end

"""
    store_vec!(x, i, v::Vec{W,F})

Store the lanes of `v` to `x[i], ..., x[i + W - 1]` of a unit-stride array,
converted to its element type when that is not `F` (`lanes`).
"""
@inline function store_vec!(x, i::Integer, v::Vec{W,F}) where {W,F}
    GC.@preserve x store_lanes(v, pointer(x, i))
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

# Load only the operand elements. Unordered atomic loads prevent widening
# across the interleaved elements, which may belong to another caller.
@inline function gather_vec(::Type{Vec{W,F}}, x::StrideTwo, i::Integer) where {W,F}
    return Vec{W,F}(ntuple(k -> F(unsafe_load(pointer(x, i + k - 1), :unordered)), Val(W)))
end

# Load each Strided lane with an unordered atomic load. These lower to
# ordinary loads while preventing LLVM from combining them into a gather
# with vector index arithmetic.
@inline function gather_vec(::Type{Vec{W,F}}, x::Strided{T}, i::Integer) where {W,F,T}
    q = pointer(x, i)
    step = x.s * sizeof(T)
    return Vec{W,F}(ntuple(k -> F(unsafe_load(q + (k - 1) * step, :unordered)), Val(W)))
end

"""
    load_split(Vec{W,F}, x, i) -> (re, im)

The complex elements `x[i], ..., x[i + W - 1]` of a unit-stride array with
element type `Complex{R}`, loaded as `2W` real lanes, converted to `F` when
`R` is not `F` (`lanes`), and separated into the vectors of their real and
imaginary parts.
"""
@inline function load_split(::Type{Vec{W,F}}, x, i::Integer) where {W,F}
    R = real(eltype(x))
    v = GC.@preserve x vload(Vec{2W,R}, Ptr{R}(pointer(x, i)))
    return deinterleave(lanes(Vec{2W,F}, v))
end

"""
    store_split!(x, i, re::Vec{W,F}, im::Vec{W,F})

Store `W` complex numbers with the given parts to `x[i], ..., x[i + W - 1]` of
a unit-stride array with element type `Complex{R}`, converted to `R` when
that is not `F` (`lanes`).
"""
@inline function store_split!(x, i::Integer, re::Vec{W,F}, im::Vec{W,F}) where {W,F}
    R = real(eltype(x))
    GC.@preserve x vstore(lanes(Vec{2W,R}, interleave(re, im)), Ptr{R}(pointer(x, i)))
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
@inline function element_store!(x::Strided{Complex{R}}, i::Integer, v::Vec{2}) where {R}
    vstore(lanes(Vec{2,R}, v), Ptr{R}(pointer(x, i)))
    return nothing
end

# A `Strided` complex vector: its elements as vectors of their two components
# (`gather_raw`), split as on unit-stride storage.
@inline gather_split(::Type{Vec{W,F}}, x::Strided{<:Complex}, i::Integer) where {W,F} =
    deinterleave(lanes(Vec{2W,F}, gather_raw(Val(W), x, i)))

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
    rget(layout, Val(w), C, x, i) -> Vec
    rget(layout, Val(w), x, i) -> Vec

The components of `x[i], ..., x[i + w - 1]` as one vector of
[`raw_type`](@ref)`(Val(w), C)`, for the compute element type `C` of the
kernel, which is the element type of `x` in the form without it: a vector
load for unit stride, loads of one element at a time otherwise, with the
lanes converted to the real type of `C` when it differs from that of `x`
(`lanes`).
"""
@inline function rget(::UnitStride, ::Val{w}, ::Type{C}, x, i::Integer) where {w,C}
    V = raw_type(Val(w), eltype(x))
    return lanes(raw_type(Val(w), C), GC.@preserve x vload(V, Ptr{eltype(V)}(pointer(x, i))))
end
@inline rget(::Layout, ::Val{w}, ::Type{C}, x, i::Integer) where {w,C} =
    lanes(raw_type(Val(w), C), gather_raw(Val(w), x, i))
@inline rget(lay::Layout, ::Val{w}, x, i::Integer) where {w} = rget(lay, Val(w), eltype(x), x, i)
# By the vector type `V` of the accumulators, `raw_type(Val(w), C)`, whose
# lane count fixes `w` for the element type of `x`.
@inline rget(lay::Layout, ::Type{Vec{N,F}}, x, i::Integer) where {N,F} =
    lanes(Vec{N,F}, rget(lay, Val(N ÷ raw_components(eltype(x))), x, i))
@inline raw_components(::Type{<:Real}) = 1
@inline raw_components(::Type{<:Complex}) = 2
@inline gather_raw(::Val{w}, x::VecLike{T}, i::Integer) where {w,T<:Real} =
    gather_vec(Vec{w,T}, x, i)
@inline gather_raw(::Val{w}, x::VecLike{Complex{R}}, i::Integer) where {w,R} =
    interleave(gather_split(Vec{w,R}, x, i)...)
# Load each strided complex element as a two-component vector and concatenate
# with a shuffle tree. Pair loads reduce shuffle work and avoid gathers.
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

"""
    rget_partial(layout, Val(w), x, i, m) -> Vec

The components of the `0 <= m <= w` elements `x[i], ..., x[i + m - 1]` in the
first lanes of a vector of [`raw_type`](@ref), and zeros in the other lanes:
a partial vector, such as the tail of a reduction or the partial row block of
`y` in `gemv!`. Unit-stride arrays are read by a
masked vector load, which reads no memory in the masked lanes; other arrays
one element at a time.
"""
@inline function rget_partial(::UnitStride, ::Val{w}, x, i::Int, m::Int) where {w}
    V = raw_type(Val(w), eltype(x))
    N = length(V)
    # A complex element occupies two lanes; mask both together so a partial
    # load never reads either component beyond the logical element range.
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
# By the vector type of the accumulators, as `rget`.
@inline rget_partial(lay::Layout, ::Type{Vec{N,F}}, x, i::Int, m::Int) where {N,F} =
    lanes(Vec{N,F}, rget_partial(lay, Val(N ÷ raw_components(eltype(x))), x, i, m))

"""
    rput!(UnitStride(), x, i, v::Vec)

Store the components in `v`, in the order of [`raw_type`](@ref), to
`x[i], ...` of a unit-stride array, converted to its real type when that is
not the lane type of `v` (`lanes`): the inverse of [`rget`](@ref).
"""
@inline function rput!(::UnitStride, x, i::Integer, v::Vec{N}) where {N}
    R = real(eltype(x))
    GC.@preserve x vstore(lanes(Vec{N,R}, v), Ptr{R}(pointer(x, i)))
    return nothing
end

"""
    raw_fill(Val(w), a) -> Vec

The vector of [`raw_type`](@ref) that holds `w` copies of `a`.
"""
@inline raw_fill(::Val{w}, a::T) where {w,T<:Real} = Vec{w,T}(a)
@inline raw_fill(::Val{w}, a::Complex{R}) where {w,R} =
    interleave(Vec{w,R}(real(a)), Vec{w,R}(imag(a)))
