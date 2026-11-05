# The Vectorized kernels of `copy!`, `swap!`, `fill!` and `scal!`, and the
# scaled copy `y = α x` that `scal!` and `axpby!` share.
#
# Evaluation: the loop of `foreach_vector`, `U` vectors of `W` elements per
# main-loop iteration, then single vectors, then the tail in vector steps of
# halving width and at most one scalar step. A step moves the real components
# of its elements as one vector (`rget`, `rput!`). With a complex `α`, scaling
# swaps adjacent components and uses the reference kernel's operations lane
# by lane (`raw_scale`). No element depends on another, so the results are the same,
# bit for bit, as the reference kernels' for every `W`, `U` and layout, except
# for the sign and payload of NaN results of `scal!` (`Vectorized`), and the
# depth and underflow weight of `scal!` are those of its reference kernel.
#
# The defaults have two vector steps per iteration: 64-byte real vectors or
# 128-byte interleaved complex vectors, as for `axpy!`. Complex scaling with
# complex alpha has 128 bytes of input and two 128-byte logical broadcasts,
# totaling 384 bytes before the swapped input (another 128 bytes). Broadcast
# lowering and reuse of temporary registers determine the actual live set;
# this count does not establish spilling or justify a narrower default.
# The unroll is intended for loops limited by loads and stores.
# `copy!` and `fill!`, which write their output without reading it,
# default to `Streaming` with the same loop, and use non-temporal stores when
# all their arrays are unit-stride and hold at least `DEFAULT_STREAMING_BYTES`
# together; the stores change no result.
#
# The compute element type `C` of a body is the type that the algorithm gives
# (`compute_type`), the element type for every default call; the loads
# convert the lanes to it and the stores back (`rget`, `rput!`, `lanes`),
# and the scalar step of `scal!` converts each element (`widen_to`). `fill!`
# stores its converted scalar and takes no compute type.

default_algorithm(::typeof(copy!), y::AbstractVector{T},
                  x::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Streaming{default_width(T),2}(DEFAULT_STREAMING_BYTES) : Reference()
default_algorithm(::typeof(swap!), x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Vectorized{default_width(T),2}() : Reference()
default_algorithm(::typeof(fill!), x::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Streaming{default_width(T),2}(DEFAULT_STREAMING_BYTES) : Reference()
default_algorithm(::typeof(scal!), x::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Vectorized{default_width(T),2}() : Reference()

# Each kernel passes the addresses of strided arrays (`address`) to its
# inlined loop, so that they stay in registers across the stores, and takes
# the loop shape of its layout (`element_loop`).

function copy_kernel!(alg::Vectorized, lay::Layout, y::AbstractVector, x::AbstractVector,
                      n::Int)
    takes_head(alg, lay, y, n) && return copy_kernel!(alg, lay, y, x, n, Val(true))
    return copy_kernel_body!(alg, lay, y, x, n, Val(false))
end
copy_kernel!(alg::Vectorized, lay::Layout, y::AbstractVector, x::AbstractVector, n::Int,
             head::Val{true}) =
    copy_kernel_body!(alg, lay, y, x, n, head)

@inline function copy_kernel_body!(alg::Vectorized, lay::Layout, y::AbstractVector,
                                   x::AbstractVector, n::Int, head::Val)
    check_vectorized(:copy!, y, x)
    check_vectorized_length(:copy!, n)
    shape = element_loop(lay, alg)
    C = compute_type(alg, y, x)
    GC.@preserve y x aligned_loop(head, copy_loop!, shape, lay, address(lay, y), n,
                                  typemax(Int), C, address(lay, y), address(lay, x))
    return nothing
end

@inline function copy_loop!(alg::Vectorized, lay::Layout, ::Type{C}, y, x, n::Int,
                            h::Int=0) where {C}
    foreach_vector(@inline((v, i) -> copy_step!(lay, v, C, y, x, i)), alg, n, h)
    return nothing
end

@inline function copy_step!(lay::Layout, ::Val{w}, ::Type{C}, y, x, i::Int) where {w,C}
    if w == 1
        copy_element!(y, x, i)
    else
        rput!(lay, y, i, rget(lay, Val(w), C, x, i))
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
    # Below the threshold the loop of Vectorized, inlined: a call costs 1-4 ns
    # per copy of a short vector.
    h < n || return @inline copy_kernel!(loop_algorithm(alg), lay, y, x, n)
    check_vectorized(:copy!, y, x)
    check_vectorized_length(:copy!, n)
    C = compute_type(alg, y, x)
    GC.@preserve y x copy_streamed!(loop_algorithm(alg), lay, C, address(lay, y),
                                    address(lay, x), h, n)
    return nothing
end

@inline function copy_streamed!(alg::Vectorized{W}, lay::UnitStride, ::Type{C}, y, x, h::Int,
                                n::Int) where {W,C}
    foreach_streamed(@inline((v, i) -> copy_step!(lay, v, C, y, x, i)),
                     @inline(i -> rput_streamed!(y, i, rget(lay, Val(W), C, x, i))), alg, h,
                     n)
    return nothing
end

function swap_kernel!(alg::Vectorized, lay::Layout, x::AbstractVector, y::AbstractVector,
                      n::Int)
    takes_head(alg, lay, x, n) && return swap_kernel!(alg, lay, x, y, n, Val(true))
    return swap_kernel_body!(alg, lay, x, y, n, Val(false))
end
swap_kernel!(alg::Vectorized, lay::Layout, x::AbstractVector, y::AbstractVector, n::Int,
             head::Val{true}) =
    swap_kernel_body!(alg, lay, x, y, n, head)

@inline function swap_kernel_body!(alg::Vectorized, lay::Layout, x::AbstractVector,
                                   y::AbstractVector, n::Int, head::Val)
    check_vectorized(:swap!, x, y)
    check_vectorized_length(:swap!, n)
    shape = element_loop(lay, alg)
    C = compute_type(alg, x, y)
    GC.@preserve x y aligned_loop(head, swap_loop!, shape, lay, address(lay, x), n,
                                  typemax(Int), C, address(lay, x), address(lay, y))
    return nothing
end

@inline function swap_loop!(alg::Vectorized, lay::Layout, ::Type{C}, x, y, n::Int,
                            h::Int=0) where {C}
    foreach_vector(@inline((v, i) -> swap_step!(lay, v, C, x, y, i)), alg, n, h)
    return nothing
end

@inline function swap_step!(lay::Layout, ::Val{w}, ::Type{C}, x, y, i::Int) where {w,C}
    if w == 1
        swap_element!(x, y, i)
    else
        a = rget(lay, Val(w), C, x, i)
        b = rget(lay, Val(w), C, y, i)
        rput!(lay, x, i, b)
        rput!(lay, y, i, a)
    end
    return nothing
end

function fill_kernel!(alg::Vectorized, lay::Layout, a, x::AbstractVector, n::Int)
    takes_head(alg, lay, x, n) && return fill_kernel!(alg, lay, a, x, n, Val(true))
    return fill_kernel_body!(alg, lay, a, x, n, Val(false))
end
fill_kernel!(alg::Vectorized, lay::Layout, a, x::AbstractVector, n::Int, head::Val{true}) =
    fill_kernel_body!(alg, lay, a, x, n, head)

@inline function fill_kernel_body!(alg::Vectorized, lay::Layout, a, x::AbstractVector,
                                   n::Int, head::Val)
    check_vectorized(:fill!, x)
    check_vectorized_length(:fill!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x aligned_loop(head, fill_loop!, shape, lay, address(lay, x), n,
                                typemax(Int), a, address(lay, x))
    return nothing
end

# One pair of elements; load a non-unit-stride complex element as a vector
# of its two components.
@inline function swap_element!(x, y, i::Int)
    @inbounds begin
        t = x[i]
        x[i] = y[i]
        y[i] = t
    end
    return nothing
end
@inline function swap_element!(x::Strided{Complex{R}}, y::Strided{Complex{R}},
                               i::Int) where {R}
    a = element_load(x, i)
    element_store!(x, i, element_load(y, i))
    element_store!(y, i, a)
    return nothing
end

# One element; a non-unit-stride complex element as one store of a vector of
# its two components, where the store of a `Complex` takes one per
# component: a strided `fill!` of ComplexF64 took 0.52 to 0.68 of the time
# on a Xeon W-2145.
@inline function copy_element!(y, x, i::Int)
    @inbounds y[i] = x[i]
    return nothing
end
@inline copy_element!(y::Strided{Complex{R}}, x::Strided{Complex{R}}, i::Int) where {R} =
    element_store!(y, i, element_load(x, i))
@inline function fill_element!(x, a, i::Int)
    @inbounds x[i] = a
    return nothing
end
@inline fill_element!(x::Strided{Complex{R}}, a::Complex{R}, i::Int) where {R} =
    element_store!(x, i, Vec{2,R}((real(a), imag(a))))

@inline function fill_loop!(alg::Vectorized, lay::Layout, a, x, n::Int, h::Int=0)
    foreach_vector(@inline((v, i) -> fill_step!(lay, v, a, x, i)), alg, n, h)
    return nothing
end

@inline function fill_step!(lay::Layout, ::Val{w}, a, x, i::Int) where {w}
    if w == 1
        fill_element!(x, a, i)
    else
        rput!(lay, x, i, raw_fill(Val(w), a))
    end
    return nothing
end

fill_kernel!(alg::Streaming, lay::Layout, a, x::AbstractVector, n::Int) =
    fill_kernel!(loop_algorithm(alg), lay, a, x, n)

function fill_kernel!(alg::Streaming, lay::UnitStride, a, x::AbstractVector, n::Int)
    h = stream_head(alg, x, n, 1)
    h < n || return @inline fill_kernel!(loop_algorithm(alg), lay, a, x, n)
    check_vectorized(:fill!, x)
    check_vectorized_length(:fill!, n)
    GC.@preserve x fill_streamed!(loop_algorithm(alg), lay, a, address(lay, x), h, n)
    return nothing
end

@inline function fill_streamed!(alg::Vectorized{W}, lay::UnitStride, a, x, h::Int,
                                n::Int) where {W}
    v = raw_fill(Val(W), a)
    foreach_streamed(@inline((w, i) -> fill_step!(lay, w, a, x, i)),
                     @inline(i -> rput_streamed!(x, i, v)), alg, h, n)
    return nothing
end

function scal_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector, n::Int)
    takes_head(alg, lay, x, n) && return scal_kernel!(alg, lay, α, x, n, Val(true))
    return scal_kernel_body!(alg, lay, α, x, n, Val(false))
end
scal_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector, n::Int,
             head::Val{true}) =
    scal_kernel_body!(alg, lay, α, x, n, head)

@inline function scal_kernel_body!(alg::Vectorized, lay::Layout, α::Number,
                                   x::AbstractVector, n::Int, head::Val)
    check_vectorized(:scal!, x)
    check_vectorized_length(:scal!, n)
    C = compute_type(alg, x)
    GC.@preserve x begin
        a = address(lay, x)
        aligned_loop(head, scale_loop!, element_loop(lay, alg), lay, a, n, typemax(Int), C,
                     α, a, a)
    end
    return nothing
end

# y = α x, element by element; `scal!` passes x as y. Each step loads its
# elements of x before it stores to y, so the same array may be both.
@inline function scale_loop!(alg::Vectorized, lay::Layout, ::Type{C}, α::Number, x, y,
                             n::Int, h::Int=0) where {C}
    foreach_vector(@inline((v, i) -> scale_step!(lay, v, C, α, x, y, i)), alg, n, h)
    return nothing
end

# A real α multiplies every real component; a complex α combines adjacent
# components in the order of `scale` (`raw_scale`).
@inline function scale_step!(lay::Layout, ::Val{w}, ::Type{C}, α::Number, x, y,
                             i::Int) where {w,C}
    if w == 1
        @inbounds y[i] = scale(α, widen_to(real(C), x[i]))
    else
        v = rget(lay, Val(w), C, x, i)
        rput!(lay, y, i, raw_scale(α, v))
    end
    return nothing
end

rounding_depth(f::typeof(scal!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(scal!), ::Vectorized, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, α, n)
