# Prints Markdown tables from one or more records: the headline value of each
# case's class per kernel, element type, size and backend, and geometric-mean
# ratios per class (implementation plan, section 2.5).
#
# Usage: julia --project=bench bench/report.jl <record.toml>...

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/report.jl: reporting is not implemented")
end

main(ARGS)
