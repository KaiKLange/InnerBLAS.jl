# Runs a suite for every backend, one Julia process per backend, twice with the
# backend order reversed, and collects the records (implementation plan,
# section 2.2).
#
# Usage: julia --project=bench bench/compare.jl <suite>

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/compare.jl: comparing backends is not implemented")
end

main(ARGS)
