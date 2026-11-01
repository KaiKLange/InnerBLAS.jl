# Alignment peeling under `Fast`: reductions whose operands start inside a
# cache line add a head of elements first, so that the vector loads after it
# start at multiples of 64 bytes and no load spans two cache lines.

"""
    Peeled{W,U}()

The loops of `Vectorized{W,U}()` with a head of the elements of a unit-stride
operand before its first element at a multiple of 64 bytes, for the
reductions of `Fast` (`asum`, the complex dot products and the `'T'` and
`'C'` forms of `gemv!`). An internal algorithm: `Fast` selects it for the
BLAS types, and it takes the head only from the sizes of `PEEL_ASUM_BYTES`,
`PEEL_DOT_BYTES`, `PEEL_GEMV_VECTORS` and `PEEL_GEMV_BYTES` up; otherwise it
runs `Vectorized{W,U}()` with its bits.

The head of `0 < h < W` elements is the first vector of the operand, loaded
unaligned, with the lanes after `h` set to zero (`head_lanes`), added to the
first accumulator; the vectors then start at element `h + 1`. The tail after
the last full vector is that of `Vectorized` for `asum` and the dot
products, and for `gemv!` the last vector of the column with the rows before
the tail zero, so that a column of few vectors adds no rows serially. Which elements share a
lane therefore depends on the address of the operand, so the bits do too: the
same array gives the same bits on every call, and a copy at another offset
within a cache line can give others. Each element still enters once, a
masked lane of both operands is zero, so no product of an infinite element
with zero enters, and the rounding depth exceeds that of `Vectorized` by at
most two, within the bounds that the queries of `Fast` give.

On a Xeon W-2145 with AVX-512 code, unaligned loads of operands in L1 and L2
took up to twice the time of aligned ones (`bench/alignment_peeling.jl`,
`bench/results/2026-11-01_xeon_alignment_peeling.md`). The sizes are not
measured on an Apple M1, whose unaligned loads cost no more than aligned
ones, so that there the head can only cost time.
"""
struct Peeled{W,U} <: Algorithm end

@inline loop_algorithm(::Peeled{W,U}) where {W,U} = Vectorized{W,U}()
check_algorithm(kernel::Symbol, ::Peeled, arrays::AbstractArray...) =
    check_vectorized(kernel, arrays...)

# The algorithm of `Fast` for a kernel with peeling: `Peeled` in place of the
# default `Vectorized`, the default otherwise.
fast_peeled(::Vectorized{W,U}) where {W,U} = Peeled{W,U}()
fast_peeled(alg::Algorithm) = alg

"""
    PEEL_ASUM_BYTES = 32768

The size of a misaligned operand from which `asum` with `Fast` adds a head
(`Peeled`). On a Xeon W-2145 the peeled loads took 0.86 to 0.97 of the time
at 32 KiB, about half from 64 to 256 KiB, and the same time at 16 KiB and
less, where the operand stays in L1.
"""
const PEEL_ASUM_BYTES = 32768

"""
    PEEL_DOT_BYTES = 32768

The size of each misaligned complex operand, divided by the number `U` of
accumulators, from which `dotc`, `dotu` and `dot` with `Fast` add a head
(`Peeled`), for operands at the same offset within a cache line: 16 KiB for
the two accumulators of ComplexF64 and 32 KiB for the one of ComplexF32. On a
Xeon W-2145 the peeled loads took 0.62 to 0.82 of the time from 16 KiB for
ComplexF64 and 0.71 to 0.75 from 32 KiB for ComplexF32; at 16 KiB the single
chain of ComplexF32, not its loads, limits the loop in L1, and the head took
1.02 to 1.05 of the time.
"""
const PEEL_DOT_BYTES = 32768

"""
    PEEL_GEMV_VECTORS = 16
    PEEL_GEMV_BYTES = 16384

The rows, in vectors of the kernel, and the size of a matrix from which
`gemv!` with `'T'` or `'C'` and `Fast` adds a head of rows (`Peeled`), for a
matrix whose columns all start at the same offset within a cache line: a
column stride of a multiple of 64 bytes, or one column. The head and the
last vector of each column take two masked steps, which shorter columns and
smaller matrices do not recover: on a Xeon W-2145 they took 1.02 to 1.13 of
the time, and from these sizes 0.44 to 1.0, about half for real types in L1
and L2.
"""
const PEEL_GEMV_VECTORS = 16
const PEEL_GEMV_BYTES = 16384

"""
    peel_count(T, p::Ptr) -> Int

The number of elements of `T` from the address `p` to the next multiple of
64 bytes: 0 for an aligned address, and 0 when the distance is not a
multiple of the element size, where no element starts at such an address.
"""
@inline function peel_count(::Type{T}, p::Ptr) where {T}
    bytes = Int((-UInt(p)) & UInt(63))
    return bytes % sizeof(T) == 0 ? bytes ÷ sizeof(T) : 0
end

"""
    head_lanes(Val(N), h) -> Vec{N,Bool}

The lanes `1:h` of a vector of `N` lanes: the elements of a head.
"""
@inline head_lanes(::Val{N}, h::Int) where {N} = Vec{N,Int}(ntuple(identity, Val(N))) <= h

# ---- asum ------------------------------------------------------------------

@inline function asum_kernel(::Peeled{W,U}, lay::Layout, x::AbstractVector{T},
                             n::Int) where {W,U,T}
    h = lay isa UnitStride && n * sizeof(T) >= PEEL_ASUM_BYTES ?
        GC.@preserve(x, peel_count(T, pointer(x))) : 0
    h == 0 && return asum_kernel(Vectorized{W,U}(), lay, x, n)
    check_vectorized_length(:asum, n)
    return peeled_asum(Val(W), Val(U), x, n, h)
end

# The head of `h` elements, the components of the first vector with the
# others zero, in the first accumulator, then the loops of `vasum` from
# element `h + 1`. Not inlined, so that short calls keep their code.
@noinline function peeled_asum(::Val{W}, ::Val{U}, x::AbstractVector{T}, n::Int,
                               h::Int) where {W,U,T}
    lay = UnitStride()
    V = raw_type(Val(W), T)
    N = length(V)
    v = vifelse(head_lanes(Val(N), (N ÷ W) * h), rget(lay, V, x, 1), zero(V))
    accs = ntuple(u -> u == 1 ? abs(v) : zero(V), Val(U))
    return vasum_from(Val(W), Val(U), lay, T, x, n, accs, h + 1)
end

# ---- complex dot products --------------------------------------------------

@inline function dot_kernel(::Peeled{W,U}, lay::Layout, flag::Union{Trans,ConjTrans},
                            x::AbstractVector{T}, y::AbstractVector, n::Int) where {W,U,T}
    h = T <: Complex && eltype(y) === T ? peel_pair(lay, x, y, n, PEEL_DOT_BYTES ÷ U) : 0
    h == 0 && return dot_kernel(Vectorized{W,U}(), lay, flag, x, y, n)
    check_vectorized_length(:dot, n)
    return peeled_dot(Val(W), Val(U), flag, x, y, n, h)
end

# The head of unit-stride complex operands of `bytes` and more at the same
# offset within a cache line, and 0 for other operands.
@inline function peel_pair(lay::Layout, x::AbstractVector{T}, y::AbstractVector{T},
                           n::Int, bytes::Int) where {T}
    lay isa UnitStride && n * sizeof(T) >= bytes || return 0
    GC.@preserve x y begin
        px, py = pointer(x), pointer(y)
        UInt(px) & UInt(63) == UInt(py) & UInt(63) || return 0
        return peel_count(T, px)
    end
end

# The head of `h` elements, the first vectors of x and y with the other lanes
# zero, in the first accumulator, then the loops of `vdot` from element
# `h + 1`.
@noinline function peeled_dot(::Val{W}, ::Val{U}, flag::Union{Trans,ConjTrans},
                              x::AbstractVector{T}, y::AbstractVector{T}, n::Int,
                              h::Int) where {W,U,T<:Complex}
    lay = UnitStride()
    V = Vec{W,real(T)}
    keep = head_lanes(Val(W), h)
    ar, ai = map(v -> vifelse(keep, v, zero(V)), sget(lay, V, x, 1))
    br, bi = map(v -> vifelse(keep, v, zero(V)), sget(lay, V, y, 1))
    z = ntuple(_ -> zero(V), Val(U))
    re, im = split_fma(Val(flag isa ConjTrans), z[1], z[1], ar, ai, br, bi)
    accs = (Base.setindex(z, re, 1), Base.setindex(z, im, 1))
    return vdot_from(Val(W), Val(U), lay, flag, T, x, y, n, accs, h + 1)
end

# ---- gemv! 'T' and 'C' -----------------------------------------------------

@inline function gemv_kernel!(alg::Peeled{W,U}, lay::Layout, flag::OpFlag, α::Number,
                              A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                              y::AbstractVector, m::Int, n::Int,
                              ws::Union{Workspace,Nothing}=nothing) where {W,U,T}
    h = flag isa NoTrans ? 0 : peel_rows(Val(W), A, n, m, compute_type(A, x, y))
    h == 0 && return gemv_kernel!(Vectorized{W,U}(), lay, flag, α, A, x, β, y, m, n, ws)
    check_vectorized(:gemv!, A, x, y)
    check_vectorized_length(:gemv!, m)
    check_vectorized_length(:gemv!, n)
    peeled_gemv_t!(Val(W), Val(U), lay, flag, α, A, x, β, y, m, n, h)
    return nothing
end

# The head of rows of a unit-stride matrix of `k` rows and `c` columns,
# computed in its own element type, of `PEEL_GEMV_BYTES` and more with
# columns of `PEEL_GEMV_VECTORS` vectors of `W` rows and more, which all
# start at the same offset within a cache line, and 0 otherwise.
@inline function peel_rows(::Val{W}, A::AbstractMatrix{T}, k::Int, c::Int,
                           ::Type{S}) where {W,T,S}
    k >= PEEL_GEMV_VECTORS * W && k * c * sizeof(T) >= PEEL_GEMV_BYTES || return 0
    S === T && layout(A) isa UnitStride || return 0
    c == 1 || (stride(A, 2) * sizeof(T)) % 64 == 0 || return 0
    return GC.@preserve A peel_count(T, pointer(A))
end

# The dot form of `gemv_layout_kernel!` with a head of `h` rows: the stored
# matrix has `n` rows, the length of x, and `m` columns.
@noinline function peeled_gemv_t!(::Val{W}, ::Val{U}, lay::Layout, flag::OpFlag, α::Number,
                                  A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                                  y::AbstractVector, m::Int, n::Int, h::Int) where {W,U,T}
    GC.@preserve A x y begin
        a = GemvMatrix(UnitStride(), matrix_address(UnitStride(), A))
        xa, ya = address(lay, x), address(lay, y)
        gemv_t!(Val(W), Val(U), lay, T, flag, α, a, xa, β, ya, n, m, h)
    end
    return nothing
end
