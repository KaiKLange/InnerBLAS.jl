# Right-side trsm! register tiles for real types: Unpacked 1x6 (the GEMM tile
# of the AVX2 and NEON profiles) against 2x3 (the portable default), both with
# 64-byte vectors. Seven rounds of alternating order, minimum of 4-ms
# Chairmarks samples of 8 evaluations; bitwise and allocation checks first.
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics
const IB = InnerBLAS
@noinline function solve!(flag, uplo, A, B0, B, alg)
    copyto!(B, B0)
    IB.trsm!('R', uplo, flag, 'N', 0.75, A, B, alg)
end
allocated(f, args...) = @allocated f(args...)
function main()
    rng = StableRNG(952)
    println("# target ", unsafe_string(Base.JLOptions().cpu_target), " ", Sys.CPU_NAME)
    for T in (Float32, Float64), (m, n) in ((7, 7), (32, 32), (64, 64), (129, 65), (64, 192),
                                            (256, 256), (16, 512)),
        flag in ('N', 'T', 'C'), uplo in ('L', 'U')
        W = 64 ÷ sizeof(T)
        A = randn(rng, T, n, n); B0 = randn(rng, T, m, n)
        for i in 1:n; A[i, i] = T(2n + 2); end
        algs = (IB.Unpacked{W,1,6,1}(), IB.Unpacked{W,2,3,1}())
        expected = IB.trsm!('R', uplo, flag, 'N', 0.75, A, copy(B0), IB.Reference())
        fs = map(algs) do alg
            B = similar(B0); solve!(flag, uplo, A, B0, B, alg)
            @assert isequal(B, expected)
            @assert allocated(solve!, flag, uplo, A, B0, B, alg) == 0
            () -> solve!(flag, uplo, A, B0, B, alg)
        end
        times = (Float64[], Float64[])
        for round in 1:7, j in (isodd(round) ? (1, 2) : (2, 1))
            push!(times[j], minimum(Chairmarks.benchmark(fs[j]; seconds=0.004, evals=8)).time)
        end
        println("$T $m $n $flag $uplo\t", median(times[1]), "\t", median(times[2]))
    end
end
main()
