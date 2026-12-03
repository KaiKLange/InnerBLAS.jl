# A caller-selectable Float32 TRMM tile on Apple M1

For repeated left, lower, non-transposed Float32 products with 128 rows and 128 right-hand sides, the existing `Packed{4,2,6,1}` algorithm cut warm time by 32.3–32.6% versus `Fast()`. It won all 120 order-128 pairs across dense and padded matrices and one and two callers. This choice also changes the rectangular update, so the order-128 call took about 6% longer than the experimental diagonal-only change. A further 120 matched pairs on two new seeds also favored the public packed tile. [Order-128 confirmation](../public128/README.md)

For a 128 × 128 Float32 triangle `A` and matrix `B`, prepare the algorithm and workspace once. Give each concurrent caller its own `B` and workspace.

```julia
import InnerBLAS as IB
blocks = IB.gemm_profile(Float32, :default).packed
alg = IB.Packed{4,2,6,1}(blocks.mc, blocks.kc, blocks.nc)
m, n = size(B)
ws = Vector{UInt8}(undef, IB.trmm_workspace_size(Float32, 'L', m, n, alg))
IB.trmm!('L', 'L', 'N', 'N', 0.7f0, A, B, ws, alg)
```

The public packed call and `Fast()` each required 151,741 workspace bytes at this shape. On the stock native image, the median first call in six fresh processes was 2.244 s for the explicit tile and 0.344 ms for `Fast()`. At the measured single-caller savings of 21.30–21.46 µs per call, it takes approximately **105,000 subsequent calls** in one process to recover the extra compilation time. This estimate assumes the method has not already been compiled and the workload continues to use the same shape. Operand preparation, the workspace query and package load were outside both cold timers. [First-call measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/public/first_calls.csv)

| Rows × RHS count | Explicit Packed/Fast, one caller | Explicit Packed/Fast, two callers |
| --- | ---: | ---: |
| 127 × 95 | 0.650–0.652 | 0.648–0.651 |
| 128 × 128 | 0.674–0.675 | 0.676–0.677 |
| 129 × 131 | 0.639–0.640 | 0.644–0.652 |
| 256 × 256 | 0.818–0.823 | 0.819–0.823 |
| 512 × 512 | 0.977–0.978 | 0.984–0.987 |

Each range spans a dense and a padded case on different seeds. Only the two-caller padded session passed the 5% calibration limit (3.47%). That session measured 67.23 µs for `Fast()` and 45.52 µs for explicit `Packed` at order 128, with a paired time ratio of 0.676 (95% interval 0.673–0.679). At 512 × 512 the smaller advantage was comparable to run variation. The dense two-caller interval included equal time. All 2,400 warm arms passed the numerical and allocation checks. [Warm paired results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/public/comparisons.csv)

Run `python3 -B verify_cold.py` here to reproduce the cold medians and estimated call counts. To repeat the cold probes from the measured checkout, run `python3 /absolute/path/to/cold.py /absolute/path/to/julia` using a copy of the scripts in a directory without a previous `first_calls.csv`. The probe pairs alternate execution order, verify full outputs against the reference and identify the loaded binary by its SHA-256 hash.
