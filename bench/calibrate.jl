# Machine calibration (bench/README.md, section 1.2): FMA throughput and
# latency for independent chains of `fma` on `Vec{W,T}`, the split complex
# multiply-add, vector loads per FMA slot, the bandwidth per cache level for
# each access pattern of the kernels, with one caller and with every caller
# count up to the number of Julia threads, and the load latency per level.
# Writes a calibration record, whose header holds the calibration and which has
# no rows.
#
# Usage: julia --project=bench -t <threads> bench/calibrate.jl [--quick] [--out=dir]
#        [--callers=1,2]
#
# Without --callers, every caller count from 1 to the number of Julia threads
# is calibrated: start Julia with as many threads as the measured core class
# has cores. On a host with many cores, each caller count is one more
# bandwidth sweep and each caller holds a buffer of at least eight times the
# last cache level, so name the caller counts of the comparisons instead, as
# `--callers=1,2` with `-t 2`; bench/run.jl calibrates its own caller counts
# before and after every run.

include("harness.jl")

const DEFAULTS = Dict{String,Any}("quick" => false, "out" => MEASUREMENT_DIR,
                                  "callers" => String[])

function main(args)
    source = measurement_source_state()
    check_measurement_settings()
    opts = parse_args(args, String[], DEFAULTS)
    callers = isempty(opts["callers"]) ? collect(1:Threads.nthreads()) :
              sort!(unique(parse.(Int, opts["callers"])))
    all(c -> 1 <= c <= Threads.nthreads(), callers) ||
        error("--callers must be between 1 and the $(Threads.nthreads()) Julia threads")
    cal = calibrate(; callers, quick=opts["quick"])
    header = record_header(; suite="calibration", backend="none", backend_version="",
                           backend_config="", callers=maximum(callers), t_min=cal["t_min"],
                           input_seed=0, order_seed=0, calibration_before=cal,
                           source_state=source,
                           extra=Dict{String,Any}("quick" => opts["quick"],
                                                  "source_changed" => git_state() != source))
    path = write_record(record_path("calibration", "none", maximum(callers),
                                    header["run_id"]; dir=opts["out"]),
                        header, Dict{String,Any}[])
    for T in ("Float64", "Float32")
        f = cal["fma"][T]
        println("$T: peak $(round(f["peak_gflops"]; digits=1)) GFLOP/s at W = ",
                "$(f["best_width"]), $(f["chains_needed"]) chains needed, FMA latency ",
                "$(round(f["latency_ns"]; digits=2)) ns")
    end
    for T in ("Float64", "Float32")
        sc = cal["split_complex"][T]
        ld = cal["loads"][T]
        println("$T split complex: peak $(round(sc["peak_gflops"]; digits=1)) GFLOP/s, ",
                "$(sc["chains_needed"]) chains needed; ",
                "$(round(ld["loads_per_fma"]; digits=2)) vector loads per FMA slot")
    end
    println("load latency: ",
            join(["$l $(round(v; digits=1)) ns"
                  for (l, v) in sort!(collect(cal["level_latency_ns"]); by=first)], ", "))
    for c in callers,
        (level, kinds) in sort!(collect(cal["level_bandwidth"][string(c)]); by=first)
        println("$c caller(s), $level: ",
                join(["$k $(round(v; digits=1)) GB/s"
                      for (k, v) in sort!(collect(kinds); by=first)], ", "))
    end
    println("t_min $(round(1e9 * cal["t_min"]; digits=1)) ns, clock tick ",
            "$(round(1e9 * cal["clock_tick_seconds"]; digits=2)) ns, power mode ",
            "$(cal["power_mode"]), cache metadata from $(cal["cache_discovery"]["source"])")
    println("settings: ",
            join(["$k $v" for (k, v) in sort!(collect(cal["machine_settings"]); by=first)],
                 ", "))
    println("record: ", path)
    return path
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
