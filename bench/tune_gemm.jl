# Reserved command for a `gemm!` sweep of the cache blocks `mc`, `kc` and `nc`
# and the thresholds; the sweep is not implemented and the command raises an
# error. The open work of doc/implementation_plan.md states the sweep and its
# measurement criteria.
#
# Usage: julia --project=bench bench/tune_gemm.jl

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/tune_gemm.jl: the gemm parameter sweep is not implemented")
end

main(ARGS)
