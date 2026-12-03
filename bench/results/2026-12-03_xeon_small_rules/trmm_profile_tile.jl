# Left trmm! with op(A) = A: Fast() against Fast with the :avx512 table profile, with and without a workspace.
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
@noinline run!(u, t, A, B, B0, alg) = (copyto!(B, B0); IB.trmm!('L', u, t, 'N', 1.0, A, B, alg))
@noinline runws!(u, t, A, B, B0, ws, alg) = (copyto!(B, B0); IB.trmm!('L', u, t, 'N', 1.0, A, B, ws, alg))
function main()
    rng = Xoshiro(parse(Int, get(ENV, "SEED", "1")))
    println("T,uplo,trans,m,n,plain_ns,profile_ns,ratio,plain_ws_ns,profile_ws_ns,ratio_ws")
    for T in (ComplexF64, ComplexF32, Float64), u in ('L', 'U'), t in ('N', 'T')
        T <: Real && t == 'T' && continue
        plain = IB.Fast(); prof = IB.Fast(IB.gemm_profile(T, :avx512))
        for (m, n) in ((8, 8), (16, 16), (32, 32), (48, 48), (64, 64), (96, 96), (128, 128), (128, 16), (192, 192), (256, 256), (384, 384), (512, 512), (512, 64))
            A = rand(rng, T, m, m); B0 = rand(rng, T, m, n); B = similar(B0)
            ws = zeros(UInt8, max(IB.trmm_workspace_size(T, 'L', m, n, plain), IB.trmm_workspace_size(T, 'L', m, n, prof)))
            reps = max(5, min(5000, 60_000_000 ÷ (m * m * n + 500)))
            a = timeit(run!, u, t, A, B, B0, plain; reps); b = timeit(run!, u, t, A, B, B0, prof; reps)
            c = timeit(runws!, u, t, A, B, B0, ws, plain; reps); d = timeit(runws!, u, t, A, B, B0, ws, prof; reps)
            println(T, ",", u, ",", t, ",", m, ",", n, ",", round(Int, a), ",", round(Int, b), ",", round(b / a; digits=3), ",", round(Int, c), ",", round(Int, d), ",", round(d / c; digits=3))
            flush(stdout)
        end
    end
end
main()
