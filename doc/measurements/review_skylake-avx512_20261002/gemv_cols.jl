using SIMD, Chairmarks, Printf, LinearAlgebra
using SIMD: Vec, vload, vstore
BLAS.set_num_threads(1)
@inline function cstep(yv::V, cols::NTuple{C,Ptr{T}}, off::Int, xs::NTuple{C,V}) where {C,W,T,V<:Vec{W,T}}
    for c in 1:C
        yv = fma(vload(V, cols[c] + off), xs[c], yv)
    end
    return yv
end
# β == 0: y zeroed, column groups of C over row chunks of MB rows, α at the end.
function gemv_cols!(::Val{W}, ::Val{C}, MB::Int, α::T, A::AbstractMatrix{T}, x, y) where {W,C,T}
    m, n = size(A); lda = stride(A, 2)
    V = Vec{W,T}
    GC.@preserve A x y begin
        pA = pointer(A); px = pointer(x); py = pointer(y)
        fill!(y, zero(T))
        i0 = 1
        while i0 <= m
            i1 = min(m, i0 + MB - 1)
            j = 1
            while j + C - 1 <= n
                cols = ntuple(c -> pA + (j + c - 2) * lda * sizeof(T), Val(C))
                xs = ntuple(c -> V(unsafe_load(px, j + c - 1)), Val(C))
                i = i0
                while i + W - 1 <= i1
                    off = (i - 1) * sizeof(T)
                    q = py + off
                    vstore(cstep(vload(V, q), cols, off, xs), q)
                    i += W
                end
                while i <= i1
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
                for i in i0:i1
                    unsafe_store!(py, fma(unsafe_load(colp, i), xj, unsafe_load(py, i)), i)
                end
                j += 1
            end
            i0 = i1 + 1
        end
        for i in 1:m
            unsafe_store!(py, fma(α, unsafe_load(py, i), -zero(T)), i)
        end
    end
    return y
end
T = Float64
for (m, n) in ((1024, 1024), (2048, 2048), (4096, 4096), (8192, 8192)), pad in (0, 8)
    P = rand(T, m + pad, n); A = view(P, 1:m, :); x = rand(T, n); y = rand(T, m); α = T(0.7)
    bytes = (m*n + n + 2m) * 8
    gb(b) = bytes / minimum(b).time / 1e9
    print(@sprintf("%5d x %5d pad %d  openblas %5.1f |", m, n, pad, gb(@be BLAS.gemv!('N', $α, $A, $x, $(T(0)), $y) seconds=0.4)))
    for (C, MB) in ((4, typemax(Int)), (8, typemax(Int)), (4, 512), (4, 2048), (8, 2048), (4, 8192), (8, 8192), (16, 2048))
        b = @be gemv_cols!($(Val(8)), $(Val(C)), $MB, $α, $A, $x, $y) seconds=0.4
        print(@sprintf(" C%d MB%s %5.1f", C, MB == typemax(Int) ? "all" : string(MB), gb(b)))
    end
    println()
end
