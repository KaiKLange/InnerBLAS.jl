# Prepare a copy for an independent build. Reuse exactly the two method
# definitions tested in the process-local experiment.
using SHA, TOML
out = abspath(only(ARGS))
@assert !ispath(out)
probe = read(joinpath(@__DIR__, "probe.jl"), String)
const src = abspath("src")
const variant = "shared"
start = first(findfirst("function experiment()", probe))
stop = first(findfirst("const replacement = experiment()", probe))
include_string(Main, probe[start:prevind(probe, stop)])
replacement = experiment()
marker = "@noinline function trsm_tile_left!"
helper, body = split(replacement, marker)
target = joinpath(out, "InnerBLAS.jl")
mkpath(joinpath(target, "bench"))
for path in ("Project.toml", "src", "ext", "bench/Project.toml", "bench/Manifest.toml")
    cp(path, joinpath(target, path))
end
file = joinpath(target, "src", "level3", "trsm", "tile.jl")
code = read(file, String)
@assert length(findall(marker, code)) == 1
offset = first(findfirst(marker, code))
original = first(split(code[offset:end], "\nend\n")) * "\nend\n"
write(file, replace(code, original => marker * body), "\n", helper)
@assert occursin("function probe_solve!", read(file, String))
TOML.print(stdout, Dict("base_tree"=>readchomp(`git rev-parse HEAD:src`),
    "probe_sha256"=>bytes2hex(sha256(replacement)),
    "tile_sha256"=>bytes2hex(open(sha256, file))))
