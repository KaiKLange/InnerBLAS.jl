# The wide tile of `PLAIN_WIDE_TILE` against the default tile for products
# of few rows, as explicit algorithms with a workspace: `C = A*op(B)`
# (`beta = 0`) and the update `C = C - A*op(B)` (`beta = 1`), with `op(B) = B`
# and `op(B) = B'`. The rows are 9/8 to 8 times 64 bytes, and 5/4 to 8 times
# for `ComplexF64`; a vector of the wide tile holds 64 bytes of a real type
# and 128 bytes of a complex one. A time is the least of five batches of
# calls. The scalars have the element type, or its real type with the
# second argument `real`: a complex tile stores with real scalars inline and
# with complex ones by a call per column.
# Arguments: seed, and optionally `real`.
using InnerBLAS, Random
const IB = InnerBLAS
@noinline function batch(A, B, C, ws, alg, flag, a, b, calls)
    start = time_ns()
    for _ in 1:calls
        IB.gemm!('N', flag, a, A, B, b, C, ws, alg)
    end
    return (time_ns() - start) / calls
end
function updates(seed, real_scalars)
    rng = Xoshiro(seed)
    println("type,flag,m,n,k,beta,wide_ns,default_ns")
    for T in (Float64, Float32, ComplexF64, ComplexF32)
        wide, default = IB.plain_wide(T), IB.Fast(IB.gemm_profile(T, :default))
        vector = 64 ÷ sizeof(T)
        eighths = T === ComplexF64 ? (10, 12, 14, 16, 18, 20, 24, 30, 32, 34, 40, 48, 64) :
                  (9, 10, 12, 15, 16, 17, 20, 24, 31, 32, 33, 40, 48, 64)
        for flag in ('N', 'C'), e in eighths, n in (1, 4, 16, 64), k in (1, 2, 4, 16)
            m = e * vector ÷ 8
            A = rand(rng, T, m, k)
            B = flag == 'N' ? rand(rng, T, k, n) : rand(rng, T, n, k)
            initial = rand(rng, T, m, n)
            C = copy(initial)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, IB.Fast()))
            calls = max(100, 200_000 ÷ (m * n * k + 50))
            for beta in (0, 1)
                S = real_scalars ? real(T) : T
                a, b = S(beta == 0 ? 1 : -1), S(beta)
                results = map((wide, default)) do alg
                    copyto!(C, initial)
                    IB.gemm!('N', flag, a, A, B, b, C, ws, alg)
                    copy(C)
                end
                @assert isequal(results...) (T, flag, m, n, k, beta)
                times = [Inf, Inf]
                for _ in 1:5, (i, alg) in enumerate((wide, default))
                    copyto!(C, initial)
                    times[i] = min(times[i], batch(A, B, C, ws, alg, flag, a, b, calls))
                end
                println(join((T, flag, m, n, k, beta, round.(times; digits=2)...), ','))
            end
        end
    end
end
updates(parse(Int, ARGS[1]), get(ARGS, 2, "") == "real")
