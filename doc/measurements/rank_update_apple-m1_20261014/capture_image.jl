using TOML, SHA
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "budget.jl"))
label, image = ARGS
image = abspath(image)
record = mktempdir() do depot
    cache = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
    mkpath(cache)
    symlink(image, joinpath(cache, basename(image)))
    only(image_sections(depot))
end
record["file_bytes"] = filesize(image)
ji = splitext(image)[1] * ".ji"
record["ji_bytes"] = isfile(ji) ? filesize(ji) : "unknown"
record["julia"] = string(VERSION)
record["configuration_verified"] = false
record["driver_sources"] = Dict(f => bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
    ("src/level3/gemm/packed.jl", "src/level3/gemm/unpacked.jl", "src/level3/syrk/packed.jl",
     "src/level3/syrk/unpacked.jl", "src/level3/syrk.jl", "src/tuning.jl"))
open(joinpath(@__DIR__, "image-" * label * ".toml"), "w") do io
    TOML.print(io, record; sorted=true)
end
println(label, ": ", record["file_bytes"], " bytes; sections ", record["status"])
