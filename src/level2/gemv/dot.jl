# The 'T' and 'C' forms of the Vectorized `gemv!`: a dot per column.

# The 'T' and 'C' forms: groups of U columns of the stored matrix, then
# groups of halving width. The stored matrix has m rows, the length of x, and n
# columns, the length of y. A head of `h > 0` rows, which only `Fast` takes
# (`Peeled`), is added to the accumulators before the vectors from row
# `h + 1` (`gemv_t_sums`).
@inline function gemv_t!(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, flag::OpFlag,
                         α::Number, A, x, β::Number, y, m::Int, n::Int,
                         h::Int=0) where {W,U,S}
    gemv_t_groups!(Val(W), Val(U), lay, S, flag, α, A, x, β, y, m, n, 1, h)
    return nothing
end

# Groups of C columns from column j, then groups of C ÷ 2, and so on to single
# columns: the columns left after the groups of U take few groups of
# independent chains rather than one each.
@inline function gemv_t_groups!(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag,
                                α::Number, A, x, β::Number, y, m::Int, n::Int,
                                j::Int, h::Int) where {W,C,S}
    while j + C - 1 <= n
        gemv_t_group!(Val(W), Val(C), lay, S, flag, α, A, x, β, y, m, j, h)
        j += C
    end
    C > 1 && gemv_t_groups!(Val(W), Val(C ÷ 2), lay, S, flag, α, A, x, β, y, m, n, j, h)
    return nothing
end

# Columns j, ..., j + C - 1: the inner product of each with x (`gemv_t_sums`),
# then the store.
@inline function gemv_t_group!(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag,
                               α::Number, A, x, β::Number, y, m::Int,
                               j::Int, h::Int) where {W,C,S}
    sums = gemv_t_sums(Val(W), Val(C), lay, S, flag, A, x, m, j, h)
    @inbounds for c in 1:C
        y[j + c - 1] = finish(α, β, sums[c], ElementLoad(y, j + c - 1))
    end
    return nothing
end

# The inner products of the columns j, ..., j + C - 1 of the m rows of A with
# x, conjugated for 'C': each by one vector accumulator and a scalar tail, as
# `vdot` with U = 1, the lanes summed by `hsum` and the tail, accumulated from
# zero, added to that sum. With a head of `0 < h < W` rows and `m >= W`, the
# accumulators start with the products of rows 1 to h, the vector of rows 1
# to W with the other lanes zero in both operands (`head_lanes`), the
# vectors start at row `h + 1`, and the rows after the last of them are
# added by the vector of the last W rows with the rows before them zero, so
# that no row is added serially. With `h = m < W`, the column is one vector
# of a masked load of its m rows, with the other lanes zero; the matrix then
# has unit-stride columns.
@inline function gemv_t_sums(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag, A,
                             x::VecLike{<:Real}, m::Int, j::Int, h::Int=0) where {W,C,S}
    V = Vec{W,S}
    accs = ntuple(_ -> zero(V), Val(C))
    i = 1
    if h > 0 && m < W
        accs = gemv_t_short(accs, A, rget_partial(lay, V, x, 1, m), m, j)
        i = m + 1
    elseif h > 0
        keep = head_lanes(Val(W), h)
        accs = gemv_t_masked(keep, accs, lay, A, vifelse(keep, vget(lay, V, x, 1), zero(V)),
                             1, j)
        i = h + 1
    end
    @inbounds begin
        while i + W - 1 <= m
            accs = gemv_t_step(accs, lay, A, vget(lay, V, x, i), i, j)
            i += W
        end
        if h > 0 && i <= m
            r = m - W + 1
            keep = !head_lanes(Val(W), i - r)
            accs = gemv_t_masked(keep, accs, lay, A, vifelse(keep, vget(lay, V, x, r), zero(V)),
                                 r, j)
            i = m + 1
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
# The products of the rows `keep` of the vector at row `i` of the columns
# j, ... of A with `xv`, which is zero in the other lanes: the step at row
# `i` with the other lanes of A zero too, so that no product of an infinite
# element with zero enters. A function of its own, as `complex_sums`.
@inline function gemv_t_masked(keep::Vec{W,Bool}, accs::NTuple{C,V}, lay::Layout, A, xv::V,
                               i::Int, j::Int) where {W,C,V<:Vec{W}}
    return ntuple(@inline(c -> fma(vifelse(keep, aget(lay, V, A, i, j + c - 1), zero(V)),
                                   xv, accs[c])), Val(C))
end
# The products of the m < W rows of the columns j, ... of A by masked loads
# with `xv`, which is zero after lane m. A function of its own, as
# `gemv_t_masked`.
@inline gemv_t_short(accs::NTuple{C,V}, A, xv::V, m::Int, j::Int) where {C,V<:Vec} =
    ntuple(@inline(c -> fma(aget_partial(V, A, 1, j + c - 1, m), xv, accs[c])), Val(C))
@inline function gemv_t_tail(tails::NTuple{C,T}, A, xi::T, i::Int, j::Int) where {C,T}
    return ntuple(@inline(c -> fma(widen_to(T, tail_element(A, i, j + c - 1)), xi,
                                   tails[c])), Val(C))
end
# An element of the scalar tail of a column. A strided matrix of a real
# floating-point type loads it by an unordered atomic load, as `gather_vec`
# does: with plain loads, LLVM's SLP vectorizer combined the loads of the C
# columns of a row into one hardware gather, which took about 30 cycles per
# row on a Xeon W-2145 with the microcode mitigation of gather data sampling.
# The value loaded is the same.
@inline tail_element(A, i::Int, j::Int) = @inbounds A[i, j]
@inline tail_element(A::GemvMatrix, i::Int, j::Int) = tail_element(A.data, i, j)
@inline tail_element(A::ColumnAddress{T}, i::Int, j::Int) where {T<:Base.IEEEFloat} =
    unsafe_load(pointer(A, i, j), :unordered)
@inline function gemv_t_sums(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag, A,
                             x::VecLike{<:Complex}, m::Int, j::Int, h::Int=0) where {W,C,S}
    F = real(S)
    V = Vec{W,F}
    conj_a = Val(flag isa ConjTrans)
    res = ntuple(_ -> zero(V), Val(C))
    ims = ntuple(_ -> zero(V), Val(C))
    i = 1
    if h > 0 && m < W
        xr, xi = deinterleave(rget_partial(lay, Vec{2W,F}, x, 1, m))
        res, ims = gemv_t_short(conj_a, res, ims, A, xr, xi, m, j)
        i = m + 1
    elseif h > 0
        res, ims = gemv_t_masked(conj_a, head_lanes(Val(W), h), res, ims, lay, A, x, 1, j)
        i = h + 1
    end
    @inbounds begin
        while i + W - 1 <= m
            xr, xi = sget(lay, V, x, i)
            res, ims = gemv_t_step(conj_a, res, ims, lay, A, xr, xi, i, j)
            i += W
        end
        if h > 0 && i <= m
            r = m - W + 1
            res, ims = gemv_t_masked(conj_a, !head_lanes(Val(W), i - r), res, ims, lay, A, x,
                                     r, j)
            i = m + 1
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
# The rows `keep` of the vector at row `i` for a complex type, as
# `gemv_t_masked`, with the parts of x and of A zero in the other lanes.
@inline function gemv_t_masked(conj_a::Val, keep::Vec{W,Bool}, res::NTuple{C,V},
                               ims::NTuple{C,V}, lay::Layout, A, x, i::Int,
                               j::Int) where {W,C,V<:Vec{W}}
    sr, si = sget(lay, V, x, i)
    xr = vifelse(keep, sr, zero(V))
    xi = vifelse(keep, si, zero(V))
    pairs = ntuple(@inline(c -> begin
                               ar, ai = asget(lay, V, A, i, j + c - 1)
                               split_fma(conj_a, res[c], ims[c], vifelse(keep, ar, zero(V)),
                                         vifelse(keep, ai, zero(V)), xr, xi)
                           end), Val(C))
    return (map(first, pairs), map(last, pairs))
end
@inline function gemv_t_short(conj_a::Val, res::NTuple{C,V}, ims::NTuple{C,V}, A, xr::V,
                              xi::V, m::Int, j::Int) where {C,V<:Vec}
    pairs = ntuple(@inline(c -> begin
                               ar, ai = asget_partial(V, A, 1, j + c - 1, m)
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
