# The 'N' form of the Vectorized `gemv!` in register blocks.

# The 'N' form: blocks of U vectors of W rows, then blocks of U ÷ 2, U ÷ 4,
# ..., 1 vectors, then vectors of halving width, each a pass over all
# columns. For unit stride, rows left that these would take in more than one
# pass, other than whole vectors, take one pass instead: the whole vectors
# and a masked vector for the rows after them (`gemv_n_rest_call!`).
@inline function gemv_n!(::Val{W}, ::Val{U}, lay::Layout, α::Number, A, x, β::Number, y,
                         m::Int, n::Int) where {W,U}
    i = 1
    while i + U * W - 1 <= m
        gemv_n_block!(Val(W), Val(U), lay, α, A, x, β, y, i, n)
        i += U * W
    end
    rows = m - i + 1
    if lay isa UnitStride && rows % W != 0 && (rows > W || !ispow2(rows))
        gemv_n_rest_call!(Val(W), Val(U - 1), α, A, x, β, y, i, m, n)
    else
        i = gemv_n_vectors!(Val(W), Val(U ÷ 2), lay, α, A, x, β, y, i, m, n)
        gemv_n_rows!(Val(W ÷ 2), lay, α, A, x, β, y, i, m, n)
    end
    return nothing
end

# The rows i, ..., m, fewer than (R + 1) W and not a multiple of W, in one
# pass over the columns: whole vectors and a masked one for the rows after
# them. With vectors of halving width, each a pass, 7 rows of Float64 took
# 2.2 to 2.8 times as long as 8 on a Xeon W-2145
# (`doc/measurements/sizes_skylake-avx512_20261008`). Not inlined: a call
# site per number of vectors changed the register allocation of the loops of
# the kernel. The call costs about 5 ns, so rows that the narrower vectors
# take in one pass do not take it.
@noinline function gemv_n_rest_call!(::Val{W}, ::Val{R}, α::Number, A, x, β::Number, y,
                                     i::Int, m::Int, n::Int) where {W,R}
    vectors, tail = divrem(m - i + 1, W)
    gemv_n_rest!(Val(W), Val(R), α, A, x, β, y, i, n, vectors, tail)
    return nothing
end
# `vectors` whole vectors, at most R, and a masked one of `tail` rows.
@inline function gemv_n_rest!(::Val{W}, ::Val{R}, α::Number, A, x, β::Number, y, i::Int,
                              n::Int, vectors::Int, tail::Int) where {W,R}
    if vectors == R
        gemv_n_partial!(Val(W), Val(R), α, A, x, β, y, i, n, tail)
    else
        gemv_n_rest!(Val(W), Val(R - 1), α, A, x, β, y, i, n, vectors, tail)
    end
    return nothing
end
# Without whole vectors, a vector of the least width of W, W ÷ 2, ..., 1 that
# holds the rows, masked unless they fill it: on a Xeon W-2145, a masked
# vector of 64 bytes for 1, 2 or 4 rows of Float64 took 1.1 times as long as
# a vector of their width.
@inline function gemv_n_rest!(::Val{W}, ::Val{0}, α::Number, A, x, β::Number, y, i::Int,
                              n::Int, vectors::Int, tail::Int) where {W}
    if tail == W
        gemv_n_block!(Val(W), Val(1), UnitStride(), α, A, x, β, y, i, n)
    elseif W > 1 && 2tail <= W
        gemv_n_rest!(Val(W ÷ 2), Val(0), α, A, x, β, y, i, n, 0, tail)
    else
        gemv_n_partial!(Val(W), Val(0), α, A, x, β, y, i, n, tail)
    end
    return nothing
end

# Rows i, ..., i + R W + tail - 1 of y, all n columns: R whole vectors and a
# vector of `tail` rows, 0 < tail < W. Masked loads and stores keep to the
# rows of the call. Unit stride only.
@inline function gemv_n_partial!(::Val{W}, ::Val{R}, α::Real, A, x::VecLike{<:Real},
                                 β::Real, y, i::Int, n::Int, tail::Int) where {W,R}
    T = eltype(A)
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(R))
    last = zero(V)
    k = i + R * W
    @inbounds @nounroll for j in 1:n
        xj = V(x[j])
        accs = gemv_n_step(accs, UnitStride(), A, xj, i, j)
        last = fma(aget_partial(Val(W), A, k, j, tail), xj, last)
    end
    for r in 1:R
        store_block!(UnitStride(), Val(W), α, β, y, i + (r - 1) * W, accs[r])
    end
    previous = iszero(β) ? V(-zero(T)) : V(β) * rget_partial(UnitStride(), Val(W), y, k,
                                                              tail)
    mask = Vec{W,Int}(ntuple(identity, Val(W))) <= tail
    vstore(fma(V(α), last, previous), pointer(y, k), mask)
    return nothing
end
@inline function gemv_n_partial!(::Val{W}, ::Val{R}, α::Number, A,
                                 x::VecLike{<:Complex}, β::Number, y, i::Int, n::Int,
                                 tail::Int) where {W,R}
    Rt = real(eltype(A))
    V = Vec{W,Rt}
    res = ntuple(_ -> zero(V), Val(R))
    ims = ntuple(_ -> zero(V), Val(R))
    lr = li = zero(V)
    k = i + R * W
    @inbounds @nounroll for j in 1:n
        xj = x[j]
        xr, xi = V(real(xj)), V(imag(xj))
        res, ims = gemv_n_step(res, ims, UnitStride(), A, xr, xi, i, j)
        ar, ai = asget_partial(Val(W), A, k, j, tail)
        lr, li = split_fma(Val(false), lr, li, ar, ai, xr, xi)
    end
    for r in 1:R
        store_block!(UnitStride(), Val(W), α, β, y, i + (r - 1) * W, res[r], ims[r])
    end
    if iszero(β)
        tr = ti = V(-zero(Rt))
    else
        yr, yi = deinterleave(rget_partial(UnitStride(), Val(W), y, k, tail))
        tr, ti = split_scale(β, yr, yi)
    end
    mask = Vec{2W,Int}(ntuple(identity, Val(2W))) <= 2tail
    vstore(interleave(split_axpy(α, lr, li, tr, ti)...), Ptr{Rt}(pointer(y, k)), mask)
    return nothing
end
@inline gemv_n_vectors!(::Val{W}, ::Val{0}, ::Layout, α, A, x, β, y, i::Int, m::Int,
                         n::Int) where {W} = i
# Blocks of R vectors while they fit, then of R ÷ 2, ...: for a U that is
# not a power of two, such as 3, a size takes more than one block.
@inline function gemv_n_vectors!(::Val{W}, ::Val{R}, lay::Layout, α, A, x, β, y, i::Int,
                                 m::Int, n::Int) where {W,R}
    while i + R * W - 1 <= m
        gemv_n_block!(Val(W), Val(R), lay, α, A, x, β, y, i, n)
        i += R * W
    end
    return gemv_n_vectors!(Val(W), Val(R ÷ 2), lay, α, A, x, β, y, i, m, n)
end
@inline gemv_n_rows!(::Val{0}, ::Layout, α, A, x, β, y, i::Int, m::Int, n::Int) = nothing
@inline function gemv_n_rows!(::Val{w}, lay::Layout, α, A, x, β, y, i::Int, m::Int,
                              n::Int) where {w}
    if i + w - 1 <= m
        gemv_n_block!(Val(w), Val(1), lay, α, A, x, β, y, i, n)
        i += w
    end
    return gemv_n_rows!(Val(w ÷ 2), lay, α, A, x, β, y, i, m, n)
end

# Rows i, ..., i + R w - 1 of y, all n columns. Real type.
@inline function gemv_n_block!(::Val{w}, ::Val{R}, lay::Layout, α::Real, A,
                               x::VecLike{<:Real}, β::Real, y, i::Int, n::Int) where {w,R}
    T = eltype(A)
    V = Vec{w,T}
    accs = ntuple(_ -> zero(V), Val(R))
    @inbounds for j in 1:n
        accs = gemv_n_step(accs, lay, A, V(x[j]), i, j)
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
@inline function gemv_n_block!(::Val{w}, ::Val{R}, lay::Layout, α::Number, A,
                               x::VecLike{<:Complex}, β::Number, y, i::Int,
                               n::Int) where {w,R}
    Rt = real(eltype(A))
    V = Vec{w,Rt}
    res = ntuple(_ -> zero(V), Val(R))
    ims = ntuple(_ -> zero(V), Val(R))
    # One column per iteration: unrolled, it spilled for znver3 (`@nounroll`).
    @inbounds @nounroll for j in 1:n
        xj = x[j]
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
