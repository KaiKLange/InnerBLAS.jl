# The Vectorized kernel of `rot!`.
#
# Evaluation: the loop of `foreach_vector`, each pair computed by the
# operations of the reference kernel, lane by lane: with a real `s` on the real
# components of the elements (`rget`), `x = fma(s, y, c*x)` and
# `y = fma(-s, x, c*y)`; with a complex `s` on the separated real and
# imaginary parts, `split_scale` by `c` and then `split_axpy` with `s` and
# `-conj(s)`. No pair depends on another, so the results equal the reference
# kernel's bit for bit for every `W`, `U` and layout, except for the sign and
# payload of NaN results (`Vectorized`), and the depth and underflow weight are
# the reference kernel's.
#
# The default: two vectors per iteration, as for `axpy!`, of 64 bytes for a
# real and 32 bytes for a complex type. One real vector holds x, y and the
# broadcasts of c, s and -s, 320 bytes at 64. One complex vector with a
# complex `s` holds the split parts of x and y and the broadcasts of c and of
# the parts of s and -conj(s), 512 bytes at 64, and one with a real `s` holds
# x, y and three broadcasts of twice the width, 640 bytes; at 32 bytes these
# take 256 and 320 bytes, within the budget of 384 bytes of the reductions'
# rule. The width does not change the results.

default_algorithm(::typeof(rot!), x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}()

function rot_kernel!(alg::Vectorized, lay::Layout, c::Real, s::Number, x::AbstractVector,
                     y::AbstractVector, n::Int)
    check_vectorized(:rot!, x, y)
    check_vectorized_length(:rot!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x y rot_loop!(shape, lay, c, s, address(lay, x), address(lay, y), n)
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

rounding_depth(f::typeof(rot!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(rot!), ::Vectorized, ::Type{T}, c::Number, s::Number,
                 n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, c, s, n)
