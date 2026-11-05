# Alignment peeling under `Fast`: reductions whose operands start inside a
# cache line add a head of elements first, so that the vector loads after it
# start at multiples of 64 bytes and no load spans two cache lines.

"""
    Peeled{W,U}()

The loops of `Vectorized{W,U}()` with a head of the elements of a unit-stride
operand before its first element at a multiple of 64 bytes, for the
reductions of `Fast` (`asum`, `nrm2` and `sumsq`, the dot products,
`axpy_dot!`, and the `'T'` and `'C'` forms of `gemv!` and `trmv!`). An
internal algorithm: `Fast` selects it for the BLAS types from the sizes of
`PEEL_ASUM_BYTES`, `PEEL_NRM2_BYTES`, `PEEL_DOT_BYTES`,
`PEEL_AXPY_DOT_VECTORS`, `PEEL_GEMV_VECTORS` and `PEEL_GEMV_BYTES` up
(`peel_size`), and for `gemv!` also from the rows after the last vector of
`GEMV_HEAD_ROWS` up, and the default below them; on other operands it runs
`Vectorized{W,U}()` with its bits.

The head of `0 < h < W` elements is the first vector of the operand, loaded
unaligned, with the lanes after `h` set to zero (`head_lanes`), added to the
first accumulator; the vectors then start at element `h + 1`. `nrm2` adds
the head as its last partial vector and moves the lanes as after a block,
`axpy_dot!` first updates the head elements one at a time, and `trmv!` gives
the part of each column of at least W rows the head of its own address,
except that the parts of a lower triangular `op(A)`, which all start at row
1, share one head in the groups of columns whose parts all have W rows. The
tail after the last full vector is that of `Vectorized`, except for
`gemv!`: the last vector of the column with the rows before the tail zero,
so that a column of few vectors adds no rows serially. `gemv!` without a head
of the address takes the `r = k mod W` rows after the last vector of a
column of k rows as its head, for `r >= GEMV_HEAD_ROWS`, so that the rows
after its last vector are none, or for `k < W` its rows as one masked
vector. Which elements share
a lane therefore depends on the address of the operand, so the bits do too:
the same array gives the same bits on every call, and a copy at another
offset within a cache line can give others. Each element still enters once,
a masked lane of both operands is zero, so no product of an infinite element
with zero enters, and the rounding depth exceeds that of `Vectorized` by at
most two, within the bounds that the queries of `Fast` give.

On a Xeon W-2145 with AVX-512 code, unaligned loads of operands in L1 and L2
took up to twice the time of aligned ones (`bench/alignment_peeling.jl`,
`bench/results/2026-11-01_xeon_alignment_peeling.md`). Calibrated Float32
Level 1 measurements on an Apple M1 found small costs for individual cases
and gains for fused AXPY_DOT; other types still need stable measurements
(`bench/results/2026-11-03_m1_level1.md`).
"""
struct Peeled{W,U} <: Algorithm end

@inline loop_algorithm(::Peeled{W,U}) where {W,U} = Vectorized{W,U}()
check_algorithm(kernel::Symbol, ::Peeled, arrays::AbstractArray...) =
    check_vectorized(kernel, arrays...)

# The algorithm of `Fast` for a kernel with peeling: `Peeled` in place of the
# default `Vectorized` for the operands of `large` sizes, the default
# otherwise, so that shorter calls run the default kernel itself. The two
# algorithms are singletons, and the call that takes the result splits on
# them without dynamic dispatch.
fast_peeled(alg::Vectorized{W,U}, large::Bool) where {W,U} = large ? Peeled{W,U}() : alg
fast_peeled(alg::Algorithm, ::Bool) = alg

# Whether the operands reach the sizes of the head (the kernels also test
# the layout and the addresses).
peel_size(f::Union{typeof(asum),typeof(nrm2),typeof(sumsq)}, x::AbstractVector) =
    unit_length(x) * sizeof(eltype(x)) >= (f === asum ? PEEL_ASUM_BYTES : PEEL_NRM2_BYTES)
peel_size(::DotKernel, ::Vectorized{W,U}, x::AbstractVector) where {W,U} =
    unit_length(x) * sizeof(eltype(x)) >= PEEL_DOT_BYTES ÷ U
peel_size(::typeof(axpy_dot!), ::Vectorized{W}, x::AbstractVector) where {W} =
    unit_length(x) >= PEEL_AXPY_DOT_VECTORS * W
peel_size(::typeof(gemv!), ::Vectorized{W}, flag::OpFlag, A::AbstractMatrix) where {W} =
    !(flag isa NoTrans) && (size(A, 1) >= PEEL_GEMV_VECTORS * W &&
                            length(A) * sizeof(eltype(A)) >= PEEL_GEMV_BYTES ||
                            head_rows(Val(W), size(A, 1)) > 0)
peel_size(::typeof(trmv!), ::Vectorized{W}, flag::OpFlag, A::AbstractMatrix) where {W} =
    !(flag isa NoTrans) && size(A, 1) >= PEEL_GEMV_VECTORS * W
peel_size(f, ::Algorithm, args...) = false

# The length of a vector operand for the size rules of `Fast` that apply to
# unit stride, and 0 for a strided operand of another stride, so that its
# length, a division for a view with a step range, is not computed again
# before the kernel.
@inline unit_length(x::StridedVector) = stride(x, 1) == 1 ? vector_length(x) : 0
@inline unit_length(x::AbstractVector) = vector_length(x)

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

The size of each misaligned operand, divided by the number `U` of
accumulators, from which `dotc`, `dotu` and `dot` with `Fast` add a head
(`Peeled`), for operands at the same offset within a cache line: 8 KiB for
the four accumulators of a real type and 16 KiB for the two of the complex
types (the complex dot products of `Fast` take `Interleaved`, with its head
from `INTERLEAVED_PEEL_BYTES`). With fewer
accumulators the chains, not the loads, limit the loop of a smaller operand
in L1. On a Xeon W-2145 the peeled loads took 0.62 to 0.82 of the time from
16 KiB for ComplexF64, and for ComplexF32 with two accumulators 0.83 to 0.88
at 16 KiB and 0.62 to 0.73 from 24 KiB, and 0.99 to 1.03 below 16 KiB; with
one accumulator ComplexF32 took 1.02 to 1.05 of the time with a head at 16
KiB.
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
    GEMV_HEAD_ROWS = 4

The rows after the last vector of a column from which `gemv!` with `'T'` or
`'C'` and `Fast` takes them as a masked head when the alignment adds no head
(`Peeled`): for columns of `k` rows and `r = k mod W >= GEMV_HEAD_ROWS`, the
rows 1 to r enter as the first vector with the other lanes zero, and the
vectors start at row `r + 1`, so that no row is added serially; columns of
`k < W` rows are then one masked vector, for vectors of 16 lanes only. A
unit-stride matrix of the element type of the call only. On a Xeon W-2145
with AVX-512 code, 32 columns took 0.41 to 0.91 of the time of the default
from r = 4, and 0.92 to 1.25 for r = 1 and 2; columns shorter than 8 lanes
took up to 2.4 times as long, and for 16 lanes 0.34 to 0.85 from 4 rows.
"""
const GEMV_HEAD_ROWS = 4

# The head of rows of `GEMV_HEAD_ROWS` for columns of `k` rows, or 0.
@inline function head_rows(::Val{W}, k::Int) where {W}
    r = k % W
    return r >= GEMV_HEAD_ROWS && (k > W || W >= 16) ? r : 0
end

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

# ---- dot products ----------------------------------------------------------

@inline function dot_kernel(::Peeled{W,U}, lay::Layout, flag::Union{Trans,ConjTrans},
                            x::AbstractVector{T}, y::AbstractVector, n::Int) where {W,U,T}
    h = eltype(y) === T ? peel_pair(lay, x, y, n, PEEL_DOT_BYTES ÷ U) : 0
    h == 0 && return dot_kernel(Vectorized{W,U}(), lay, flag, x, y, n)
    check_vectorized_length(:dot, n)
    return peeled_dot(Val(W), Val(U), flag, x, y, n, h)
end

# The head of unit-stride operands of `bytes` and more at the same offset
# within a cache line, and 0 for other operands.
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
# `h + 1`. A real operand of the default takes these loads in place of the
# realigned ones (`Realigned`), which cost a shuffle per vector.
@noinline function peeled_dot(::Val{W}, ::Val{U}, flag::Union{Trans,ConjTrans},
                              x::AbstractVector{T}, y::AbstractVector{T}, n::Int,
                              h::Int) where {W,U,T<:Real}
    lay = UnitStride()
    V = Vec{W,T}
    keep = head_lanes(Val(W), h)
    a = vifelse(keep, vget(lay, V, x, 1), zero(V))
    b = vifelse(keep, vget(lay, V, y, 1), zero(V))
    z = ntuple(_ -> zero(V), Val(U))
    accs = Base.setindex(z, fma(a, b, z[1]), 1)
    return vdot_from(Val(W), Val(U), lay, flag, T, x, y, n, accs, h + 1)
end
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

# ---- nrm2 and sumsq ---------------------------------------------------------

"""
    PEEL_NRM2_BYTES = 32768

The size of a misaligned operand from which `nrm2` and `sumsq` with `Fast`
add a head (`Peeled`). On a Xeon W-2145 aligned operands took 0.74 to 0.87 of
the time from 32 KiB and 0.91 to 0.98 below, where the classification of the
components, not the loads, limits the loop.
"""
const PEEL_NRM2_BYTES = 32768

@inline function nrm2_kernel(::Peeled{W,U}, lay::Layout, x::AbstractVector{T}, n::Int,
                             out::Union{NormResult,NormSums}) where {W,U,T}
    h = lay isa UnitStride && n * sizeof(T) >= PEEL_NRM2_BYTES ?
        GC.@preserve(x, peel_count(T, pointer(x))) : 0
    h == 0 && return nrm2_kernel(Vectorized{W,U}(), lay, x, n, out)
    check_vectorized_length(:nrm2, n)
    return peeled_nrm2(Val(W), Val(U), x, n, out, h)
end
@noinline peeled_nrm2(::Val{W}, ::Val{U}, x::AbstractVector{T}, n::Int, out,
                      h::Int) where {W,U,T} =
    vnrm2(Val(W), Val(U), UnitStride(), T, x, n, Val(false), out, h)

# ---- axpy_dot! -------------------------------------------------------------

"""
    PEEL_AXPY_DOT_VECTORS = 128

The vectors of the kernel in each misaligned operand from which `axpy_dot!`
with `Fast` adds a head (`Peeled`), for `x`, `y` and `z` at the same offset
within a cache line: 8 KiB for a real type and 16 KiB for a complex one,
whose vectors hold `W` elements of two components. On a Xeon W-2145 the
peeled calls took 0.56 to 0.72 of the time from 8 KiB for real types and
0.69 to 0.87 from 16 KiB for complex types, where at 8 KiB they took the same
time as the default.
"""
const PEEL_AXPY_DOT_VECTORS = 128

@inline function axpy_dot_kernel!(::Peeled{W,U}, lay::Layout, same::Val,
                                  flag::Union{Trans,ConjTrans}, α::Number,
                                  x::AbstractVector{T}, y::AbstractVector, z::AbstractVector,
                                  n::Int) where {W,U,T}
    h = eltype(y) === T && eltype(z) === T && n >= PEEL_AXPY_DOT_VECTORS * W ?
        peel_pair(lay, x, y, n, 0) : 0
    h > 0 && GC.@preserve(x, z, UInt(pointer(x)) & UInt(63) == UInt(pointer(z)) & UInt(63)) ||
        return axpy_dot_kernel!(Vectorized{W,U}(), lay, same, flag, α, x, y, z, n)
    check_vectorized_length(:axpy_dot!, n)
    return peeled_axpy_dot!(Val(W), Val(U), same, flag, α, x, y, z, n, h)
end

# The loops of `axpy_dot!` with a head of `h` elements. Not inlined, so that
# short calls keep their code.
@noinline function peeled_axpy_dot!(::Val{W}, ::Val{U}, same::Val, flag, α::Number,
                                    x::AbstractVector, y::AbstractVector, z::AbstractVector,
                                    n::Int, h::Int) where {W,U}
    lay = UnitStride()
    GC.@preserve x y z begin
        return axpy_dot_loop!(Val(W), Val(U), lay, same, flag, α, address(lay, x),
                              address(lay, y), address(lay, z), n, h)
    end
end

# ---- trmv! 'T' and 'C' -----------------------------------------------------

# The inner products of `trmv!` with `op(A)` transposed, for a matrix of
# order `PEEL_GEMV_VECTORS` vectors and more whose columns all start at one
# offset within a cache line: each part of a column of at least W rows
# takes the head of the rows before its first row at a multiple of 64 bytes
# (`trmv_dot_heads`). The parts of the columns of a lower triangular `op(A)`
# start at row 1 and share one head, computed once per group, so that the
# loops of an aligned matrix are those of the default; those of an upper
# one start below the diagonal, each at its own offset.
@inline function trmv_kernel!(alg::Peeled{W,U}, lay::Layout, lower::Bool, unit::Bool,
                              fa::OpFlag, A::AbstractMatrix{T}, x::AbstractVector,
                              n::Int) where {W,U,T}
    peels = !(fa isa NoTrans) && n >= PEEL_GEMV_VECTORS * W && compute_type(A, x) === T &&
            strided_vector_of(lay, A, x) && (n == 1 || (stride(A, 2) * sizeof(T)) % 64 == 0)
    peels || return trmv_kernel!(Vectorized{W,U}(), lay, lower, unit, fa, A, x, n)
    check_vectorized(:trmv!, A, x)
    check_vectorized_length(:trmv!, n)
    peeled_trmv!(Val(W), Val(U), lay, lower, unit, fa, A, x, n)
    return nothing
end
@noinline function peeled_trmv!(::Val{W}, ::Val{U}, lay::Layout, lower::Bool, unit::Bool,
                                fa::OpFlag, A::AbstractMatrix{T}, x::AbstractVector,
                                n::Int) where {W,U,T}
    GC.@preserve A x trmv_dots!(Val(W), Val(U), UnitStride(), T, lower, unit, fa,
                                ColumnAddress(A), vector_address(lay, x), n, Val(true))
    return nothing
end

# ---- gemv! 'T' and 'C' -----------------------------------------------------

@inline function gemv_kernel!(alg::Peeled{W,U}, lay::Layout, flag::OpFlag, α::Number,
                              A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                              y::AbstractVector, m::Int, n::Int,
                              ws::Union{Workspace,Nothing}=nothing) where {W,U,T}
    S = compute_type(A, x, y)
    h = flag isa NoTrans ? 0 : peel_rows(Val(W), A, n, m, S)
    if h == 0 && !(flag isa NoTrans) && S === T && layout(A) isa UnitStride
        h = head_rows(Val(W), n)
    end
    h == 0 && return gemv_kernel!(Vectorized{W,U}(), lay, flag, α, A, x, β, y, m, n, ws)
    check_vectorized(:gemv!, A, x, y)
    check_vectorized_length(:gemv!, m)
    check_vectorized_length(:gemv!, n)
    peeled_gemv_t!(Val(W), Val(U), layout(x), lay, flag, α, A, x, β, y, m, n, h)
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
# matrix has `n` rows, the length of x, and `m` columns. `x` is loaded by its
# own layout `xlay`, `y` by the common layout `lay`.
@noinline function peeled_gemv_t!(::Val{W}, ::Val{U}, xlay::Layout, lay::Layout,
                                  flag::OpFlag, α::Number, A::AbstractMatrix{T},
                                  x::AbstractVector, β::Number, y::AbstractVector, m::Int,
                                  n::Int, h::Int) where {W,U,T}
    GC.@preserve A x y begin
        a = GemvMatrix(UnitStride(), matrix_address(UnitStride(), A))
        xa, ya = address(xlay, x), address(lay, y)
        gemv_t!(Val(W), Val(U), xlay, T, flag, α, a, xa, β, ya, n, m, h)
    end
    return nothing
end

# ---- the reflector products of geqrf! -------------------------------------

reflect_product(alg::Peeled) = alg

# The products of the rows below j of the columns c, ... with the reflector,
# with the head of rows of `gemv!` with 'C' (`gemv_t_sums`): for a
# unit-stride matrix whose columns all start at one offset within a cache
# line and parts of `PEEL_GEMV_VECTORS` vectors and more, the rows before the
# first at a multiple of 64 bytes, which the reflector, in the same rows of
# column j, shares. Below that size, the products of `Vectorized`.
@inline function reflector_products(::Peeled{W}, ::Val{G}, lay::Layout, A::AbstractMatrix{T},
                                    a, x, j::Int, rows::Int, c::Int) where {W,G,T}
    rows > 0 || return ntuple(_ -> zero(T), Val(G))
    h = lay isa UnitStride && rows >= PEEL_GEMV_VECTORS * W &&
        (stride(A, 2) * sizeof(T)) % 64 == 0 ? peel_count(T, pointer(ColumnAddress(A), j + 1, c)) : 0
    return gemv_t_sums(Val(W), Val(G), lay, T, adjoint_flag(T), a, x, rows, c, h)
end
