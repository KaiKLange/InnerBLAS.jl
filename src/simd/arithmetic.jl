# Arithmetic on vectors in the orders of the scalar functions of
# src/arithmetic.jl, lane by lane: the products of the reference kernels on
# interleaved and on split complex components, the forms of the products of
# a register tile, the scaling and the update of an output, and the division
# by a complex diagonal element.

"""
    split_fma(conj, sr, si, ar, ai, br, bi) -> (sr, si)

The split complex multiply-add `s + op(a) b` on vectors of real and imaginary
parts, lane by lane, where `op(a)` is `conj(a)` if `conj` is `Val(true)` and
`a` otherwise. The operations are those of the scalar `fma_dot`, in the same
order, so each lane gives the bits of the reference kernel's update:

    sr = fma(∓ai, bi, fma(ar, br, sr))
    si = fma(±ai, br, fma(ar, bi, si))

with the upper signs for `a` and the lower ones for `conj(a)`: the form
`TileProduct{conj,false,false}` of `tile_fma`, which states the order once.
"""
@inline split_fma(::Val{C}, sr::V, si::V, ar::V, ai::V, br::V, bi::V) where {C,V<:Vec} =
    tile_fma(TileProduct{C,false,false}(), sr, si, ar, ai, br, bi)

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

"""
    TileProduct{CV,CU,SWAP}()

The form of the products of a complex register tile. `CV` conjugates the
vector operand, the panel `a` whose columns the tile loads as vectors, and
`CU` the broadcast operand, the panel `b` whose elements it broadcasts. With
`SWAP` the broadcast operand is the first factor of the reference kernel's
products and the vector operand the second, as when a driver computes
`transpose(C) = B*A`: the imaginary part of a product adds its two real
products in the order of the factors (`fma_dot`), so the order changes the
bits. Each form is a separate compiled tile. A real tile ignores the form: a
real product is the same in either order, and conjugation does not change it.
"""
struct TileProduct{CV,CU,SWAP} end

# `s + x*y` for the vector operand `v` and the broadcast operand `u`, with
# `x = v` and `y = u`, or the converse with `SWAP`, each conjugated as the form
# states: the operations of `fma_dot(s, x, y)`. A conjugation negates the
# imaginary part of its operand, and so the products that contain it; the
# negation is exact, so the products are those of the reference kernel,
# which conjugates before the product.
@inline function tile_fma(::TileProduct{CV,CU,SWAP}, sr::V, si::V, vr::V, vi::V, ur::V,
                          ui::V) where {CV,CU,SWAP,V<:Vec}
    sr = signed_fma(Val(CV == CU), vi, ui, fma(vr, ur, sr))
    if SWAP
        si = signed_fma(Val(CU), vr, ui, signed_fma(Val(CV), vi, ur, si))
    else
        si = signed_fma(Val(CV), vi, ur, signed_fma(Val(CU), vr, ui, si))
    end
    return (sr, si)
end
# The same for one element `s + x*y` of the vector operand `v` and the
# broadcast operand `u`: the operations of a lane of `tile_fma`.
@inline function form_dot(::TileProduct{CV,CU,SWAP}, s, v, u) where {CV,CU,SWAP}
    x = CV ? conj(v) : v
    y = CU ? conj(u) : u
    return SWAP ? fma_dot(s, y, x) : fma_dot(s, x, y)
end
# `fma(-x, y, s)` with `Val(true)` and `fma(x, y, s)` otherwise.
@inline signed_fma(::Val{N}, x::V, y::V, s::V) where {N,V<:Vec} =
    N ? fma(-x, y, s) : fma(x, y, s)
# The form with the roles of the operands exchanged: the broadcast operand
# becomes the vector operand and the converse, with their conjugations, and
# the order of the factors is kept, so that each element receives the
# operations of the original form (the row solves of `trsm!`).
@inline exchanged(::TileProduct{CV,CU,SWAP}) where {CV,CU,SWAP} = TileProduct{CU,CV,!SWAP}()

# `scale(β, y)` and `fma_axpy(α, x, y)` on vectors of real and imaginary
# parts, lane by lane, in the orders of the scalar functions.
@inline split_scale(β::Real, yr::V, yi::V) where {V<:Vec} = (V(β) * yr, V(β) * yi)
@inline function split_scale(β::Complex, yr::V, yi::V) where {V<:Vec}
    βr, βi = V(real(β)), V(imag(β))
    return (fma(-βi, yi, βr * yr), fma(βi, yr, βr * yi))
end
@inline split_axpy(α::Real, xr::V, xi::V, yr::V, yi::V) where {V<:Vec} =
    (fma(V(α), xr, yr), fma(V(α), xi, yi))
@inline function split_axpy(α::Complex, xr::V, xi::V, yr::V, yi::V) where {V<:Vec}
    αr, αi = V(real(α)), V(imag(α))
    return (fma(αr, xr, fma(-αi, xi, yr)), fma(αr, xi, fma(αi, xr, yi)))
end

"""
    finish(α, β, acc, load)

The output finish of the products and updates: `fma_axpy(α, acc, scale(β, y))`
with `-0.0` in place of `β*y` when `β == 0`, so that `y` is not read
(doc/design.md, section 2). `acc` is a vector of real elements, a
pair of vectors of real and imaginary parts, or one element, and the result
has its form. `load` is a loader of the piece of `y` that the result
replaces, which `finish` calls only for a nonzero `β`: a [`LayoutLoad`](@ref),
a [`MaskedLoad`](@ref), a [`PointerLoad`](@ref) or an [`ElementLoad`](@ref).
The decision on `β` precedes every load, and the constant of a zero `β` is
selected per real component, never against a loaded composite value.
"""
@inline function finish(α::Real, β::Real, acc::V, load) where {V<:Vec}
    t = exact_zero(β) ? V(-zero(eltype(V))) : V(β) * load_vector(load, V)
    return fma(V(α), acc, t)
end
@inline function finish(α::Number, β::Number, (sr, si)::Tuple{V,V}, load) where {V<:Vec}
    if exact_zero(β)
        tr = ti = V(-zero(eltype(V)))
    else
        tr, ti = split_scale(β, load_parts(load, V)...)
    end
    return split_axpy(α, sr, si, tr, ti)
end
@inline function finish(α::Number, β::Number, s::Real, load)
    t = exact_zero(β) ? -zero(s) : scale(β, widen_to(typeof(s), load_element(load)))
    return fma_axpy(α, s, t)
end
@inline function finish(α::Number, β::Number, s::Complex, load)
    R = real(typeof(s))
    if exact_zero(β)
        tr = ti = -zero(R)
    else
        tr, ti = reim(scale(β, widen_to(R, load_element(load))))
    end
    return fma_axpy(α, s, complex(tr, ti))
end

"""
    LayoutLoad(layout, y, i)
    MaskedLoad(p, mask)
    PointerLoad(p)
    ElementLoad(y, k)

The loaders of the piece of an output that [`finish`](@ref) replaces, called
only for a nonzero `β`: the elements `y[i], ...` by their layout (`vget`,
`sget`), the lanes of `mask` at the pointer `p` by a masked vector load (for
parts, `p` and `mask` address the real components), the vector or the
element at `p`, and the element `y[k]`. A loader is an immutable value, so
that a generated store creates no closure. A vector loader converts the
lanes to the vector type it is asked for (`lanes`), and `finish` converts
an element to the type of its result (`widen_to`).
"""
struct LayoutLoad{L<:Layout,Y}
    layout::L
    y::Y
    i::Int
end
@inline load_vector(l::LayoutLoad, ::Type{V}) where {V<:Vec} = vget(l.layout, V, l.y, l.i)
@inline load_parts(l::LayoutLoad, ::Type{V}) where {V<:Vec} = sget(l.layout, V, l.y, l.i)
struct MaskedLoad{P<:Ptr,M<:Vec}
    p::P
    mask::M
end
@inline load_vector(l::MaskedLoad, ::Type{Vec{N,F}}) where {N,F} =
    load_lanes(Vec{N,F}, l.p, l.mask)
@inline load_parts(l::MaskedLoad, ::Type{Vec{W,R}}) where {W,R} =
    deinterleave(lanes(Vec{2W,R}, vload(Vec{2W,eltype(l.p)}, l.p, l.mask)))
struct PointerLoad{P<:Ptr}
    p::P
end
@inline load_vector(l::PointerLoad, ::Type{Vec{N,F}}) where {N,F} =
    load_lanes(Vec{N,F}, l.p)
@inline load_element(l::PointerLoad) = unsafe_load(l.p)
struct ElementLoad{Y}
    y::Y
    k::Int
end
@inline load_element(l::ElementLoad) = l.y[l.k]

# The conjugate of a diagonal element of the vector operand when the form
# conjugates it, and of the broadcast operand when it conjugates that one.
@inline vector_conj(::TileProduct{CV}, a) where {CV} = CV ? conj(a) : a
@inline broadcast_conj(::TileProduct{CV,CU}, a) where {CV,CU} = CU ? conj(a) : a

# The vectors of parts (tr, ti) divided by the complex `a` as `divide` divides
# each element: the branch of Smith's algorithm, the ratio and the
# denominator are those of the scalar `a`, the rest is done by lanes.
@inline left_divide(tr::V, ti::V, a::Complex) where {V<:Vec} =
    first(divide_parts(V, (tr,), (ti,), a))

# The R vectors of parts (tr, ti) divided by the complex `a` as `divide`
# divides each element: the branch of Smith's algorithm and the ratio and
# denominator are those of the scalar `a`, and the rest is done by lanes.
# As in `divide`, the second case negates the operands of the `fma`, not
# its result.
@inline function divide_parts(::Type{V}, trs::Tuple, tis::Tuple, a::Complex) where {V<:Vec}
    ar, ai = reim(a)
    s = abs(ar) >= abs(ai)
    c, d = s ? (ar, ai) : (ai, ar)
    r = d / c
    e = V(fma(d, r, c))
    rv = V(r)
    # Without `@inline`, Julia can compile the closure as a separate function
    # in the complex TRSM tiles, which then call it once per vector.
    return tuple_map(trs, tis) do tr, ti
        @inline
        p, q = s ? (tr, ti) : (ti, tr)
        return (fma(q, rv, p) / e, fma(s ? -p : p, rv, s ? q : -q) / e)
    end
end
