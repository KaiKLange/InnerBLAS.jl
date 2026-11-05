# The 'N' form of the Vectorized `gemv!` in register blocks.

# The 'N' form: blocks of U vectors of W rows, then blocks of U ÷ 2, U ÷ 4,
# ..., 1 vectors, then vectors of halving width, each a pass over all
# columns. For a unit-stride matrix, rows left that these would take in more
# than one pass take one pass instead: the whole vectors and, if needed, a
# masked vector for the rows after them (`gemv_n_rest_call!`), stored by the
# layout of y (`lay`).
@inline function gemv_n!(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, α::Number, A, x,
                         β::Number, y, m::Int, n::Int) where {W,U,S}
    i = 1
    while i + U * W - 1 <= m
        gemv_n_block!(Val(W), Val(U), lay, S, α, A, x, β, y, i, n)
        i += U * W
    end
    gemv_n_rest_rows!(Val(W), Val(U), lay, S, α, A, x, β, y, i, m, n)
    return nothing
end
# The rows from i to m after the blocks of U vectors.
@inline function gemv_n_rest_rows!(::Val{W}, ::Val{U}, lay::Layout, ::Type{S}, α::Number, A,
                                   x, β::Number, y, i::Int, m::Int, n::Int) where {W,U,S}
    rows = m - i + 1
    if unit_rows(A) && rows > 0 && !ispow2(rows)
        gemv_n_rest_call!(Val(W), Val(U - 1), lay, S, α, A, x, β, y, i, m, n)
    else
        i = gemv_n_vectors!(Val(W), Val(U ÷ 2), lay, S, α, A, x, β, y, i, m, n)
        gemv_n_rows!(Val(W ÷ 2), lay, S, α, A, x, β, y, i, m, n)
    end
    return nothing
end

# Process remaining rows in one pass over columns, with whole vectors
# and an optional masked tail. Keep this call out of line to isolate its register
# allocation. A narrower vector that covers the rows in one pass avoids
# this call's setup.
@noinline function gemv_n_rest_call!(::Val{W}, ::Val{R}, lay::Layout, ::Type{S}, α::Number,
                                     A, x, β::Number, y, i::Int, m::Int,
                                     n::Int) where {W,R,S}
    vectors, tail = divrem(m - i + 1, W)
    gemv_n_rest!(Val(W), Val(R), lay, S, α, A, x, β, y, i, n, vectors, tail)
    return nothing
end
# Whether the matrix operand has unit-stride columns, which the masked loads
# of `gemv_n_partial!` require.
@inline unit_rows(::GemvMatrix{UnitStride}) = true
@inline unit_rows(A) = false
# `vectors` whole vectors, at most R, and an optional tail of fewer than W rows.
@inline function gemv_n_rest!(::Val{W}, ::Val{R}, lay::Layout, ::Type{S}, α::Number, A, x,
                              β::Number, y, i::Int, n::Int, vectors::Int,
                              tail::Int) where {W,R,S}
    if vectors == R
        if iszero(tail)
            gemv_n_block!(Val(W), Val(R), lay, S, α, A, x, β, y, i, n)
        else
            gemv_n_partial!(Val(W), Val(R), lay, S, α, A, x, β, y, i, n, tail)
        end
    else
        gemv_n_rest!(Val(W), Val(R - 1), lay, S, α, A, x, β, y, i, n, vectors, tail)
    end
    return nothing
end
# With no whole vectors, the caller supplies a non-power-of-two tail.
# Choose the smallest halving width that holds it; it cannot fill that width.
@inline function gemv_n_rest!(::Val{W}, ::Val{0}, lay::Layout, ::Type{S}, α::Number, A, x,
                              β::Number, y, i::Int, n::Int, vectors::Int,
                              tail::Int) where {W,S}
    if W > 1 && 2tail <= W
        gemv_n_rest!(Val(W ÷ 2), Val(0), lay, S, α, A, x, β, y, i, n, 0, tail)
    else
        gemv_n_partial!(Val(W), Val(0), lay, S, α, A, x, β, y, i, n, tail)
    end
    return nothing
end

# Rows i, ..., i + R W + tail - 1 of y, all n columns: R whole vectors and a
# vector of `tail` rows, 0 < tail < W. Masked loads and stores keep to the
# rows of the call. The matrix has unit-stride columns; `y` is stored by its
# layout `lay`, the partial vector by `store_partial!`.
@inline function gemv_n_partial!(::Val{W}, ::Val{R}, lay::Layout, ::Type{S}, α::Real, A,
                                 x::VecLike{<:Real}, β::Real, y, i::Int, n::Int,
                                 tail::Int) where {W,R,S}
    V = Vec{W,S}
    accs = ntuple(_ -> zero(V), Val(R))
    last = zero(V)
    k = i + R * W
    @inbounds @nounroll for j in 1:n
        xj = V(widen_to(S, x[j]))
        accs = gemv_n_step(accs, UnitStride(), A, xj, i, j)
        last = fma(aget_partial(V, A, k, j, tail), xj, last)
    end
    for r in 1:R
        store_block!(lay, Val(W), α, β, y, i + (r - 1) * W, accs[r])
    end
    store_partial!(lay, α, β, y, k, tail, last)
    return nothing
end
@inline function gemv_n_partial!(::Val{W}, ::Val{R}, lay::Layout, ::Type{S}, α::Number, A,
                                 x::VecLike{<:Complex}, β::Number, y, i::Int, n::Int,
                                 tail::Int) where {W,R,S}
    F = real(S)
    V = Vec{W,F}
    res = ntuple(_ -> zero(V), Val(R))
    ims = ntuple(_ -> zero(V), Val(R))
    lr = li = zero(V)
    k = i + R * W
    @inbounds @nounroll for j in 1:n
        xj = widen_to(F, x[j])
        xr, xi = V(real(xj)), V(imag(xj))
        res, ims = gemv_n_step(res, ims, UnitStride(), A, xr, xi, i, j)
        ar, ai = asget_partial(V, A, k, j, tail)
        lr, li = split_fma(Val(false), lr, li, ar, ai, xr, xi)
    end
    for r in 1:R
        store_block!(lay, Val(W), α, β, y, i + (r - 1) * W, res[r], ims[r])
    end
    store_partial!(lay, α, β, y, k, tail, lr, li)
    return nothing
end

# The store of the first `tail` lanes of the partial vector to `y[k], ...`:
# a masked vector store for unit stride, one element at a time by the
# scalar finish otherwise, which gives each lane the bits of the vector
# finish.
@inline function store_partial!(::UnitStride, α::Real, β::Real, y, k::Int, tail::Int,
                                v::Vec{W}) where {W}
    mask = Vec{W,Int}(ntuple(identity, Val(W))) <= tail
    q = pointer(y, k)
    store_lanes(finish(α, β, v, MaskedLoad(q, mask)), q, mask)
    return nothing
end
@inline function store_partial!(::Layout, α::Real, β::Real, y, k::Int, tail::Int,
                                v::Vec)
    @inbounds for l in 1:tail
        y[k + l - 1] = finish(α, β, v[l], ElementLoad(y, k + l - 1))
    end
    return nothing
end
@inline function store_partial!(::UnitStride, α::Number, β::Number, y, k::Int, tail::Int,
                                lr::Vec{W}, li::Vec{W}) where {W}
    Rt = real(eltype(y))
    mask = Vec{2W,Int}(ntuple(identity, Val(2W))) <= 2tail
    q = Ptr{Rt}(pointer(y, k))
    vstore(lanes(Vec{2W,Rt}, interleave(finish(α, β, (lr, li), MaskedLoad(q, mask))...)), q,
           mask)
    return nothing
end
@inline function store_partial!(::Layout, α::Number, β::Number, y, k::Int, tail::Int,
                                lr::Vec, li::Vec)
    @inbounds for l in 1:tail
        y[k + l - 1] = finish(α, β, complex(lr[l], li[l]), ElementLoad(y, k + l - 1))
    end
    return nothing
end
@inline gemv_n_vectors!(::Val{W}, ::Val{0}, ::Layout, ::Type, α, A, x, β, y, i::Int, m::Int,
                         n::Int) where {W} = i
# Blocks of R vectors while they fit, then of R ÷ 2, ...: for a U that is
# not a power of two, such as 3, a size takes more than one block.
@inline function gemv_n_vectors!(::Val{W}, ::Val{R}, lay::Layout, ::Type{S}, α, A, x, β, y,
                                 i::Int, m::Int, n::Int) where {W,R,S}
    while i + R * W - 1 <= m
        gemv_n_block!(Val(W), Val(R), lay, S, α, A, x, β, y, i, n)
        i += R * W
    end
    return gemv_n_vectors!(Val(W), Val(R ÷ 2), lay, S, α, A, x, β, y, i, m, n)
end
@inline gemv_n_rows!(::Val{0}, ::Layout, ::Type, α, A, x, β, y, i::Int, m::Int, n::Int) =
    nothing
@inline function gemv_n_rows!(::Val{w}, lay::Layout, ::Type{S}, α, A, x, β, y, i::Int,
                              m::Int, n::Int) where {w,S}
    if i + w - 1 <= m
        gemv_n_block!(Val(w), Val(1), lay, S, α, A, x, β, y, i, n)
        i += w
    end
    return gemv_n_rows!(Val(w ÷ 2), lay, S, α, A, x, β, y, i, m, n)
end

# Rows i, ..., i + R w - 1 of y, all n columns. Real type.
@inline function gemv_n_block!(::Val{w}, ::Val{R}, lay::Layout, ::Type{S}, α::Real, A,
                               x::VecLike{<:Real}, β::Real, y, i::Int, n::Int) where {w,R,S}
    V = Vec{w,S}
    accs = ntuple(_ -> zero(V), Val(R))
    @inbounds for j in 1:n
        accs = gemv_n_step(accs, lay, A, V(widen_to(S, x[j])), i, j)
    end
    for r in 1:R
        store_block!(lay, Val(w), α, β, y, i + (r - 1) * w, accs[r])
    end
    return nothing
end
@inline function gemv_n_step(accs::NTuple{R,V}, lay::Layout, A, xj::V, i::Int,
                             j::Int) where {R,w,V<:Vec{w}}
    return ntuple(@inline(r -> fma(aget(lay, V, A, i + (r - 1) * w, j), xj, accs[r])),
                  Val(R))
end
# Complex type: vectors of real and imaginary parts per row vector.
@inline function gemv_n_block!(::Val{w}, ::Val{R}, lay::Layout, ::Type{S}, α::Number, A,
                               x::VecLike{<:Complex}, β::Number, y, i::Int,
                               n::Int) where {w,R,S}
    F = real(S)
    V = Vec{w,F}
    res = ntuple(_ -> zero(V), Val(R))
    ims = ntuple(_ -> zero(V), Val(R))
    # One column per iteration: unrolled, it spilled for znver3 (`@nounroll`).
    @inbounds @nounroll for j in 1:n
        xj = widen_to(F, x[j])
        res, ims = gemv_n_step(res, ims, lay, A, V(real(xj)), V(imag(xj)), i, j)
    end
    for r in 1:R
        store_block!(lay, Val(w), α, β, y, i + (r - 1) * w, res[r], ims[r])
    end
    return nothing
end
@inline function gemv_n_step(res::NTuple{R,V}, ims::NTuple{R,V}, lay::Layout, A, xr::V,
                             xi::V, i::Int, j::Int) where {R,w,V<:Vec{w}}
    pairs = ntuple(@inline(r -> begin
                               ar, ai = asget(lay, V, A, i + (r - 1) * w, j)
                               split_fma(Val(false), res[r], ims[r], ar, ai, xr, xi)
                           end), Val(R))
    return (map(first, pairs), map(last, pairs))
end
