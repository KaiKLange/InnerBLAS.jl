# The 'N' form of the Vectorized `gemv!` in register blocks.

# The 'N' form: blocks of U vectors of W rows, then blocks of U ÷ 2, U ÷ 4,
# ..., 1 vectors, then vectors of halving width.
@inline function gemv_n!(::Val{W}, ::Val{U}, lay::Layout, α::Number, A, x, β::Number, y,
                         m::Int, n::Int) where {W,U}
    # A nearly full tail otherwise needs two or more passes over the columns.
    # Short tails cost less with the narrower vectors below.
    if lay isa UnitStride && W >= 8 && 2W - 2 <= m < 2W
        gemv_n_partial_pair!(Val(W), α, A, x, β, y, m - W, n)
        return nothing
    end
    i = 1
    while i + U * W - 1 <= m
        gemv_n_block!(Val(W), Val(U), lay, α, A, x, β, y, i, n)
        i += U * W
    end
    i = gemv_n_vectors!(Val(W), Val(U ÷ 2), lay, α, A, x, β, y, i, m, n)
    gemv_n_rows!(Val(W ÷ 2), lay, α, A, x, β, y, i, m, n)
    return nothing
end

# A full vector and a partial vector share one pass over the columns. Masked
# loads keep the final column in bounds, and only valid output lanes are stored.
# The real form is inlined: as a call, it changes the register allocation of
# the kernel, and with AVX-512 code for znver4 and znver5 the main loop of the
# Float64 blocks then reloads the column stride from the stack. The complex
# form is a call: inlined, its loop has 3 stack accesses with AVX2 code.
@inline function gemv_n_partial_pair!(::Val{W}, α::Real, A,
                                      x::VecLike{<:Real}, β::Real, y,
                                      tail::Int, n::Int) where {W}
    T = eltype(A)
    V = Vec{W,T}
    first = last = zero(V)
    @inbounds for j in 1:n
        xj = V(x[j])
        first = fma(aget(UnitStride(), V, A, 1, j), xj, first)
        last = fma(aget_partial(Val(W), A, W + 1, j, tail), xj, last)
    end
    store_block!(UnitStride(), Val(W), α, β, y, 1, first)
    previous = iszero(β) ? V(-zero(T)) : V(β) * rget_partial(UnitStride(), Val(W), y,
                                                              W + 1, tail)
    result = fma(V(α), last, previous)
    @inbounds for k in 1:tail
        y[W + k] = result[k]
    end
    return nothing
end

@noinline function gemv_n_partial_pair!(::Val{W}, α::Number, A,
                                      x::VecLike{<:Complex}, β::Number, y,
                                      tail::Int, n::Int) where {W}
    R = real(eltype(A))
    V = Vec{W,R}
    fr = fi = lr = li = zero(V)
    @inbounds for j in 1:n
        xj = x[j]
        xr, xi = V(real(xj)), V(imag(xj))
        ar, ai = asget(UnitStride(), V, A, 1, j)
        fr, fi = split_fma(Val(false), fr, fi, ar, ai, xr, xi)
        ar, ai = asget_partial(Val(W), A, W + 1, j, tail)
        lr, li = split_fma(Val(false), lr, li, ar, ai, xr, xi)
    end
    store_block!(UnitStride(), Val(W), α, β, y, 1, fr, fi)
    if iszero(β)
        tr = ti = V(-zero(R))
    else
        yr, yi = deinterleave(rget_partial(UnitStride(), Val(W), y, W + 1, tail))
        tr, ti = split_scale(β, yr, yi)
    end
    rr, ri = split_axpy(α, lr, li, tr, ti)
    @inbounds for k in 1:tail
        y[W + k] = complex(rr[k], ri[k])
    end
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
