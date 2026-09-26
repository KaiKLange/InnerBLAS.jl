# Composed workloads: fixed sequences of kernels over row chunks of generated
# matrices, with one caller and with several (implementation plan, section
# 2.4).
#
# A suite file defines `cases()`, the cases to measure, each with its kernel,
# element type, shape, layout, flop and byte counts and evaluation policy.

function cases()
    error("bench/suites/composed.jl: the composed suite has no cases")
end
