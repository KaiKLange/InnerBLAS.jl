# The 'T' and 'C' forms of the Vectorized `gemv!`: a dot per column.

# The 'T' and 'C' forms: groups of U columns of the stored matrix, then
# groups of halving width. The stored matrix has m rows, the length of x, and n
# columns, the length of y.
@inline function gemv_t!(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, flag::OpFlag,
                         α::Number, A, x, β::Number, y, m::Int, n::Int) where {W,U,S}
    gemv_t_groups!(Val(W), Val(U), lay, S, flag, α, A, x, β, y, m, n, 1)
    return nothing
end

# Groups of C columns from column j, then groups of C ÷ 2, and so on to single
# columns: the columns left after the groups of U take few groups of
# independent chains rather than one each.
@inline function gemv_t_groups!(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag,
                                α::Number, A, x, β::Number, y, m::Int, n::Int,
                                j::Int) where {W,C,S}
    while j + C - 1 <= n
        gemv_t_group!(Val(W), Val(C), lay, S, flag, α, A, x, β, y, m, j)
        j += C
    end
    C > 1 && gemv_t_groups!(Val(W), Val(C ÷ 2), lay, S, flag, α, A, x, β, y, m, n, j)
    return nothing
end

# Columns j, ..., j + C - 1: the inner product of each with x (`gemv_t_sums`),
# then the store.
@inline function gemv_t_group!(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag,
                               α::Number, A, x, β::Number, y, m::Int,
                               j::Int) where {W,C,S}
    sums = gemv_t_sums(Val(W), Val(C), lay, S, flag, A, x, m, j)
    @inbounds for c in 1:C
        y[j + c - 1] = finish(α, β, sums[c], ElementLoad(y, j + c - 1))
    end
    return nothing
end

# The inner products of the columns j, ..., j + C - 1 of the m rows of A with
# x, conjugated for 'C': each by one vector accumulator and a scalar tail, as
# `vdot` with U = 1, the lanes summed by `hsum` and the tail, accumulated from
# zero, added to that sum.
@inline function gemv_t_sums(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag, A,
                             x::VecLike{<:Real}, m::Int, j::Int) where {W,C,S}
    V = Vec{W,S}
    accs = ntuple(_ -> zero(V), Val(C))
    i = 1
    @inbounds begin
        while i + W - 1 <= m
            accs = gemv_t_step(accs, lay, A, vget(lay, V, x, i), i, j)
            i += W
        end
        sums = map(hsum, accs)
        tails = ntuple(_ -> zero(S), Val(C))
        while i <= m
            tails = gemv_t_tail(tails, A, widen_to(S, x[i]), i, j)
            i += 1
        end
    end
    return map(+, sums, tails)
end
@inline function gemv_t_step(accs::NTuple{C,V}, lay::Layout, A, xv::V, i::Int,
                             j::Int) where {C,V<:Vec}
    return ntuple(@inline(c -> fma(aget(lay, V, A, i, j + c - 1), xv, accs[c])), Val(C))
end
@inline function gemv_t_tail(tails::NTuple{C,T}, A, xi::T, i::Int, j::Int) where {C,T}
    return ntuple(@inline(c -> fma(widen_to(T, @inbounds(A[i, j + c - 1])), xi, tails[c])),
                  Val(C))
end
@inline function gemv_t_sums(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag, A,
                             x::VecLike{<:Complex}, m::Int, j::Int) where {W,C,S}
    F = real(S)
    V = Vec{W,F}
    conj_a = Val(flag isa ConjTrans)
    res = ntuple(_ -> zero(V), Val(C))
    ims = ntuple(_ -> zero(V), Val(C))
    i = 1
    @inbounds begin
        while i + W - 1 <= m
            xr, xi = sget(lay, V, x, i)
            res, ims = gemv_t_step(conj_a, res, ims, lay, A, xr, xi, i, j)
            i += W
        end
        sums = complex_sums(res, ims)
        tails = ntuple(_ -> zero(S), Val(C))
        while i <= m
            tails = gemv_t_tail(flag, tails, A, widen_to(F, x[i]), i, j)
            i += 1
        end
    end
    return map(+, sums, tails)
end
# The lane sums of the accumulators as complex numbers. A function of its
# own: a closure over the accumulators, which the loop reassigns, would box
# them.
@inline complex_sums(res::Tuple{V,Vararg{V}}, ims::Tuple{V,Vararg{V}}) where {V<:Vec} =
    ntuple(@inline(c -> complex(hsum(res[c]), hsum(ims[c]))), Val(length(res)))
@inline function gemv_t_step(conj_a::Val, res::NTuple{C,V}, ims::NTuple{C,V}, lay::Layout,
                             A, xr::V, xi::V, i::Int, j::Int) where {C,V<:Vec}
    pairs = ntuple(@inline(c -> begin
                               ar, ai = asget(lay, V, A, i, j + c - 1)
                               split_fma(conj_a, res[c], ims[c], ar, ai, xr, xi)
                           end), Val(C))
    return (map(first, pairs), map(last, pairs))
end
@inline function gemv_t_tail(flag::OpFlag, tails::NTuple{C,T}, A, xi::T, i::Int,
                             j::Int) where {C,T}
    F = real(T)
    return ntuple(@inline(c -> fma_dot(tails[c],
                                       op_conj(flag, widen_to(F, @inbounds(A[i, j + c - 1]))),
                                       xi)), Val(C))
end
