# Separate tile shape from unroll, using unchanged NN storage.
include("pointers.jl")
function sample(mode, tile, A, B, C)
    trial = Chairmarks.benchmark(() -> tile!(mode, tile, A, B, C); seconds=0.05)
    return median(s.time for s in trial.samples)
end
function factorial()
    rng = StableRNG(919)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    checks = 0
    for T in (Float32, Float64), R in (1, 2), K in (1, 2)
        W, N = 64 ÷ sizeof(T), 6 ÷ R
        tile = IB.RegisterTile{W,R,N,K}()
        for k in (0:6..., 31, 64, 127), pad in (0, 1)
            A = randn(rng, T, R * W, k)
            owner = randn(rng, T, k + pad, N)
            B, C = view(owner, 1:k, :), zeros(T, R * W, N)
            expected = IB.gemm!('N', 'N', one(T), A, B, zero(T), similar(C), IB.Reference())
            for mode in (Val(:baseline), Val(:advancing))
                tile!(mode, tile, A, B, C)
                @assert isequal(C, expected)
                @assert allocated(mode, tile, A, B, C) == 0
                checks += 1
            end
            k < 31 && continue
            b1, a, b2 = Float64[], Float64[], Float64[]
            for rep in 1:8
                if isodd(rep)
                    push!(b1, sample(Val(:baseline), tile, A, B, C))
                    push!(a, sample(Val(:advancing), tile, A, B, C))
                    push!(b2, sample(Val(:baseline), tile, A, B, C))
                else
                    push!(b2, sample(Val(:baseline), tile, A, B, C))
                    push!(a, sample(Val(:advancing), tile, A, B, C))
                    push!(b1, sample(Val(:baseline), tile, A, B, C))
                end
            end
            push!(rows, Dict("type"=>string(T), "R"=>R, "NR"=>N, "KU"=>K,
                "k"=>k, "padding"=>pad, "baseline_first"=>b1, "candidate"=>a,
                "baseline_second"=>b2, "ratio"=>median(2 .* a ./ (b1 .+ b2)),
                "control_ratio"=>median(b2 ./ b1)))
        end
    end
    open(joinpath(@__DIR__, "factorial.toml"), "w") do io
        TOML.print(io, Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "threads"=>Threads.nthreads(), "load_before"=>before, "load_after"=>load_snapshot(),
            "checks"=>checks, "rows"=>rows,
            "source_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
                ("src/level3/gemm/tile.jl", "src/arithmetic.jl")),
            "experiment_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(@__DIR__, f)))) for f in
                ("pointers.jl", "factorial.jl"))); sorted=true)
    end
    println(checks, " implementation cases passed reference and allocation checks; 48 timed cases")
end
factorial()
