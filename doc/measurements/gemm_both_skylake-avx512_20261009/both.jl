# The thresholds of `both` in `GEMM_THRESHOLDS` at b2c9ab4, by type and
# algorithm, as `PackThreshold(rows, cols, k, work)` tuples.
const BOTH = Dict(("Float64", "default") => (32, 8, 1, 0), ("Float32", "default") => (0, 32, 0, 0),
                  ("ComplexF64", "default") => (24, 6, 0, 0),
                  ("ComplexF32", "default") => (12, 6, 0, 8^3),
                  ("Float64", "tuned") => (32, 32, 1, 0), ("Float32", "tuned") => (0, 48, 0, 0),
                  ("ComplexF64", "tuned") => (32, 16, 1, 0),
                  ("ComplexF32", "tuned") => (0, 32, 0, 0))
