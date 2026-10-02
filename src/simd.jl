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
    Strided(x)

The first element's address and the stride in elements of a strided vector
whose stride is not 1, including a negative stride: element `i` is at
`p + (i - 1) s`. The reductions load the lanes of their vectors from these two
values, one load per lane (`gather_vec`, `gather_split`), and the elementwise
kernels index it one element at a time (`element_loop`). The caller keeps `x`
alive with `GC.@preserve` while the address is used.
"""
struct Strided{T}
    p::Ptr{T}
    s::Int
end
Strided(x::AbstractVector{T}) where {T} = Strided{T}(pointer(x, 1), stride(x, 1))
Base.eltype(::Type{Strided{T}}) where {T} = T
@inline Base.pointer(c::Strided{T}, i::Integer) where {T} = c.p + (i - 1) * c.s * sizeof(T)
@inline Base.getindex(c::Strided, i::Integer) = unsafe_load(pointer(c, i))
@inline function Base.setindex!(c::Strided{T}, v, i::Integer) where {T}
    unsafe_store!(pointer(c, i), convert(T, v))
    return c
end

"""
    StrideTwo{T,F}(p)

The first element's address of a real vector of stride 2 (`F = true`) or -2
(`F = false`), for the strided dot. A vector of `W` of its elements spans
`2W - 1` elements of storage, which two contiguous vector loads cover without
reading outside its first and last element, and one shuffle selects its
lanes (`gather_vec`): about a seventh of the shuffles of one load per lane.
The memory between two elements belongs to the parent array of the view.
"""
struct StrideTwo{T,F}
    p::Ptr{T}
end
Base.eltype(::Type{StrideTwo{T,F}}) where {T,F} = T
@inline Base.pointer(c::StrideTwo{T,F}, i::Integer) where {T,F} =
    c.p + (i - 1) * (F ? 2 : -2) * sizeof(T)
@inline Base.getindex(c::StrideTwo, i::Integer) = unsafe_load(pointer(c, i))

"""
    Realigned{T,O}(x, n)

The first element's address and the end of a unit-stride vector `x` of `n`
elements of a real type whose first element lies `O` elements past a
multiple of the vector size, for the reductions on misaligned operands of
`REALIGN_BYTES` and more. A vector of `W` elements at `x[i]` is loaded from
the two aligned vectors that hold its elements and formed by one shuffle
(`realign`), which gives the lanes of the unaligned load, so the results do
not change. A 64-byte load that crosses a cache line reads two lines; on a
Xeon W-2145 the misaligned `dot` of operands in L2 ran at 0.55 of the speed
of aligned operands with unaligned loads and at the aligned speed with
realigned loads, and `asum` at 0.5 and 0.8. Complex operands keep the
unaligned loads: the complex `dot` gained nothing, and with the 16
registers of AVX2 the loops of their vectors of 128 bytes of components
spill. The first vector, whose aligned
vector would start before `x[1]`, a vector whose second aligned vector would
end after `x[n]`, and a vector at an index that is not one past a multiple
of `W`, where the lane offset differs, are loaded unaligned, so no memory
outside `x` is read. The caller keeps `x` alive with `GC.@preserve`.
"""
struct Realigned{T,O}
    p::Ptr{T}
    pend::Ptr{T}
end
@inline function Realigned{T,O}(x::AbstractVector{T}, n::Int) where {T,O}
    p = pointer(x, 1)
    return Realigned{T,O}(p, p + n * sizeof(T))
end
Base.eltype(::Type{Realigned{T,O}}) where {T,O} = T
@inline Base.pointer(c::Realigned{T}, i::Integer) where {T} = c.p + (i - 1) * sizeof(T)
@inline Base.getindex(c::Realigned, i::Integer) = unsafe_load(pointer(c, i))

"""
    REALIGN_BYTES = 32768

The size of an operand from which a reduction on a misaligned unit-stride
operand loads its vectors realigned (`Realigned`). Below it, in L1, the
realigned loads were slower on a Xeon W-2145; from it on, the operands of a
reduction fill the L2 and the loads that cross cache lines limit the speed.
The choice changes only the speed.
"""
const REALIGN_BYTES = 32768

"""
    lane_offset(x, bytes) -> Int

The number of real components of `x` from the last multiple of `bytes`, the
size of a vector of the kernel, to `x[1]`: 0 for an aligned operand.
"""
@inline function lane_offset(x::AbstractVector{T}, bytes::Int) where {T}
    return Int(UInt(pointer(x, 1)) & UInt(bytes - 1)) ÷ sizeof(real(T))
end

"""
    realigns(x, n, bytes) -> Bool

Whether a reduction loads the unit-stride operand `x` of `n` elements
realigned: a real element type, `n` elements holding at least
`REALIGN_BYTES`, and `x[1]` not at a multiple of `bytes`, the kernel's
vector size.
"""
@inline function realigns(x::AbstractVector{T}, n::Int, bytes::Int) where {T}
    return T <: Real && n * sizeof(T) >= REALIGN_BYTES && lane_offset(x, bytes) != 0
end

# The lanes O, ..., O + N - 1 of the concatenation of a and b.
@generated function realign(a::Vec{N,R}, b::Vec{N,R}, ::Val{O}) where {N,R,O}
    idx = Tuple(O:(O + N - 1))
    return :($(Expr(:meta, :inline)); shufflevector(a, b, Val($idx)))
end

"""
    main_length(x, n, W) -> Int

The last index up to which a loop over vectors of `W` elements of the
operand `x` of `n` elements may load realigned vectors: `n` for other
operands, and for a `Realigned` operand `n - W + o`, where `o` is the lane
offset in elements, so that the second aligned vector of a vector at `i`
with `i + W - 1` within it ends within `x`.
"""
@inline main_length(x, n::Int, W::Int) = n
@inline function main_length(::Realigned{T,O}, n::Int, W::Int) where {T,O}
    return n - W + O ÷ (sizeof(T) ÷ sizeof(real(T)))
end

"""
    unaligned(x)

The `Contiguous` address of a `Realigned` operand, for the vectors after
its realigned main loop; other operands unchanged.
"""
@inline unaligned(x) = x
@inline unaligned(x::Realigned{T}) where {T} = Contiguous{T}(x.p)

"""
    aligned_block(V, x::Realigned, i) -> V

The aligned vector of `N` real components that holds the first component
of `x[i]`, by an aligned load, for `i > 1` one past a multiple of the
vector's elements.
"""
@inline function aligned_block(::Type{V}, x::Realigned{T,O},
                               i::Int) where {N,R,V<:Vec{N,R},T,O}
    return vload(V, Ptr{R}(pointer(x, i)) - O * sizeof(R))
end

"""
    realigned_fold(g, V, accs, x::Realigned, i, prev, Val(k), Val(U)) -> (accs, next)
    realigned_fold(g, V, accs, x, y, i, px, py, Val(k), Val(U)) -> (accs, nx, ny)

Fold the last `k` of `U` vectors of `N` real components, the vector `u = U
- k + 1` at `x[i]` (and `y[i]`) first, into the accumulators: for each
vector, load the aligned vector after the one that holds its first
component, form it by one shuffle from the two (`realign`), and set `accs =
g(accs, Val(u), v)` (or `g(accs, Val(u), xv, yv)`). `prev` is the aligned
vector that holds `x[i]`; the aligned vector after the last one is returned
for the next call. Each vector is formed and consumed before the next is
loaded, which keeps the live vectors to the accumulators, the carried
aligned vectors and the vector in hand: with the `U` vectors of both
operands formed first, the loops spilled with the 16 registers of AVX2.
The count `k` decreases in the recursion, which inference follows; a
growing index widened to a dynamic call.
"""
@inline realigned_fold(g::G, ::Type{V}, accs, x::Realigned, i::Int, prev::V, ::Val{0},
                       ::Val{U}) where {G,V<:Vec,U} = (accs, prev)
@inline function realigned_fold(g::G, ::Type{V}, accs, x::Realigned, i::Int, prev::V,
                                ::Val{k}, ::Val{U}) where {G,V<:Vec,k,U}
    nxt, v, W = realigned_next(V, x, i, prev)
    return realigned_fold(g, V, g(accs, Val(U - k + 1), v), x, i + W, nxt, Val(k - 1),
                          Val(U))
end
@inline realigned_fold(g::G, ::Type{V}, accs, x::Realigned, y::Realigned, i::Int, px::V,
                       py::V, ::Val{0}, ::Val{U}) where {G,V<:Vec,U} = (accs, px, py)
@inline function realigned_fold(g::G, ::Type{V}, accs, x::Realigned, y::Realigned, i::Int,
                                px::V, py::V, ::Val{k}, ::Val{U}) where {G,V<:Vec,k,U}
    nx, xv, W = realigned_next(V, x, i, px)
    ny, yv, _ = realigned_next(V, y, i, py)
    return realigned_fold(g, V, g(accs, Val(U - k + 1), xv, yv), x, y, i + W, nx, ny,
                          Val(k - 1), Val(U))
end
# The aligned vector after the one that holds x[i], the vector at x[i], and
# the number of elements of a vector.
@inline function realigned_next(::Type{V}, x::Realigned{T,O}, i::Int,
                                prev::V) where {N,R,V<:Vec{N,R},T,O}
    bytes = N * sizeof(R)
    nxt = vload(V, Ptr{R}(pointer(x, i)) - O * sizeof(R) + bytes)
    return (nxt, realign(prev, nxt, Val(O)), bytes ÷ sizeof(T))
end

"""
    offset_dispatch(f, O, Val(N), Val(step))

Call `f(Val(O))` for the lane offset `O`, one of `step, 2 step, ..., N - step`,
where `N` is the number of elements of a vector and `step` is 1, so that
the loop of `f` is compiled for each offset.
"""
@inline offset_value(::Val{k}) where {k} = k
@generated function offset_dispatch(f::F, O::Int, ::Val{N}, ::Val{step}) where {F,N,step}
    ex = :(throw(ArgumentError("lane offset $O is not a multiple of $($step) below $($N)")))
    for k in reverse(step:step:(N - step))
        ex = :(O == $k ? f(Val($k)) : $ex)
    end
    return :($(Expr(:meta, :inline)); $ex)
end

"""
    realigned(f, Val(W), x, n)

Call `f(Realigned{T,O}(x, n))` for the lane offset `O` of the unit-stride
operand `x`, whose kernel loads vectors of `W` elements; the caller has
checked `realigns`. Not inlined, and `x` is preserved here: a
`GC.@preserve` in the kernel would give every call a GC frame, and the
kernels' code on aligned operands stays as it was.
"""
@noinline function realigned(f::F, ::Val{W}, x::AbstractVector{T},
                             n::Int) where {F,W,T<:Real}
    O = lane_offset(x, W * sizeof(T))
    GC.@preserve x begin
        return offset_dispatch(@inline(o -> f(Realigned{T,offset_value(o)}(x, n))), O,
                               Val(W), Val(1))
    end
end

"""
    address(layout, x)

The operand of a vectorized loop for an array of the given layout:
`Contiguous(x)` for unit stride, `Strided(x)` for another stride, and `x`
itself for the generic layout. The caller keeps `x` alive with `GC.@preserve`.
"""
@inline address(::UnitStride, x::AbstractVector) = Contiguous(x)
@inline address(::NonUnitStride, x::AbstractVector) = Strided(x)
@inline address(::GenericLayout, x::AbstractVector) = x

"""
    VecLike{T}

A vector or a `Contiguous` or `Strided` address with element type `T`: the
operands of the vectorized loops.
"""
const VecLike{T} = Union{AbstractVector{T},Contiguous{T},Strided{T},StrideTwo{T}}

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
    check_vectorized_length(kernel::Symbol, n::Int)

Raise an `ArgumentError` for a length `n` above `typemax(Int) ÷ 2`. The
vectorized loops compare `i + U W - 1` with `n`; below this length these sums
cannot overflow. `nrm2` bounds its block span before multiplying the number
of iterations by the step size.
No array in memory comes near it; a lazy generic vector can.
"""
function check_vectorized_length(kernel::Symbol, n::Int)
    n <= typemax(Int) ÷ 2 && return nothing
    throw_vectorized_length(kernel, n)
end

@noinline throw_vectorized_length(kernel::Symbol, n::Int) =
    throw(ArgumentError("$kernel: Vectorized supports lengths up to " *
                        "$(typemax(Int) ÷ 2), got $n"))

"""
    check_vectorized(kernel::Symbol, arrays...)

Raise an `ArgumentError` unless all arrays have the same element type among
the four BLAS types, as `Vectorized` requires. A union of these types, such as
`Union{Float32,Float64}`, is not one of them.
"""
function check_vectorized(kernel::Symbol, arrays::AbstractArray...)
    T = eltype(first(arrays))
    (T <: BlasFloat && isconcretetype(T) && all(a -> eltype(a) === T, arrays)) &&
        return nothing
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
@inline function split_fma(::Val{false}, sr::V, si::V, ar::V, ai::V, br::V,
                           bi::V) where {V<:Vec}
    return (fma(-ai, bi, fma(ar, br, sr)), fma(ai, br, fma(ar, bi, si)))
end
@inline function split_fma(::Val{true}, sr::V, si::V, ar::V, ai::V, br::V,
                           bi::V) where {V<:Vec}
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
    foreach_vector(f, Vectorized{W,U}(), n, h = 0)

The loop of an elementwise kernel over the indices `1:n`: a head of `h < W`
elements in vector steps of halving width as in [`foreach_tail`](@ref), then
`f(Val(W), i)` for `U` consecutive vectors per main-loop iteration, then for
the remaining full vectors one at a time, then `foreach_tail` for the fewer
than `W` elements left. Each index is passed to exactly one call. `f` handles
a vector of `w` elements at index `i`, and one element at a time for
`w = 1`. The head aligns the stores of the vectors after it (`align_head`).
"""
@inline function foreach_vector(f::F, ::Vectorized{W,U}, n::Int, h::Int=0) where {F,W,U}
    h > 0 && foreach_tail(f, Val(W), 1, h)
    i = h + 1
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
    aligned_loop(head, loop!, alg, layout, out, n, max_bytes, args...)

Run the loop of an elementwise kernel, `loop!(alg, layout, args..., n, h)`, with
the head `h` of its output `out` (`align_head`) if `head` is `Val(true)` and
`h = 0` if it is `Val(false)`. Each kernel has a method without the head, which
takes the `Val(true)` method for outputs that `takes_head` selects and
otherwise runs the loop alone, as before the head existed: the loop with a
head inlined into the same code made calls on short vectors, which take
none, about 1 ns slower. The selection adds a comparison of the output size.
"""
@inline function aligned_loop(head::Val{H}, loop!::L, alg::Vectorized, lay::Layout, out,
                              n::Int, max_bytes::Int, args...) where {H,L}
    h = H ? align_head(alg, lay, out, n, max_bytes) : 0
    return loop!(alg, lay, args..., n, h)
end

"""
    takes_head(alg, layout, out, n) -> Bool

Whether an elementwise kernel takes its method with `Val(true)`, which aligns
the stores of its output `out` (`aligned_loop`): for the loop of `Vectorized`
on a unit-stride output of `n` elements holding at least `ALIGN_HEAD_BYTES`
whose first element is not at a multiple of 64 bytes. An aligned output keeps
the loop without a head; through the head method it took 3-6% longer.
"""
@inline function takes_head(alg::Algorithm, lay::Layout, out::AbstractArray, n::Int)
    loop_algorithm(alg) isa Vectorized && lay isa UnitStride || return false
    n * sizeof(eltype(out)) >= ALIGN_HEAD_BYTES || return false
    return GC.@preserve out UInt(pointer(out, 1)) % UInt(64) != 0
end

"""
    align_head(alg::Vectorized{W}, layout, x, n, max_bytes = typemax(Int)) -> Int

The number of leading elements of the output `x` of an elementwise kernel
that precede its first element at a multiple of 64 bytes, or of the vector
size if smaller: `foreach_vector` stores them first, so that the vectors after
them do not cross cache lines. A vector store that crosses a line writes two
lines; on a Xeon W-2145 the head took 0.5-0.75 of the time for misaligned
outputs in L1 and 0.72-0.94 in L2 (0.61-0.81 with AVX2 code). The head is
taken for a unit-stride output of `n` elements holding at least
`ALIGN_HEAD_BYTES` and below `max_bytes`; shorter outputs, for which the head
cost 1-3 ns, and other layouts return 0, as does an output whose elements
cannot reach such an address. The results do not change: each element is
computed by the same operations in a step of any width.
"""
@inline align_head(::Vectorized, ::Layout, x, n::Int, max_bytes::Int=typemax(Int)) = 0
@inline function align_head(::Vectorized{W}, ::UnitStride, x::Contiguous{T}, n::Int,
                            max_bytes::Int=typemax(Int)) where {W,T}
    ALIGN_HEAD_BYTES <= n * sizeof(T) < max_bytes || return 0
    align = min(W * sizeof(T), 64)
    bytes = Int((-UInt(x.p)) & UInt(align - 1))
    bytes % sizeof(T) == 0 || return 0
    return bytes ÷ sizeof(T)
end

"""
    ALIGN_HEAD_BYTES = 4096

The size from which an elementwise kernel aligns the stores of its output
(`align_head`). Julia allocates arrays of this size and more at multiples of
64 bytes, so the head applies to views and matrix columns that start inside
a cache line.
"""
const ALIGN_HEAD_BYTES = 4096

"""
    stream_head(alg::Streaming{W}, x, n, k) -> Int

The number of leading elements of the unit-stride output `x` of length `n`
that `alg` stores as `Vectorized` does, for a call whose `k` arrays have `n`
elements of the type of `x` each: the elements before the first element whose
address is a multiple of the vector size, `W` elements of `x`. Returns `n`,
so that nothing is streamed, if the arrays hold fewer than `alg.min_bytes`
bytes together or if no element of `x` lies at such an address, which happens
when the address of `x[1]` is not a multiple of the element size.
"""
@inline function stream_head(alg::Streaming{W}, x::AbstractVector{T}, n::Int,
                             k::Int) where {W,T}
    n >= cld(alg.min_bytes, k * sizeof(T)) || return n
    bytes = GC.@preserve x aligned_offset(UInt(pointer(x, 1)), W * sizeof(T))
    bytes % sizeof(T) == 0 || return n
    return min(bytes ÷ sizeof(T), n)
end

"""
    foreach_streamed(f, g, Vectorized{W,U}(), h, n)

The loop of a [`Streaming`](@ref) kernel over the indices `1:n`, whose first
`h < n` elements precede the first address that is a multiple of the vector
size (`stream_head`): `f(Val(w), i)` for the head of `h < W` elements and the
tail of fewer than `W` elements, as in [`foreach_tail`](@ref), and `g(i)` for
the vectors of `W` elements between them, `U` per main-loop iteration, which
`g` stores with non-temporal stores. Ends with [`stream_fence`](@ref).
"""
@inline function foreach_streamed(f::F, g::G, ::Vectorized{W,U}, h::Int,
                                  n::Int) where {F,G,W,U}
    h > 0 && foreach_tail(f, Val(W), 1, h)
    i = h + 1
    while i + U * W - 1 <= n
        for u in 0:(U - 1)
            g(i + u * W)
        end
        i += U * W
    end
    while i + W - 1 <= n
        g(i)
        i += W
    end
    foreach_tail(f, Val(W), i, n)
    stream_fence()
    return nothing
end

"""
    rput_streamed!(x::Contiguous, i, v::Vec)

Store `v` as [`rput!`](@ref) does, with a non-temporal store. The address of
`x[i]` must be a multiple of the size of `v`.
"""
@inline function rput_streamed!(x::Contiguous, i::Integer, v::Vec)
    vstorent(v, Ptr{eltype(v)}(pointer(x, i)))
    return nothing
end

"""
    stream_fence()

Order the non-temporal stores before the stores that follow them. On x86
non-temporal stores are weakly ordered and the fence is `sfence`; on other
targets it is a sequentially consistent fence, `dmb ish` on AArch64.
"""
@inline function stream_fence()
    @static if Sys.ARCH in (:x86_64, :i686)
        ccall("llvm.x86.sse.sfence", llvmcall, Cvoid, ())
    else
        Threads.atomic_fence()
    end
    return nothing
end

"""
    element_loop(layout, alg::Vectorized) -> Vectorized

The loop shape of an elementwise kernel: `alg` for unit stride, and for other
layouts one element per step, four steps per iteration. The elements of an
elementwise kernel do not depend on each other, so the shape does not change
the results. With vectors at a non-unit stride, the compiler combined the
loads of a vector's lanes into gather instructions and kept one register per
lane offset, and the kernels took two to six times as long as with single
elements, which run at the speed of the load and store ports.
"""
@inline element_loop(::UnitStride, alg::Vectorized) = alg
@inline element_loop(::Layout, ::Vectorized) = Vectorized{1,4}()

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

"""
    swap_components(v::Vec{N,R}) -> Vec{N,R}

Swap the real and imaginary components in each adjacent pair of lanes of an
interleaved complex vector. `N` is even.
"""
@generated function swap_components(v::Vec{N,R}) where {N,R}
    order = ntuple(j -> (j - 1) ⊻ 1, N)
    return :(shufflevector(v, Val($order)))
end

# Multiplying swapped components by (-αi, αi, ...) forms the imaginary
# contribution to a complex product, including the signs of zero components.
@inline function raw_imaginary(::Type{Vec{N,R}}, α::Complex) where {N,R}
    ai = R(imag(α))
    nai = -ai
    return Vec{N,R}(ntuple(j -> isodd(j) ? nai : ai, Val(N)))
end

"""
    raw_axpy(α, x::Vec, y::Vec) -> Vec

The component vector of `α*x + y`, in the order of [`fma_axpy`](@ref). For
a complex `α`, `x` and `y` hold interleaved complex components, and the
imaginary product is added before the real product. A real `α` takes one
FMA per component, without an imaginary product.
"""
@inline raw_axpy(α::Real, x::V, y::V) where {V<:Vec} = fma(V(α), x, y)
@inline function raw_axpy(α::Complex, x::V, y::V) where {V<:Vec}
    return fma(V(real(α)), x, fma(raw_imaginary(V, α), swap_components(x), y))
end

"""
    raw_scale(α, x::Vec) -> Vec

The component vector of `α*x`, in the order of [`scale`](@ref). For a complex
`α`, `x` holds interleaved complex components: the real product is rounded
before the imaginary product is added by FMA.
"""
@inline raw_scale(α::Real, x::V) where {V<:Vec} = V(α) * x
@inline function raw_scale(α::Complex, x::V) where {V<:Vec}
    return fma(raw_imaginary(V, α), swap_components(x), V(real(α)) * x)
end
