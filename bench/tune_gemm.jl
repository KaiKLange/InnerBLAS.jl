# Reserved command for a `gemm!` parameter sweep of the tiles and block sizes
# of `Unpacked` and `Packed`; it raises an error. The open work of
# doc/implementation_plan.md states the sweep and its measurement criteria.
#
# Usage: julia --project=bench bench/tune_gemm.jl

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/tune_gemm.jl: the gemm parameter sweep is not implemented")
end

main(ARGS)
