# Run with Julia 1.13.0 and the current checkout's benchmark environment.
# Example: JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1 OPENBLAS_NUM_THREADS=1 \
#   julia +1.13 --startup-file=no --threads=1 --check-bounds=auto \
#   --heap-size-hint=1400M --project=CURRENT_SOURCE/bench \
#   CURRENT_SOURCE/bench/results/reproduce_triangular_latency.jl \
#   BASELINE_SOURCE CURRENT_SOURCE OUTPUT_DIR
# BASELINE_SOURCE can be a clean archive of commit
# 44d56828b6556856b142131a4d9e60024565e0f3 from this same repository.
# Both source directories need their tracked bench/Manifest.toml. Instantiate
# those environments before timing if their dependency caches are unavailable.
# Choose an empty OUTPUT_DIR outside both source directories.
# This recipe has been reviewed but not executed; the measured run used the
# retained scratch Python orchestrator with the same child-process intervals.
@assert VERSION == v"1.13.0"
length(ARGS) == 3 || error("expected BASELINE_SOURCE CURRENT_SOURCE OUTPUT_DIR")
baseline, repo, out = abspath.(ARGS)
for source in (baseline, repo)
    isfile(joinpath(source,"bench","Manifest.toml")) ||
        error("source directory needs its tracked bench/Manifest.toml: $source")
end
realpath(Base.active_project()) == realpath(joinpath(repo,"bench","Project.toml")) ||
    error("run with --project=CURRENT_SOURCE/bench")
include(joinpath(repo, "bench", "budget.jl"))
isdir(out) && !isempty(readdir(out)) && error("OUTPUT_DIR must be empty for cold image builds")
mkpath(out)
check_measurement_settings()
current_identity = ispath(joinpath(repo,".git")) ?
    Dict(string(k)=>v for (k,v) in pairs(git_state(repo))) :
    Dict("git_available"=>false,"source_directory"=>repo)

function latency_fresh(source, depot, code)
    separator = Sys.iswindows() ? ";" : ":"
    cmd = `$(Base.julia_cmd()) -O2 --startup-file=no --threads=1 --check-bounds=auto
           --heap-size-hint=1400M --project=$(joinpath(source, "bench")) -e $code`
    env = ("JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], separator),
           "JULIA_IMAGE_THREADS" => "1", "JULIA_NUM_PRECOMPILE_TASKS" => "1",
           "OPENBLAS_NUM_THREADS" => "1")
    return strip(read(addenv(cmd, env...), String))
end

rows = Dict{String,Any}[]
for (label, source) in (("before", baseline), ("after", repo))
    depot = joinpath(out, "$label-depot")
    mkpath(depot)
    build_code = """
    using TOML
    @assert VERSION == v"1.13.0"
    dependency_seconds = @elapsed begin
        @eval using LinearAlgebra, SIMD
        Base.require(Base.PkgId(Base.UUID("aea7be01-6a6a-4083-8856-8a6e6704d82a"),"PrecompileTools"))
    end
    build_seconds = @elapsed Base.compilecache(Base.identify_package("InnerBLAS"))
    TOML.print(stdout,Dict("dependency_prepare_seconds"=>dependency_seconds,
        "package_compilecache_seconds"=>build_seconds))
    """
    build = TOML.parse(latency_fresh(source, depot, build_code))
    push!(rows, merge(Dict{String,Any}("source"=>label,"quantity"=>"build"),build))
    # The budget helper counts regular cache files and omits debug bundles.
    push!(rows, Dict{String,Any}("source"=>label,"quantity"=>"image",
                               "bytes_by_extension"=>image_bytes(depot)))
    load_code = """
    using LinearAlgebra,TOML
    seconds = @elapsed @eval using InnerBLAS
    include($(repr(joinpath(repo,"bench","tune_gemm.jl"))))
    TOML.print(stdout,Dict("load_seconds"=>seconds,"loaded_source"=>pathof(InnerBLAS),
        "loaded_image"=>sweep_image_files(),"image_target"=>image_target(),
        "settings"=>julia_settings()))
    """
    load = TOML.parse(latency_fresh(source, depot, load_code))
    push!(rows, merge(Dict{String,Any}("source"=>label,"quantity"=>"load"),load))
    for T in ("Float32", "Float64"), case in CompilationWorkloads.triangular_choice_probes(),
        repeat in 1:3
        timing = TOML.parse(latency_fresh(source, depot, budget_first_call_code(T,case)))
        push!(rows, merge(Dict{String,Any}("source"=>label,"quantity"=>"first_call",
                                         "kernel"=>first(case),"eltype"=>T,"repeat"=>repeat),timing))
    end
    if ispath(joinpath(repo,".git"))
        Dict(string(k)=>v for (k,v) in pairs(git_state(repo))) == current_identity ||
            error("current source changed during latency measurements")
    end
    open(joinpath(out,"triangular-image-latency.toml"),"w") do io
        TOML.print(io,Dict("baseline_source_directory"=>baseline,
                          "current_source_directory"=>repo,"current_source"=>current_identity,
                          "julia"=>string(VERSION),"rows"=>rows))
    end
end

# Optional application preparation probes, using the current image:
# julia +1.13 --startup-file=no --threads=1 --check-bounds=auto --project=CURRENT_SOURCE/bench \
#   CURRENT_SOURCE/bench/profile_preparation.jl Float32 neon OUTPUT_DIR/prepared-Float32.toml
# julia +1.13 --startup-file=no --threads=1 --check-bounds=auto --project=CURRENT_SOURCE/bench \
#   CURRENT_SOURCE/bench/profile_preparation.jl Float64 neon OUTPUT_DIR/prepared-Float64.toml
# Put OUTPUT_DIR/after-depot first in JULIA_DEPOT_PATH for these commands to
# reuse this run's exact current image rather than compiling another one.
println(joinpath(out,"triangular-image-latency.toml"))
