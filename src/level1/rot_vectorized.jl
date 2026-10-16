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
    is_blas_type(T) ? Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}() : Reference()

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
    # The compute element type of the body (`axpy_vectorized.jl`).
    C = compute_type(alg, x, y)
    GC.@preserve x y aligned_loop(head, rot_loop!, shape, lay, address(lay, x), n,
                                  typemax(Int), C, c, s, address(lay, x), address(lay, y))
    return nothing
end

@inline function rot_loop!(alg::Vectorized, lay::Layout, ::Type{C}, c::Real, s::Number, x, y,
                           n::Int, h::Int=0) where {C}
    foreach_vector(@inline((v, i) -> rot_step!(lay, v, C, c, s, x, y, i)), alg, n, h)
    return nothing
end

@inline function rot_step!(lay::Layout, ::Val{w}, ::Type{C}, c::Real, s::Real, x, y,
                           i::Int) where {w,C}
    if w == 1
        rot_scalar!(C, c, s, x, y, i)
    else
        xv = rget(lay, Val(w), C, x, i)
        yv = rget(lay, Val(w), C, y, i)
        rput!(lay, x, i, raw_axpy(s, yv, raw_scale(c, xv)))
        rput!(lay, y, i, raw_axpy(-s, xv, raw_scale(c, yv)))
    end
    return nothing
end
@inline function rot_step!(lay::Layout, ::Val{w}, ::Type{C}, c::Real, s::Complex, x, y,
                           i::Int) where {w,C}
    if w == 1
        rot_element!(C, c, s, x, y, i)
    else
        xv = rget(lay, Val(w), C, x, i)
        yv = rget(lay, Val(w), C, y, i)
        rput!(lay, x, i, raw_axpy(s, yv, raw_scale(c, xv)))
        rput!(lay, y, i, raw_axpy(-conj(s), xv, raw_scale(c, yv)))
    end
    return nothing
end

# For complex s and non-unit strides, load each element as a two-component
# vector and apply the reference operations lane by lane. Other arrays and
# the unit-stride one-element tail use scalar operations.
@inline rot_element!(::Type{C}, c::Real, s::Complex, x, y, i::Int) where {C} =
    rot_scalar!(C, c, s, x, y, i)
@inline function rot_element!(::Type{C}, c::Real, s::Complex, x::Strided{Complex{R}},
                              y::Strided{Complex{R}}, i::Int) where {C,R}
    V = Vec{2,real(C)}
    xv = lanes(V, element_load(x, i))
    yv = lanes(V, element_load(y, i))
    element_store!(x, i, raw_axpy(s, yv, raw_scale(c, xv)))
    element_store!(y, i, raw_axpy(-conj(s), xv, raw_scale(c, yv)))
    return nothing
end

# One pair by the operations of the reference kernel, on the elements
# converted to the compute type.
@inline function rot_scalar!(::Type{C}, c::Real, s::Number, x, y, i::Int) where {C}
    F = real(C)
    @inbounds begin
        xi = widen_to(F, x[i])
        yi = widen_to(F, y[i])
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
