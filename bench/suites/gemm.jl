# Suite of matrix products: square and rectangular shapes, every transpose
# and conjugation, traffic model of the blocked product (implementation plan,
# sections 1.4 and 2.4).
#
# A suite file defines `cases()`, the cases to measure, each with its kernel,
# element type, shape, layout, flop and byte counts and evaluation policy.

function cases()
    error("bench/suites/gemm.jl: the gemm suite has no cases")
end
