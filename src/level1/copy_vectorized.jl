# The Vectorized kernels of `copy!`, `swap!`, `fill!` and `scal!`, and the
# scaled copy `y = α x` that `scal!` and `axpby!` share.
#
# Evaluation: the loop of `foreach_vector`, `U` vectors of `W` elements per
# main-loop iteration, then single vectors, then the tail in vector steps of
# halving width and at most one scalar step. A step moves the real components
# of its elements as one vector (`rget`, `rput!`), so complex data needs no
# separation into real and imaginary parts, except for `scal!` with a complex
# `α`, which uses the reference kernel's operations lane by lane on the
# separated parts. No element depends on another, so the results are the same,
# bit for bit, as the reference kernels' for every `W`, `U` and layout, except
# for the sign and payload of NaN results of `scal!` (`Vectorized`), and the
# depth and underflow weight of `scal!` are those of its reference kernel.
#
# The defaults: two vectors of 64 bytes per iteration, as for `axpy!`. The
# kernels are limited by loads and stores, so a longer unroll only lengthens
# the tail. `copy!` and `fill!`, which write their output without reading it,
# default to `Streaming` with the same loop, and use non-temporal stores when
# their arrays hold at least `DEFAULT_STREAMING_BYTES` together; the stores
# change no result.

default_algorithm(::typeof(copy!), y::AbstractVector{T},
                  x::AbstractVector{T}) where {T<:BlasFloat} =
    Streaming{default_width(T),2}(DEFAULT_STREAMING_BYTES)
default_algorithm(::typeof(swap!), x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()
default_algorithm(::typeof(fill!), x::AbstractVector{T}) where {T<:BlasFloat} =
    Streaming{default_width(T),2}(DEFAULT_STREAMING_BYTES)
default_algorithm(::typeof(scal!), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()

# Each kernel passes the addresses of strided arrays (`address`) to its
# inlined loop, so that they stay in registers across the stores, and takes
# the loop shape of its layout (`element_loop`).

function copy_kernel!(alg::Vectorized, lay::Layout, y::AbstractVector, x::AbstractVector,
                      n::Int)
    check_vectorized(:copy!, y, x)
    check_vectorized_length(:copy!, n)
    shape = element_loop(lay, alg)
    GC.@preserve y x copy_loop!(shape, lay, address(lay, y), address(lay, x), n)
    return y
end

@inline function copy_loop!(alg::Vectorized, lay::Layout, y, x, n::Int)
    foreach_vector(@inline((v, i) -> copy_step!(lay, v, y, x, i)), alg, n)
    return nothing
end

@inline function copy_step!(lay::Layout, ::Val{w}, y, x, i::Int) where {w}
    if w == 1
        @inbounds y[i] = x[i]
    else
        rput!(lay, y, i, rget(lay, Val(w), x, i))
    end
    return nothing
end

# Streaming: the loop of `Vectorized` for other layouts and for outputs that
# are too short or cannot be aligned (`stream_head`).
copy_kernel!(alg::Streaming, lay::Layout, y::AbstractVector, x::AbstractVector, n::Int) =
    copy_kernel!(loop_algorithm(alg), lay, y, x, n)

function copy_kernel!(alg::Streaming, lay::UnitStride, y::AbstractVector,
                      x::AbstractVector, n::Int)
    h = stream_head(alg, y, n, 2)
    h < n || return copy_kernel!(loop_algorithm(alg), lay, y, x, n)
    check_vectorized(:copy!, y, x)
    check_vectorized_length(:copy!, n)
    GC.@preserve y x copy_streamed!(loop_algorithm(alg), lay, address(lay, y),
                                    address(lay, x), h, n)
    return y
end

@inline function copy_streamed!(alg::Vectorized{W}, lay::UnitStride, y, x, h::Int,
                                n::Int) where {W}
    foreach_streamed(@inline((v, i) -> copy_step!(lay, v, y, x, i)),
                     @inline(i -> rput_streamed!(y, i, rget(lay, Val(W), x, i))), alg, h,
                     n)
    return nothing
end

function swap_kernel!(alg::Vectorized, lay::Layout, x::AbstractVector, y::AbstractVector,
                      n::Int)
    check_vectorized(:swap!, x, y)
    check_vectorized_length(:swap!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x y swap_loop!(shape, lay, address(lay, x), address(lay, y), n)
    return x
end

@inline function swap_loop!(alg::Vectorized, lay::Layout, x, y, n::Int)
    foreach_vector(@inline((v, i) -> swap_step!(lay, v, x, y, i)), alg, n)
    return nothing
end

@inline function swap_step!(lay::Layout, ::Val{w}, x, y, i::Int) where {w}
    if w == 1
        @inbounds begin
            t = x[i]
            x[i] = y[i]
            y[i] = t
        end
    else
        a = rget(lay, Val(w), x, i)
        b = rget(lay, Val(w), y, i)
        rput!(lay, x, i, b)
        rput!(lay, y, i, a)
    end
    return nothing
end

function fill_kernel!(alg::Vectorized, lay::Layout, a, x::AbstractVector, n::Int)
    check_vectorized(:fill!, x)
    check_vectorized_length(:fill!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x fill_loop!(shape, lay, a, address(lay, x), n)
    return x
end

@inline function fill_loop!(alg::Vectorized, lay::Layout, a, x, n::Int)
    foreach_vector(@inline((v, i) -> fill_step!(lay, v, a, x, i)), alg, n)
    return nothing
end

@inline function fill_step!(lay::Layout, ::Val{w}, a, x, i::Int) where {w}
    if w == 1
        @inbounds x[i] = a
    else
        rput!(lay, x, i, raw_fill(Val(w), a))
    end
    return nothing
end

fill_kernel!(alg::Streaming, lay::Layout, a, x::AbstractVector, n::Int) =
    fill_kernel!(loop_algorithm(alg), lay, a, x, n)

function fill_kernel!(alg::Streaming, lay::UnitStride, a, x::AbstractVector, n::Int)
    h = stream_head(alg, x, n, 1)
    h < n || return fill_kernel!(loop_algorithm(alg), lay, a, x, n)
    check_vectorized(:fill!, x)
    check_vectorized_length(:fill!, n)
    GC.@preserve x fill_streamed!(loop_algorithm(alg), lay, a, address(lay, x), h, n)
    return x
end

@inline function fill_streamed!(alg::Vectorized{W}, lay::UnitStride, a, x, h::Int,
                                n::Int) where {W}
    v = raw_fill(Val(W), a)
    foreach_streamed(@inline((w, i) -> fill_step!(lay, w, a, x, i)),
                     @inline(i -> rput_streamed!(x, i, v)), alg, h, n)
    return nothing
end

function scal_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector, n::Int)
    check_vectorized(:scal!, x)
    check_vectorized_length(:scal!, n)
    GC.@preserve x begin
        a = address(lay, x)
        scale_loop!(element_loop(lay, alg), lay, α, a, a, n)
    end
    return x
end

# y = α x, element by element; `scal!` passes x as y. Each step loads its
# elements of x before it stores to y, so the same array may be both.
@inline function scale_loop!(alg::Vectorized, lay::Layout, α::Number, x, y, n::Int)
    foreach_vector(@inline((v, i) -> scale_step!(lay, v, α, x, y, i)), alg, n)
    return nothing
end

# A real α multiplies every real component; a complex α of complex data needs
# the separated parts.
@inline function scale_step!(lay::Layout, ::Val{w}, α::Real, x, y, i::Int) where {w}
    if w == 1
        @inbounds y[i] = scale(α, x[i])
    else
        v = rget(lay, Val(w), x, i)
        rput!(lay, y, i, typeof(v)(α) * v)
    end
    return nothing
end
@inline function scale_step!(lay::Layout, ::Val{w}, α::Complex, x, y, i::Int) where {w}
    if w == 1
        @inbounds y[i] = scale(α, x[i])
    else
        V = Vec{w,real(eltype(x))}
        sput!(lay, y, i, split_scale(α, sget(lay, V, x, i)...)...)
    end
    return nothing
end

# α*x on vectors of real and imaginary parts, in the order of `scale`.
@inline split_scale(α::Real, xr::V, xi::V) where {V<:Vec} = (V(α) * xr, V(α) * xi)
@inline function split_scale(α::Complex, xr::V, xi::V) where {V<:Vec}
    ar = V(real(α))
    ai = V(imag(α))
    return (fma(-ai, xi, ar * xr), fma(ai, xr, ar * xi))
end

rounding_depth(f::typeof(scal!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(scal!), ::Vectorized, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, α, n)
