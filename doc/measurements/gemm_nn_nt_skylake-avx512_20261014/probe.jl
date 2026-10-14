# From the repository root: julia --project=bench --check-bounds=auto probe.jl
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
const IB = InnerBLAS

# Compile both flag paths before timing. Materialization and correctness checks
# are outside the timers; each call overwrites C with beta zero.
@noinline nn!(A, B, C, alg) = IB.gemm!('N', 'N', one(eltype(C)), A, B, zero(eltype(C)), C, alg)
@noinline nt!(A, B, C, alg) = IB.gemm!('N', 'T', one(eltype(C)), A, B, zero(eltype(C)), C, alg)
function elapsed(f, A, B, C, alg)
    trial = Chairmarks.benchmark(() -> f(A, B, C, alg); seconds=0.025)
    return median(s.time for s in trial.samples)
end
function probe(mode; output=mode * ".toml")
    mode in ("default", "two-row") || error("expected default or two-row")
    rows = Dict{String,Any}[]
    rng = StableRNG(917)
    before = load_snapshot()
    for T in (Float32, Float64), n in (8, 17, 24, 31, 32, 48, 65, 96, 128), pad in (0, 1)
        A, logical_b = randn(rng, T, n, n), randn(rng, T, n, n)
        b_owner, bt_owner = zeros(T, n + pad, n), zeros(T, n + pad, n)
        B, Bt = view(b_owner, 1:n, :), view(bt_owner, 1:n, :)
        B .= logical_b
        Bt .= transpose(logical_b)
        C, D = zeros(T, n, n), zeros(T, n, n)
        alg = mode == "default" ? IB.default_algorithm(IB.gemm!, A, B, C).unpacked :
              IB.Unpacked{64 ÷ sizeof(T),2,3,2}()
        nn!(A, B, C, alg)
        nt!(A, Bt, D, alg)
        expected = IB.gemm!('N', 'N', one(T), A, B, zero(T), similar(C), IB.Reference())
        @assert isequal(C, expected) && isequal(D, expected)
        allocated_nn = @allocated nn!(A, B, C, alg)
        allocated_nt = @allocated nt!(A, Bt, D, alg)
        @assert allocated_nn == allocated_nt == 0
        nn, nt = Float64[], Float64[]
        for repeat in 1:6
            # Alternate order to reduce a systematic first/second bias.
            if isodd(repeat)
                push!(nn, elapsed(nn!, A, B, C, alg))
                push!(nt, elapsed(nt!, A, Bt, D, alg))
            else
                push!(nt, elapsed(nt!, A, Bt, D, alg))
                push!(nn, elapsed(nn!, A, B, C, alg))
            end
        end
        push!(rows, Dict("type"=>string(T), "n"=>n, "padding"=>pad,
            "algorithm"=>string(typeof(alg)), "nn_seconds"=>nn, "nt_seconds"=>nt,
            "paired_ratio"=>nn ./ nt, "median_ratio"=>median(nn ./ nt),
            "nn_allocated"=>allocated_nn, "nt_allocated"=>allocated_nt))
    end
    files = ("src/level3/gemm/tile.jl", "src/level3/gemm/unpacked.jl", "src/arithmetic.jl")
    record = Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
        "threads"=>Threads.nthreads(), "load_before"=>before, "load_after"=>load_snapshot(),
        "source_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in files),
        "rows"=>rows)
    open(joinpath(@__DIR__, output), "w") do io
        TOML.print(io, record; sorted=true)
    end
    println("36 cases: both forms match the reference bitwise and allocate zero bytes")
end
if abspath(PROGRAM_FILE) == @__FILE__()
    for mode in (isempty(ARGS) ? ["default"] : ARGS)
        probe(mode)
    end
end
