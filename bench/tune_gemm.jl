# Reserved command for a future `gemm!` parameter sweep. The proposed sweep
# and its measurement criteria are in the implementation guide, section 3.10.
# InnerBLAS does not yet provide `gemm!` or its parameter type.
#
# Usage: julia --project=bench bench/tune_gemm.jl

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/tune_gemm.jl: the gemm parameter sweep is not implemented")
end

main(ARGS)
