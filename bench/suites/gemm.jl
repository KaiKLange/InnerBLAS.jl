# Reserved suite for matrix products. The harness has no case type for
# `gemm!` yet (`bench/kernels.jl`), so there are no cases to measure; the
# measurements of `gemm!` so far are records with their own scripts in
# `doc/measurements`.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure.

function cases(; quick::Bool=false, eltypes=[Float64])
    error("bench/suites/gemm.jl: no cases are available; the harness has no case " *
          "type for gemm! yet")
end
