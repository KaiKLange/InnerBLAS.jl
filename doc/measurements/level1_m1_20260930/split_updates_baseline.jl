# Original split-component loops from commit 3731b9a, isolated for paired timings.
module SplitUpdatesBaseline
import InnerBLAS
const IB = InnerBLAS
using InnerBLAS: Layout, Vec, VecLike, fma_axpy, scale, rget, rput!, vget, vput!, sget,
                 sput!, foreach_vector, Vectorized
struct SplitUpdates{W,U} <: IB.Algorithm end
IB.check_algorithm(::Symbol, ::SplitUpdates, arrays::AbstractArray...) = IB.check_vectorized(:split_updates, arrays...)
shape(lay, ::SplitUpdates{W,U}) where {W,U} = IB.element_loop(lay, Vectorized{W,U}())
function IB.axpy_kernel!(alg::SplitUpdates, lay::Layout, a::Number, x::AbstractVector, y::AbstractVector, n::Int)
    IB.check_vectorized(:axpy!, x, y)
    IB.check_vectorized_length(:axpy!, n)
    GC.@preserve x y axpy_loop!(shape(lay, alg), lay, a, IB.address(lay, x), IB.address(lay, y), n)
    return y
end
function IB.axpby_kernel!(alg::SplitUpdates, lay::Layout, a::Number, x::AbstractVector, b::Number, y::AbstractVector, n::Int)
    IB.check_vectorized(:axpby!, x, y)
    IB.check_vectorized_length(:axpby!, n)
    GC.@preserve x y axpby_loop!(shape(lay, alg), lay, a, IB.address(lay, x), b, IB.address(lay, y), n)
    return y
end
function IB.scal_kernel!(alg::SplitUpdates, lay::Layout, a::Number, x::AbstractVector, n::Int)
    IB.check_vectorized(:scal!, x)
    IB.check_vectorized_length(:scal!, n)
    GC.@preserve x scale_loop!(shape(lay, alg), lay, a, IB.address(lay, x), IB.address(lay, x), n)
    return x
end
function IB.rot_kernel!(alg::SplitUpdates, lay::Layout, c::Real, s::Number, x::AbstractVector, y::AbstractVector, n::Int)
    IB.check_vectorized(:rot!, x, y)
    IB.check_vectorized_length(:rot!, n)
    GC.@preserve x y rot_loop!(shape(lay, alg), lay, c, s, IB.address(lay, x), IB.address(lay, y), n)
    return nothing
end
@inline function axpy_loop!(alg::Vectorized, lay::Layout, α::Number, x, y, n::Int)
    foreach_vector(@inline((v, i) -> axpy_step!(lay, v, α, x, y, i)), alg, n)
    return nothing
end

# One vector of w elements at index i, or one element for w = 1.
@inline function axpy_step!(lay::Layout, ::Val{w}, α::Number, x::VecLike{T}, y::VecLike{T},
                            i::Int) where {w,T<:Real}
    V = Vec{w,T}
    vput!(lay, y, i, fma(V(α), vget(lay, V, x, i), vget(lay, V, y, i)))
    return nothing
end
@inline function axpy_step!(lay::Layout, ::Val{w}, α::Number, x::VecLike{T}, y::VecLike{T},
                            i::Int) where {w,T<:Complex}
    V = Vec{w,real(T)}
    xr, xi = sget(lay, V, x, i)
    yr, yi = sget(lay, V, y, i)
    yr, yi = split_axpy(α, xr, xi, yr, yi)
    sput!(lay, y, i, yr, yi)
    return nothing
end
@inline function axpy_step!(::Layout, ::Val{1}, α::Number, x::VecLike{T}, y::VecLike{T},
                            i::Int) where {T<:Real}
    @inbounds y[i] = fma_axpy(α, x[i], y[i])
    return nothing
end
@inline function axpy_step!(::Layout, ::Val{1}, α::Number, x::VecLike{T}, y::VecLike{T},
                            i::Int) where {T<:Complex}
    @inbounds y[i] = fma_axpy(α, x[i], y[i])
    return nothing
end

# α*x + y on vectors of real and imaginary parts, in the order of `fma_axpy`.
@inline function split_axpy(α::Real, xr::V, xi::V, yr::V, yi::V) where {V<:Vec}
    a = V(α)
    return (fma(a, xr, yr), fma(a, xi, yi))
end
@inline function split_axpy(α::Complex, xr::V, xi::V, yr::V, yi::V) where {V<:Vec}
    ar = V(real(α))
    ai = V(imag(α))
    return (fma(ar, xr, fma(-ai, xi, yr)), fma(ar, xi, fma(ai, xr, yi)))
end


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


@inline function axpby_loop!(alg::Vectorized, lay::Layout, α::Number, x, β::Number, y,
                             n::Int)
    foreach_vector(@inline((v, i) -> axpby_step!(lay, v, α, x, β, y, i)), alg, n)
    return nothing
end

@inline function axpby_step!(lay::Layout, ::Val{w}, α::Real, x, β::Real, y,
                             i::Int) where {w}
    if w == 1
        @inbounds y[i] = fma_axpy(α, x[i], scale(β, y[i]))
    else
        xv = rget(lay, Val(w), x, i)
        yv = rget(lay, Val(w), y, i)
        V = typeof(xv)
        rput!(lay, y, i, fma(V(α), xv, V(β) * yv))
    end
    return nothing
end
@inline function axpby_step!(lay::Layout, ::Val{w}, α::Number, x, β::Number, y,
                             i::Int) where {w}
    if w == 1
        @inbounds y[i] = fma_axpy(α, x[i], scale(β, y[i]))
    else
        V = Vec{w,real(eltype(y))}
        xr, xi = sget(lay, V, x, i)
        tr, ti = split_scale(β, sget(lay, V, y, i)...)
        sput!(lay, y, i, split_axpy(α, xr, xi, tr, ti)...)
    end
    return nothing
end


@inline function rot_loop!(alg::Vectorized, lay::Layout, c::Real, s::Number, x, y, n::Int)
    foreach_vector(@inline((v, i) -> rot_step!(lay, v, c, s, x, y, i)), alg, n)
    return nothing
end

@inline function rot_step!(lay::Layout, ::Val{w}, c::Real, s::Real, x, y, i::Int) where {w}
    if w == 1
        rot_scalar!(c, s, x, y, i)
    else
        xv = rget(lay, Val(w), x, i)
        yv = rget(lay, Val(w), y, i)
        V = typeof(xv)
        rput!(lay, x, i, fma(V(s), yv, V(c) * xv))
        rput!(lay, y, i, fma(V(-s), xv, V(c) * yv))
    end
    return nothing
end
@inline function rot_step!(lay::Layout, ::Val{w}, c::Real, s::Complex, x, y,
                           i::Int) where {w}
    if w == 1
        rot_scalar!(c, s, x, y, i)
    else
        V = Vec{w,real(eltype(y))}
        xr, xi = sget(lay, V, x, i)
        yr, yi = sget(lay, V, y, i)
        sput!(lay, x, i, split_axpy(s, yr, yi, split_scale(c, xr, xi)...)...)
        sput!(lay, y, i, split_axpy(-conj(s), xr, xi, split_scale(c, yr, yi)...)...)
    end
    return nothing
end

# One pair by the operations of the reference kernel.
@inline function rot_scalar!(c::Real, s::Number, x, y, i::Int)
    @inbounds begin
        xi = x[i]
        yi = y[i]
        x[i] = fma_axpy(s, yi, scale(c, xi))
        y[i] = fma_axpy(-conj(s), xi, scale(c, yi))
    end
    return nothing
end


end
