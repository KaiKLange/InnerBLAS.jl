# Float32 GEMM packing at order 128 on the M1

Delaying packing cut elapsed time by 12.5–13.0% for two simultaneous callers multiplying dense or padded 128 × 128 Float32 matrices. Both processes cleared the prespecified 5% time-saving threshold on both layouts. Even the least favorable endpoint of the four within-process 95% intervals gave a 12.1% saving. At order 127, where both policies use the same driver, all four control intervals lay within 1% of equal time.

| Input seed | Layout | Portable (µs) | Later packing (µs) | Time ratio (95% interval) |
| ---: | --- | ---: | ---: | --- |
| 2003 | Dense | 52.29 | 45.58 | 0.870 (0.868–0.873) |
| 2027 | Dense | 52.29 | 45.58 | 0.874 (0.871–0.878) |
| 2003 | Padded | 52.58 | 45.92 | 0.874 (0.869–0.879) |
| 2027 | Padded | 52.58 | 45.92 | 0.873 (0.869–0.877) |

The candidate applies the existing NEON column-packing threshold to portable Fast. At order 128 the portable policy packs and the candidate stays unpacked. The tiles and other thresholds match. Both callers compute `C = A*B + 0.5*C` on private arrays with explicit workspace. Within each caller both policies use the same buffers, and each timed call starts from the same output. The padded layout adds three elements to the leading dimensions of A and B. These results support the existing NEON threshold for this workload. They cover one M1, two square sizes, normal operands and warm buffers.

Each process used independent input and order seeds. For each size and layout, 30 adjacent pairs included 15 in each order. Each arm timed 20 synchronized rounds. The time for a round was the slower caller's elapsed time. The absolute times in the table are medians of the 30 arm medians. The ratio is the geometric mean of the 30 within-pair ratios. The intervals use the paired log ratios. The order-128 gain persisted in both orders and in each chronological half of both runs. The [full comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-29_m1_paired_packing/comparisons.csv) include the controls and the order and time splits.

Calibration drift was 3.41% and 3.21% in seed order. All 21 power samples showed AC with Low Power Mode off. Concurrent application load and clock frequency were unmeasured. Both callers passed the harness's numerical check after every timed arm, and warmed allocation checks returned zero for both policies on each caller's operands. The earlier [three-pass measurements](../2026-11-28_m1_validation/two-caller-and-neon/float32-columns/lower/ac-repeat/README.md) provide the wider size screen.

## Reproduction

Use the script in this directory with the benchmark manifest at revision `7133282d`, Julia 1.13.0 and a native M1 package image built with one image thread. From the measured checkout root, run the script by absolute path in two separate Julia processes. Each command takes an input seed followed by an order seed.

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --project=bench -t2 "$script" 2003 2011
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --project=bench -t2 "$script" 2027 2029
```

In this results directory, run `python3 analyze.py | diff comparisons.csv -` to verify the retained records and reproduce the table data. The compressed TOML files include calibration, source and script identity, and the results of every arm.
