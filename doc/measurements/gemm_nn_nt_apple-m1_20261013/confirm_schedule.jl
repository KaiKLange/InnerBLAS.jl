# Complete products for each independent tile-shape/unroll combination.
module ScheduleExperiment
include("broadcasts.jl")
@inline function accumulate(w, r, nr, ::Val{K}, form, k, a, b) where {K}
    accs = IB.tile_zeros(w, r, nr, IB.tile_eltype(typeof(a)))
    p = 1
    while p + K - 1 <= k
        for q in 0:(K - 1)
            accs = scheduled_step(Val(:rowfirst), w, r, nr, accs, a, b, p + q)
        end
        p += K
    end
    while p <= k
        accs = scheduled_step(Val(:rowfirst), w, r, nr, accs, a, b, p)
        p += 1
    end
    return accs
end
end
include("probe.jl")
variant, label = ARGS
variant in ("baseline", "rowfirst") || error("expected baseline or rowfirst")
if variant == "rowfirst"
    @eval IB begin
        @inline function gemm_tile_accumulate(w::Val{W}, r::Val{R}, nr::Val{N}, ku::Val{K},
                                              form::TileProduct, k::Int,
                                              a::ColumnPanel{T}, b::ColumnPanel{T},
                                              rows::Nothing) where {W,R,N,K,T<:Union{Float32,Float64}}
            return Main.ScheduleExperiment.accumulate(w, r, nr, ku, form, k, a, b)
        end
    end
end
function longer(f, A, B, C, alg)
    trial = Chairmarks.benchmark(() -> f(A, B, C, alg); seconds=0.1)
    return median(s.time for s in trial.samples)
end
function confirm(variant, label)
    rng = StableRNG(920)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64), R in (2,), K in (1, 2), n in (64, 96)
        A, logical_b = randn(rng, T, n, n), randn(rng, T, n, n)
        owner, owner_t = zeros(T, n + 1, n), zeros(T, n + 1, n)
        B, Bt = view(owner, 1:n, :), view(owner_t, 1:n, :)
        B .= logical_b
        Bt .= transpose(logical_b)
        C, D = zeros(T, n, n), zeros(T, n, n)
        alg = IB.Unpacked{64 ÷ sizeof(T),R,6 ÷ R,K}()
        nn!(A, B, C, alg)
        nt!(A, Bt, D, alg)
        expected = IB.gemm!('N', 'N', one(T), A, B, zero(T), similar(C), IB.Reference())
        @assert isequal(C, expected) && isequal(D, expected)
        @assert (@allocated nn!(A, B, C, alg)) == 0
        @assert (@allocated nt!(A, Bt, D, alg)) == 0
        nn, nt = Float64[], Float64[]
        for rep in 1:6
            if isodd(rep)
                push!(nn, longer(nn!, A, B, C, alg))
                push!(nt, longer(nt!, A, Bt, D, alg))
            else
                push!(nt, longer(nt!, A, Bt, D, alg))
                push!(nn, longer(nn!, A, B, C, alg))
            end
        end
        push!(rows, Dict("type"=>string(T), "R"=>R, "NR"=>6 ÷ R, "KU"=>K, "n"=>n,
            "nn_seconds"=>nn, "nt_seconds"=>nt, "paired_ratio"=>nn ./ nt))
    end
    open(joinpath(@__DIR__, "schedule-$(label).toml"), "w") do io
        TOML.print(io, Dict("variant"=>variant, "julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "threads"=>Threads.nthreads(), "load_before"=>before, "load_after"=>load_snapshot(),
            "rows"=>rows, "source_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT, f))))
                for f in ("src/level3/gemm/tile.jl", "src/level3/gemm/unpacked.jl", "src/arithmetic.jl")),
            "experiment_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(@__DIR__, f))))
                for f in ("pointers.jl", "probe.jl", "broadcasts.jl", "confirm_schedule.jl"))); sorted=true)
    end
    println(variant, " ", label, ": 8 NN/NT cases passed bitwise and allocation checks")
end
confirm(variant, label)
