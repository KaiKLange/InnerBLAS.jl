using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
@noinline function solve!(flag, A, x0, x, alg)
    copyto!(x, x0)
    IB.trsv!('U', flag, 'N', A, x, alg)
    return x
end
allocated(args...) = @allocated solve!(args...)
function probe()
    rng = StableRNG(927)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (32, 96, 256), flag in ('N', 'T', 'C')
        A = randn(rng, T, n, n)
        for i in 1:n
            A[i, i] = T(2n + 2)
        end
        x0, x = randn(rng, T, n), zeros(T, n)
        default = IB.default_algorithm(IB.trsv!, A, x)
        W, U = typeof(default).parameters
        algs = (default, IB.Vectorized{W ÷ 2,U}(), IB.Vectorized{W,1}())
        names = ("default", "half-width", "one-column")
        expected = IB.trsv!('U', flag, 'N', A, copy(x0), IB.Reference())
        for alg in algs
            solve!(flag, A, x0, x, alg)
            @assert isequal(x, expected) (T, n, flag, alg)
            @assert allocated(flag, A, x0, x, alg) == 0
        end
        times = Dict(name => Float64[] for name in names)
        for rep in 1:8
            for i in (isodd(rep) ? (1, 2, 3) : (3, 2, 1))
                alg = algs[i]
                trial = Chairmarks.benchmark(() -> solve!(flag, A, x0, x, alg); seconds=0.025)
                push!(times[names[i]], median(s.time for s in trial.samples))
            end
        end
        push!(rows, Dict("type" => string(T), "n" => n, "flag" => string(flag),
            "default_width" => W, "default_unroll" => U, "seconds" => times,
            "half_width_ratio" => median(times["half-width"] ./ times["default"]),
            "one_column_ratio" => median(times["one-column"] ./ times["default"])))
    end
    open(joinpath(@__DIR__, "confirmation.toml"), "w") do io
        TOML.print(io, Dict("rows" => rows, "julia" => string(VERSION), "cpu" => Sys.CPU_NAME,
            "threads" => Threads.nthreads(), "load_before" => before, "load_after" => load_snapshot(),
            "script_sha256" => bytes2hex(sha256(read(@__FILE__))),
            "source_sha256" => Dict(f => bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
                ("src/level2/trsv.jl", "src/level2/trsv_vectorized.jl", "src/level3/trsm/tile.jl", "src/level3/trsm/unpacked.jl"))); sorted=true)
    end
    println("108 parameter cases pass bitwise Reference and zero warm allocation checks")
end
probe()
