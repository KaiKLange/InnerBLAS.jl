# Reserved suite for matrix products. InnerBLAS does not implement `gemm!`,
# so there are no cases to measure.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure.

function cases(; quick::Bool=false, eltypes=[Float64])
    error("bench/suites/gemm.jl: no cases are available because InnerBLAS.gemm! is not implemented")
end
