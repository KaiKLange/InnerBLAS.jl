# The Vectorized kernels of `copy!`, `swap!`, `fill!` and `scal!`.
#
# Evaluation: the loop of `foreach_vector`, `U` vectors of `W` elements per
# main-loop iteration, then single vectors, then the tail in vector steps of
# halving width and at most one scalar step. A step moves the real components
# of its elements as one vector (`rget`, `rput!`), so complex data needs no
# separation into real and imaginary parts, except for `scal!` with a complex
# `α`, which uses the reference kernel's operations lane by lane on the
# separated parts. No element depends on another, so the results are the same,
# bit for bit, as the reference kernels' for every `W`, `U` and layout, and the
# depth and underflow weight of `scal!` are those of its reference kernel.
#
# The defaults: two vectors of 64 bytes per iteration, as for `axpy!`. The
# kernels are limited by loads and stores, so a longer unroll only lengthens
# the tail.

default_algorithm(::typeof(copy!), y::AbstractVector{T}, x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()
default_algorithm(::typeof(swap!), x::AbstractVector{T}, y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()
default_algorithm(::typeof(fill!), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()
default_algorithm(::typeof(scal!), x::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()

# Each kernel passes the addresses of unit-stride arrays (`Contiguous`) to its
# inlined loop, so that they stay in registers across the stores.

function copy_kernel!(alg::Vectorized, lay::Layout, y::AbstractVector, x::AbstractVector)
    check_vectorized(:copy!, y, x)
    n = length(y)
    if lay isa UnitStride
        GC.@preserve y x copy_loop!(alg, lay, Contiguous(y), Contiguous(x), n)
    else
        copy_loop!(alg, lay, y, x, n)
    end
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

function swap_kernel!(alg::Vectorized, lay::Layout, x::AbstractVector, y::AbstractVector)
    check_vectorized(:swap!, x, y)
    n = length(x)
    if lay isa UnitStride
        GC.@preserve x y swap_loop!(alg, lay, Contiguous(x), Contiguous(y), n)
    else
        swap_loop!(alg, lay, x, y, n)
    end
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

function fill_kernel!(alg::Vectorized, lay::Layout, a, x::AbstractVector)
    check_vectorized(:fill!, x)
    n = length(x)
    if lay isa UnitStride
        GC.@preserve x fill_loop!(alg, lay, a, Contiguous(x), n)
    else
        fill_loop!(alg, lay, a, x, n)
    end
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

function scal_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector)
    check_vectorized(:scal!, x)
    n = length(x)
    if lay isa UnitStride
        GC.@preserve x scal_loop!(alg, lay, α, Contiguous(x), n)
    else
        scal_loop!(alg, lay, α, x, n)
    end
    return x
end

@inline function scal_loop!(alg::Vectorized, lay::Layout, α::Number, x, n::Int)
    foreach_vector(@inline((v, i) -> scal_step!(lay, v, α, x, i)), alg, n)
    return nothing
end

# A real α multiplies every real component; a complex α of complex data needs
# the separated parts.
@inline function scal_step!(lay::Layout, ::Val{w}, α::Real, x, i::Int) where {w}
    if w == 1
        @inbounds x[i] = scale(α, x[i])
    else
        v = rget(lay, Val(w), x, i)
        rput!(lay, x, i, typeof(v)(α) * v)
    end
    return nothing
end
@inline function scal_step!(lay::Layout, ::Val{w}, α::Complex, x, i::Int) where {w}
    if w == 1
        @inbounds x[i] = scale(α, x[i])
    else
        V = Vec{w,real(eltype(x))}
        xr, xi = sget(lay, V, x, i)
        ar = V(real(α))
        ai = V(imag(α))
        sput!(lay, x, i, fma(-ai, xi, ar * xr), fma(ai, xr, ar * xi))
    end
    return nothing
end

rounding_depth(f::typeof(scal!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(scal!), ::Vectorized, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, α, n)
