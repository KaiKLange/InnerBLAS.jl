# Parameter sweep for the blocked `gemm!` (implementation plan, section 3.10):
# register tiles, then `kc`, `mc`, `nc` and the unpacked-to-packed threshold,
# with one caller and with as many callers as the measured core class has.
#
# Usage: julia --project=bench bench/tune_gemm.jl

include("common.jl")

function main(args)
    check_measurement_settings()
    error("bench/tune_gemm.jl: the gemm parameter sweep is not implemented")
end

main(ARGS)
