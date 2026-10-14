# Realigned loads: a misaligned unit-stride operand read in aligned vectors
# and shuffled into place (`Realigned`).

"""
    Realigned{T,O}(x)

The starting address of a unit-stride vector `x` of real elements, whose
first element lies `O` elements past a multiple of the realignment unit
(`realign_unit`), for the real `dot` on misaligned operands of
`REALIGN_BYTES` and more. A vector of `W` elements at `x[i]` is loaded from
the two aligned vectors that hold its elements and formed by one shuffle
(`realign`), which gives the lanes of the unaligned load, so the results do
not change. Realignment can reduce split-cache-line loads, at the cost of
shuffles and extra live registers. Complex dot products and ASUM use ordinary
unaligned loads because this tradeoff does not consistently favor realignment.
The first vector, whose aligned
vector would start before `x[1]`, a vector whose second aligned vector would
end after the last element of `x`, and a vector at an index that is not one
past a multiple of `W`, where the lane offset differs, are loaded unaligned, so no memory
outside `x` is read. These are necessary exclusions; the dot loop also uses
ordinary unaligned loads for the whole first group of `U` vectors and for
vectors after its last complete realigned group. The caller keeps `x` alive
with `GC.@preserve`.
"""
struct Realigned{T<:Real,O}
    p::Ptr{T}
end
@inline Realigned{T,O}(x::AbstractVector{T}) where {T<:Real,O} =
    Realigned{T,O}(pointer(x, 1))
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
    realign_unit(Val(W), T) -> Int

The bytes to which the real `dot` with vectors of `W` elements of `T`
realigns its loads: the vector size, or 64 bytes, the size of a cache line
on current targets, if smaller. A vector that starts at a multiple of 64 bytes
crosses no cache line it does not fill, so wider vectors realign only by
the offset from a multiple of 64 bytes, and each width compiles at most
`64 ÷ sizeof(T) - 1` realigned loops.
"""
realign_unit(::Val{W}, ::Type{T}) where {W,T} = min(W * sizeof(T), 64)

"""
    lane_offset(x, bytes) -> Int

The number of real components of `x` from the last multiple of `bytes`, the
realignment unit of the kernel, to `x[1]`: 0 for an aligned operand.
"""
@inline function lane_offset(x::AbstractVector{T}, bytes::Int) where {T}
    return Int(UInt(pointer(x, 1)) & UInt(bytes - 1)) ÷ sizeof(real(T))
end

"""
    realigns(x, n, bytes) -> Bool

Whether the real `dot` loads the unit-stride operand `x` of `n` elements
realigned: `n` elements holding at least `REALIGN_BYTES`, and `x[1]` not at
a multiple of `bytes`, the realignment unit of the kernel.
"""
@inline function realigns(x::AbstractVector{T}, n::Int, bytes::Int) where {T<:Real}
    return n * sizeof(T) >= REALIGN_BYTES && lane_offset(x, bytes) != 0
end

# The lanes O, ..., O + N - 1 of the concatenation of a and b.
@generated function realign(a::Vec{N,R}, b::Vec{N,R}, ::Val{O}) where {N,R,O}
    idx = Tuple(O:(O + N - 1))
    return :($(Expr(:meta, :inline)); shufflevector(a, b, Val($idx)))
end

"""
    main_length(x, n, W) -> Int

The last permitted vector-end index in the realigned main loop:
`n - W + O`, where `n` is the operand length, `W` is the vector width and
`O` is the lane offset in elements. Requiring `i + W - 1` to be at most
this index keeps the second aligned load within `x`.
"""
@inline function main_length(::Realigned{T,O}, n::Int, W::Int) where {T,O}
    return n - W + O
end

"""
    unaligned(x)

The `Contiguous` address of a `Realigned` operand, for the vectors after
its realigned main loop.
"""
@inline unaligned(x::Realigned{T}) where {T} = Contiguous{T}(x.p)

"""
    aligned_block(V, x::Realigned, i) -> V

The vector of `N` real components that starts at the multiple of the
realignment unit before the first component of `x[i]`, for `i > 1` one past a
multiple of the vector's elements. The load declares only element alignment
to LLVM.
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
both operands formed first, the live set can exceed the 16 registers of
AVX2. The count `k` decreases in the recursion to keep inference finite and
the recursive calls statically resolved.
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
    offset_dispatch(f, O, Val(N))

Call `f(Val(O))` for the lane offset `O` in `1:(N - 1)`, where `N` is the
number of elements of the realignment unit. The loop of `f` is compiled for
each offset.
"""
@inline offset_value(::Val{k}) where {k} = k
@generated function offset_dispatch(f::F, O::Int, ::Val{N}) where {F,N}
    ex = :(throw(ArgumentError(string("lane offset ", O,
                                      " must be between 1 and ", $(N - 1)))))
    for k in reverse(1:(N - 1))
        ex = :(O == $k ? f(Val($k)) : $ex)
    end
    return :($(Expr(:meta, :inline)); $ex)
end
