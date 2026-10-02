# The Vectorized kernel of `dotc`, `dotu` and `dot`.
#
# Evaluation (theory, algorithm "Dot product with A vector accumulators"):
#
# 1. `U` vector accumulators of `W` lanes start at zero. Each main-loop
#    iteration adds `U` consecutive vectors of products, vector `u` to
#    accumulator `u`, lane by lane with `fma`.
# 2. The remaining full vectors, fewer than `U`, go to accumulators 1, 2, ...
#    in order.
# 3. The accumulators are summed by `tree_sum`, a fixed balanced tree, and the
#    lanes of the result by `hsum`, a fixed balanced tree of shuffles.
# 4. The tail of fewer than `W` elements is accumulated serially into a scalar
#    `t` from zero, as in the reference kernel, and the result is `s + t`.
#
# For a complex type each accumulator is a pair of vectors of real and
# imaginary parts, updated by `split_fma`, the reference kernel's operations
# lane by lane, and the result is `complex(s_re, s_im) + t`.
#
# Rounding depth, with `k = ⌈n/(U W)⌉`: a term in an accumulator is rounded by
# at most `k` fmas of its lane (`2k` for a complex type, two per product), then
# by `⌈log₂ U⌉` additions of the accumulator tree, `log₂ W` of the lane tree
# and the final addition. A tail term is rounded by at most `W - 1` fmas
# (`2(W - 1)`) and the final addition. So
#
#     D = max(k + ⌈log₂ U⌉ + log₂ W + 1, W)             for a real type,
#     D = max(2k + ⌈log₂ U⌉ + log₂ W + 1, 2W - 1)       for a complex type.
#
# The underflow weight is that of the reference kernel: every fma can
# underflow once, and additions in the subnormal range are exact.

# The defaults: vectors of 64 bytes, four accumulators for a real and one for
# a complex type. The rule: the accumulators and the operands of one iteration
# take at most 384 bytes, three quarters of the 512 bytes of vector registers
# of both 128-bit NEON and AVX2, leaving room for temporaries. A real
# iteration holds 4 accumulators and 2 operands of 64 bytes; a complex one 2
# accumulators (real and imaginary parts) and 4 operands. With two complex
# accumulators the M1 code spills. On NEON the real default keeps 16
# independent chains of 2 lanes, and the complex one 8 chains of two
# dependent fmas per part.
function default_algorithm(::DotKernel, x::AbstractVector{T},
                           y::AbstractVector{T}) where {T<:BlasFloat}
    return Vectorized{default_width(T),T <: Complex ? 1 : 4}()
end

function dot_kernel(::Vectorized{W,U}, lay::Layout, flag::Union{Trans,ConjTrans},
                    x::AbstractVector{T}, y::AbstractVector, n::Int) where {W,U,T}
    check_vectorized(:dot, x, y)
    check_vectorized_length(:dot, n)
    if lay isa NonUnitStride
        X = Strided(x)
        Y = Strided(y)
        T <: Real && n >= 2W && abs(X.s) == 2 && abs(Y.s) == 2 &&
            return GC.@preserve x y stride_two_dot(Val(W), Val(U), flag, X, Y, n)
        return GC.@preserve x y vdot(Val(W), Val(U), lay, flag, X, Y, n)
    end
    return vdot(Val(W), Val(U), lay, flag, x, y, n)
end

# Not inlined, and the arrays are preserved here: a `GC.@preserve` in the
# caller would give every call a GC frame.
@noinline function realigned_dot(::Val{W}, ::Val{U}, flag, x::AbstractVector{T},
                                 y::AbstractVector{T}, n::Int) where {W,U,T}
    O = lane_offset(x, W * sizeof(T))
    step = sizeof(T) ÷ sizeof(real(T))
    GC.@preserve x y begin
        return offset_dispatch(@inline(o -> vdot(Val(W), Val(U), UnitStride(), flag,
                                                 Realigned{T,offset_value(o)}(x, n),
                                                 Realigned{T,offset_value(o)}(y, n), n)),
                               O, Val(W * step), Val(step))
    end
end

# Real vectors of strides ±2 from 2W elements on load their vectors as
# `StrideTwo`; the lanes are the same. On a Xeon W-2145 this took 0.15-0.55 of
# the time for Float32 and 0.38-0.65 for Float64 from 64 elements on (0.32-0.62
# and about 1.0 with AVX2 code). Not inlined, so that the code of other strided
# calls stays as it was.
@noinline function stride_two_dot(::Val{W}, ::Val{U}, flag, x::Strided{T}, y::Strided{T},
                                  n::Int) where {W,U,T}
    lay = NonUnitStride()
    if x.s > 0
        y.s > 0 && return vdot(Val(W), Val(U), lay, flag, StrideTwo{T,true}(x.p),
                               StrideTwo{T,true}(y.p), n)
        return vdot(Val(W), Val(U), lay, flag, StrideTwo{T,true}(x.p),
                    StrideTwo{T,false}(y.p), n)
    end
    y.s > 0 && return vdot(Val(W), Val(U), lay, flag, StrideTwo{T,false}(x.p),
                           StrideTwo{T,true}(y.p), n)
    return vdot(Val(W), Val(U), lay, flag, StrideTwo{T,false}(x.p),
                StrideTwo{T,false}(y.p), n)
end

# Operands loaded realigned (`Realigned`, the same lane offset for both):
# the first block of U vectors unaligned, then blocks whose vectors come
# from one aligned load each (`realigned_vectors`) up to `main_length`, then
# the plain loop from there, so that every vector goes to the accumulator it
# goes to with unaligned loads. Real and complex types.
function vdot(::Val{W}, ::Val{U}, lay::UnitStride, flag, x::Realigned{T,O},
              y::Realigned{T,O}, n::Int) where {W,U,T,O}
    R = real(T)
    V = raw_type(Val(W), T)
    accs = dot_zero(Val(W), Val(U), T)
    xu = unaligned(x)
    yu = unaligned(y)
    i = 1
    nm = main_length(x, n, W)
    if U * W <= n
        accs = dot_block(flag, accs, lay, xu, yu, i, typemax(Int))
        i += U * W
    end
    if i + U * W - 1 <= nm
        px = aligned_block(V, x, i)
        py = aligned_block(V, y, i)
        while i + U * W - 1 <= nm
            xs, px = realigned_vectors(V, x, i, px, Val(U))
            ys, py = realigned_vectors(V, y, i, py, Val(U))
            accs = dot_vectors(flag, accs, xs, ys)
            i += U * W
        end
    end
    return vdot_from(Val(W), Val(U), lay, flag, xu, yu, n, accs, i)
end
@inline dot_zero(::Val{W}, ::Val{U}, ::Type{T}) where {W,U,T<:Real} =
    ntuple(_ -> zero(Vec{W,T}), Val(U))
@inline dot_zero(::Val{W}, ::Val{U}, ::Type{Complex{R}}) where {W,U,R} =
    (ntuple(_ -> zero(Vec{W,R}), Val(U)), ntuple(_ -> zero(Vec{W,R}), Val(U)))
@inline dot_block(flag, accs::Tuple{Vec,Vararg{Vec}}, lay, x, y, i, n) =
    dot_block(accs, lay, x, y, i, n)
@inline dot_block(flag, accs::Tuple{Tuple,Tuple}, lay, x, y, i, n) =
    dot_block(Val(flag isa ConjTrans), accs[1], accs[2], lay, x, y, i, n)
# The accumulators updated by the U vectors of x and of y, real vectors
# directly and complex components split as `sget` does.
@inline function dot_vectors(flag, accs::Tuple{V,Vararg{V}}, xs::Tuple{V,Vararg{V}},
                             ys::Tuple{V,Vararg{V}}) where {V<:Vec}
    return ntuple(@inline(u -> fma(xs[u], ys[u], accs[u])), Val(length(accs)))
end
@inline function dot_vectors(flag, accs::Tuple{Tuple,Tuple}, xs::Tuple{V,Vararg{V}},
                             ys::Tuple{V,Vararg{V}}) where {V<:Vec}
    res, ims = accs
    conj_x = Val(flag isa ConjTrans)
    pairs = ntuple(@inline(u -> split_fma(conj_x, res[u], ims[u], deinterleave(xs[u])...,
                                          deinterleave(ys[u])...)), Val(length(xs)))
    return (map(first, pairs), map(last, pairs))
end

# Misaligned unit-stride operands of REALIGN_BYTES and more with the same
# lane offset are loaded realigned. The test is here and not in
# `dot_kernel`, whose code, and that of the entry point into which it is
# inlined, then stay as they were.
@inline function takes_realigned(lay::Layout, ::Val{W}, x, y, n::Int) where {W}
    lay isa UnitStride && x isa AbstractVector && y isa AbstractVector || return false
    bytes = W * sizeof(eltype(x))
    return realigns(x, n, bytes) && lane_offset(x, bytes) == lane_offset(y, bytes)
end

function vdot(::Val{W}, ::Val{U}, lay::Layout, flag, x::VecLike{T},
              y::VecLike{T}, n::Int) where {W,U,T<:Real}
    takes_realigned(lay, Val(W), x, y, n) &&
        return realigned_dot(Val(W), Val(U), flag, x, y, n)
    V = Vec{W,T}
    return vdot_from(Val(W), Val(U), lay, flag, x, y, n, ntuple(_ -> zero(V), Val(U)), 1)
end
# The loop from index i with the accumulators accs, inlined into the
# methods above, so that each holds its loops.
@inline function vdot_from(::Val{W}, ::Val{U}, lay::Layout, flag, x::VecLike{T},
                           y::VecLike{T}, n::Int, accs::Tuple, i::Int) where {W,U,T<:Real}
    @inbounds begin
        while i + U * W - 1 <= n
            accs = dot_block(accs, lay, x, y, i, typemax(Int))
            i += U * W
        end
        # Fewer than U full vectors remain: accumulator u takes the one at
        # i + (u - 1) W if it exists.
        accs = dot_block(accs, lay, x, y, i, n)
        i += W * ((n - i + 1) ÷ W)
        s = hsum(tree_sum(accs))
        t = zero(T)
        while i <= n
            t = fma(x[i], y[i], t)
            i += 1
        end
    end
    return s + t
end

function vdot(::Val{W}, ::Val{U}, lay::Layout, flag, x::VecLike{T},
              y::VecLike{T}, n::Int) where {W,U,T<:Complex}
    takes_realigned(lay, Val(W), x, y, n) &&
        return realigned_dot(Val(W), Val(U), flag, x, y, n)
    V = Vec{W,real(T)}
    zeros = ntuple(_ -> zero(V), Val(U))
    return vdot_from(Val(W), Val(U), lay, flag, x, y, n, (zeros, zeros), 1)
end
@inline function vdot_from(::Val{W}, ::Val{U}, lay::Layout, flag, x::VecLike{T},
                           y::VecLike{T}, n::Int, accs::Tuple{Tuple,Tuple},
                           i::Int) where {W,U,T<:Complex}
    conj_x = Val(flag isa ConjTrans)
    res, ims = accs
    @inbounds begin
        while i + U * W - 1 <= n
            res, ims = dot_block(conj_x, res, ims, lay, x, y, i, typemax(Int))
            i += U * W
        end
        res, ims = dot_block(conj_x, res, ims, lay, x, y, i, n)
        i += W * ((n - i + 1) ÷ W)
        s = complex(hsum(tree_sum(res)), hsum(tree_sum(ims)))
        t = zero(T)
        while i <= n
            t = fma_dot(t, op_conj(flag, x[i]), y[i])
            i += 1
        end
    end
    return s + t
end

# Add the vectors at i, i + W, ..., i + (U - 1) W to accumulators 1, ..., U,
# each vector only if all its elements are within 1:n. The main loop passes
# n = typemax(Int), for which the compiler removes the tests. The accumulator
# index of each vector is known at compile time, and the loop index is an
# argument, so that the accumulators stay in registers.
@inline function dot_block(accs::Tuple{V,Vararg{V}}, lay::Layout, x, y, i::Int,
                           n::Int) where {W,T,V<:Vec{W,T}}
    return ntuple(@inline(u -> dot_step(accs[u], lay, x, y, i + (u - 1) * W, n)),
                  Val(length(accs)))
end
@inline function dot_block(conj_x::Val, res::Tuple{V,Vararg{V}}, ims::Tuple{V,Vararg{V}},
                           lay::Layout, x, y, i::Int, n::Int) where {W,R,V<:Vec{W,R}}
    pairs = ntuple(@inline(u -> dot_step(conj_x, res[u], ims[u], lay, x, y,
                                         i + (u - 1) * W, n)),
                   Val(length(res)))
    return (map(first, pairs), map(last, pairs))
end

# One accumulator's update by the vector at j, if it lies within 1:n. Named and
# inlined, so that the loop keeps its accumulators in registers.
@inline function dot_step(acc::V, lay::Layout, x, y, j::Int, n::Int) where {W,T,V<:Vec{W,T}}
    j + W - 1 <= n || return acc
    return fma(vget(lay, V, x, j), vget(lay, V, y, j), acc)
end
@inline function dot_step(conj_x::Val, re::V, im::V, lay::Layout, x, y, j::Int,
                          n::Int) where {W,R,V<:Vec{W,R}}
    j + W - 1 <= n || return (re, im)
    ar, ai = sget(lay, V, x, j)
    br, bi = sget(lay, V, y, j)
    return split_fma(conj_x, re, im, ar, ai, br, bi)
end

function rounding_depth(::DotKernel, ::Vectorized{W,U}, ::Type{T},
                        n::Integer) where {W,U,T<:Number}
    check_dims(n)
    n == 0 && return 0
    k = cld(Int(n), U * W)
    trees = (U == 1 ? 0 : ceil(Int, log2(U))) + trailing_zeros(W) + 1
    return T <: Complex ? max(2k + trees, 2W - 1) : max(k + trees, W)
end

underflow_weight(f::DotKernel, ::Vectorized, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)
