# Isolated axpy! prototype for the level 1 measurements on Apple Silicon.
# Include this file from a Julia process using this repository's environment,
# then pass RawAxpyPrototype.RawAxpy{W,U}() to InnerBLAS.axpy!. The existing
# Reference and Vectorized methods are unchanged.
#
# The arrays, scalars, W and U are explicit inputs. The prototype uses the
# public entry point's checks and conversions, the existing layout selection,
# and the same scalar tail and non-unit-stride loop as Vectorized. Only the
# representation of the SIMD arithmetic changes: complex components stay in
# interleaved storage order. Compare outputs with Reference before timing.
module RawAxpyPrototype

import InnerBLAS
using SIMD: Vec, shufflevector

const IB = InnerBLAS

export RawAxpy

"""
    RawAxpy{W,U}() <: InnerBLAS.Algorithm

An axpy! measurement prototype with W elements per vector and U vectors per
iteration. It keeps real and imaginary components interleaved and performs
the same arithmetic as Vectorized, in the same order for each component.
"""
struct RawAxpy{W,U} <: IB.Algorithm
    function RawAxpy{W,U}() where {W,U}
        IB.Vectorized{W,U}()
        return new{W,U}()
    end
end

function IB.check_algorithm(kernel::Symbol, alg::RawAxpy, arrays::AbstractArray...)
    kernel === :axpy! || IB.throw_algorithm(kernel, alg)
    return IB.check_vectorized(kernel, arrays...)
end

function IB.axpy_kernel!(::RawAxpy{W,U}, lay::IB.Layout, α::Number,
                         x::AbstractVector, y::AbstractVector, n::Int) where {W,U}
    IB.check_vectorized(:axpy!, x, y)
    IB.check_vectorized_length(:axpy!, n)
    shape = IB.element_loop(lay, IB.Vectorized{W,U}())
    GC.@preserve x y raw_axpy_loop!(shape, lay, α, IB.address(lay, x),
                                    IB.address(lay, y), n)
    return y
end

@inline function raw_axpy_loop!(alg::IB.Vectorized, lay::IB.Layout, α::Number,
                                x, y, n::Int)
    IB.foreach_vector(@inline((w, i) -> raw_axpy_step!(lay, w, α, x, y, i)), alg, n)
    return nothing
end

@inline function raw_axpy_step!(lay::IB.Layout, ::Val{W}, α::Number,
                                x, y, i::Int) where {W}
    if W == 1
        @inbounds y[i] = IB.fma_axpy(α, x[i], y[i])
    else
        xv = IB.rget(lay, Val(W), x, i)
        yv = IB.rget(lay, Val(W), y, i)
        IB.rput!(lay, y, i, raw_axpy(α, xv, yv))
    end
    return nothing
end

@inline raw_axpy(α::Real, xv::V, yv::V) where {V<:Vec} = fma(V(α), xv, yv)

@inline function raw_axpy(α::Complex, xv::V, yv::V) where {V<:Vec}
    ar = V(real(α))
    ai = imaginary_coefficients(V, α)
    # Each pair is (xr, xi). Add (-αi*xi, αi*xr) first, then
    # (αr*xr, αr*xi), with one explicit fma for each addition.
    return fma(ar, xv, fma(ai, swap_pairs(xv), yv))
end

@inline function imaginary_coefficients(::Type{Vec{N,R}}, α::Complex) where {N,R}
    ai = R(imag(α))
    nai = -ai
    return Vec{N,R}(ntuple(j -> isodd(j) ? nai : ai, Val(N)))
end

@generated function swap_pairs(v::Vec{N,R}) where {N,R}
    order = ntuple(j -> (j - 1) ⊻ 1, N)
    return :(shufflevector(v, Val($order)))
end

end
