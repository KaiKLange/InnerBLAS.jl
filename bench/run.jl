# Runs one suite of bench/suites/ against one backend in this process, with a
# given number of concurrent callers, and writes a record (implementation plan,
# sections 1.3 to 1.5 and 1.9).
#
# Usage: julia --project=bench bench/run.jl <suite> <backend> <callers>

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/run.jl: running a suite is not implemented")
end

main(ARGS)
