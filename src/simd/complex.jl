# Complex arithmetic on vectors: the shuffles between interleaved and split
# components, and the products of the reference kernels lane by lane.

"""
    deinterleave(v::Vec{N,R}) -> (re::Vec{N÷2,R}, im::Vec{N÷2,R})

The lanes `1, 3, ...` and `2, 4, ...` of `v`: the real and imaginary parts of
`N ÷ 2` interleaved complex numbers.
"""
@generated function deinterleave(v::Vec{N,R}) where {N,R}
    return :($(Expr(:meta, :inline));
             (shufflevector(v, Val($(Tuple(0:2:(N - 1))))),
              shufflevector(v, Val($(Tuple(1:2:(N - 1)))))))
end

"""
    interleave(re::Vec{W,R}, im::Vec{W,R}) -> Vec{2W,R}

The lanes `re[1], im[1], re[2], im[2], ...`: the inverse of `deinterleave`.
"""
@generated function interleave(re::Vec{W,R}, im::Vec{W,R}) where {W,R}
    order = Tuple(vcat([[k, W + k] for k in 0:(W - 1)]...))
    return :($(Expr(:meta, :inline)); shufflevector(re, im, Val($order)))
end

"""
    split_fma(conj, sr, si, ar, ai, br, bi) -> (sr, si)

The split complex multiply-add `s + op(a) b` on vectors of real and imaginary
parts, lane by lane, where `op(a)` is `conj(a)` if `conj` is `Val(true)` and
`a` otherwise. The operations are those of the scalar `fma_dot`, in the same
order, so each lane gives the bits of the reference kernel's update:

    sr = fma(∓ai, bi, fma(ar, br, sr))
    si = fma(±ai, br, fma(ar, bi, si))

with the upper signs for `a` and the lower ones for `conj(a)`.
"""
@inline function split_fma(::Val{false}, sr::V, si::V, ar::V, ai::V, br::V,
                           bi::V) where {V<:Vec}
    return (fma(-ai, bi, fma(ar, br, sr)), fma(ai, br, fma(ar, bi, si)))
end
@inline function split_fma(::Val{true}, sr::V, si::V, ar::V, ai::V, br::V,
                           bi::V) where {V<:Vec}
    return (fma(ai, bi, fma(ar, br, sr)), fma(-ai, br, fma(ar, bi, si)))
end

"""
    swap_components(v::Vec{N,R}) -> Vec{N,R}

Swap the real and imaginary components in each adjacent pair of lanes of an
interleaved complex vector. `N` is even.
"""
@generated function swap_components(v::Vec{N,R}) where {N,R}
    order = ntuple(j -> (j - 1) ⊻ 1, N)
    return :($(Expr(:meta, :inline)); shufflevector(v, Val($order)))
end

# Multiplying swapped components by (-αi, αi, ...) forms the imaginary
# contribution to a complex product, including the signs of zero components.
@inline function raw_imaginary(::Type{Vec{N,R}}, α::Complex) where {N,R}
    ai = R(imag(α))
    nai = -ai
    return Vec{N,R}(ntuple(j -> isodd(j) ? nai : ai, Val(N)))
end

"""
    raw_axpy(α, x::Vec, y::Vec) -> Vec

The component vector of `α*x + y`, in the order of [`fma_axpy`](@ref). For
a complex `α`, `x` and `y` hold interleaved complex components, and the
imaginary product is added before the real product. A real `α` takes one
FMA per component, without an imaginary product.
"""
@inline raw_axpy(α::Real, x::V, y::V) where {V<:Vec} = fma(V(α), x, y)
@inline function raw_axpy(α::Complex, x::V, y::V) where {V<:Vec}
    return fma(V(real(α)), x, fma(raw_imaginary(V, α), swap_components(x), y))
end

"""
    raw_scale(α, x::Vec) -> Vec

The component vector of `α*x`, in the order of [`scale`](@ref). For a complex
`α`, `x` holds interleaved complex components: the real product is rounded
before the imaginary product is added by FMA.
"""
@inline raw_scale(α::Real, x::V) where {V<:Vec} = V(α) * x
@inline function raw_scale(α::Complex, x::V) where {V<:Vec}
    return fma(raw_imaginary(V, α), swap_components(x), V(real(α)) * x)
end

"""
    scale_broadcasts(V, α)

The vectors of `α` that [`raw_scale`](@ref) forms for a vector of type `V`:
`V(α)` for a real `α`, and the real part and `raw_imaginary` for a complex
one. `raw_scale(scale_broadcasts(V, α), x)` gives the result of
`raw_scale(α, x)`. A loop that scales by several scalars forms their
broadcasts once before the loop: with the scalars in a tuple, LLVM formed
them again in every iteration.
"""
@inline scale_broadcasts(::Type{V}, α::Real) where {V<:Vec} = V(α)
@inline scale_broadcasts(::Type{V}, α::Complex) where {V<:Vec} =
    (V(real(α)), raw_imaginary(V, α))
@inline raw_scale(b::V, x::V) where {V<:Vec} = b * x
@inline raw_scale((re, im)::Tuple{V,V}, x::V) where {V<:Vec} =
    fma(im, swap_components(x), re * x)
