# Two right-hand sides of `gemv_batch!` with the Vectorized kernel: the
# blocks of the 'N' form and the groups of U columns of the 'T' and 'C'
# forms load each vector of the matrix once for both columns of X. Each
# element of the two outputs takes the operations of the single call in
# the same order, so each column has the bits of `gemv!`; the rows after
# the blocks and the columns after the groups take the loops of the single
# call, for each column in turn.

"""
    gemv_pair!(alg, flag, α, A, X, β, Y, k, m, n, ws) -> Bool

Overwrite the columns `k` and `k + 1` of `Y` as `gemv_batch!` does, by one
pass over `A` for both, and return `true`, if `alg` is a `Vectorized`
algorithm, `A` and the two columns of `X` and of `Y` are unit-stride with
one element type, and the single call would take the blocks of the 'N'
form rather than its column form; otherwise return `false` without
writing. The arguments are those of the checked batch, with `α != 0` and
`n > 0`.
"""
@inline gemv_pair!(::Algorithm, flag::OpFlag, α::Number, A::AbstractMatrix,
                   X::AbstractMatrix, β::Number, Y::AbstractMatrix, k::Int, m::Int, n::Int,
                   ws::Union{Workspace,Nothing}) = false
@inline function gemv_pair!(alg::Vectorized{W,U}, flag::OpFlag, α::Number,
                            A::AbstractMatrix{T}, X::AbstractMatrix, β::Number,
                            Y::AbstractMatrix, k::Int, m::Int, n::Int,
                            ws::Union{Workspace,Nothing}) where {W,U,T}
    x1, x2 = view(X, :, k), view(X, :, k + 1)
    y1, y2 = view(Y, :, k), view(Y, :, k + 1)
    layout(A, x1, y1) isa UnitStride && layout(A, x2, y2) isa UnitStride || return false
    if flag isa NoTrans
        # The column form of the single call (`gemv_layout_kernel!`).
        columns = n >= GEMV_COLUMNS_MIN && m * n * sizeof(T) >= GEMV_COLUMNS_BYTES
        columns && (exact_zero(β) || ws !== nothing) && return false
    end
    gemv_pair_kernel!(Val(W), Val(U), compute_type(alg, A, x1, y1), flag, α, A, x1, x2, β,
                      y1, y2, m, n)
    return true
end

@noinline function gemv_pair_kernel!(::Val{W}, ::Val{U}, ::Type{S}, flag::OpFlag, α::Number,
                                     A::AbstractMatrix, x1::AbstractVector,
                                     x2::AbstractVector, β::Number, y1::AbstractVector,
                                     y2::AbstractVector, m::Int, n::Int) where {W,U,S}
    check_vectorized_length(:gemv_batch!, m)
    check_vectorized_length(:gemv_batch!, n)
    lay = UnitStride()
    GC.@preserve A x1 x2 y1 y2 begin
        a = GemvMatrix(lay, matrix_address(lay, A))
        xa1, xa2 = address(lay, x1), address(lay, x2)
        ya1, ya2 = address(lay, y1), address(lay, y2)
        if flag isa NoTrans
            gemv_n_pair!(Val(W), Val(U), lay, S, α, a, xa1, xa2, β, ya1, ya2, m, n)
        else
            # The stored matrix has n rows, the length of x, and m columns.
            gemv_t_pair!(Val(W), Val(U), lay, S, flag, α, a, xa1, xa2, β, ya1, ya2, n, m)
        end
    end
    return nothing
end

# The 'N' form: the blocks of U vectors for both columns, then the rows
# after them for each (`gemv_n_rest_rows!`).
@inline function gemv_n_pair!(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, α::Number, A, x1,
                              x2, β::Number, y1, y2, m::Int, n::Int) where {W,U,S}
    i = 1
    while i + U * W - 1 <= m
        gemv_n_block_pair!(Val(W), Val(U), lay, S, α, A, x1, x2, β, y1, y2, i, n)
        i += U * W
    end
    gemv_n_rest_rows!(Val(W), Val(U), lay, S, α, A, x1, β, y1, i, m, n)
    gemv_n_rest_rows!(Val(W), Val(U), lay, S, α, A, x2, β, y2, i, m, n)
    return nothing
end
# Rows i, ..., i + R w - 1 of both outputs, all n columns, as
# `gemv_n_block!`: the steps of the two columns load the same vectors of A.
@inline function gemv_n_block_pair!(::Val{w}, ::Val{R}, lay::Layout, ::Type{S}, α::Real, A,
                                    x1::VecLike{<:Real}, x2::VecLike{<:Real}, β::Real, y1,
                                    y2, i::Int, n::Int) where {w,R,S}
    V = Vec{w,S}
    accs1 = accs2 = ntuple(_ -> zero(V), Val(R))
    @inbounds for j in 1:n
        accs1 = gemv_n_step(accs1, lay, A, V(widen_to(S, x1[j])), i, j)
        accs2 = gemv_n_step(accs2, lay, A, V(widen_to(S, x2[j])), i, j)
    end
    for r in 1:R
        store_block!(lay, Val(w), α, β, y1, i + (r - 1) * w, accs1[r])
        store_block!(lay, Val(w), α, β, y2, i + (r - 1) * w, accs2[r])
    end
    return nothing
end
@inline function gemv_n_block_pair!(::Val{w}, ::Val{R}, lay::Layout, ::Type{S}, α::Number,
                                    A, x1::VecLike{<:Complex}, x2::VecLike{<:Complex},
                                    β::Number, y1, y2, i::Int, n::Int) where {w,R,S}
    F = real(S)
    V = Vec{w,F}
    res1 = ims1 = res2 = ims2 = ntuple(_ -> zero(V), Val(R))
    @inbounds @nounroll for j in 1:n
        xj1 = widen_to(F, x1[j])
        xj2 = widen_to(F, x2[j])
        res1, ims1 = gemv_n_step(res1, ims1, lay, A, V(real(xj1)), V(imag(xj1)), i, j)
        res2, ims2 = gemv_n_step(res2, ims2, lay, A, V(real(xj2)), V(imag(xj2)), i, j)
    end
    for r in 1:R
        store_block!(lay, Val(w), α, β, y1, i + (r - 1) * w, res1[r], ims1[r])
        store_block!(lay, Val(w), α, β, y2, i + (r - 1) * w, res2[r], ims2[r])
    end
    return nothing
end

# The 'T' and 'C' forms: the groups of U columns for both right-hand sides,
# then the columns after them for each (`gemv_t_groups!`).
@inline function gemv_t_pair!(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, flag::OpFlag,
                              α::Number, A, x1, x2, β::Number, y1, y2, m::Int,
                              n::Int) where {W,U,S}
    j = 1
    while j + U - 1 <= n
        sums1, sums2 = gemv_t_sums_pair(Val(W), Val(U), lay, S, flag, A, x1, x2, m, j)
        @inbounds for c in 1:U
            y1[j + c - 1] = finish(α, β, sums1[c], ElementLoad(y1, j + c - 1))
            y2[j + c - 1] = finish(α, β, sums2[c], ElementLoad(y2, j + c - 1))
        end
        j += U
    end
    if U > 1
        gemv_t_groups!(Val(W), Val(U ÷ 2), lay, S, flag, α, A, x1, β, y1, m, n, j, 0)
        gemv_t_groups!(Val(W), Val(U ÷ 2), lay, S, flag, α, A, x2, β, y2, m, n, j, 0)
    end
    return nothing
end
# The inner products of `gemv_t_sums` without a head for both right-hand
# sides: the steps of the two load the same vectors and tail elements of A.
@inline function gemv_t_sums_pair(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag,
                                  A, x1::VecLike{<:Real}, x2::VecLike{<:Real}, m::Int,
                                  j::Int) where {W,C,S}
    V = Vec{W,S}
    accs1 = accs2 = ntuple(_ -> zero(V), Val(C))
    i = 1
    @inbounds begin
        while i + W - 1 <= m
            accs1 = gemv_t_step(accs1, lay, A, vget(lay, V, x1, i), i, j)
            accs2 = gemv_t_step(accs2, lay, A, vget(lay, V, x2, i), i, j)
            i += W
        end
        sums1, sums2 = map(hsum, accs1), map(hsum, accs2)
        tails1 = tails2 = ntuple(_ -> zero(S), Val(C))
        while i <= m
            tails1 = gemv_t_tail(tails1, A, widen_to(S, x1[i]), i, j)
            tails2 = gemv_t_tail(tails2, A, widen_to(S, x2[i]), i, j)
            i += 1
        end
    end
    return (map(+, sums1, tails1), map(+, sums2, tails2))
end
@inline function gemv_t_sums_pair(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, flag::OpFlag,
                                  A, x1::VecLike{<:Complex}, x2::VecLike{<:Complex},
                                  m::Int, j::Int) where {W,C,S}
    F = real(S)
    V = Vec{W,F}
    conj_a = Val(flag isa ConjTrans)
    res1 = ims1 = res2 = ims2 = ntuple(_ -> zero(V), Val(C))
    i = 1
    @inbounds begin
        while i + W - 1 <= m
            xr1, xi1 = sget(lay, V, x1, i)
            xr2, xi2 = sget(lay, V, x2, i)
            res1, ims1 = gemv_t_step(conj_a, res1, ims1, lay, A, xr1, xi1, i, j)
            res2, ims2 = gemv_t_step(conj_a, res2, ims2, lay, A, xr2, xi2, i, j)
            i += W
        end
        sums1, sums2 = complex_sums(res1, ims1), complex_sums(res2, ims2)
        tails1 = tails2 = ntuple(_ -> zero(S), Val(C))
        while i <= m
            tails1 = gemv_t_tail(flag, tails1, A, widen_to(F, x1[i]), i, j)
            tails2 = gemv_t_tail(flag, tails2, A, widen_to(F, x2[i]), i, j)
            i += 1
        end
    end
    return (map(+, sums1, tails1), map(+, sums2, tails2))
end
