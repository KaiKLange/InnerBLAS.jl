# The Vectorized kernel of `rot!`.
#
# Evaluation: the loop of `foreach_vector`, each pair computed by the
# operations of the reference kernel, lane by lane: with a real `s` on the real
# components of the elements (`rget`), `x = fma(s, y, c*x)` and
# `y = fma(-s, x, c*y)`; with a complex `s` on interleaved real and
# imaginary components, `raw_scale` by `c` and then `raw_axpy` with `s` and
# `-conj(s)`. No pair depends on another, so the results equal the reference
# kernel's bit for bit for every `W`, `U` and layout, except for the sign and
# payload of NaN results (`Vectorized`), and the depth and underflow weight are
# the reference kernel's.
#
# The default: two vectors per iteration, as for `axpy!`, of 64 bytes for a
# real and 32 bytes for a complex type. A complex vector holds twice as many
# real components; its narrower width leaves room for both old operands,
# their swapped components and the scalar broadcasts. The width does not
# change the results.

default_algorithm(::typeof(rot!), x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}()

function rot_kernel!(alg::Vectorized, lay::Layout, c::Real, s::Number, x::AbstractVector,
                     y::AbstractVector, n::Int)
    takes_head(alg, lay, x, n) && return rot_kernel!(alg, lay, c, s, x, y, n, Val(true))
    return rot_kernel_body!(alg, lay, c, s, x, y, n, Val(false))
end
rot_kernel!(alg::Vectorized, lay::Layout, c::Real, s::Number, x::AbstractVector,
            y::AbstractVector, n::Int, head::Val{true}) =
    rot_kernel_body!(alg, lay, c, s, x, y, n, head)

@inline function rot_kernel_body!(alg::Vectorized, lay::Layout, c::Real, s::Number,
                                  x::AbstractVector, y::AbstractVector, n::Int, head::Val)
    check_vectorized(:rot!, x, y)
    check_vectorized_length(:rot!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x y aligned_loop(head, rot_loop!, shape, lay, address(lay, x), n,
                                  typemax(Int), c, s, address(lay, x), address(lay, y))
    return nothing
end

@inline function rot_loop!(alg::Vectorized, lay::Layout, c::Real, s::Number, x, y, n::Int,
                           h::Int=0)
    foreach_vector(@inline((v, i) -> rot_step!(lay, v, c, s, x, y, i)), alg, n, h)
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
        rot_element!(c, s, x, y, i)
    else
        xv = rget(lay, Val(w), x, i)
        yv = rget(lay, Val(w), y, i)
        rput!(lay, x, i, raw_axpy(s, yv, raw_scale(c, xv)))
        rput!(lay, y, i, raw_axpy(-conj(s), xv, raw_scale(c, yv)))
    end
    return nothing
end

# One pair with a complex s: at a non-unit stride each element as a vector of
# its two components, with the operations of the vector steps, which are the
# reference kernel's lane by lane; this took 0.60-0.73 of the time of the
# scalar operations on complex numbers in L1 and L2. Other arrays, and the
# one-element tail of unit-stride arrays, take the scalar operations.
@inline rot_element!(c::Real, s::Complex, x, y, i::Int) = rot_scalar!(c, s, x, y, i)
@inline function rot_element!(c::Real, s::Complex, x::Strided{Complex{R}},
                              y::Strided{Complex{R}}, i::Int) where {R}
    xv = element_load(x, i)
    yv = element_load(y, i)
    element_store!(x, i, raw_axpy(s, yv, raw_scale(c, xv)))
    element_store!(y, i, raw_axpy(-conj(s), xv, raw_scale(c, yv)))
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
