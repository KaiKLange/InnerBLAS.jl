# The Vectorized kernel of `dotc`, `dotu` and `dot`.
#
# Evaluation (theory, algorithm "Dot product with U vector accumulators"):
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

# Defaults use 64-byte vectors: four accumulators for real types, two for
# ComplexF64, and one for ComplexF32. The nominal budget is 384 bytes for
# accumulators and operands, leaving room for temporaries in a 512-byte
# register file. ComplexF64 is an explicit exception: two split accumulators
# and two split operands exceed that budget. These values are portable inputs,
# not a register count inferred from the host.
function default_algorithm(::DotKernel, x::AbstractVector{T},
                           y::AbstractVector{T}) where {T<:BlasFloat}
    is_blas_type(T) || return Reference()
    return Vectorized{default_width(T),T === ComplexF64 ? 2 : T <: Complex ? 1 : 4}()
end

# The compute type of the body, `S`, is the type of the result that the
# algorithm gives: the element type of the operands for every default call,
# and `promote_type(F, T)` for `Widened{F}(Vectorized{W,U}())`, whose
# layout is the storage layout of the operands (`kernel_layout`). The
# vectors hold its real type; the loads convert the lanes to it (`lanes`)
# and the tails each element (`widen_to`).
function dot_kernel(alg::Vectorized{W,U}, lay::Layout, flag::Union{Trans,ConjTrans},
                    x::AbstractVector, y::AbstractVector, n::Int) where {W,U}
    check_vectorized(:dot, x, y)
    return dot_vectorized(Val(W), Val(U), lay, flag, dot_result_type(alg, x, y), x, y, n)
end
function dot_kernel(alg::Widened{F,Vectorized{W,U}}, lay::Layout, flag::Union{Trans,ConjTrans},
                    x::AbstractVector, y::AbstractVector, n::Int) where {F,W,U}
    S = dot_result_type(alg, x, y)
    check_vectorized(:dot, S, x, y)
    return dot_vectorized(Val(W), Val(U), lay, flag, S, x, y, n)
end
@inline function dot_vectorized(::Val{W}, ::Val{U}, lay::Layout, flag::Union{Trans,ConjTrans},
                                ::Type{S}, x::AbstractVector{T}, y::AbstractVector,
                                n::Int) where {W,U,S,T}
    check_vectorized_length(:dot, n)
    n < W && return dot_short(flag, S, x, y, n)
    if lay isa NonUnitStride
        X = Strided(x)
        Y = Strided(y)
        T <: Real && n >= 2W && abs(X.s) == 2 && abs(Y.s) == 2 &&
            return GC.@preserve x y stride_two_dot(Val(W), Val(U), flag, S, X, Y, n)
        return GC.@preserve x y vdot(Val(W), Val(U), lay, flag, S, X, Y, n)
    end
    return vdot(Val(W), Val(U), lay, flag, S, x, y, n)
end

# Not inlined, and the arrays are preserved here: a `GC.@preserve` in the
# caller would give every call a GC frame.
@noinline function realigned_dot(::Val{W}, ::Val{U}, flag, ::Type{S}, x::AbstractVector{T},
                                 y::AbstractVector{T}, n::Int) where {W,U,S,T<:Real}
    bytes = realign_unit(Val(W), T)
    O = lane_offset(x, bytes)
    GC.@preserve x y begin
        return offset_dispatch(@inline(o -> vdot(Val(W), Val(U), UnitStride(), flag, S,
                                                 Realigned{T,offset_value(o)}(x),
                                                 Realigned{T,offset_value(o)}(y), n)),
                               O, Val(bytes ÷ sizeof(T)))
    end
end

# Real vectors of strides ±2 use StrideTwo from 2W elements onward, preserving
# lane grouping. Keep this path out of line to isolate its generated code from
# other strided calls.
@noinline function stride_two_dot(::Val{W}, ::Val{U}, flag, ::Type{S}, x::Strided{T},
                                  y::Strided{T}, n::Int) where {W,U,S,T}
    lay = NonUnitStride()
    if x.s > 0
        y.s > 0 && return vdot(Val(W), Val(U), lay, flag, S, StrideTwo{T,true}(x.p),
                               StrideTwo{T,true}(y.p), n)
        return vdot(Val(W), Val(U), lay, flag, S, StrideTwo{T,true}(x.p),
                    StrideTwo{T,false}(y.p), n)
    end
    y.s > 0 && return vdot(Val(W), Val(U), lay, flag, S, StrideTwo{T,false}(x.p),
                           StrideTwo{T,true}(y.p), n)
    return vdot(Val(W), Val(U), lay, flag, S, StrideTwo{T,false}(x.p),
                StrideTwo{T,false}(y.p), n)
end

# Real operands loaded realigned (`Realigned`, the same lane offset for
# both): the first block of U vectors unaligned, then blocks whose vectors
# come from one aligned load each (`realigned_fold`) up to `main_length`,
# then the plain loop from there, so that every vector goes to the
# accumulator it goes to with unaligned loads. The aligned loads read the
# element type itself, so the realigned path takes `S === T` only
# (`takes_realigned`).
function vdot(::Val{W}, ::Val{U}, lay::UnitStride, flag, ::Type{S}, x::Realigned{T,O},
              y::Realigned{T,O}, n::Int) where {W,U,S,T<:Real,O}
    V = Vec{W,real(S)}
    accs = ntuple(_ -> zero(V), Val(U))
    xu = unaligned(x)
    yu = unaligned(y)
    i = 1
    nm = main_length(x, n, W)
    if U * W <= n
        accs = dot_block(accs, lay, xu, yu, i, typemax(Int))
        i += U * W
    end
    if i + U * W - 1 <= nm
        px = aligned_block(V, x, i)
        py = aligned_block(V, y, i)
        while i + U * W - 1 <= nm
            accs, px, py = realigned_fold(dot_fold, V, accs, x, y, i, px, py, Val(U),
                                          Val(U))
            i += U * W
        end
    end
    return vdot_from(Val(W), Val(U), lay, flag, S, xu, yu, n, accs, i)
end
# The update of accumulator u by one vector of x and of y, for `realigned_fold`.
@inline dot_fold(accs::Tuple{V,Vararg{V}}, ::Val{u}, xv::V, yv::V) where {V<:Vec,u} =
    tuple_replace(accs, fma(xv, yv, accs[u]), u)

# Misaligned unit-stride real operands of REALIGN_BYTES and more with the
# same lane offset, computed in their element type, are loaded realigned.
# The test is here and not in `dot_kernel`, so that the kernel and its
# inlined entry point do not specialize on the realigned path.
@inline function takes_realigned(lay::Layout, ::Val{W}, ::Type{S}, x, y, n::Int) where {W,S}
    lay isa UnitStride && x isa AbstractVector && y isa AbstractVector || return false
    eltype(x) === S || return false
    bytes = realign_unit(Val(W), S)
    return realigns(x, n, bytes) && lane_offset(x, bytes) == lane_offset(y, bytes)
end

function vdot(::Val{W}, ::Val{U}, lay::Layout, flag, ::Type{S}, x::VecLike{T},
              y::VecLike{T}, n::Int) where {W,U,S,T<:Real}
    takes_realigned(lay, Val(W), S, x, y, n) &&
        return realigned_dot(Val(W), Val(U), flag, S, x, y, n)
    V = Vec{W,S}
    return vdot_from(Val(W), Val(U), lay, flag, S, x, y, n, ntuple(_ -> zero(V), Val(U)), 1)
end
# The loop from index i with the accumulators accs, inlined into the
# methods above, so that each holds its loops.
@inline function vdot_from(::Val{W}, ::Val{U}, lay::Layout, flag, ::Type{S}, x::VecLike{T},
                           y::VecLike{T}, n::Int, accs::Tuple, i::Int) where {W,U,S,T<:Real}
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
    end
    return s + dot_tail(flag, S, x, y, i, n)
end

# Fewer than W elements: the sum of the zero accumulators is +0, and the
# result `+0 + t` of the tail alone. Not inlined, so that the short path
# stays out of line in the callers that inline `dot_vectorized`.
@noinline dot_short(flag, ::Type{S}, x, y, n::Int) where {S} =
    zero(S) + dot_tail(flag, S, x, y, 1, n)

# The serial tail: the products of the elements i:n added in order to zero.
@inline function dot_tail(flag, ::Type{S}, x::VecLike{T}, y::VecLike{T}, i::Int,
                          n::Int) where {S,T<:Real}
    t = zero(S)
    @inbounds while i <= n
        t = fma(widen_to(S, x[i]), widen_to(S, y[i]), t)
        i += 1
    end
    return t
end
@inline function dot_tail(flag, ::Type{S}, x::VecLike{T}, y::VecLike{T}, i::Int,
                          n::Int) where {S,T<:Complex}
    F = real(S)
    t = zero(S)
    @inbounds while i <= n
        t = fma_dot(t, op_conj(flag, widen_to(F, x[i])), widen_to(F, y[i]))
        i += 1
    end
    return t
end

function vdot(::Val{W}, ::Val{U}, lay::Layout, flag, ::Type{S}, x::VecLike{T},
              y::VecLike{T}, n::Int) where {W,U,S,T<:Complex}
    V = Vec{W,real(S)}
    zeros = ntuple(_ -> zero(V), Val(U))
    return vdot_from(Val(W), Val(U), lay, flag, S, x, y, n, (zeros, zeros), 1)
end
@inline function vdot_from(::Val{W}, ::Val{U}, lay::Layout, flag, ::Type{S}, x::VecLike{T},
                           y::VecLike{T}, n::Int, accs::Tuple{Tuple,Tuple},
                           i::Int) where {W,U,S,T<:Complex}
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
    end
    return s + dot_tail(flag, S, x, y, i, n)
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
