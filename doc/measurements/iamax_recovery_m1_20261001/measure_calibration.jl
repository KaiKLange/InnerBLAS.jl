include(joinpath(@__DIR__, "..", "level1_m1_20260930", "explore.jl"))

sizes = [4096, 65536, 1048576]
results = Dict{String,Any}()
for callers in (1, 2)
    results[string(callers)] = bandwidth_sweep(sizes, callers; min_seconds=0.01)
end
results["julia"] = string(VERSION)
results["cpu"] = Sys.CPU_NAME
results["threads"] = Threads.nthreads()
results["time_utc"] = string(now(UTC))
open(joinpath(@__DIR__, "calibration.toml"), "w") do io
    TOML.print(io, results)
end
println("bandwidth measurements complete for one and two callers")
