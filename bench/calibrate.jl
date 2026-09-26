# Machine calibration (implementation plan, section 1.2): FMA throughput and
# latency for independent chains of `fma` on `Vec{W,T}`, and the bandwidth per
# cache level for a read-only sum, a copy and a triad, with one caller and with
# every caller count up to the number of Julia threads. Writes a calibration
# record, whose header holds the calibration and which has no rows.
#
# Usage: julia --project=bench -t <threads> bench/calibrate.jl [--quick] [--out=dir]
#
# Start Julia with as many threads as the measured core class has cores. The
# load latency by pointer chase and the split complex multiply-add sequence are
# added in stage 1.

include("harness.jl")

const DEFAULTS = Dict{String,Any}("quick" => false, "out" => MEASUREMENT_DIR)

function main(args)
    check_measurement_settings()
    opts = parse_args(args, String[], DEFAULTS)
    callers = collect(1:Threads.nthreads())
    cal = calibrate(; callers, quick=opts["quick"])
    header = record_header(; suite="calibration", backend="none", backend_version="",
                           backend_config="", callers=maximum(callers), t_min=cal["t_min"],
                           input_seed=0, order_seed=0, calibration_before=cal,
                           extra=Dict{String,Any}("quick" => opts["quick"]))
    path = write_record(record_path("calibration", "none", maximum(callers), header["run_id"];
                                    dir=opts["out"]), header, Dict{String,Any}[])
    for T in ("Float64", "Float32")
        f = cal["fma"][T]
        println("$T: peak $(round(f["peak_gflops"]; digits=1)) GFLOP/s at W = ",
                "$(f["best_width"]), $(f["chains_needed"]) chains needed, FMA latency ",
                "$(round(f["latency_ns"]; digits=2)) ns")
    end
    for c in callers, (level, kinds) in sort!(collect(cal["level_bandwidth"][string(c)]))
        println("$c caller(s), $level: ",
                join(["$k $(round(v; digits=1)) GB/s" for (k, v) in sort!(collect(kinds))], ", "))
    end
    println("t_min $(round(1e9 * cal["t_min"]; digits=1)) ns, power mode $(cal["power_mode"])")
    println("record: ", path)
    return path
end

main(ARGS)
