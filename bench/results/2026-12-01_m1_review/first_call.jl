# Run in a fresh process in either measured checkout. Time the public entry.
using InnerBLAS, LinearAlgebra, SHA, TOML
const IB = InnerBLAS
const root = realpath(joinpath(dirname(pathof(IB)), ".."))
include(joinpath(root, "bench", "compilation_timing.jl"))
const revision = readchomp(`git -C $root rev-parse HEAD`)
isempty(readchomp(`git -C $root status --porcelain`)) || error("dirty checkout")
BLAS.set_num_threads(1)
cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
target = only(Base.parse_image_targets(Base.parse_cache_header(cache)[6])).name
target == Sys.CPU_NAME || error("expected a native package image")
family, scalar, file = ARGS
a = scalar == "integer" ? 1 : 1.0
b = scalar == "integer" ? 0 : 0.0
x, y = ones(16), zeros(16)
A, C = Matrix{Float64}(I,16,16), zeros(16,16)
if family == "axpy"
    call = :(IB.axpy!(a,x,y))
elseif family == "syr"
    call = :(IB.syr!('U',a,x,C))
elseif family == "gemmw"
    ws = zeros(UInt8,IB.gemmw_workspace_size(Float64,16,16,16))
    call = :(IB.gemmw!('N','N',a,A,x,A,b,C,ws))
else
    error("unknown case $family")
end
Base.cumulative_compile_timing(true)
compilation_stamp()
function measure(expr)
    start = compilation_stamp()
    Core.eval(Main, expr)
    return compilation_seconds(start, compilation_stamp())
end
measure(:(nothing))
first_seconds, first_compile = measure(call)
warm_seconds, warm_compile = measure(call)
ok = family == "axpy" ? y == 2x : family == "syr" ? C == triu(fill(2.,16,16)) : C == A
ok || error("wrong result")
open(file,"w") do io
    TOML.print(io, Dict("revision"=>revision,"family"=>family,"scalar"=>scalar,
        "scalar_type"=>string(typeof(a)),"cpu"=>Sys.CPU_NAME,"target"=>target,
        "julia"=>string(VERSION),"image_sha256"=>bytes2hex(open(sha256,Base.ocachefile_from_cachefile(cache))),
        "seconds"=>first_seconds,"compile_seconds"=>first_compile,
        "warm_seconds"=>warm_seconds,"warm_compile_seconds"=>warm_compile,"checked"=>ok))
end
