# The Vectorized kernel of `axpby!`.
#
# Evaluation: the loop of `foreach_vector`, each element computed by the
# operations of the reference kernel, lane by lane: with real `α` and `β` on
# the real components of the elements (`rget`), `fma(α, x, β*y)`; otherwise on
# interleaved components, `raw_scale` and then `raw_axpy`.
# With `β == 0`, `y = α*x` by the scaled copy of `scal!`. No element depends on
# another, so the results equal the reference kernel's bit for bit for every
# `W`, `U` and layout, except for the sign and payload of NaN results
# (`Vectorized`), and the depth and underflow weight are the reference
# kernel's.
#
# The default: two vectors per iteration, as for `axpy!`, of 64 bytes for a
# real and 32 bytes for a complex type. A complex vector holds twice as many
# real components; its narrower width leaves room for x, y, their swapped
# components and the scalar broadcasts. The width does not change the results.

default_algorithm(::typeof(axpby!), x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}() : Reference()

function axpby_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                       β::Number, y::AbstractVector, n::Int)
    takes_head(alg, lay, y, n) && return axpby_kernel!(alg, lay, α, x, β, y, n, Val(true))
    return axpby_kernel_body!(alg, lay, α, x, β, y, n, Val(false))
end
axpby_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector, β::Number,
              y::AbstractVector, n::Int, head::Val{true}) =
    axpby_kernel_body!(alg, lay, α, x, β, y, n, head)

@inline function axpby_kernel_body!(alg::Vectorized, lay::Layout, α::Number,
                                    x::AbstractVector, β::Number, y::AbstractVector, n::Int,
                                    head::Val)
    check_vectorized(:axpby!, x, y)
    check_vectorized_length(:axpby!, n)
    shape = element_loop(lay, alg)
    GC.@preserve x y aligned_loop(head, axpby_loop!, shape, lay, address(lay, y), n,
                                  typemax(Int), α, address(lay, x), β, address(lay, y))
    return nothing
end

@inline function axpby_loop!(alg::Vectorized, lay::Layout, α::Number, x, β::Number, y,
                             n::Int, h::Int=0)
    foreach_vector(@inline((v, i) -> axpby_step!(lay, v, α, x, β, y, i)), alg, n, h)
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
        xv = rget(lay, Val(w), x, i)
        yv = rget(lay, Val(w), y, i)
        rput!(lay, y, i, raw_axpy(α, xv, raw_scale(β, yv)))
    end
    return nothing
end

function scale_copy_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                            y::AbstractVector, n::Int)
    takes_head(alg, lay, y, n) && return scale_copy_kernel!(alg, lay, α, x, y, n, Val(true))
    return scale_copy_kernel_body!(alg, lay, α, x, y, n, Val(false))
end
scale_copy_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                   y::AbstractVector, n::Int, head::Val{true}) =
    scale_copy_kernel_body!(alg, lay, α, x, y, n, head)

@inline function scale_copy_kernel_body!(alg::Vectorized, lay::Layout, α::Number,
                                         x::AbstractVector, y::AbstractVector, n::Int,
                                         head::Val)
    check_vectorized(:axpby!, x, y)
    check_vectorized_length(:axpby!, n)
    shape = element_loop(lay, alg)
    # Limit the alignment head to outputs below DEFAULT_STREAMING_BYTES
    # (16 MiB of y, twice the output size at which copy! streams). Large
    # misaligned outputs can be slower with a head. This path does not read y.
    GC.@preserve x y aligned_loop(head, scale_loop!, shape, lay, address(lay, y), n,
                                  DEFAULT_STREAMING_BYTES, α, address(lay, x),
                                  address(lay, y))
    return nothing
end

rounding_depth(f::typeof(axpby!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(axpby!), ::Vectorized, ::Type{T}, α::Number, β::Number,
                 n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, β, n)
