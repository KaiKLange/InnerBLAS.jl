# Apple M1 matrix product and QR measurements

Float64 QR incurred its largest blocking penalty at the first blocked square, 65 × 65. Float32 triangular multiplication had different bottlenecks at orders 128 and 512. The two-caller comparisons below give absolute times for the small GEMM and TRSM cases in the [earlier Level 3 study](../2026-11-30_m1_level3_confirmation/README.md).

The stock kernel and harness revision was `443a761972ef00864ec534d49516066a125aba59`. The TRMM candidate used a separately compiled native image of the same kernel sources with the [narrow diagonal tile patch](../2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/candidate.patch). The driver checked every other source and extension file against the stock tree and verified the loaded package path, image target and partition count. Each process recorded the native binary digest. Both native images targeted Apple M1 with one image partition.

## Two simultaneous Float32 calls

Each of the two Julia callers used private dense matrices. NN means both GEMM inputs were used as stored. TN transposed the left input. LLNN denotes a left, lower, non-transposed TRSM with a stored diagonal. Times are the ranges of block medians across qualifying processes. Ratios are geometric means of adjacent pairs within each process, so dividing the separate medians can give a different value.

| Operation | Order | Qualified sessions | Fast (µs) | OpenBLAS (µs) | OpenBLAS/Fast |
| --- | ---: | ---: | ---: | ---: | ---: |
| GEMM NN | 32 | 2 | 0.854 | 1.156–1.167 | 1.428–1.498 |
| GEMM TN | 32 | 2 | 1.583 | 1.234–1.250 | 0.853–0.902 |
| GEMM NN | 64 | 2 | 5.792–5.802 | 6.698–6.833 | 1.141–1.172 |
| GEMM TN | 64 | 2 | 7.416–7.417 | 7.011–7.094 | 0.935–0.952 |
| TRSM LLNN | 32 | 2 | 1.792 | 4.208–4.431 | 2.378–2.475 |
| TRSM LLNN | 128 | 2 | 55.250 | 78.635–78.834 | 1.424–1.427 |

Fast won the as-stored products and both triangular solves. OpenBLAS won both transposed products. The flags reversed the ranking even at a fixed size. [Times, controls and intervals for every process](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_product_followup/comparisons.csv)

## Narrow-diagonal Float32 TRMM

Each of two processes profiled two concurrent calls with private inputs and a supplied workspace. The table shows the percentage of samples inside the built candidate's kernel across the two input seeds. At 128, the diagonal calculation accounts for most samples. At 512, the rectangular updates dominate. Packing alone accounted for at most 4.1% at either order.

| Square order | Kernel samples per seed | Diagonal | Rectangular update | Packing | Scaling |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 128 | 4,076–4,108 | 62.2–64.0% | 28.1–29.8% | 3.6–4.0% | 3.6–4.2% |
| 512 | 4,257–4,261 | 22.8–23.3% | 71.5–71.9% | 3.9–4.0% | 1.3% |

Unclassified samples account for up to 0.4%. The [earlier calibrated dense two-caller comparison](../2026-11-30_m1_trmm/library/README.md) measured 42.57 versus 29.54 µs at 128 and 2.04 versus 1.78 ms at 512 for the candidate and OpenBLAS. The new profile locates work within InnerBLAS. Assigning a fraction of the difference to a particular stage would require matching stage measurements inside OpenBLAS. [Stack counts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_product_followup/profiles.csv)

With seven dense right-hand sides, packing on the candidate won at all five tested orders across both qualifying input seeds for each caller count. Orders 88, 136, 176 and 208 fill gaps in the earlier grid. Order 112 is an independent repeat. Both algorithms produced the same results in the preflight comparisons. The advantage at 136 was about 2–3%, far smaller than at 112 or 176. Together with the [mixed results around order 84](../2026-11-30_m1_trmm/thin/README.md), these comparisons leave the location of a general packing cutoff open.

| TRMM rows × RHS | Packed/unpacked, one caller | Packed/unpacked, two callers |
| --- | ---: | ---: |
| 88 × 7 | 0.931–0.948 | 0.940–0.943 |
| 112 × 7 | 0.782–0.788 | 0.793–0.794 |
| 136 × 7 | 0.971–0.977 | 0.982–0.983 |
| 176 × 7 | 0.831–0.834 | 0.833–0.834 |
| 208 × 7 | 0.865–0.867 | 0.870 |

## Float64 QR around 65 reflectors

Both algorithms received their queried workspace. The plain-call column describes what an ordinary call without supplied workspace would do at that shape. Task-local workspace becomes available at `m*n*min(m,n) >= 262144`. The blocked algorithm starts a compact block update only when `min(m,n) > 64`. Every shape below the workspace threshold therefore has at most 63 reflectors and uses the unblocked panel under either algorithm.

| QR dimensions | Plain call borrows workspace | Blocked/unblocked | Range of 95% interval endpoints |
| --- | --- | ---: | ---: |
| 63 × 63 | No | 1.000–1.003 | 0.992–1.009 |
| 65 × 63 | No | 1.001–1.004 | 0.999–1.009 |
| 63 × 65 | No | 1.000–1.001 | 0.992–1.008 |
| 64 × 64 | Yes | 1.005 | 1.001–1.008 |
| 65 × 65 | Yes | 1.284–1.286 | 1.279–1.291 |
| 66 × 66 | Yes | 1.247–1.250 | 1.245–1.253 |
| 68 × 68 | Yes | 1.205–1.211 | 1.202–1.215 |
| 72 × 64 | Yes | 0.999–1.003 | 0.993–1.005 |
| 64 × 72 | Yes | 1.004 | 1.003–1.006 |
| 72 × 65 | Yes | 1.177–1.179 | 1.175–1.182 |
| 65 × 72 | Yes | 1.206–1.207 | 1.203–1.211 |

At 65 × 65, unblocked QR took 27.74–27.75 µs and blocked QR took 35.68–35.77 µs. The 28% penalty appeared in both qualifying sessions. At 72 × 65 it fell to about 18%, and at 65 × 72 it was about 21%. All three shapes have 65 reflectors. Both square and rectangular inputs matter when fitting a crossover. The endpoint ranges in the table span the two within-process intervals. The timings cover warm dense matrices on one CPU.

## Checks and interpretation

All 7,620 timing arms passed the numerical and warmed allocation checks. 14 of 27 paired timing sessions qualified for absolute times. The raw archive includes every attempt. Each family and caller count has two qualifying processes with different input seeds. The order-32 GEMM comparisons had the largest relative spread, and the queue repeated that size separately after the other families finished. The two additional stack-sampling sessions checked both callers and are excluded from the timing-session count. [Paired records and power samples](https://github.com/KaiKLange/InnerBLAS.jl/tree/records/bench/results/2026-11-30_m1_product_followup/raw) · [Paired estimates](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_product_followup/comparisons.csv) · [Profile counts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_product_followup/profiles.csv)

## Reproduction

Use the harness revision in the records with Julia 1.13.0 on an Apple M1. Instantiate the stock `bench` project and use Python 3.11 or later for the queue and verification. Build the candidate once from the recorded TRMM source patch in an isolated leading depot. Run from the root of the harness checkout with `study` set to the absolute directory containing these scripts and `work` set to an empty directory outside the checkout.

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1 OPENBLAS_NUM_THREADS=1
export JULIA_DEPOT_PATH="$(julia --startup-file=no -e 'print(join(DEPOT_PATH, ":"))')"
julia --startup-file=no --project=bench -t1 -e 'using InnerBLAS'
mkdir -p "$work/candidate" "$work/depot"
git archive ac59e72f src ext Project.toml bench/Project.toml bench/Manifest.toml |
    tar -x -C "$work/candidate"
patch -s -p1 -d "$work/candidate/src" \
    -i "$PWD/bench/results/2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/candidate.patch"
JULIA_DEPOT_PATH="$work/depot:$JULIA_DEPOT_PATH" \
    julia --startup-file=no --project="$work/candidate/bench" -t1 -e 'using InnerBLAS'
python3 "$study/queue.py" "$(command -v julia)" "$work/candidate" "$work/depot" "$work/raw" --attempts 12
```

The queue runs one process at a time with sleep prevention scoped to that process. Power samples bracket each job. Each timing process takes a full calibration before and after 30 pairs per case, with 15 pairs in each order. Each arm uses the median of 12 rounds, taking the slower caller in each simultaneous round. Concurrent calls use separately allocated operands and a single-threaded OpenBLAS. Numerical checks run outside the timer for both algorithms and every caller. A matching result can reuse an earlier higher-precision check from the same process and input. Every arm independently measures warmed allocation. A control runs the first algorithm twice at the first shape.

Absolute times use sessions on AC with Low Power Mode off and at most 5% drift. A ratio below one favors the second algorithm. Intervals are two-sided 95% Student intervals on the logarithms of the 30 paired time ratios within a process. They describe the spread on that seed and build. Phase percentages use only kernel stacks, excluding operand restoration and scheduling.

To verify the archived data from the report directory, run

```sh
python3 -B verify.py raw | diff comparisons.csv -
python3 -B verify.py raw --profiles | diff profiles.csv -
```
