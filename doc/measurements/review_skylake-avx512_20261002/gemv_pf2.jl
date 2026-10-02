using SIMD, Chairmarks, Printf, LinearAlgebra
using SIMD: Vec, vload, vstore
BLAS.set_num_threads(1)
@inline function prefetch(p::Ptr, ::Val{L}) where {L}
    ccall("llvm.prefetch.p0", llvmcall, Cvoid, (Ptr{Cvoid}, Int32, Int32, Int32), p, Int32(0), Int32(L), Int32(1))
end
@inline function nstep(accs::NTuple{R,V}, colp::Ptr{T}, xj::V) where {R,W,T,V<:Vec{W,T}}
    return ntuple(@inline(r -> fma(vload(V, colp + (r - 1) * W * sizeof(T)), xj, accs[r])), Val(R))
end
@inline function block!(::Val{W}, ::Val{R}, ::Val{D}, ::Val{L}, pA::Ptr{T}, lda::Int, px::Ptr{T}, py::Ptr{T}, n::Int, α::T, β::T, i0::Int) where {W,R,D,L,T}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(R))
    colp = pA + (i0 - 1) * sizeof(T)
    step = lda * sizeof(T)
    lines = max(1, (R * W * sizeof(T)) ÷ 64)
    for j in 1:n
        xj = V(unsafe_load(px, j))
        if D > 0 && j + D <= n
            q = colp + D * step
            for l in 0:(lines - 1)
                prefetch(q + 64l, Val(L))
            end
        end
        accs = nstep(accs, colp, xj)
        colp += step
    end
    p = py + (i0 - 1) * sizeof(T)
    for r in 1:R
        q = p + (r - 1) * W * sizeof(T)
        vstore(fma(V(α), accs[r], V(β) * vload(V, q)), q)
    end
end
function gemvN!(::Val{W}, ::Val{R}, ::Val{D}, ::Val{L}, α::T, A::Matrix{T}, x, β::T, y) where {W,R,D,L,T}
    m, n = size(A); lda = m
    GC.@preserve A x y begin
        pA = pointer(A); px = pointer(x); py = pointer(y)
        i = 1
        while i + R * W - 1 <= m
            block!(Val(W), Val(R), Val(D), Val(L), pA, lda, px, py, n, α, β, i)
            i += R * W
        end
    end
    return y
end
T = Float64
for (m, n) in ((4096, 4096), (8192, 8192), (2048, 2048), (1024, 1024))
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); α = T(0.7); β = T(-1.3)
    bytes = (m*n + n + 2m) * 8
    gb(b) = bytes / minimum(b).time / 1e9
    print(@sprintf("%5d x %5d  openblas %5.1f |", m, n, gb(@be BLAS.gemv!('N', $α, $A, $x, $β, $y) seconds=0.4)))
    for (R, D, L) in ((8,0,3), (8,8,2), (8,16,2), (8,32,2), (8,16,1), (8,32,1), (8,64,1), (16,16,2), (16,32,1), (4,32,2), (4,64,1))
        b = @be gemvN!($(Val(8)), $(Val(R)), $(Val(D)), $(Val(L)), $α, $A, $x, $β, $y) seconds=0.4
        print(@sprintf(" R%d D%d t%d %5.1f", R, D, 3-L, gb(b)))
    end
    println()
end
