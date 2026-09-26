# The Vectorized kernel of `axpy!`.
#
# Evaluation: each element is computed by the operations of the reference
# kernel (`fma_axpy`), lane by lane: `y = fma(α, x, y)` for a real type, and for
# a complex type, on the vectors of real and imaginary parts,
# `yr = fma(αr, xr, fma(-αi, xi, yr)); yi = fma(αr, xi, fma(αi, xr, yi))`, or
# one `fma` per part with a real `α`. The main loop handles `U` vectors of `W`
# elements per iteration, then single vectors, then the tail of fewer than `W`
# elements in vector steps of halving width and at most one scalar step
# (`foreach_tail`). No element depends on another, so the result is the same,
# bit for bit, as the reference kernel's for every `W`, `U` and layout, and the
# depth and underflow weight are those of the reference kernel.

# The default: two vectors of 64 bytes per iteration. The kernel is limited by
# loads and stores, so a longer unroll only lengthens the tail.
default_algorithm(::typeof(axpy!), x::AbstractVector{T}, y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),2}()

function axpy_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                      y::AbstractVector)
    check_vectorized(:axpy!, x, y)
    if lay isa UnitStride
        # The loop stores to y: pass the addresses, so that they stay in
        # registers.
        GC.@preserve x y axpy_loop!(alg, lay, α, Contiguous(x), Contiguous(y), length(y))
    else
        axpy_loop!(alg, lay, α, x, y, length(y))
    end
    return y
end

# Inlined into `axpy_kernel!`, where the `Contiguous` addresses are made, so
# that they are values in registers rather than arguments in memory, which
# the compiler would reload after each store.
@inline function axpy_loop!(::Vectorized{W,U}, lay::Layout, α::Number, x, y,
                            n::Int) where {W,U}
    i = 1
    @inbounds begin
        while i + U * W - 1 <= n
            for u in 0:(U - 1)
                axpy_step!(lay, Val(W), α, x, y, i + u * W)
            end
            i += U * W
        end
        while i + W - 1 <= n
            axpy_step!(lay, Val(W), α, x, y, i)
            i += W
        end
        foreach_tail((v, j) -> axpy_step!(lay, v, α, x, y, j), Val(W), i, n)
    end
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

rounding_depth(f::typeof(axpy!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(axpy!), ::Vectorized, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, α, n)
