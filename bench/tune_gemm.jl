# Reserved command for a future `gemm!` parameter sweep of the tiles and block
# sizes of `Unpacked` and `Packed`. The proposed sweep and its measurement
# criteria are in the implementation guide, section 3.10.
#
# Usage: julia --project=bench bench/tune_gemm.jl

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/tune_gemm.jl: the gemm parameter sweep is not implemented")
end

main(ARGS)
