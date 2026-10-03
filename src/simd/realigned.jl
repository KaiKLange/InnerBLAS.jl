# Realigned loads: a misaligned unit-stride operand read in aligned vectors
# and shuffled into place (`Realigned`).

"""
    Realigned{T,O}(x, n)

The first element's address and the end of a unit-stride vector `x` of `n`
elements of a real type whose first element lies `O` elements past a
multiple of the vector size, for the real `dot` on misaligned operands of
`REALIGN_BYTES` and more. A vector of `W` elements at `x[i]` is loaded from
the two aligned vectors that hold its elements and formed by one shuffle
(`realign`), which gives the lanes of the unaligned load, so the results do
not change. A 64-byte load that crosses a cache line reads two lines; on a
Xeon W-2145 the misaligned `dot` of operands in L2 ran at 0.55 of the speed
of aligned operands with unaligned loads and at the aligned speed with
realigned loads, while on an Apple M1, whose unaligned loads cost nothing,
the realigned loop took 1.07 times the time of the unaligned loads at 32
KiB per operand and the same time above. Complex operands and `asum` keep
the unaligned loads: the complex `dot` gained nothing, with the 16
registers of AVX2 the loops of complex vectors of 128 bytes of components
spill, and the realigned `asum` took 1.25 to 1.5 times the time of the
unaligned loads on the M1. The first vector, whose aligned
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
    REALIGN_BYTES = 65536

The size of an operand from which the real `dot` on misaligned unit-stride
operands loads its vectors realigned (`Realigned`). Below it the realigned
loads were slower on a Xeon W-2145 in L1 and on an Apple M1 at 32 KiB; from
it on, the operands fill the L2 of the Xeon and the loads that cross cache
lines limit its speed, while the M1 loses nothing. The choice changes only
the speed.
"""
const REALIGN_BYTES = 65536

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

Whether the real `dot` loads the unit-stride operand `x` of `n` elements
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
    realigned_fold(g, V, accs, x, y, i, px, py, Val(k), Val(U)) -> (accs, nx, ny)

Fold the last `k` of `U` vectors of `N` real components, the vector `u = U
- k + 1` at `x[i]` and `y[i]` first, into the accumulators: for each
vector, load the aligned vector after the one that holds its first
component, form it by one shuffle from the two (`realign`), and set `accs =
g(accs, Val(u), xv, yv)`. `px` and `py` are the aligned
vectors that hold `x[i]` and `y[i]`; those after the last vector are
returned for the next call. Each vector is formed and consumed before the
next is loaded, which keeps the live vectors to the accumulators, the
carried aligned vectors and the vector in hand: with the `U` vectors of
both operands formed first, the loops spilled with the 16 registers of
AVX2.
The count `k` decreases in the recursion, which inference follows; a
growing index widened to a dynamic call.
"""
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
