using InnerBLAS, TOML, SHA, Dates
const ROOT=normpath(joinpath(@__DIR__,"..","..",".."))
include(joinpath(ROOT,"bench","budget_specializations.jl"))
# No kernel workload: inspect code retained after loading the current image.
record=budget_inferred_code(InnerBLAS)
origin=get(Base.pkgorigins,Base.PkgId(InnerBLAS),nothing)
cache=origin===nothing ? nothing : origin.cachepath
record["image"]=if cache isa String && isfile(cache)
    native=Base.ocachefile_from_cachefile(cache)
    Dict("cache_file"=>basename(cache),"ji_bytes"=>filesize(cache),
         "native_file"=>basename(native),"native_bytes"=>isfile(native) ? filesize(native) : "unknown")
else
    Dict("status"=>"unknown","reason"=>"No serialized cache path was recorded for the loaded package")
end
record["cpu"]=Sys.CPU_NAME
record["bounds_check"]=Int(Base.JLOptions().check_bounds)
record["script_sha256"]=bytes2hex(sha256(read(@__FILE__)))
record["sources"]=Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in
    ("src/level3/trsm/tile.jl","bench/budget_specializations.jl"))
open(joinpath(@__DIR__,only(ARGS)*".toml"),"w") do io; TOML.print(io,record;sorted=true);end
println("Unique compressed bytes: ",record["unique_compressed_bytes"])
for row in record["method_groups"][1:min(10,length(record["method_groups"]))]; println(row); end
