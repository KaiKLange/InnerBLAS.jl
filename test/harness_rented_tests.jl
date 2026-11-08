# The harness parts for other machines: the clock resolution of the rows,
# the cache metadata fallback, and the placement and core identity of the
# records.

@testsetup module RentedHarness
include(joinpath(@__DIR__, "..", "bench", "run.jl"))
module REPORT
include(joinpath(@__DIR__, "..", "bench", "report.jl"))
end
function synthetic_calibration()
    fma = Dict{String,Any}("peak_gflops_per_caller" => Dict("1" => 10.0, "2" => 10.0))
    bw(x) = Dict("sum" => x, "copy" => x / 2, "update" => x / 3, "scale" => x / 3,
                 "fill" => x / 4)
    return Dict{String,Any}("fma" => Dict("Float64" => fma, "Float32" => fma),
        "levels" => [Dict{String,Any}("name" => "L2", "bytes" => 2^20, "shared_by" => 2)],
        "level_bandwidth" => Dict("1" => Dict("L2" => bw(100.0), "memory" => bw(10.0))),
        "bandwidth" => Dict("1" => Dict("sum" => [[4096, 100.0], [2^19, 100.0],
                                                  [2^23, 10.0]])),
        "t_min" => 50e-9, "clock_tick_seconds" => 40e-9)
end
end

@testitem "harness: clock resolution, cache fallback and placement" tags = [:other] setup = [
    RentedHarness,
] begin
    const H = RentedHarness
    f = H.clock_fields(1e-6, 40e-9)
    @test f["clock_ticks"] ≈ 25 && f["clock_resolution_limited"]
    @test !H.clock_fields(10e-6, 41.67e-9)["clock_resolution_limited"]
    @test !H.clock_fields(1e-9, NaN)["clock_resolution_limited"]
    tick = H.clock_tick_seconds()
    @test 0 < tick < 1e-5
    # The report leaves out the pairs of a row with few ticks.
    row(backend, t, limited) = Dict{String,Any}("backend" => backend,
        "rows" => [Dict{String,Any}("kernel" => "axpy!", "eltype" => "Float64", "m" => 0,
                                    "n" => 64, "seconds_min" => t, "seconds_median" => t,
                                    "check_passed" => true, "allocated" => false,
                                    "check_flag" => "ok", "class" => "latency",
                                    "level" => "L1", "policy" => "batch", "batch" => 4,
                                    "clock_resolution_limited" => limited,
                                    "input_index" => 1)])
    cases(a, b) = Dict(1 => Dict("innerblas p1" => a["rows"][1],
                                 "openblas p1" => b["rows"][1]))
    r = H.REPORT.time_ratios(cases(row("innerblas", 1e-7, true),
                                   row("openblas", 2e-7, false)), "openblas")
    @test isempty(r.ratios) && r.excluded == Dict("clock" => 1)
    r = H.REPORT.time_ratios(cases(row("innerblas", 1e-7, false),
                                   row("openblas", 2e-7, false)), "openblas")
    @test r.ratios["latency"] == [0.5]
    @test occursin("few clock ticks", H.REPORT.excluded_note(Dict("clock" => 1)))
    # lscpu describes the caches when sysfs lacks a file of an index.
    table = """NAME ONE-SIZE ALL-SIZE TYPE        LEVEL
               L1d     49152   393216 Data            1
               L1i     32768   262144 Instruction     1
               L2    2097152 16777216 Unified         2
               L3   33554432 33554432 Unified         3
               """
    levels = H.lscpu_cache_levels(table; cores=8)
    @test [l["name"] for l in levels] == ["L1", "L2", "L3"]
    @test [l["bytes"] for l in levels] == [49152, 2097152, 33554432]
    @test [l["shared_by"] for l in levels] == [1, 1, 8]
    mktempdir() do root
        dir = mkpath(joinpath(root, "index0"))
        write(joinpath(dir, "type"), "Data")
        metadata = H.linux_cache_metadata(; root, lscpu=() -> table)
        @test metadata["complete"] && startswith(metadata["source"], "lscpu")
        @test length(metadata["levels"]) == 3
        metadata = H.linux_cache_metadata(; root, lscpu=() -> error("no lscpu"))
        @test !metadata["complete"] && metadata["source"] == "none"
        @test isempty(metadata["levels"])
    end
    status = "Name:\tjulia\nCpus_allowed_list:\t2-3\nMems_allowed_list:\t0\n"
    placement = H.process_placement(; status=() -> status, system=true)
    @test placement == Dict("cpus_allowed_list" => "2-3", "mems_allowed_list" => "0")
    @test H.process_placement(; status=() -> status, system=false)["cpus_allowed_list"] ==
          "unknown"
    cpuinfo = "processor\t: 0\nBogoMIPS\t: 2100.00\nCPU implementer\t: 0x41\n" *
              "CPU architecture: 8\nCPU variant\t: 0x1\nCPU part\t: 0xd40\nCPU revision\t: 1\n"
    arm = H.arm_cpu_identity(; cpuinfo=() -> cpuinfo, system=true)
    @test arm == Dict("cpu_implementer" => "0x41", "cpu_variant" => "0x1",
                      "cpu_part" => "0xd40", "cpu_revision" => "1")
    @test isempty(H.arm_cpu_identity(; cpuinfo=() -> cpuinfo, system=false))
    settings = withenv("JULIA_LLVM_ARGS" => "-x86-branches-within-32B-boundaries") do
        H.julia_settings()
    end
    @test settings["julia_llvm_args"] == "-x86-branches-within-32B-boundaries"
    @test haskey(settings, "julia_image_threads")
end
