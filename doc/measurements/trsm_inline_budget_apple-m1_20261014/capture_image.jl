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
record["tile_sha256"] = bytes2hex(sha256(read(joinpath(ROOT, "src/level3/trsm/tile.jl"))))
open(joinpath(@__DIR__, "image-" * label * ".toml"), "w") do io
    TOML.print(io, record; sorted=true)
end
println(label, ": ", record["file_bytes"], " bytes; sections ", record["status"])
