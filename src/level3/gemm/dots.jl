# The Vectorized algorithm of `gemm!`: each element of `C` as an element of
# the 'T' and 'C' forms of the vectorized `gemv!` (doc/design.md, section 7).
#
# Evaluation: element (i, j) is `finish(α, β, s, C[i, j])` for the inner
# product `s` of row i of op(A) with column j of op(B) over the whole inner
# dimension, without blocks of `kc` steps: `W` lanes from the first step by
# `fma`, the lanes summed by `hsum`, and the steps after the last full vector
# added one at a time from zero to that sum (`gemv_t_sums`). The rows of
# op(A) take the conjugation of op(A); for op(B) = Bᴴ the element is the
# conjugate of that sum with the conjugation of op(A) exchanged, which is
# exact. The columns of `C` take groups of `U` elements, then groups of
# halving width, as `gemv!` takes its columns; the groups change the speed
# only. Each element is one dot product of `W` independent chains, where the
# tiles run one chain per element: a product whose output is smaller than a
# tile and whose inner dimension is long gains, others do not.

@noinline function gemm_kernel!(alg::Vectorized{W,U}, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::Number, A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing}=nothing) where {W,U}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    S = compute_type(alg, A, B, C)
    # The flag of the rows of op(A) as columns of the stored matrix of
    # gemv!, exchanged for op(B) = Bᴴ.
    flag = fa isa ConjTrans ? ConjTrans() : Trans()
    conjb = Val(fb isa ConjTrans)
    flag = conjb === Val(true) ? exchange_conj(flag) : flag
    GC.@preserve A B C begin
        if !(fa isa NoTrans) || !(layout(A) isa Union{UnitStride,NonUnitStride})
            # One call for each layout of A: the layout of an array whose
            # components may be unaligned, such as a reinterpreted workspace,
            # is known at run time only, and one call of the union would be
            # dynamic.
            lay_a = layout(A)
            if lay_a isa UnitStride
                gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, op_rows(lay_a, fa, A), B, β,
                           C, m, n, k)
            elseif lay_a isa NonUnitStride
                gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, op_rows(lay_a, fa, A), B, β,
                           C, m, n, k)
            else
                gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α,
                           op_rows(GenericLayout(), fa, A), B, β, C, m, n, k)
            end
        elseif stride(A, 2) == 1
            # A row of unit stride: the rows of a one-row A.
            a = GemvMatrix(UnitStride(),
                           ColumnAddress{eltype(A)}(first_address(A), 1, stride(A, 1)))
            gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, a, B, β, C, m, n, k)
        else
            a = GemvMatrix(NonUnitStride(),
                           ColumnAddress{eltype(A)}(first_address(A), stride(A, 2),
                                                    stride(A, 1)))
            layout(A) isa UnitStride && m >= transposed_rows(Val(W)) && S === eltype(A) &&
                S <: Real &&
                (a = TransposedRows(a, ColumnAddress(A)))
            gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, a, B, β, C, m, n, k)
        end
    end
    return nothing
end

# The Vectorized gemm! for op(A) = A of one row whose elements have unit
# stride, and op(B) = B, by the steps of gemm_checked! and the branch of
# gemm_kernel! for that row, which gives the same bits. The route of Fast
# for one row calls it so that the image holds no kernels for the strided
# rows of A, which it does not take.
@noinline function gemm_row_checked!(α::Number, A::AbstractMatrix, B::AbstractMatrix,
                                     β::Number, C::AbstractMatrix,
                                     alg::Vectorized{W,U}) where {W,U}
    m, n, k, T, αT, βT = gemm_entry(NoTrans(), NoTrans(), α, A, B, β, C, alg)
    (m == 0 || n == 0) && return C
    if k == 0 || exact_zero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    S = compute_type(alg, A, B, C)
    GC.@preserve A B C begin
        a = GemvMatrix(UnitStride(),
                       ColumnAddress{eltype(A)}(first_address(A), 1, stride(A, 1)))
        gemm_dots!(Val(W), Val(U), S, Trans(), Val(false), NoTrans(),
                   driver_scalar(alg, T, αT), a, B, driver_scalar(alg, T, βT), C, m, n, k)
    end
    return C
end
@inline unit_row(A::AbstractMatrix) =
    size(A, 1) == 1 && layout(A) isa Union{UnitStride,NonUnitStride} && stride(A, 2) == 1

# Load real row vectors by transposing DOTS_ROWS × W column blocks in
# registers. Small row groups use the strided view directly. Complex rows
# also use strided loads, avoiding simultaneous real/imaginary transpose
# blocks and their additional register pressure.
struct TransposedRows{M,T}
    rows::M
    cols::ColumnAddress{T}
end
@inline Base.getindex(a::TransposedRows, p::Int, i::Int) = @inbounds a.rows[p, i]

@inline exchange_conj(::Trans) = ConjTrans()
@inline exchange_conj(::ConjTrans) = Trans()

# The stored matrix of gemv! whose column i is row i of op(A): A itself for
# op(A) transposed, by its layout `lay`, and the transpose of a generic A.
@inline op_rows(lay::Layout, fa::OpFlag, A::AbstractMatrix) =
    GemvMatrix(lay, matrix_address(lay, fa isa NoTrans ? transpose(A) : A))

"""
    DOTS_COLUMNS = 2

The columns of `C` that the Vectorized `gemm!` takes at once, except with
the transposed row blocks of a real `A` (`TransposedRows`), which take
`DOTS_ROW_COLUMNS` columns: each vector of the rows of `op(A)` is loaded
once for all of them. It changes the speed, not the bits.
"""
const DOTS_COLUMNS = 2

# Reuse a register-transposed DOTS_ROWS × W block of A across
# DOTS_ROW_COLUMNS output columns to amortize its shuffles.
const DOTS_ROWS = 4
const DOTS_ROW_COLUMNS = 5
@inline transposed_rows(::Val{W}) where {W} = min(W, DOTS_ROWS)
@inline dots_block_columns(a) = Val(DOTS_COLUMNS)
@inline dots_block_columns(::TransposedRows) = Val(DOTS_ROW_COLUMNS)

# The columns of C in blocks of H, then of H ÷ 2, and so on; the columns of
# op(B) of a block by their layout, which is the same for all.
@noinline function gemm_dots!(::Val{W}, ::Val{U}, ::Type{S}, flag::OpFlag, conjb::Val,
                              fb::OpFlag, α::Number, a, B::AbstractMatrix, β::Number,
                              C::AbstractMatrix, m::Int, n::Int, k::Int) where {W,U,S}
    dots_column_blocks!(Val(W), Val(U), dots_block_columns(a), S, flag, conjb, fb, α, a, B,
                        β, C, m, n, k, 1)
    return nothing
end
@inline function dots_column_blocks!(::Val{W}, ::Val{U}, ::Val{H}, ::Type{S}, flag::OpFlag,
                                     conjb::Val, fb::OpFlag, α::Number, a,
                                     B::AbstractMatrix, β::Number, C::AbstractMatrix,
                                     m::Int, n::Int, k::Int, j::Int) where {W,U,H,S}
    while j + H - 1 <= n
        dots_columns!(Val(W), Val(U), Val(H), S, flag, conjb, fb, α, a, B, β, C, m, k, j)
        j += H
    end
    H > 1 && dots_column_blocks!(Val(W), Val(U), Val(H ÷ 2), S, flag, conjb, fb, α, a, B, β,
                                 C, m, n, k, j)
    return nothing
end

@inline function dots_columns!(::Val{W}, ::Val{U}, ::Val{H}, ::Type{S}, flag::OpFlag,
                               conjb::Val, fb::OpFlag, α::Number, a, B::AbstractMatrix,
                               β::Number, C::AbstractMatrix, m::Int, k::Int,
                               j::Int) where {W,U,H,S}
    xvs = ntuple(q -> fb isa NoTrans ? view(B, :, j + q - 1) : view(B, j + q - 1, :), Val(H))
    ys = ntuple(q -> view(C, :, j + q - 1), Val(H))
    xlay = layout(xvs[1])
    if xlay isa UnitStride
        dots_groups!(Val(W), Val(U), UnitStride(), S, flag, conjb, α, a,
                     map(x -> address(UnitStride(), x), xvs), β, ys, k, m, 1)
    elseif xlay isa NonUnitStride
        dots_groups!(Val(W), Val(U), NonUnitStride(), S, flag, conjb, α, a,
                     map(x -> address(NonUnitStride(), x), xvs), β, ys, k, m, 1)
    else
        dots_groups!(Val(W), Val(U), GenericLayout(), S, flag, conjb, α, a, xvs, β, ys, k,
                     m, 1)
    end
    return nothing
end

# Elements i, ... of the columns ys of C in groups of G, then of G ÷ 2, and
# so on.
@inline function dots_groups!(::Val{W}, ::Val{G}, xlay::Layout, ::Type{S}, flag::OpFlag,
                              conjb::Val, α::Number, a, xs::NTuple{H}, β::Number,
                              ys::NTuple{H}, k::Int, m::Int, i::Int) where {W,G,H,S}
    while i + G - 1 <= m
        sums = dots_block_sums(Val(W), Val(G), xlay, S, flag, a, xs, k, i)
        dots_store!(conjb, α, β, ys, sums, i)
        i += G
    end
    G > 1 && dots_groups!(Val(W), Val(G ÷ 2), xlay, S, flag, conjb, α, a, xs, β, ys, k, m, i)
    return nothing
end
# Groups of rows by transposed blocks, then the rows left as above.
@inline function dots_groups!(::Val{W}, ::Val{G}, xlay::Layout, ::Type{S}, flag::OpFlag,
                              conjb::Val, α::Number, a::TransposedRows, xs::NTuple{H},
                              β::Number, ys::NTuple{H}, k::Int, m::Int,
                              i::Int) where {W,G,H,S}
    R = transposed_rows(Val(W))
    while i + R - 1 <= m
        sums = dots_block_sums(Val(W), Val(R), xlay, S, flag, a, xs, k, i)
        dots_store!(conjb, α, β, ys, sums, i)
        i += R
    end
    dots_groups!(Val(W), Val(G), xlay, S, flag, conjb, α, a.rows, xs, β, ys, k, m, i)
    return nothing
end
# Unrolled over the columns and the elements: a loop over the tuple `ys`
# rebuilt the tuple of views for each element.
@inline function dots_store!(conjb::Val, α::Number, β::Number, ys::Tuple, sums::Tuple,
                             i::Int)
    map(@inline((y, s) -> dots_store_column!(conjb, α, β, y, s, i)), ys, sums)
    return nothing
end
@inline function dots_store_column!(conjb::Val, α::Number, β::Number, y, sums::NTuple{G},
                                    i::Int) where {G}
    ntuple(Val(G)) do c
        @inline
        s = conjb === Val(true) ? conj(sums[c]) : sums[c]
        @inbounds y[i + c - 1] = finish(α, β, s, ElementLoad(y, i + c - 1))
        return nothing
    end
    return nothing
end

# The inner products of the columns i, ..., i + G - 1 of the stored matrix
# `a` with each vector of `xs`, the operations of `gemv_t_sums` for each
# element: one vector accumulator from the first step, `hsum`, and the
# steps after the last full vector added from zero to that sum.
@inline function dots_block_sums(::Val{W}, ::Val{G}, xlay::Layout, ::Type{S}, flag::OpFlag,
                                 a, xs::NTuple{H,VecLike{<:Real}}, k::Int,
                                 i::Int) where {W,G,H,S}
    V = Vec{W,S}
    accs = ntuple(@inline(_ -> ntuple(@inline(_ -> zero(V)), Val(G))), Val(H))
    p = 1
    @inbounds begin
        while p + W - 1 <= k
            accs = dots_block_step(accs, xlay, a, xs, p, i)
            p += W
        end
        sums = nested_sums(accs)
        tails = ntuple(@inline(_ -> ntuple(@inline(_ -> zero(S)), Val(G))), Val(H))
        while p <= k
            tails = dots_block_tail(tails, a, xs, p, i)
            p += 1
        end
    end
    return map(add_tuples, sums, tails)
end
# Reduce all output accumulators with one `hsums` call. Each accumulator
# still uses its own fixed reduction tree.
@inline function nested_sums(accs::Tuple{Tuple{V,Vararg{V}},
                                         Vararg{Tuple{V,Vararg{V}}}}) where {V<:Vec}
    H, G = length(accs), length(accs[1])
    sums = hsums(flatten_tuples(accs))
    return ntuple(@inline(q -> ntuple(@inline(c -> sums[(q - 1) * G + c]), Val(G))), Val(H))
end
@inline flatten_tuples(t::Tuple{Tuple}) = t[1]
@inline flatten_tuples(t::Tuple{Tuple,Tuple,Vararg{Tuple}}) =
    (t[1]..., flatten_tuples(Base.tail(t))...)
@inline add_tuples(s::Tuple, t::Tuple) = map(+, s, t)
@inline function dots_block_step(accs::Tuple, xlay::Layout, a, xs, p::Int, i::Int)
    V = typeof(accs[1][1])
    avs = ntuple(@inline(c -> aget(xlay, V, a, p, i + c - 1)), Val(length(accs[1])))
    return ntuple(@inline(q -> fma_column(avs, vget(xlay, V, xs[q], p), accs[q])),
                  Val(length(accs)))
end
@inline function dots_block_step(accs::Tuple{Tuple{Vec{W,T},Vararg{Vec{W,T}}},
                                             Vararg{Tuple{Vec{W,T},Vararg{Vec{W,T}}}}},
                                 xlay::Layout, a::TransposedRows, xs, p::Int,
                                 i::Int) where {W,T}
    V = Vec{W,T}
    avs = transposed_rows(Val(W), Val(length(accs[1])), a.cols, i, p)
    return map(@inline((x, acc) -> fma_column(avs, vget(xlay, V, x, p), acc)), xs, accs)
end
# Rows i, ..., i + R - 1 of the columns p, ..., p + W - 1 of `a`, as R vectors
# along the rows: the W columns loaded as vectors of R rows, concatenated W ÷ R
# at a time, and the R × R blocks of each vector transposed in registers.
@inline function transposed_rows(::Val{W}, ::Val{R}, a::ColumnAddress{T}, i::Int,
                                 p::Int) where {W,R,T}
    cols = ntuple(Val(R)) do l
        @inline
        concat_tree(ntuple(@inline(b -> vload(Vec{R,T}, pointer(a, i, p + l - 1 + (b - 1) * R))),
                           Val(W ÷ R)))
    end
    return transpose_square(Val(R), cols)
end
@inline fma_column(avs::NTuple{G,V}, xv::V, acc::NTuple{G,V}) where {G,V} =
    ntuple(@inline(c -> fma(avs[c], xv, acc[c])), Val(G))
@inline function dots_block_tail(tails::Tuple, a, xs, p::Int, i::Int)
    T = typeof(tails[1][1])
    as = ntuple(@inline(c -> widen_to(T, @inbounds(a[p, i + c - 1]))), Val(length(tails[1])))
    return ntuple(@inline(q -> fma_tail(as, widen_to(T, @inbounds(xs[q][p])), tails[q])),
                  Val(length(tails)))
end
@inline fma_tail(as::NTuple{G,T}, x::T, t::NTuple{G,T}) where {G,T} =
    ntuple(@inline(c -> fma(as[c], x, t[c])), Val(G))

@inline function dots_block_sums(::Val{W}, ::Val{G}, xlay::Layout, ::Type{S}, flag::OpFlag,
                                 a, xs::NTuple{H,VecLike{<:Complex}}, k::Int,
                                 i::Int) where {W,G,H,S}
    F = real(S)
    V = Vec{W,F}
    conj_a = Val(flag isa ConjTrans)
    res = ntuple(@inline(_ -> ntuple(@inline(_ -> zero(V)), Val(G))), Val(H))
    ims = res
    p = 1
    @inbounds begin
        while p + W - 1 <= k
            res, ims = dots_block_step(conj_a, res, ims, xlay, a, xs, p, i)
            p += W
        end
        sums = nested_complex_sums(res, ims)
        tails = ntuple(@inline(_ -> ntuple(@inline(_ -> zero(S)), Val(G))), Val(H))
        while p <= k
            tails = dots_block_tail(flag, tails, a, xs, p, i)
            p += 1
        end
    end
    return map(add_tuples, sums, tails)
end
@inline function nested_complex_sums(res::Tuple{Tuple{V,Vararg{V}},
                                                Vararg{Tuple{V,Vararg{V}}}},
                                     ims::Tuple{Tuple{V,Vararg{V}},
                                                Vararg{Tuple{V,Vararg{V}}}}) where {V<:Vec}
    H, G = length(res), length(res[1])
    sums = hsums((flatten_tuples(res)..., flatten_tuples(ims)...))
    return ntuple(@inline(q -> ntuple(@inline(c -> complex(sums[(q - 1) * G + c],
                                                           sums[(H + q - 1) * G + c])),
                                      Val(G))), Val(H))
end
@inline function dots_block_step(conj_a::Val, res::Tuple, ims::Tuple, xlay::Layout, a, xs,
                                 p::Int, i::Int)
    V = typeof(res[1][1])
    aps = ntuple(@inline(c -> asget(xlay, V, a, p, i + c - 1)), Val(length(res[1])))
    cols = ntuple(@inline(q -> split_column(conj_a, aps, sget(xlay, V, xs[q], p), res[q],
                                            ims[q])), Val(length(res)))
    return (map(first, cols), map(last, cols))
end
@inline function split_column(conj_a::Val, aps::NTuple{G}, (xr, xi)::Tuple{V,V},
                              res::NTuple{G,V}, ims::NTuple{G,V}) where {G,V}
    pairs = ntuple(@inline(c -> split_fma(conj_a, res[c], ims[c], aps[c][1], aps[c][2], xr,
                                          xi)), Val(G))
    return (map(first, pairs), map(last, pairs))
end
@inline function dots_block_tail(flag::OpFlag, tails::Tuple, a, xs, p::Int, i::Int)
    F = real(typeof(tails[1][1]))
    as = ntuple(@inline(c -> op_conj(flag, widen_to(F, @inbounds(a[p, i + c - 1])))),
                Val(length(tails[1])))
    return ntuple(@inline(q -> dot_tail(as, widen_to(F, @inbounds(xs[q][p])), tails[q])),
                  Val(length(tails)))
end
@inline dot_tail(as::Tuple, x, t::Tuple) = map((a, s) -> fma_dot(s, a, x), as, t)

function rounding_depth(::typeof(gemm!), alg::Vectorized, ::Type{T}, m::Integer,
                        n::Integer, k::Integer) where {T<:Number}
    check_dims(m, n, k)
    n == 0 && return 0
    return rounding_depth(gemv!, alg, T, m, k)
end
underflow_weight(f::typeof(gemm!), ::Vectorized, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, n, k)
