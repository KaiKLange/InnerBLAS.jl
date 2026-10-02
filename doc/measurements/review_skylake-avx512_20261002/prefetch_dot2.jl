using InnerBLAS, SIMD, Chairmarks, Printf, LinearAlgebra
using SIMD: Vec, vload
const IB = InnerBLAS
include(joinpath(@__DIR__, "gemv_proto.jl"))
using .GemvProto
BLAS.set_num_threads(1)
@inline prefetch(p::Ptr) = ccall("llvm.prefetch.p0", llvmcall, Cvoid, (Ptr{Cvoid}, Int32, Int32, Int32), p, Int32(0), Int32(3), Int32(1))
@inline function pf_step(accs::NTuple{U,V}, px::Ptr{T}, py::Ptr{T}, off::Int) where {U,W,T,V<:Vec{W,T}}
    return ntuple(@inline(u -> fma(vload(V, px + off + (u-1)*W*sizeof(T)), vload(V, py + off + (u-1)*W*sizeof(T)), accs[u])), Val(U))
end
function dot_pf(::Val{W}, ::Val{U}, ::Val{D}, px::Ptr{T}, py::Ptr{T}, n::Int) where {W,U,D,T}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    i = 1
    lines = U*W*sizeof(T) ÷ 64
    while i + U * W - 1 <= n
        off = (i - 1) * sizeof(T)
        if D > 0
            for u in 0:(lines - 1)
                prefetch(px + off + D + 64u); prefetch(py + off + D + 64u)
            end
        end
        accs = pf_step(accs, px, py, off)
        i += U * W
    end
    s = IB.hsum(IB.tree_sum(accs))
    t = zero(T)
    while i <= n
        t = fma(unsafe_load(px, i), unsafe_load(py, i), t); i += 1
    end
    return s + t
end
T = Float64
gb(b, bytes) = bytes / minimum(b).time / 1e9
for n in (16384, 49984, 65536, 99968, 1_000_000)
    x = rand(T, n); y = rand(T, n); px = pointer(x); py = pointer(y)
    @assert dot_pf(Val(8), Val(4), Val(0), px, py, n) == IB.dot(x, y)
    b0 = @be IB.dot($x, $y) seconds=0.2
    res = [gb((@be dot_pf($(Val(8)), $(Val(4)), $(Val(D)), $px, $py, $n) seconds=0.2), 2n*8) for D in (0, 256, 512, 1024, 2048)]
    @printf("n=%7d  package %5.1f | no pf %5.1f  pf256 %5.1f  pf512 %5.1f  pf1024 %5.1f  pf2048 %5.1f GB/s\n", n, gb(b0, 2n*8), res...)
end
# Float32 gemv prototype
for (m, n) in ((64, 64), (256, 256), (1024, 1024), (16384, 8))
    T = Float32; W = 16
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); α = T(0.7); β = T(-1.3); xt = rand(T, m); z = rand(T, n)
    bytes = (m*n + n + 2m) * sizeof(T)
    y1 = copy(y); IB.gemv!('N', α, A, x, β, y1, IB.Reference()); y2 = copy(y); GemvProto.gemvN!(Val(W), Val(8), α, A, x, β, y2); @assert y1 == y2
    b1 = @be GemvProto.gemvN!($(Val(W)), $(Val(8)), $α, $A, $x, $β, $y) seconds=0.3
    b2 = @be BLAS.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3
    b3 = @be IB.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3
    b4 = @be GemvProto.gemvT!($(Val(W)), $(Val(2)), $(Val(4)), $α, $A, $xt, $β, $z) seconds=0.3
    b5 = @be BLAS.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3
    b6 = @be IB.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3
    @printf("Float32 %5d x %5d  N: proto %8.1f ns  openblas %8.1f  reference %9.1f | T: proto %8.1f  openblas %8.1f  reference %9.1f\n", m, n,
        minimum(b1).time*1e9, minimum(b2).time*1e9, minimum(b3).time*1e9, minimum(b4).time*1e9, minimum(b5).time*1e9, minimum(b6).time*1e9)
end
