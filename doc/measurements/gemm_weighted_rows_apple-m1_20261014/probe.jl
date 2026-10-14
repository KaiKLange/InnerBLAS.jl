using InnerBLAS, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
T = ComplexF32
shapes = [(3, 2, 5, 4.0), (7, 5, 33, 2.0), (16, 6, 128, 1.0)]
record = Dict{String,Any}("julia" => string(VERSION), "cpu" => Sys.CPU_NAME,
    "threads" => Threads.nthreads(), "shapes" => [collect(s) for s in shapes],
    "source_sha256" => bytes2hex(sha256(read(joinpath(ROOT, "src/tuning.jl")))),
    "script_sha256" => bytes2hex(sha256(read(@__FILE__))))
record["load_before"] = load_snapshot()
rows = Any[]
for mode in ("full_tile", "weighted")
    settings = mode == "weighted" ? shapes : nothing
    elapsed = @timed IB.measure_gemm_profile(T; register_files=(:avx2,), rounds=7,
                                            row_shapes=settings)
    profile, seconds = elapsed.value
    push!(rows, Dict("mode" => mode, "algorithm" => repr(profile.unpacked),
        "setup_seconds" => elapsed.time, "setup_bytes" => elapsed.bytes,
        "packed_tile_seconds" => last.(seconds)))
end
# Fixed-tile scores expose row-block choices independently of packed-tile noise.
tile = (32, 1, 6, 1)
steps = IB.profile_row_steps(T, tile, (:avx2,))
record["row_steps"] = steps
record["weighted_scores_seconds"] = IB.row_block_scores(T, tile, steps,
                                                       IB.validate_row_shapes(shapes), 7)
record["full_tile_scores_seconds_per_fma"] = IB.row_block_scores(T, tile, steps, nothing, 7)
checks = Any[]
# Held-out dimensions check the numerical/allocation contract, not optimality.
for kb in steps, (m, n, k) in ((3, 2, 5), (7, 5, 33), (16, 6, 128),
                              (5, 3, 9), (17, 7, 65), (32, 12, 256))
    case = IB.RowProductCase(T, first(IB.profile_algorithms(T, tile, kb * sizeof(T))), m, n, k)
    reference = similar(case.c)
    IB.gemm!('T', 'N', 1f0, case.a, case.b, 0f0, reference, IB.Reference())
    @assert reinterpret(UInt32, vec(case.c)) == reinterpret(UInt32, vec(reference))
    @assert @allocated(IB.run_row_product(case)) == 0
    trials = [IB.tile_seconds(case) for _ in 1:7]
    push!(checks, Dict("kb" => kb, "m" => m, "n" => n, "k" => k, "seconds" => trials))
end
record["profiles"] = rows
record["products"] = checks
record["load_after"] = load_snapshot()
open(joinpath(@__DIR__, "weighted.toml"), "w") do io
    TOML.print(io, record; sorted=true)
end
println("Validated ", length(checks), " products; weighted KB=",
        steps[argmin(record["weighted_scores_seconds"])])
