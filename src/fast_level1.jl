# The Level 1 reductions of `Fast` without serial tails: the elements after
# the last full vector enter as one vector whose other lanes are zero
# (`Masked`), and the complex dot products accumulate the products of the
# interleaved components (`Interleaved`).

"""
    Masked{W,U}()

The loops of `Vectorized{W,U}()` in which the elements after the last full
vector, fewer than `W`, enter as one more vector of the last block, loaded
with the other lanes zero (`rget_partial`), in place of the serial tail: the
real dot products, `asum` and `axpy_dot!` of `Fast` on unit-stride operands
of one BLAS element type below the sizes of `Peeled`, from `W` elements and
for lengths that are not multiples of `W` (`masked_tail`), `axpy_dot!` for
a tail of at least four elements (`masked_update_tail`). For larger unit-stride
inputs, `asum` also uses this loop with four accumulators from
`FAST_ASUM_WIDE_BYTES` up to the peeling threshold, including full vectors. An internal
algorithm; on other operands it runs `Vectorized{W,U}()` with its bits.

Each accumulator takes at most `k = ⌈n/(U W)⌉` vectors, so the depth is that
of the lane accumulations and their reduction tree. The query also covers
the serial tail of the vectorized fallback.
A masked lane of every operand is zero, so no product of an infinite element
with zero enters, and `axpy_dot!` zeroes the masked lanes of the updated `y`
before they enter and stores only the lanes of its elements.
"""
struct Masked{W,U} <: Algorithm
    function Masked{W,U}() where {W,U}
        Vectorized{W,U}()
        return new{W,U}()
    end
end

@inline loop_algorithm(::Masked{W,U}) where {W,U} = Vectorized{W,U}()
# The kernels with a method for `Masked`; another kernel raises the error of
# an unsupported algorithm.
const MASKED_KERNELS = (:dot, :dotu, :dotc, :asum, :axpy_dot!)
function check_algorithm(kernel::Symbol, alg::Masked, arrays::AbstractArray...)
    kernel in MASKED_KERNELS || throw_algorithm(kernel, alg)
    return check_vectorized(kernel, arrays...)
end

"""
    Interleaved{W,U}()

The dot products `dotc`, `dotu` and `dot` of complex vectors on the
interleaved components of `W` elements per vector, `2W` lanes: `U` pairs of
accumulators `a` and `b` take `a += x .* y` and `b += x .* swap(y)`, where
`swap` exchanges the real and imaginary part of each element, so that the
even and odd lanes of `a` hold the products `xr yr` and `xi yi`, and those
of `b` the products `xr yi` and `xi yr`. After the loop the accumulators are
summed by `tree_sum`, their even and odd lanes are added or subtracted, and
`hsum` sums the lanes: `dotc` is `(Σ a_even + Σ a_odd) + i (Σ b_even - Σ b_odd)`
and `dotu` is `(Σ a_even - Σ a_odd) + i (Σ b_even + Σ b_odd)`, the lanes
added first. The elements after the last full vector enter as one more
vector with the other lanes zero, and operands of `INTERLEAVED_PEEL_BYTES`
and more at the same offset within a cache line take the elements before
their first at a multiple of 64 bytes as a first vector with the other lanes
zero, as `Peeled` does. An internal algorithm of `Fast` for unit-stride
operands of one complex BLAS type; on other operands it runs the default.

Each product enters one lane, rounded by at most `k = ⌈(n + h)/(U W)⌉` fused
multiply-adds for a head of `h` elements, then by `⌈log₂ U⌉` additions of
the accumulator tree, one of the lanes and `log₂ W` of `hsum`:
`D = k + ⌈log₂ U⌉ + log₂ W + 1`, at most that of the default, whose
products take two fused multiply-adds each. The four products of every
complex product enter, as in the split form. The split form takes one
shuffle per vector of each operand and its accumulators chain two fused
multiply-adds per product; this form takes one shuffle per vector of `y`.
"""
struct Interleaved{W,U} <: Algorithm
    function Interleaved{W,U}() where {W,U}
        Vectorized{W,U}()
        return new{W,U}()
    end
end

function check_algorithm(kernel::Symbol, alg::Interleaved, arrays::AbstractArray...)
    kernel in (:dot, :dotu, :dotc) || throw_algorithm(kernel, alg)
    return check_vectorized(kernel, arrays...)
end

# ---- dot products ----------------------------------------------------------

@inline function dot_kernel(::Masked{W,U}, lay::Layout, flag::Union{Trans,ConjTrans},
                            x::AbstractVector{T}, y::AbstractVector,
                            n::Int) where {W,U,T}
    lay isa UnitStride && eltype(y) === T && T <: Real ||
        return dot_kernel(Vectorized{W,U}(), lay, flag, x, y, n)
    check_vectorized_length(:dot, n)
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    i = 1
    @inbounds while i + U * W - 1 <= n
        accs = dot_block(accs, lay, x, y, i, typemax(Int))
        i += U * W
    end
    return hsum(tree_sum(masked_dot_block(accs, x, y, i, n)))
end

# The block after the main loop: accumulator u takes the vector at
# i + (u - 1) W. The accumulators and the index are arguments, so that the
# closure does not capture variables that the loop reassigns.
@inline masked_dot_block(accs::Tuple{V,Vararg{V}}, x, y, i::Int, n::Int) where {W,V<:Vec{W}} =
    ntuple(@inline(u -> masked_dot_step(accs[u], x, y, i + (u - 1) * W, n)), Val(length(accs)))

# The vector at j of a block after the main loop: a full vector, the masked
# vector of the last elements, or none.
@inline function masked_dot_step(acc::V, x, y, j::Int, n::Int) where {W,V<:Vec{W}}
    lay = UnitStride()
    j + W - 1 <= n && return fma(vget(lay, V, x, j), vget(lay, V, y, j), acc)
    j <= n || return acc
    return fma(rget_partial(lay, V, x, j, n - j + 1), rget_partial(lay, V, y, j, n - j + 1),
               acc)
end

"""
    INTERLEAVED_PEEL_BYTES = 16384

The size of each operand from which the complex dot products of `Fast`
(`Interleaved`) take a head of the elements before the first at a multiple
of 64 bytes, for operands at the same offset within a cache line: the size
of `PEEL_DOT_BYTES ÷ 2` of the split form with two accumulators.
"""
const INTERLEAVED_PEEL_BYTES = 16384

@inline function dot_kernel(::Interleaved{W,U}, lay::Layout, flag::Union{Trans,ConjTrans},
                            x::AbstractVector{T}, y::AbstractVector,
                            n::Int) where {W,U,T}
    lay isa UnitStride && eltype(y) === T && T <: Complex ||
        return dot_kernel(default_dot(T), lay, flag, x, y, n)
    check_vectorized_length(:dot, n)
    h = peel_pair(lay, x, y, n, INTERLEAVED_PEEL_BYTES)
    peel_head(Val(W), h) || (h = 0)
    return interleaved_dot(Val(W), Val(U), Val(flag isa ConjTrans), x, y, n, h)
end

# The default of the dot products for the element type `T` of `x`.
default_dot(::Type{T}) where {T} =
    is_blas_type(T) ? Vectorized{default_width(T),T === ComplexF64 ? 2 : T <: Complex ? 1 : 4}() :
    Reference()

@inline function interleaved_dot(::Val{W}, ::Val{U}, conj_x::Val{C}, x::AbstractVector{T},
                                 y::AbstractVector{T}, n::Int, h::Int) where {W,U,C,T}
    lay = UnitStride()
    V = raw_type(Val(W), T)
    z = ntuple(_ -> zero(V), Val(U))
    a, b = z, z
    i = 1
    if h > 0
        keep = head_lanes(Val(2W), 2h)
        xv = vifelse(keep, rget(lay, V, x, 1), zero(V))
        yv = vifelse(keep, rget(lay, V, y, 1), zero(V))
        a = tuple_replace(a, fma(xv, yv, a[1]), 1)
        b = tuple_replace(b, fma(xv, swap_components(yv), b[1]), 1)
        i = h + 1
    end
    @inbounds while i + U * W - 1 <= n
        a, b = interleaved_block(a, b, x, y, i, typemax(Int))
        i += U * W
    end
    a, b = interleaved_block(a, b, x, y, i, n)
    ae, ao = deinterleave(tree_sum(a))
    be, bo = deinterleave(tree_sum(b))
    re, im = C ? hsums((ae + ao, be - bo)) : hsums((ae - ao, be + bo))
    return complex(re, im)
end

# Accumulator pair u takes the vector at i + (u - 1) W, each only if it lies
# within 1:n; the main loop passes n = typemax(Int).
@inline function interleaved_block(a::Tuple{V,Vararg{V}}, b::Tuple{V,Vararg{V}}, x, y, i::Int,
                                   n::Int) where {V<:Vec}
    W = length(V) ÷ 2
    pairs = ntuple(@inline(u -> interleaved_step(a[u], b[u], x, y, i + (u - 1) * W, n)),
                   Val(length(a)))
    return (map(first, pairs), map(last, pairs))
end

# The vector of the elements at j: whole, masked at the last elements, or
# none after n.
@inline function interleaved_step(a::V, b::V, x, y, j::Int, n::Int) where {V<:Vec}
    lay = UnitStride()
    W = length(V) ÷ 2
    if j + W - 1 <= n
        xv = rget(lay, V, x, j)
        yv = rget(lay, V, y, j)
    elseif j <= n
        xv = rget_partial(lay, V, x, j, n - j + 1)
        yv = rget_partial(lay, V, y, j, n - j + 1)
    else
        return (a, b)
    end
    return (fma(xv, yv, a), fma(xv, swap_components(yv), b))
end

function rounding_depth(::DotKernel, ::Interleaved{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    # A head of fewer than W elements adds at most one vector.
    k = cld(Int(n), U * W) + 1
    return k + (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(W) + 1
end
function rounding_depth(f::DotKernel, ::Masked{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    k = cld(Int(n), U * W)
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(W) + 1
    return max(T <: Complex ? 2k + trees : k + trees, rounding_depth(f, Vectorized{W,U}(), T, n))
end
underflow_weight(f::DotKernel, ::Union{Masked,Interleaved}, ::Type{T},
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, n)

# ---- asum ------------------------------------------------------------------

@inline function asum_kernel(::Masked{W,U}, lay::Layout, x::AbstractVector{T},
                             n::Int) where {W,U,T}
    lay isa UnitStride || return asum_kernel(Vectorized{W,U}(), lay, x, n)
    check_vectorized_length(:asum, n)
    V = raw_type(Val(W), T)
    accs = ntuple(_ -> zero(V), Val(U))
    i = 1
    @inbounds while i + U * W - 1 <= n
        accs = asum_block(Val(W), accs, lay, x, i, typemax(Int))
        i += U * W
    end
    return hsum(tree_sum(masked_asum_block(Val(W), accs, x, i, n)))
end
@inline masked_asum_block(::Val{W}, accs::Tuple{V,Vararg{V}}, x, i::Int, n::Int) where {W,V<:Vec} =
    ntuple(@inline(u -> masked_asum_step(accs[u], x, i + (u - 1) * W, n)), Val(length(accs)))
@inline function masked_asum_step(acc::V, x::AbstractVector{T}, j::Int,
                                  n::Int) where {V<:Vec,T}
    lay = UnitStride()
    W = length(V) ÷ raw_components(T)
    j + W - 1 <= n && return acc + abs(rget(lay, V, x, j))
    j <= n || return acc
    return acc + abs(rget_partial(lay, V, x, j, n - j + 1))
end

function rounding_depth(f::typeof(asum), ::Masked{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    k = cld(Int(n), U * W)
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(W) + 1
    return max(T <: Complex ? k + trees + 1 : k + trees, rounding_depth(f, Vectorized{W,U}(), T, n))
end
underflow_weight(f::typeof(asum), ::Masked, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)

# ---- axpy_dot! -------------------------------------------------------------

@inline function axpy_dot_kernel!(::Masked{W,U}, lay::Layout, same::Val,
                                  flag::Union{Trans,ConjTrans}, α::Number,
                                  x::AbstractVector{T}, y::AbstractVector, z::AbstractVector,
                                  n::Int) where {W,U,T}
    lay isa UnitStride && eltype(y) === T && eltype(z) === T ||
        return axpy_dot_kernel!(Vectorized{W,U}(), lay, same, flag, α, x, y, z, n)
    check_vectorized_length(:axpy_dot!, n)
    GC.@preserve x y z begin
        return masked_axpy_dot!(Val(W), Val(U), same, flag, α, Contiguous(x), Contiguous(y),
                                Contiguous(z), n)
    end
end

@inline function masked_axpy_dot!(::Val{W}, ::Val{U}, same::Val, flag, α::Real,
                                  x::Contiguous{T}, y::Contiguous{T}, z::Contiguous{T},
                                  n::Int) where {W,U,T<:Real}
    lay = UnitStride()
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    a = V(α)
    i = 1
    @inbounds while i + U * W - 1 <= n
        accs = axpy_dot_block(accs, lay, same, a, x, y, z, i, typemax(Int))
        i += U * W
    end
    return hsum(tree_sum(masked_axpy_dot_block(accs, same, a, x, y, z, i, n)))
end
@inline masked_axpy_dot_block(accs::Tuple{V,Vararg{V}}, same::Val, a::V, x, y, z, i::Int,
                              n::Int) where {W,V<:Vec{W}} =
    ntuple(@inline(u -> masked_axpy_dot_step(accs[u], same, a, x, y, z, i + (u - 1) * W, n)),
           Val(length(accs)))
@inline function masked_axpy_dot_step(acc::V, same::Val, a::V, x, y, z, j::Int,
                                      n::Int) where {W,V<:Vec{W}}
    lay = UnitStride()
    j + W - 1 <= n && return axpy_dot_step(acc, lay, same, a, x, y, z, j, typemax(Int))
    j <= n || return acc
    m = n - j + 1
    keep = head_lanes(Val(W), m)
    yv = fma(a, rget_partial(lay, V, x, j, m), rget_partial(lay, V, y, j, m))
    vstore(yv, pointer(y, j), keep)
    # A nonfinite α makes the masked lanes NaN: they enter as zeros.
    yv = vifelse(keep, yv, zero(V))
    zv = same isa Val{true} ? yv : rget_partial(lay, V, z, j, m)
    return fma(zv, yv, acc)
end

@inline function masked_axpy_dot!(::Val{W}, ::Val{U}, same::Val, flag, α::Number,
                                  x::Contiguous{T}, y::Contiguous{T}, z::Contiguous{T},
                                  n::Int) where {W,U,T<:Complex}
    lay = UnitStride()
    V = Vec{W,real(T)}
    conj_z = Val(flag isa ConjTrans)
    res = ntuple(_ -> zero(V), Val(U))
    ims = ntuple(_ -> zero(V), Val(U))
    a = axpy_dot_scalars(V, α)
    i = 1
    @inbounds while i + U * W - 1 <= n
        res, ims = axpy_dot_block(conj_z, res, ims, lay, same, a, x, y, z, i, typemax(Int))
        i += U * W
    end
    res, ims = masked_axpy_dot_block(conj_z, res, ims, same, a, x, y, z, i, n)
    return complex(hsum(tree_sum(res)), hsum(tree_sum(ims)))
end
@inline function masked_axpy_dot_block(conj_z::Val, res::Tuple{V,Vararg{V}},
                                       ims::Tuple{V,Vararg{V}}, same::Val, a, x, y, z, i::Int,
                                       n::Int) where {W,V<:Vec{W}}
    pairs = ntuple(@inline(u -> masked_axpy_dot_step(conj_z, res[u], ims[u], same, a, x, y, z,
                                                     i + (u - 1) * W, n)), Val(length(res)))
    return (map(first, pairs), map(last, pairs))
end
@inline function masked_axpy_dot_step(conj_z::Val, re::V, im::V, same::Val, a, x, y, z,
                                      j::Int, n::Int) where {W,V<:Vec{W}}
    lay = UnitStride()
    j + W - 1 <= n &&
        return axpy_dot_step(conj_z, re, im, lay, same, a, x, y, z, j, typemax(Int))
    j <= n || return (re, im)
    m = n - j + 1
    keep = head_lanes(Val(W), m)
    xr, xi = deinterleave(rget_partial(lay, Val(W), x, j, m))
    yr, yi = deinterleave(rget_partial(lay, Val(W), y, j, m))
    yr, yi = split_axpy(a, xr, xi, yr, yi)
    R = eltype(V)
    vstore(interleave(yr, yi), Ptr{R}(pointer(y, j)), head_lanes(Val(2W), 2m))
    # A nonfinite α makes the masked lanes NaN: they enter as zeros.
    yr = vifelse(keep, yr, zero(V))
    yi = vifelse(keep, yi, zero(V))
    zr, zi = same isa Val{true} ? (yr, yi) : deinterleave(rget_partial(lay, Val(W), z, j, m))
    return split_fma(conj_z, re, im, zr, zi, yr, yi)
end

# ---- the selections of Fast ------------------------------------------------

@inline masked(::Vectorized{W,U}) where {W,U} = Masked{W,U}()

# Whether a unit-stride `x` has a tail after its last full vector of the
# default `Vectorized{W}`: from `W` elements, not a multiple of `W`. Below
# `W` elements the serial loop of the default is faster, and without a tail
# `Masked` has nothing to mask.
@inline function masked_tail(::Vectorized{W}, x::AbstractVector) where {W}
    n = unit_length(x)
    return n >= W && n % W != 0
end

# `axpy_dot!` takes `Masked` for a tail of at least four elements: its masked
# step loads and stores `y`, which costs more than up to three serial
# elements, and a masked load that overlaps a store of the same call waits
# for it.
@inline function masked_update_tail(::Vectorized{W}, x::AbstractVector) where {W}
    n = unit_length(x)
    return n >= W && n % W >= 4
end

"""
    FAST_INTERLEAVED_MIN = 7

Minimum length for the interleaved complex dot-product route under `Fast`.
Shorter unit-stride vectors use the default algorithm.
"""
const FAST_INTERLEAVED_MIN = 7
@inline fast_interleaves(x::AbstractVector) = unit_length(x) >= FAST_INTERLEAVED_MIN

"""
    FAST_INTERLEAVED_U = 2

Number of accumulator pairs in Fast interleaved complex dot products.
A 64-byte vector holds eight ComplexF32 or four ComplexF64 elements. Two
accumulator pairs plus the two operands occupy the nominal 384-byte budget.
"""
const FAST_INTERLEAVED_U = 2
fast_interleaved(::Type{T}) where {T<:Complex} =
    Interleaved{DEFAULT_VECTOR_BYTES ÷ sizeof(T),FAST_INTERLEAVED_U}()

"""
    FAST_ASUM_WIDE_BYTES = 4096
    FAST_ASUM_WIDE_U = 4

Operand size and accumulator count for the wider Fast absolute-sum loop.
From `FAST_ASUM_WIDE_BYTES` on, unit-stride inputs use four accumulators:
through `Masked` below `PEEL_ASUM_BYTES`, and through `Peeled` from there,
which runs the loops of `Vectorized` with four accumulators on an aligned
input. Four accumulators hide the latency of the additions while the input
is in L1: on the Xeon they gain 8 to 18 percent over the default three at
33 KiB, aligned or not, and are within noise from 40 KiB. Each choice has
an explicit reduction order.
"""
const FAST_ASUM_WIDE_BYTES = 4096
const FAST_ASUM_WIDE_U = 4
@inline fast_asum_wide(x::AbstractVector) =
    unit_length(x) * sizeof(eltype(x)) >= FAST_ASUM_WIDE_BYTES
@inline wide_asum(::Vectorized{W}) where {W} = Masked{W,FAST_ASUM_WIDE_U}()
@inline wide_peeled_asum(::Vectorized{W}) where {W} = Peeled{W,FAST_ASUM_WIDE_U}()
