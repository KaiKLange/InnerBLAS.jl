# ger! layouts: default algorithm and Reference, StableRNG inputs; median of a
# 50 ms Chairmarks sample per case, one line per case.
using InnerBLAS, Chairmarks, StableRNGs
const IB = InnerBLAS
rng = StableRNG(2026)
stepped(v, s) = s == 1 ? copy(v) : (o = zeros(eltype(v), 2length(v)); w = view(o, s > 0 ? (1:2:2length(v)) : (2length(v)-1:-2:1)); copyto!(w, v); w)
for T in (Float32, Float64, ComplexF32, ComplexF64), n in (64, 256, 1024)
    x0, y0, A = randn(rng, T, n), randn(rng, T, n), randn(rng, T, n, n)
    α = T(1e-3)
    for (lname, sx, sy) in (("dense", 1, 1), ("x2", 2, 1), ("y2", 1, 2), ("rev", -2, -2))
        x, y = stepped(x0, sx), stepped(y0, sy)
        for (aname, alg) in (("default", IB.default_algorithm(IB.ger!, x0, y0, A)), ("ref", IB.Reference()))
            aname == "ref" && n == 1024 && continue
            b = @be IB.ger!(α, x, y, A, alg) seconds = 0.05
            println("$T $n $lname $aname\t", 1e9 * Chairmarks.median(b).time)
        end
    end
end
