# The Vectorized kernel of `axpby!`.
#
# Evaluation: the loop of `foreach_vector`, each element computed by the
# operations of the reference kernel, lane by lane: with real `α` and `β` on
# the real components of the elements (`rget`), `fma(α, x, β*y)`; otherwise on
# the separated real and imaginary parts, `split_scale` and then `split_axpy`.
# With `β == 0`, `y = α*x` by the scaled copy of `scal!`. No element depends on
# another, so the results equal the reference kernel's bit for bit for every
# `W`, `U` and layout, except for the sign and payload of NaN results
# (`Vectorized`), and the depth and underflow weight are the reference
# kernel's.
#
# The default: two vectors per iteration, as for `axpy!`, of 64 bytes for a
# real and 32 bytes for a complex type. One complex vector needs the split
# parts of x and y and the four broadcasts of the parts of α and β; with
# 64-byte vectors these take 512 bytes, all of the vector registers of
# 128-bit NEON and AVX2, and the compiler spills the broadcasts on AVX2. With
# 32-byte vectors they take 256 bytes, within the budget of 384 bytes of the
# reductions' rule. The width does not change the results.

default_algorithm(::typeof(axpby!), x::AbstractVector{T}, y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{T <: Complex ? narrow_width(T) : default_width(T),2}()

function axpby_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                       β::Number, y::AbstractVector)
    check_vectorized(:axpby!, x, y)
    n = length(y)
    if lay isa UnitStride
        GC.@preserve x y axpby_loop!(alg, lay, α, Contiguous(x), β, Contiguous(y), n)
    else
        axpby_loop!(alg, lay, α, x, β, y, n)
    end
    return y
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

function scale_copy_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                            y::AbstractVector)
    check_vectorized(:axpby!, x, y)
    n = length(y)
    if lay isa UnitStride
        GC.@preserve x y scale_loop!(alg, lay, α, Contiguous(x), Contiguous(y), n)
    else
        scale_loop!(alg, lay, α, x, y, n)
    end
    return y
end

rounding_depth(f::typeof(axpby!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(axpby!), ::Vectorized, ::Type{T}, α::Number, β::Number,
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, α, β, n)
