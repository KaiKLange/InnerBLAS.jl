# Repeat the warm grid with the methods actually loaded from the two images.
using InnerBLAS, LinearAlgebra, Random, SHA, TOML
const IB = InnerBLAS
const seed = parse(Int, ARGS[1])
module Cal
    for file in ("common.jl", "model.jl", "calibration.jl")
        include(joinpath(pwd(), "bench", file))
    end
end
BLAS.set_num_threads(1)
Cal.check_measurement_settings()
const lib = Base.ocachefile_from_cachefile(Base.pkgorigins[Base.PkgId(IB)].cachepath)
@assert startswith(realpath(lib), realpath(first(DEPOT_PATH)) * "/")
@assert length(IB.PRECOMPILE_TYPES) == 4 && Cal.image_threads() == 1
@assert Cal.image_target() == Sys.CPU_NAME == "apple-m1"
const which_image = isdefined(IB, :probe_solve!) ? "shared" : "base"
const census = TOML.parsefile(ARGS[2])
@assert bytes2hex(open(sha256, lib)) == census["image_sha256"]
@assert (which_image == "shared") == haskey(census["by_method"], "InnerBLAS.probe_solve!")
# Only the fixture and sampling functions are needed. Avoid redefining any
# methods in InnerBLAS or running the probe's empty-image cold-call experiment.
probe = read(joinpath(@__DIR__, "probe.jl"), String)
lo = first(findfirst("function launcher(", probe))
hi = first(findfirst("Base.cumulative_compile_timing(true)", probe))
include_string(Main, probe[lo:prevind(probe, hi)])
start = length(ARGS) == 3 ? parse(Int, ARGS[3]) : 1
for attempt in start:(start + 2)
    file = joinpath(dirname(ARGS[2]), "native-$which_image-$seed-$attempt.toml")
    @assert !isfile(file)
    data = warm()
    merge!(data, Dict("variant"=>which_image, "seed"=>seed, "image_sha256"=>census["image_sha256"]))
    open(io -> TOML.print(io, data; sorted=true), file, "w")
    @show which_image attempt data["drift"]
    data["drift"] <= 0.05 && break
end
