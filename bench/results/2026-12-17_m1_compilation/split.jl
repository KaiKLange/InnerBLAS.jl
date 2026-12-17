# In a separate Julia process, compare two representations of an explicit Split.
# Re-evaluate the same two methods in both processes to control for invalidation.
using InnerBLAS
const IB = InnerBLAS
const dir = joinpath(dirname(pathof(IB)), "level3", "congruence")
entry = read(joinpath(dir, "entry.jl"), String)
driver = read(joinpath(dir, "driver.jl"), String)
entry = entry[first(findfirst("function congruence_update!", entry)):end]
entry = first(split(entry, "\nend\n")) * "\nend\n"
driver = first(split(driver, "\nend\n")) * "\nend\n"
if ARGS[1] == "tag"
    @assert occursin("alg isa Split ? :split", entry)
    entry = replace(entry, "alg isa Split ? :split" => "alg isa Split ? Val(:split)")
    driver = replace(driver, "route::Symbol" => "route::Union{Symbol,Val{:split}}",
                     "route === :split" => "(route isa Val{:split} || route === :split)")
else
    @assert ARGS[1] == "symbol"
end
Base.include_string(IB, driver * entry, "split_probe.jl")
popfirst!(ARGS)
include("cold.jl")
for f in (IB.split_congruence!, IB.panel_congruence!, IB.small_congruence!,
          IB.congruence_panel!, IB.congruence_kernel!)
    cached = count(mi -> mi isa Core.MethodInstance && isdefined(mi, :cache),
                   (mi for m in methods(f) for mi in Base.specializations(m)))
    println(stderr, nameof(f), " ", cached)
end
println(stderr, "output ", bytes2hex(sha256(reinterpret(UInt8, vec(C)))))
