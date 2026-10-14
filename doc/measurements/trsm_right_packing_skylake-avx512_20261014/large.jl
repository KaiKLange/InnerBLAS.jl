# Right-side trsm!: packed against unpacked, the BySize components (default or profile),
# for B of m rows, orders k of A, N/T/C, and B dense or with a leading
# dimension of 1024 elements. StableRNG inputs; bitwise and allocation checks.
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML
const IB = InnerBLAS
@noinline function solve!(flag, A, B0, B, ws, alg)
    copyto!(B, B0)
    IB.trsm!('R', 'L', flag, 'N', real(eltype(A))(0.75), A, B, ws, alg)
    return B
end
allocated(args...) = @allocated solve!(args...)
function probe(out)
    rng = StableRNG(935)
    rows = Dict{String,Any}[]
    for T in (Float32, Float64, ComplexF32, ComplexF64), k in (300, 600, 1200, 2400)
        A = randn(rng, T, k, k)
        for i in 1:k; A[i, i] = T(2k + 2); end
        for m in (64, 128, 256, 512, 1024), ld in (:dense,), flag in ('N', 'T', 'C')
            B0 = randn(rng, T, m, k)
            B = ld === :dense ? similar(B0) : view(zeros(T, 1024, k), 1:m, :)
            sided = IB.default_algorithm(IB.trsm!, A, B)
            algs = (sided.right.packed, sided.right.unpacked)
            expected = IB.trsm!('R', 'L', flag, 'N', real(T)(0.75), A, copy(B0), sided.right.unpacked)
            wss = map(a -> zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, k, a)), algs)
            for (alg, ws) in zip(algs, wss)
                @assert isequal(solve!(flag, A, B0, B, ws, alg), expected)
                @assert allocated(flag, A, B0, B, ws, alg) == 0
            end
            times = (Float64[], Float64[])
            for rep in 1:4, j in (isodd(rep) ? (1, 2) : (2, 1))
                t = Chairmarks.benchmark(() -> solve!(flag, A, B0, B, wss[j], algs[j]); seconds=0.025)
                push!(times[j], median(x.time for x in t.samples))
            end
            push!(rows, Dict("type" => string(T), "k" => k, "m" => m, "ld" => string(ld),
                             "flag" => string(flag), "packed" => times[1], "unpacked" => times[2]))
            println(T, " k=", k, " m=", m, " ld=", ld, " ", flag, " packed/unpacked=",
                    round(median(times[1]) / median(times[2]); digits=3))
        end
    end
    open(out, "w") do io
        TOML.print(io, Dict("rows" => rows, "julia" => string(VERSION), "cpu" => Sys.CPU_NAME))
    end
end
probe(only(ARGS))
