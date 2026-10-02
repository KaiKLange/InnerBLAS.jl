# Prototype of a Vectorized gemv for real element types, outside the package.
# N form: register-blocked axpy form, R vectors of W rows per block, all columns
# per block, accumulators from zero, store y = fma(α, acc, β y) (the Reference
# order for every element). T form: C columns per group, U accumulators per
# column (the order of the Vectorized dot per column), then the same store.
module GemvProto
using SIMD: Vec, vload, vstore
using InnerBLAS: InnerBLAS
const IB = InnerBLAS

@inline function nblock_step(accs::NTuple{R,V}, colp::Ptr{T}, xj::V) where {R,W,T,V<:Vec{W,T}}
    return ntuple(@inline(r -> fma(vload(V, colp + (r - 1) * W * sizeof(T)), xj, accs[r])), Val(R))
end

# Rows i0 .. i0 + R W - 1 of y, all n columns.
@inline function gemvN_block!(::Val{W}, ::Val{R}, pA::Ptr{T}, lda::Int, px::Ptr{T}, py::Ptr{T},
                              n::Int, α::T, β::T, i0::Int) where {W,R,T}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(R))
    colp = pA + (i0 - 1) * sizeof(T)
    step = lda * sizeof(T)
    j = 1
    while j <= n
        xj = V(unsafe_load(px, j))
        accs = nblock_step(accs, colp, xj)
        colp += step
        j += 1
    end
    p = py + (i0 - 1) * sizeof(T)
    for r in 1:R
        q = p + (r - 1) * W * sizeof(T)
        yv = iszero(β) ? V(-zero(T)) : V(β) * vload(V, q)
        vstore(fma(V(α), accs[r], yv), q)
    end
    return nothing
end

@inline prefetch(p::Ptr) =
    ccall("llvm.prefetch.p0", llvmcall, Cvoid, (Ptr{Cvoid}, Int32, Int32, Int32), p, Int32(0), Int32(3), Int32(1))
@inline function gemvN_block_pf!(::Val{W}, ::Val{R}, ::Val{D}, pA::Ptr{T}, lda::Int, px::Ptr{T}, py::Ptr{T},
                              n::Int, α::T, β::T, i0::Int) where {W,R,D,T}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(R))
    colp = pA + (i0 - 1) * sizeof(T)
    step = lda * sizeof(T)
    j = 1
    lines = max(1, (R * W * sizeof(T)) ÷ 64)
    while j <= n
        xj = V(unsafe_load(px, j))
        if j + D <= n
            q = colp + D * step
            for l in 0:(lines - 1)
                prefetch(q + 64l)
            end
        end
        accs = nblock_step(accs, colp, xj)
        colp += step
        j += 1
    end
    p = py + (i0 - 1) * sizeof(T)
    for r in 1:R
        q = p + (r - 1) * W * sizeof(T)
        yv = iszero(β) ? V(-zero(T)) : V(β) * vload(V, q)
        vstore(fma(V(α), accs[r], yv), q)
    end
    return nothing
end
function gemvN_pf!(::Val{W}, ::Val{R}, ::Val{D}, α::T, A::AbstractMatrix{T}, x::AbstractVector{T}, β::T,
                y::AbstractVector{T}) where {W,R,D,T}
    m, n = size(A)
    lda = stride(A, 2)
    GC.@preserve A x y begin
        pA = pointer(A); px = pointer(x); py = pointer(y)
        i = 1
        while i + R * W - 1 <= m
            gemvN_block_pf!(Val(W), Val(R), Val(D), pA, lda, px, py, n, α, β, i)
            i += R * W
        end
        i = ladder_vectors(Val(W), Val(R ÷ 2), pA, lda, px, py, n, α, β, i, m)
        i = ladder_rows(Val(W ÷ 2), pA, lda, px, py, n, α, β, i, m)
    end
    return y
end

# y = α A x + β y for A of size m × n, leading dimension lda, unit-stride x and y.
function gemvN!(::Val{W}, ::Val{R}, α::T, A::AbstractMatrix{T}, x::AbstractVector{T}, β::T,
                y::AbstractVector{T}) where {W,R,T}
    m, n = size(A)
    lda = stride(A, 2)
    GC.@preserve A x y begin
        pA = pointer(A); px = pointer(x); py = pointer(y)
        i = 1
        while i + R * W - 1 <= m
            gemvN_block!(Val(W), Val(R), pA, lda, px, py, n, α, β, i)
            i += R * W
        end
        # Remaining full vectors: blocks of R/2, R/4, ..., 1 vectors.
        i = ladder_vectors(Val(W), Val(R ÷ 2), pA, lda, px, py, n, α, β, i, m)
        # Fewer than W rows: vectors of halving width.
        i = ladder_rows(Val(W ÷ 2), pA, lda, px, py, n, α, β, i, m)
    end
    return y
end
@inline ladder_vectors(::Val{W}, ::Val{0}, pA, lda, px, py, n, α, β, i, m) where {W} = i
@inline function ladder_vectors(::Val{W}, ::Val{R}, pA, lda, px, py, n, α, β, i, m) where {W,R}
    if i + R * W - 1 <= m
        gemvN_block!(Val(W), Val(R), pA, lda, px, py, n, α, β, i)
        i += R * W
    end
    return ladder_vectors(Val(W), Val(R ÷ 2), pA, lda, px, py, n, α, β, i, m)
end
@inline ladder_rows(::Val{0}, pA, lda, px, py, n, α, β, i, m) = i
@inline function ladder_rows(::Val{w}, pA, lda, px, py, n, α, β, i, m) where {w}
    if i + w - 1 <= m
        gemvN_block!(Val(w), Val(1), pA, lda, px, py, n, α, β, i)
        i += w
    end
    return ladder_rows(Val(w ÷ 2), pA, lda, px, py, n, α, β, i, m)
end

# T form. Columns j0 .. j0 + C - 1, U accumulators each; x of length m.
@inline function tstep(accs::NTuple{U,V}, colp::Ptr{T}, xs::NTuple{U,V}) where {U,W,T,V<:Vec{W,T}}
    return ntuple(@inline(u -> fma(vload(V, colp + (u - 1) * W * sizeof(T)), xs[u], accs[u])), Val(U))
end
@inline function tgroup_step(accs::NTuple{C,NTuple{U,V}}, cols::NTuple{C,Ptr{T}}, off::Int,
                             xs::NTuple{U,V}) where {C,U,W,T,V<:Vec{W,T}}
    return ntuple(@inline(c -> tstep(accs[c], cols[c] + off, xs)), Val(C))
end
# Vector u of the remainder, if it exists: accumulator u of every column.
@inline function tstep_bounded(accs::NTuple{U,V}, colp::Ptr{T}, xs::NTuple{U,V}, i::Int,
                               m::Int) where {U,W,T,V<:Vec{W,T}}
    return ntuple(@inline(u -> i + u * W - 1 <= m ?
                              fma(vload(V, colp + (u - 1) * W * sizeof(T)), xs[u], accs[u]) :
                              accs[u]), Val(U))
end
@inline function tgroup_rem(accs::NTuple{C,NTuple{U,V}}, cols::NTuple{C,Ptr{T}}, px::Ptr{T},
                            i::Int, m::Int) where {C,U,W,T,V<:Vec{W,T}}
    off = (i - 1) * sizeof(T)
    xs = ntuple(@inline(u -> i + u * W - 1 <= m ? vload(V, px + off + (u - 1) * W * sizeof(T)) :
                            zero(V)), Val(U))
    return ntuple(@inline(c -> tstep_bounded(accs[c], cols[c] + off, xs, i, m)), Val(C))
end
@inline group_sums(accs::NTuple{C,NTuple{U,V}}) where {C,U,V} =
    ntuple(@inline(c -> IB.hsum(IB.tree_sum(accs[c]))), Val(C))
@inline function ttail_step(tails::NTuple{C,T}, cols::NTuple{C,Ptr{T}}, i::Int, xi::T) where {C,T}
    return ntuple(@inline(c -> fma(unsafe_load(cols[c], i), xi, tails[c])), Val(C))
end
@inline function gemvT_group!(::Val{W}, ::Val{U}, ::Val{C}, pA::Ptr{T}, lda::Int, px::Ptr{T},
                              py::Ptr{T}, m::Int, α::T, β::T, j0::Int) where {W,U,C,T}
    V = Vec{W,T}
    accs = ntuple(_ -> ntuple(_ -> zero(V), Val(U)), Val(C))
    cols = ntuple(c -> pA + (j0 + c - 2) * lda * sizeof(T), Val(C))
    i = 1
    while i + U * W - 1 <= m
        off = (i - 1) * sizeof(T)
        xs = ntuple(@inline(u -> vload(V, px + off + (u - 1) * W * sizeof(T))), Val(U))
        accs = tgroup_step(accs, cols, off, xs)
        i += U * W
    end
    accs = tgroup_rem(accs, cols, px, i, m)
    i += W * ((m - i + 1) ÷ W)
    sums = group_sums(accs)
    tails = ntuple(_ -> zero(T), Val(C))
    while i <= m
        tails = ttail_step(tails, cols, i, unsafe_load(px, i))
        i += 1
    end
    for c in 1:C
        s = sums[c] + tails[c]
        q = py + (j0 + c - 2) * sizeof(T)
        yold = iszero(β) ? -zero(T) : β * unsafe_load(q)
        unsafe_store!(q, fma(α, s, yold))
    end
    return nothing
end

function gemvT!(::Val{W}, ::Val{U}, ::Val{C}, α::T, A::AbstractMatrix{T}, x::AbstractVector{T},
                β::T, y::AbstractVector{T}) where {W,U,C,T}
    m, n = size(A)
    lda = stride(A, 2)
    GC.@preserve A x y begin
        pA = pointer(A); px = pointer(x); py = pointer(y)
        j = 1
        while j + C - 1 <= n
            gemvT_group!(Val(W), Val(U), Val(C), pA, lda, px, py, m, α, β, j)
            j += C
        end
        while j <= n
            gemvT_group!(Val(W), Val(U), Val(1), pA, lda, px, py, m, α, β, j)
            j += 1
        end
    end
    return y
end
end # module
module GemvProto2
using SIMD: Vec, vload, vstore
# N form with y resident in cache: column groups of C, each sweeping all rows.
# Needs y to hold the accumulators, so it is the Reference order only with β == 0
# (y is zeroed first, and α applied at the end): y = fma(α, Σ_j a_ij x_j, -0.0).
@inline function cstep(yv::V, cols::NTuple{C,Ptr{T}}, off::Int, xs::NTuple{C,V}) where {C,W,T,V<:Vec{W,T}}
    for c in 1:C
        yv = fma(vload(V, cols[c] + off), xs[c], yv)
    end
    return yv
end
function gemvN_cols_beta0!(::Val{W}, ::Val{C}, α::T, A::AbstractMatrix{T}, x::AbstractVector{T},
                           y::AbstractVector{T}) where {W,C,T}
    m, n = size(A)
    lda = stride(A, 2)
    V = Vec{W,T}
    GC.@preserve A x y begin
        pA = pointer(A); px = pointer(x); py = pointer(y)
        fill!(y, zero(T))
        j = 1
        while j + C - 1 <= n
            cols = ntuple(c -> pA + (j + c - 2) * lda * sizeof(T), Val(C))
            xs = ntuple(c -> V(unsafe_load(px, j + c - 1)), Val(C))
            i = 1
            while i + W - 1 <= m
                off = (i - 1) * sizeof(T)
                q = py + off
                vstore(cstep(vload(V, q), cols, off, xs), q)
                i += W
            end
            while i <= m
                yi = unsafe_load(py, i)
                for c in 1:C
                    yi = fma(unsafe_load(cols[c], i), unsafe_load(px, j + c - 1), yi)
                end
                unsafe_store!(py, yi, i)
                i += 1
            end
            j += C
        end
        while j <= n
            colp = pA + (j - 1) * lda * sizeof(T)
            xj = unsafe_load(px, j)
            for i in 1:m
                unsafe_store!(py, fma(unsafe_load(colp, i), xj, unsafe_load(py, i)), i)
            end
            j += 1
        end
        for i in 1:m
            unsafe_store!(py, fma(α, unsafe_load(py, i), -zero(T)), i)
        end
    end
    return y
end
end
