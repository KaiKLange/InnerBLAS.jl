# ComplexF32 packing thresholds on the M1

The frozen ComplexF32 candidate lowered held-out log regret for all nine
shape and stride families. The largest reversals occurred for GEMM with
both operands transposed. The candidate improved 50 of the 57 held-out
decisions it changed, but one newly selected path took 1.712 times as
long as the shipped choice. This fit supplies candidates for independent
public calls on new shapes.

| Shape family | Changed held-out decisions | Improved | Geometric mean fitted/shipped time on changed cases | Largest ratio |
|---|---:|---:|---:|---:|
| Normal left operand | 58 | 53 | 0.936 | 1.043 |
| Transposed left operand | 11 | 8 | 0.971 | 1.068 |
| Both operands transposed | 57 | 50 | 0.896 | 1.712 |
| Rank-k, normal | 40 | 35 | 0.956 | 1.004 |
| Rank-k, transposed below order 128 | 13 | 13 | 0.807 | 0.905 |
| Rank-k, transposed from order 128 | 9 | 8 | 0.890 | 1.001 |

The raw TSV contains forced packed and unpacked driver times. The log
retains all shipped and fitted thresholds, train and held-out regrets,
and the fitted stride policies. Seven alternating rounds
were run for each path. Every third case within each family was held out.
The fitting run has no public-call throughput calibration. Its estimates
do not establish a speedup for the public entry points.

Use native Julia 1.13.0 at the source in `sessions.json`, with one Julia
thread, one image thread and one BLAS thread. Run the recorded arguments
from the root, or use `bench/fit_thresholds.jl --from=FILE` with the same
type and profile to refit. Run `python3 verify.py` here to check the raw
hashes and reproduce all nine families' training and held-out scores.
