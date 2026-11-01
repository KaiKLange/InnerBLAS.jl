# The Vectorized kernel of `axpy_dot!`.
#
# Evaluation: the loop of the Vectorized `dotc` (src/level1/dot_vectorized.jl)
# over `z` and `y`, in which each vector of `y` is first updated by the
# operations of the reference `axpy!`, lane by lane, and stored, and then
# enters the accumulator of the dot product: `U` vector accumulators of `W`
# lanes, a main loop of `U` vectors, the remaining full vectors to
# accumulators 1, 2, ..., the fixed trees `tree_sum` and `hsum`, and a tail
# of fewer than `W` elements, updated and added serially into a scalar from
# zero. With `z === y` the updated vector is also the vector of `z`. Every
# element of `y` has the bits of `axpy!` and the result those of
# `dotc(z, y, Vectorized{W,U}())` on the updated `y`, whose depth and weight
# apply. A complex vector is updated in the split form of `sget`, by the
# operations of `fma_axpy` on its real and imaginary parts, and stored
# interleaved. Unit-stride vectors are stored as vectors; other layouts store
# the lanes one element at a time.
#
# The default is the default of `dotc` (`default_algorithm(axpy_dot!, ...)`),
# so that the default call gives the bits of `axpy!` followed by `dotc` with
# their defaults. On a Xeon W-2145 with AVX-512 code, the fused default took
# 75 to 85 percent of the time of the two calls for real and ComplexF32
# vectors from 64 to 10^6 elements, and 80 to 98 percent for ComplexF64; the
# loop holds `U` accumulators, three operands and the broadcasts of `α`,
# more than the nominal 384 bytes for the real defaults with `U = 4`.

function axpy_dot_kernel!(::Vectorized{W,U}, lay::Layout, same::Val,
                          flag::Union{Trans,ConjTrans}, α::Number, x::AbstractVector,
                          y::AbstractVector, z::AbstractVector, n::Int) where {W,U}
    check_vectorized(:axpy_dot!, x, y, z)
    check_vectorized_length(:axpy_dot!, n)
    GC.@preserve x y z begin
        return axpy_dot_loop!(Val(W), Val(U), lay, same, flag, α, address(lay, x),
                              address(lay, y), address(lay, z), n)
    end
end

# With a head of `0 < h < W` elements, which only `Fast` takes (`Peeled`),
# the elements 1 to h are updated one at a time and enter the first
# accumulator as the vector of elements 1 to W with the other lanes zero
# (`axpy_dot_head`), and the vectors start at element `h + 1`.
@inline function axpy_dot_loop!(::Val{W}, ::Val{U}, lay::Layout, same::Val, flag, α::Real,
                                x::VecLike{T}, y::VecLike{T}, z::VecLike{T}, n::Int,
                                h::Int=0) where {W,U,T<:Real}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    a = V(α)
    i = 1
    if h > 0
        accs = axpy_dot_head(accs, lay, same, α, x, y, z, h)
        i = h + 1
    end
    @inbounds begin
        while i + U * W - 1 <= n
            accs = axpy_dot_block(accs, lay, same, a, x, y, z, i, typemax(Int))
            i += U * W
        end
        # Fewer than U full vectors remain: accumulator u takes the one at
        # i + (u - 1) W if it exists.
        accs = axpy_dot_block(accs, lay, same, a, x, y, z, i, n)
        i += W * ((n - i + 1) ÷ W)
        s = hsum(tree_sum(accs))
        t = zero(T)
        while i <= n
            yi = fma_axpy(α, x[i], y[i])
            y[i] = yi
            t = fma(axpy_dot_z(same, z, yi, i), yi, t)
            i += 1
        end
    end
    return s + t
end
# The vectors at i, i + W, ..., i + (U - 1) W to accumulators 1, ..., U, each
# only if it lies within 1:n; the main loop passes n = typemax(Int). The loop
# index is an argument, so that the accumulators stay in registers.
@inline function axpy_dot_block(accs::Tuple{V,Vararg{V}}, lay::Layout, same::Val, a::V, x, y,
                                z, i::Int, n::Int) where {W,V<:Vec{W}}
    return ntuple(@inline(u -> axpy_dot_step(accs[u], lay, same, a, x, y, z, i + (u - 1) * W,
                                             n)), Val(length(accs)))
end
@inline function axpy_dot_block(conj_z::Val, res::Tuple{V,Vararg{V}}, ims::Tuple{V,Vararg{V}},
                                lay::Layout, same::Val, a, x, y, z, i::Int,
                                n::Int) where {W,V<:Vec{W}}
    pairs = ntuple(@inline(u -> axpy_dot_step(conj_z, res[u], ims[u], lay, same, a, x, y, z,
                                              i + (u - 1) * W, n)), Val(length(res)))
    return (map(first, pairs), map(last, pairs))
end
@inline function axpy_dot_step(acc::V, lay::Layout, same::Val, a::V, x, y, z, j::Int,
                               n::Int) where {W,V<:Vec{W}}
    j + W - 1 <= n || return acc
    yv = fma(a, vget(lay, V, x, j), vget(lay, V, y, j))
    axpy_dot_put!(lay, y, j, yv)
    zv = same isa Val{true} ? yv : vget(lay, V, z, j)
    return fma(zv, yv, acc)
end

@inline function axpy_dot_loop!(::Val{W}, ::Val{U}, lay::Layout, same::Val, flag, α::Number,
                                x::VecLike{T}, y::VecLike{T}, z::VecLike{T}, n::Int,
                                h::Int=0) where {W,U,T<:Complex}
    F = real(T)
    V = Vec{W,F}
    conj_z = Val(flag isa ConjTrans)
    res = ntuple(_ -> zero(V), Val(U))
    ims = ntuple(_ -> zero(V), Val(U))
    a = axpy_dot_scalars(V, α)
    i = 1
    if h > 0
        res, ims = axpy_dot_head(conj_z, res, ims, lay, same, α, x, y, z, h)
        i = h + 1
    end
    @inbounds begin
        while i + U * W - 1 <= n
            res, ims = axpy_dot_block(conj_z, res, ims, lay, same, a, x, y, z, i, typemax(Int))
            i += U * W
        end
        res, ims = axpy_dot_block(conj_z, res, ims, lay, same, a, x, y, z, i, n)
        i += W * ((n - i + 1) ÷ W)
        s = complex(hsum(tree_sum(res)), hsum(tree_sum(ims)))
        t = zero(T)
        while i <= n
            yi = fma_axpy(α, x[i], y[i])
            y[i] = yi
            t = fma_dot(t, op_conj(flag, axpy_dot_z(same, z, yi, i)), yi)
            i += 1
        end
    end
    return s + t
end
@inline function axpy_dot_step(conj_z::Val, re::V, im::V, lay::Layout, same::Val, a, x, y, z,
                               j::Int, n::Int) where {W,V<:Vec{W}}
    j + W - 1 <= n || return (re, im)
    xr, xi = sget(lay, V, x, j)
    yr, yi = sget(lay, V, y, j)
    yr, yi = split_axpy(a, xr, xi, yr, yi)
    axpy_dot_put!(lay, y, j, yr, yi)
    zr, zi = same isa Val{true} ? (yr, yi) : sget(lay, V, z, j)
    return split_fma(conj_z, re, im, zr, zi, yr, yi)
end

# The head of `h` elements: the updates of `axpy!` one at a time, then the
# vectors of the updated `y` and of `z` at element 1 with the lanes after `h`
# zero into the first accumulator. Functions of their own, as `complex_sums`.
@inline function axpy_dot_head(accs::Tuple{V,Vararg{V}}, lay::Layout, same::Val, α, x, y, z,
                               h::Int) where {W,V<:Vec{W}}
    @inbounds for i in 1:h
        y[i] = fma_axpy(α, x[i], y[i])
    end
    keep = head_lanes(Val(W), h)
    yv = vifelse(keep, vget(lay, V, y, 1), zero(V))
    zv = same isa Val{true} ? yv : vifelse(keep, vget(lay, V, z, 1), zero(V))
    return tuple_replace(accs, fma(zv, yv, accs[1]), 1)
end
@inline function axpy_dot_head(conj_z::Val, res::Tuple{V,Vararg{V}}, ims::Tuple{V,Vararg{V}},
                               lay::Layout, same::Val, α, x, y, z, h::Int) where {W,V<:Vec{W}}
    @inbounds for i in 1:h
        y[i] = fma_axpy(α, x[i], y[i])
    end
    keep = head_lanes(Val(W), h)
    sr, si = sget(lay, V, y, 1)
    yr = vifelse(keep, sr, zero(V))
    yi = vifelse(keep, si, zero(V))
    if same isa Val{true}
        zr, zi = yr, yi
    else
        tr, ti = sget(lay, V, z, 1)
        zr = vifelse(keep, tr, zero(V))
        zi = vifelse(keep, ti, zero(V))
    end
    re, im = split_fma(conj_z, res[1], ims[1], zr, zi, yr, yi)
    return (tuple_replace(res, re, 1), tuple_replace(ims, im, 1))
end

# The element of `z` at `i`, or the updated element of `y` when `z` is `y`.
@inline axpy_dot_z(::Val{true}, z, yi, i::Int) = yi
@inline axpy_dot_z(::Val{false}, z, yi, i::Int) = @inbounds z[i]

# The broadcasts of `α` for the split complex update: the real `α`, or its
# real part, its negated imaginary part and its imaginary part.
@inline axpy_dot_scalars(::Type{V}, α::Real) where {V<:Vec} = V(α)
@inline axpy_dot_scalars(::Type{V}, α::Complex) where {V<:Vec} =
    (V(real(α)), V(-imag(α)), V(imag(α)))

# The update `α*x + y` on vectors of real and imaginary parts, by the
# operations of `fma_axpy` lane by lane.
@inline split_axpy(a::V, xr::V, xi::V, yr::V, yi::V) where {V<:Vec} =
    (fma(a, xr, yr), fma(a, xi, yi))
@inline function split_axpy((ar, nai, ai)::NTuple{3,V}, xr::V, xi::V, yr::V,
                            yi::V) where {V<:Vec}
    return (fma(ar, xr, fma(nai, xi, yr)), fma(ar, xi, fma(ai, xr, yi)))
end

# The store of an updated vector: a vector store for unit stride, the lanes
# one element at a time otherwise.
@inline axpy_dot_put!(lay::UnitStride, y, j::Int, v::Vec) = vput!(lay, y, j, v)
@inline function axpy_dot_put!(::Layout, y, j::Int, v::Vec{W}) where {W}
    for k in 1:W
        @inbounds y[j + k - 1] = v[k]
    end
    return nothing
end
@inline axpy_dot_put!(lay::UnitStride, y, j::Int, re::Vec, im::Vec) = sput!(lay, y, j, re, im)
@inline function axpy_dot_put!(::Layout, y, j::Int, re::Vec{W}, im::Vec{W}) where {W}
    for k in 1:W
        @inbounds y[j + k - 1] = complex(re[k], im[k])
    end
    return nothing
end
