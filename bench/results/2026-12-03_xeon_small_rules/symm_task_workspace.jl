# Plain symm! without borrowing (direct), with the task workspace forced, per shape.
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
@noinline direct!(s, A, B, C) = IB.symm_checked!(:symm!, Val(false), IB.side_flag(s), IB.uplo_flag('U'), 1.0, A, B, 0.0, C, nothing, IB.Fast())
@noinline borrow!(s, A, B, C) = IB.with_task_workspace(IB.symm!, IB.Fast(), eltype(C), (s, size(C)...), s, 'U', 1.0, A, B, 0.0, C)
function main()
    rng = Xoshiro(parse(Int, get(ENV, "SEED", "1")))
    println("T,side,k,other,direct_ns,borrow_ns,ratio")
    for T in (Float64, Float32, ComplexF64, ComplexF32), s in ('L', 'R'), k in (4, 6, 8, 10, 12, 14, 16, 20, 24, 32, 48, 64, 96)
        for r in (0.125, 0.25, 0.5, 1.0, 2.0, 4.0)
            o = max(1, round(Int, k * r))
            m, n = s == 'L' ? (k, o) : (o, k)
            m * n * k >= IB.TASK_WORKSPACE_WORK && continue
            A = rand(rng, T, k, k); B = rand(rng, T, m, n); C = zeros(T, m, n)
            reps = max(50, min(20000, 20_000_000 ÷ (m * n * k + 200)))
            a = timeit(direct!, s, A, B, C; reps); b = timeit(borrow!, s, A, B, C; reps)
            println(T, ",", s, ",", k, ",", o, ",", round(a; digits=1), ",", round(b; digits=1), ",", round(a / b; digits=3))
        end
    end
end
main()
