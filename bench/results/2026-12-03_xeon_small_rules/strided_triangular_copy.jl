# Fast transposed trmv!/trsv! with a strided x: direct against the copy into a workspace.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
@noinline function timeit(f::F, args...; reps) where {F}
    f(args...); best = Inf
    for r in 1:7
        t = time_ns()
        for _ in 1:reps; f(args...); end
        best = min(best, (time_ns() - t) / reps)
    end
    return best
end
# The direct call; the copy as the Fast entry does it, forced.
@noinline direct!(f, u, t, A, x, x0) = (copyto!(x, x0); f(u, t, 'N', A, x, IB.Fast()))
@noinline function copied!(f, u, t, A, x, x0, tmp)
    copyto!(x, x0); copyto!(tmp, x); f(u, t, 'N', A, tmp, IB.Fast()); copyto!(x, tmp)
end
function main()
    rng = Xoshiro(parse(Int, get(ENV, "SEED", "1")))
    println("kernel,T,uplo,trans,step,n,direct_ns,copied_ns,ratio")
    for f in (IB.trmv!, IB.trsv!), T in (Float64, Float32, ComplexF64, ComplexF32), (u, t) in (('U', 'T'), ('L', 'C')), step in (2, -3)
        for n in (8, 16, 24, 32, 48, 64, 80, 95, 112, 128, 160, 192, 224, 256, 320, 384, 448, 511, 640, 768, 1024)
            A = rand(rng, T, n, n) + n * I; x0 = rand(rng, T, n); buf = zeros(T, 3n + 3)
            x = step > 0 ? view(buf, 1:step:(1 + (n - 1) * step)) : view(buf, (1 + (n - 1) * (-step)):step:1)
            tmp = zeros(T, n)
            reps = max(30, min(20000, 30_000_000 ÷ (n * n + 200)))
            a = timeit(direct!, f, u, t, A, x, x0; reps); b = timeit(copied!, f, u, t, A, x, x0, tmp; reps)
            println(nameof(f), ",", T, ",", u, ",", t, ",", step, ",", n, ",", round(a; digits=1), ",", round(b; digits=1), ",", round(a / b; digits=3))
        end
    end
end
main()
