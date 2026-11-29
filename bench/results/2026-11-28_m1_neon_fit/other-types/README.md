# Double-precision and ComplexF32 packing thresholds on the M1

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

## Float64 and ComplexF64

The Float64 normal-left work threshold changed 18 held-out decisions, and
all 18 selected the faster driver. Other families had tradeoffs. The new
Float64 transposed-left rule slowed one changed case by 22%, and the
normal/normal stride candidate had a geometric mean ratio of 1.002 among
the five decisions it changed. A fitted threshold can reduce total regret
while losing on particular workloads.

| Type | GEMM family | Held-out decisions changed | Improved | Geometric mean fitted/shipped time | Largest ratio |
|---|---|---:|---:|---:|---:|
| Float64 | Normal left | 18 | 18 | 0.900 | 0.984 |
| Float64 | Transposed left | 30 | 19 | 0.955 | 1.220 |
| Float64 | Both transposed | 73 | 64 | 0.873 | 1.171 |
| ComplexF64 | Normal left | 27 | 24 | 0.945 | 1.040 |
| ComplexF64 | Transposed left | 17 | 10 | 0.978 | 1.064 |
| ComplexF64 | Both transposed | 48 | 45 | 0.944 | 1.042 |

The log and verifier also cover rank-k, small transposed rank-k and the
three stride policies for each type. The independent ComplexF32 public
calls found regressions near the fitted cutoffs. [Public-call results](complex-public/README.md)

## Measurement and reproduction

The raw TSV for each type contains forced packed and unpacked driver times. The log
retains all shipped and fitted thresholds, train and held-out regrets,
and the fitted stride policies. Seven alternating rounds
were run for each path. Every third case within each family was held out.
The fitting run has no public-call throughput calibration. Its estimates
do not establish a speedup for the public entry points.

Use native Julia 1.13.0 at the source in `sessions.json`, with one Julia
thread, one image thread and one BLAS thread. Run the recorded arguments
from the root, or use `bench/fit_thresholds.jl --from=FILE` with the same
type and profile to refit. Run `python3 verify.py` here to check the raw
hashes and reproduce all nine families' training and held-out scores for each type.
