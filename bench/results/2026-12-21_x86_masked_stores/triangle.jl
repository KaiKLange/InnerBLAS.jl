# Rank-k products of small orders, whose tiles store through the store of
# the GEMM tile, with a range of lanes per column on a diagonal block:
# `syrk!` and `herk!` for both triangles, `C = -A*A'` (`beta = 0`) and
# `C = C - A*A'` (`beta = 1`), with `Fast()`, the default algorithm and the
# profile of the wide tile. A time is the least of seven batches of calls.
using InnerBLAS, Random
const IB = InnerBLAS

@noinline function batch(f!::F, C, calls) where {F}
    t = time_ns()
    for _ in 1:calls
        f!(C)
    end
    return (time_ns() - t) / calls
end

function least(f!, C, C0, calls)
    copyto!(C, C0)
    f!(C)
    best = Inf
    for _ in 1:7
        copyto!(C, C0)
        best = min(best, batch(f!, C, calls))
    end
    return best
end

function triangle()
    rng = Xoshiro(77)
    println("type,kernel,alg,uplo,n,k,beta,ns")
    for T in (Float64, Float32, ComplexF64), n in (6, 12, 20, 31, 48, 100), k in (4, 32),
        uplo in ('U', 'L'), beta in (0, 1)

        A = rand(rng, T, n, k)
        C0 = rand(rng, T, n, n)
        C0 = C0 + C0'
        C = copy(C0)
        calls = max(200, 400_000 ÷ (n * n * k + 100))
        algs = (("fast", IB.Fast()), ("default", IB.default_algorithm(IB.syrk!, T)),
                ("wide", IB.Fast(IB.gemm_profile(T, :avx512))))
        for (name, alg) in algs
            ws = zeros(UInt8, max(IB.syrk_workspace_size(T, n, k, alg), 64))
            f! = if T <: Complex
                C -> IB.herk!(uplo, 'N', -1.0, A, Float64(beta), C, ws, alg)
            else
                C -> IB.syrk!(uplo, 'N', -1.0, A, Float64(beta), C, ws, alg)
            end
            kernel = T <: Complex ? "herk" : "syrk"
            time = round(least(f!, C, C0, calls); digits=1)
            println(join((T, kernel, name, uplo, n, k, beta, time), ','))
        end
    end
end

triangle()
