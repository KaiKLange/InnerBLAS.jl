# The Vectorized kernel of `axpy!`.
#
# Evaluation: each element is computed by the operations of the reference
# kernel (`fma_axpy`), lane by lane: `y = fma(α, x, y)` for a real type, and for
# a complex type, on interleaved real and imaginary components,
# `yr = fma(αr, xr, fma(-αi, xi, yr)); yi = fma(αr, xi, fma(αi, xr, yi))`, or
# one `fma` per part with a real `α`. The main loop handles `U` vectors of `W`
# elements per iteration, then single vectors, then the tail of fewer than `W`
# elements in vector steps of halving width and at most one scalar step
# (`foreach_vector`). No element depends on another, so the result is the same,
# bit for bit, as the reference kernel's for every `W`, `U` and layout, except
# for the sign and payload of NaN results (`Vectorized`), and the depth and
# underflow weight are those of the reference kernel.
#
# The compute element type `C` of the body is the type that the algorithm
# gives (`compute_type`), the element type for every default call; the loads
# convert the lanes to it and the stores back (`rget`, `rput!`, `lanes`), and
# the scalar step converts each element (`widen_to`).

# The default has two vector steps per iteration, with 64 bytes per real
# component stream: 64-byte real vectors or 128-byte interleaved complex vectors.
# For complex alpha, x, y and two full logical broadcasts total 512 bytes;
# counting the swapped x adds another 128 bytes. These are logical-value
# counts, not simultaneous hardware-register requirements: broadcasts can
# occupy one hardware register and temporaries can reuse dead values. The
# 384-byte budget is a heuristic; narrowing this default requires timings.
# The unroll is intended for a loop limited by loads and stores.
default_algorithm(::typeof(axpy!), x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    is_blas_type(T) ? Vectorized{default_width(T),2}() : Reference()

# The method without a head runs the body itself, so that the call has no
# further layer; outputs that take a head (`takes_head`) go to the method with
# `Val(true)` (`aligned_loop`).
function axpy_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector,
                      y::AbstractVector, n::Int)
    takes_head(alg, lay, y, n) && return axpy_kernel!(alg, lay, α, x, y, n, Val(true))
    return axpy_kernel_body!(alg, lay, α, x, y, n, Val(false))
end
axpy_kernel!(alg::Vectorized, lay::Layout, α::Number, x::AbstractVector, y::AbstractVector,
             n::Int, head::Val{true}) =
    axpy_kernel_body!(alg, lay, α, x, y, n, head)

@inline function axpy_kernel_body!(alg::Vectorized, lay::Layout, α::Number,
                                   x::AbstractVector, y::AbstractVector, n::Int, head::Val)
    check_vectorized(:axpy!, x, y)
    check_vectorized_length(:axpy!, n)
    # The loop stores to y: pass the addresses, so that they stay in
    # registers.
    shape = element_loop(lay, alg)
    C = compute_type(alg, x, y)
    GC.@preserve x y aligned_loop(head, axpy_loop!, shape, lay, address(lay, y), n,
                                  typemax(Int), C, α, address(lay, x), address(lay, y))
    return nothing
end

# Inlined into `axpy_kernel!`, where the `Contiguous` addresses are made, so
# that they are values in registers rather than arguments in memory, which
# the compiler would reload after each store.
@inline function axpy_loop!(alg::Vectorized, lay::Layout, ::Type{C}, α::Number, x, y, n::Int,
                            h::Int=0) where {C}
    foreach_vector(@inline((v, i) -> axpy_step!(lay, v, C, α, x, y, i)), alg, n, h)
    return nothing
end

# One vector of w elements at index i, or one element for w = 1.
@inline function axpy_step!(lay::Layout, ::Val{w}, ::Type{C}, α::Number, x::VecLike{T},
                            y::VecLike{T}, i::Int) where {w,C,T<:Real}
    V = Vec{w,C}
    vput!(lay, y, i, fma(V(α), vget(lay, V, x, i), vget(lay, V, y, i)))
    return nothing
end
@inline function axpy_step!(lay::Layout, ::Val{w}, ::Type{C}, α::Number, x::VecLike{T},
                            y::VecLike{T}, i::Int) where {w,C,T<:Complex}
    xv = rget(lay, Val(w), C, x, i)
    yv = rget(lay, Val(w), C, y, i)
    rput!(lay, y, i, raw_axpy(α, xv, yv))
    return nothing
end
@inline function axpy_step!(::Layout, ::Val{1}, ::Type{C}, α::Number, x::VecLike{T},
                            y::VecLike{T}, i::Int) where {C,T<:Real}
    @inbounds y[i] = fma_axpy(α, widen_to(C, x[i]), widen_to(C, y[i]))
    return nothing
end
@inline function axpy_step!(::Layout, ::Val{1}, ::Type{C}, α::Number, x::VecLike{T},
                            y::VecLike{T}, i::Int) where {C,T<:Complex}
    F = real(C)
    @inbounds y[i] = fma_axpy(α, widen_to(F, x[i]), widen_to(F, y[i]))
    return nothing
end

rounding_depth(f::typeof(axpy!), ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, n)
underflow_weight(f::typeof(axpy!), ::Vectorized, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, α, n)
