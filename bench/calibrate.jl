# Machine calibration (implementation plan, section 1.2): FMA latency and
# throughput for independent chains of `fma` on `Vec{W,T}`, vector loads per
# cycle from L1, bandwidth per cache level for a read-only sum, a copy and a
# triad, and load latency by a pointer chase, with one caller and with several.
# Writes a calibration record to doc/measurements/.
#
# Usage: julia --project=bench bench/calibrate.jl

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/calibrate.jl: calibration is not implemented")
end

main(ARGS)
