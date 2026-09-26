# Suite of matrix products: square and rectangular shapes, every transpose
# and conjugation, traffic model of the blocked product (implementation plan,
# sections 1.4 and 2.4). InnerBLAS has no gemm! before stage 5.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure.

function cases(; quick::Bool=false, eltypes=[Float64])
    error("bench/suites/gemm.jl: the gemm suite has no cases; gemm! is built in stage 5")
end
