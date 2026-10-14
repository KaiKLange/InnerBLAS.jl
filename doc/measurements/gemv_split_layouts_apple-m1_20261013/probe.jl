using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
@noinline call!(flag, A, x, y, alg) = IB.gemv!(flag, one(eltype(A)), A, x, zero(eltype(A)), y, alg)
allocated(args...) = @allocated call!(args...)
function probe(label)
    rng = StableRNG(928)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (64, 256), flag in ('N', 'T', 'C')
        A, x0 = randn(rng, T, n, n), randn(rng, T, n)
        y0 = zeros(T, n)
        alg = IB.default_algorithm(IB.gemv!, A, x0, y0)
        call!(flag, A, x0, y0, alg)
        for mode in ("dense", "x-stride", "y-stride", "both-reversed")
            xo, yo = zeros(T, 2n), zeros(T, 2n)
            x = mode == "dense" || mode == "y-stride" ? copy(x0) :
                view(xo, mode == "both-reversed" ? (2n:-2:2) : (1:2:(2n - 1)))
            y = mode == "dense" || mode == "x-stride" ? zeros(T, n) :
                view(yo, mode == "both-reversed" ? (2n:-2:2) : (1:2:(2n - 1)))
            x .= x0
            call!(flag, A, x, y, alg)
            @assert isequal(y, y0) (T, n, flag, mode)
            @assert allocated(flag, A, x, y, alg) == 0
            times = Float64[]
            for rep in 1:6
                trial = Chairmarks.benchmark(() -> call!(flag, A, x, y, alg); seconds=0.025)
                push!(times, median(s.time for s in trial.samples))
            end
            push!(rows, Dict("type"=>string(T), "n"=>n, "flag"=>string(flag), "layout"=>mode, "seconds"=>times))
        end
    end
    open(joinpath(@__DIR__, "$(label).toml"), "w") do io
        TOML.print(io, Dict("rows"=>rows, "julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "threads"=>Threads.nthreads(), "load_before"=>before, "load_after"=>load_snapshot(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "source_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in
                ("src/level2/gemv_vectorized.jl", "src/level2/gemv/address.jl", "src/level2/gemv/blocks.jl"))); sorted=true)
    end
    println(label, ": 96 bitwise and zero-allocation cases passed")
end
probe(only(ARGS))
