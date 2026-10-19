# The scalars of the tiled products: the parts of a complex α or β with their
# kind, so that one compiled driver and one compiled tile serve the four
# pairs of real and complex scalars, and the conversions between the scalars
# of the entry points, of the drivers and of the tiles.

"""
    ScalarParts(R, a)

`α` or `β` of a complex tile: the parts of `a` in the real type `R` and
whether `a` is complex. A real scalar multiplies each part once, and a complex
one takes the operations of a complex product (`fma_axpy`, `scale`), so the
kind changes the results. With the kind as a value, one compiled tile serves
the four pairs of real and complex `α` and `β`: it chooses the store of the
kinds once per tile (`gemm_tile_store!`). A branch per stored vector instead
doubled the time of a tile with `kc = 16` on a Xeon W-2145.
"""
struct ScalarParts{R<:AbstractFloat}
    re::R
    im::R
    complex::Bool
end
ScalarParts(::Type{R}, a::Real) where {R} = ScalarParts{R}(R(a), zero(R), false)
ScalarParts(::Type{R}, a::Complex) where {R} = ScalarParts{R}(R(real(a)), R(imag(a)), true)

# α and β in the GEMM and rank-k drivers: of the compute type, or for a complex
# type with a tiled algorithm their parts (`driver_scalar`).
const DriverScalar = Union{Number,ScalarParts}

# `f(α, β)` with the scalars of the kinds of `α` and `β`.
@inline function with_kinds(f, α::ScalarParts, β::ScalarParts)
    a = complex(α.re, α.im)
    b = complex(β.re, β.im)
    if α.complex
        β.complex ? f(a, b) : f(a, β.re)
    else
        β.complex ? f(α.re, b) : f(α.re, β.re)
    end
end

# The scalars of the tile: of the real type itself, and the parts of either
# kind for a complex type (`ScalarParts`).
@inline tile_scalar(::Type{T}, a::T) where {T<:Real} = a
@inline tile_scalar(::Type{Complex{F}}, a::Number) where {F} = ScalarParts(F, a)
@inline tile_scalar(::Type{Complex{F}}, a::ScalarParts{F}) where {F} = a

# The scalars that `gemm!` passes to the drivers of a tiled algorithm: for a
# complex type their parts, so that the drivers compile once for the four
# pairs of real and complex `α` and `β`, as the tiles do; the scalars
# themselves otherwise.
@inline driver_scalar(::Union{Unpacked,Packed,BySize,WidenedTiled}, ::Type{T},
                       a::Number) where {T<:Complex} = ScalarParts(real(T), a)
@inline driver_scalar(::Algorithm, ::Type, a::Number) = a

# Whether α multiplies nothing: a real 1, or a complex 1 + 0im, as `isone`
# decides in the reference kernel.
@inline alpha_one(α::Real) = exact_one(α)
@inline alpha_one(α::ScalarParts) = exact_one(α.re) && exact_zero(α.im)
