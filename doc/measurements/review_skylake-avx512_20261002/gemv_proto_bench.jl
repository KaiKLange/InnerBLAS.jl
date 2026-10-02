include(joinpath(@__DIR__, "gemv_proto.jl"))
using .GemvProto, InnerBLAS, LinearAlgebra, Chairmarks, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
tmin(b) = minimum(b).time
# Correctness: N equals the Reference bit for bit; T equals per-column Vectorized dot + store.
for T in (Float64, Float32), (m, n) in ((1,1), (5,7), (17, 3), (64, 64), (100, 37), (257, 129), (3, 1000))
    W = IB.default_width(T)
    A = rand(T, m, n); x = rand(T, n); y0 = rand(T, m)
    for β in (T(0), T(-1.3))
        y1 = copy(y0); y2 = copy(y0)
        IB.gemv!('N', T(0.7), A, x, β, y1, IB.Reference())
        GemvProto.gemvN!(Val(W), Val(8), T(0.7), A, x, β, y2)
        y1 == y2 || println("N mismatch T=$T m=$m n=$n β=$β maxdiff=", maximum(abs.(y1 .- y2)))
        xt = rand(T, m); z1 = rand(T, n); z2 = copy(z1)
        GemvProto.gemvT!(Val(W), Val(2), Val(4), T(0.7), A, xt, β, z2)
        for j in 1:n
            s = IB.dot(view(A, :, j), xt, IB.Vectorized{W,2}())
            z1[j] = IB.fma_axpy(T(0.7), s, iszero(β) ? -zero(T) : IB.scale(β, z1[j]))
        end
        z1 == z2 || println("T mismatch T=$T m=$m n=$n β=$β maxdiff=", maximum(abs.(z1 .- z2)))
    end
end
println("correctness checked")
function row(name, T, m, n, secs, bytes)
    @printf("%-10s %-8s %7d x %7d %12.1f ns %8.2f GB/s\n", name, T, m, n, secs*1e9, bytes/secs/1e9)
end
for T in (Float64,), (m, n) in ((16,16), (64,64), (256,256), (1024,1024), (4096,4096), (2^14, 8), (2^18, 8), (8, 2^14), (8, 2^18), (60, 60), (200, 200))
    W = IB.default_width(T)
    A = rand(T, m, n); x = rand(T, n); y = rand(T, m); xt = rand(T, m); z = rand(T, n)
    α = T(0.7); β = T(-1.3)
    bytes = (m*n + n + 2m) * sizeof(T)
    b = @be GemvProto.gemvN!(Val($W), Val(8), $α, $A, $x, $β, $y) seconds=0.3; row("protoN", T, m, n, tmin(b), bytes)
    b = @be BLAS.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3; row("openblasN", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvN!(Val($W), Val(4), $α, $A, $x, $β, $y) seconds=0.3; row("protoN R4", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvN!(Val($W), Val(16), $α, $A, $x, $β, $y) seconds=0.3; row("protoN R16", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvN_pf!(Val($W), Val(8), Val(4), $α, $A, $x, $β, $y) seconds=0.3; row("protoN pf4", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvN_pf!(Val($W), Val(8), Val(12), $α, $A, $x, $β, $y) seconds=0.3; row("protoN pf12", T, m, n, tmin(b), bytes)
    b = @be IB.gemv!('N', $α, $A, $x, $β, $y) seconds=0.3; row("referenceN", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvT!(Val($W), Val(2), Val(4), $α, $A, $xt, $β, $z) seconds=0.3; row("protoT", T, m, n, tmin(b), bytes)
    b = @be BLAS.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3; row("openblasT", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvT!(Val($W), Val(4), Val(2), $α, $A, $xt, $β, $z) seconds=0.3; row("protoT U4C2", T, m, n, tmin(b), bytes)
    b = @be GemvProto.gemvT!(Val($W), Val(1), Val(8), $α, $A, $xt, $β, $z) seconds=0.3; row("protoT U1C8", T, m, n, tmin(b), bytes)
    b = @be IB.gemv!('T', $α, $A, $xt, $β, $z) seconds=0.3; row("referenceT", T, m, n, tmin(b), bytes)
end
