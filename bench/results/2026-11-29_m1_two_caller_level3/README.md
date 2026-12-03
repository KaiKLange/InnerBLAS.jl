# Two-caller Float32 GEMM, triangular multiply and solve on Apple M1

Triangular multiplication had the largest repeatable gap. For a left, lower, non-transposed Float32 triangle at order 128, single-threaded OpenBLAS took about 43% of the time of portable InnerBLAS Fast. At order 512 it took about 71%. OpenBLAS won all 240 triangular-multiply pairs across the four orders and two processes. Triangular solves favored Fast at orders 32, 128 and 256. At order 512 both solve intervals included equal time.

For square GEMM, the layout of the left operand changed the result at order 32. With both operands as stored, OpenBLAS took 45–48% longer than Fast. With the left operand transposed, OpenBLAS took 20–22% less time. At order 64 the normal/normal case favored Fast in both processes. With the left operand transposed at order 64, OpenBLAS won 59 of 60 pairs, but the first process had one large reversal. The median paired ratio was 0.934, but one pair reached 2.654. The interval for the geometric mean crossed equal time. Six later comparisons put the order-64 transposed-left GEMM advantage at 4.5–7.3%. Two calibrated order-512 solve intervals were within 5% of equal time. [Independent repeats](../2026-11-30_m1_level3_confirmation/README.md)

## Paired results

A ratio below one favors OpenBLAS. Each entry gives the geometric mean OpenBLAS/Fast time ratio and its within-process 95% interval. Each application thread ran its own operation. The machine ran two Julia application threads, with OpenBLAS configured for one thread.

| Operation | Order | Input seed 2039 | Input seed 2063 |
| --- | ---: | ---: | ---: |
| GEMM NN | 32 | 1.455 (1.396–1.516) | 1.479 (1.367–1.599) |
| GEMM TN | 32 | 0.801 (0.774–0.828) | 0.779 (0.732–0.829) |
| GEMM NN | 64 | 1.130 (1.120–1.140) | 1.161 (1.148–1.173) |
| GEMM TN | 64 | 0.947 (0.869–1.032) | 0.943 (0.935–0.952) |
| TRMM | 32 | 0.388 (0.364–0.413) | 0.383 (0.366–0.401) |
| TRSM | 32 | 2.181 (1.919–2.478) | 2.410 (2.372–2.449) |
| TRMM | 128 | 0.438 (0.401–0.477) | 0.430 (0.397–0.465) |
| TRSM | 128 | 1.360 (1.256–1.472) | 1.428 (1.421–1.434) |
| TRMM | 256 | 0.603 (0.599–0.607) | 0.601 (0.599–0.602) |
| TRSM | 256 | 1.072 (1.061–1.083) | 1.086 (1.073–1.100) |
| TRMM | 512 | 0.713 (0.704–0.722) | 0.714 (0.711–0.718) |
| TRSM | 512 | 0.970 (0.932–1.009) | 0.991 (0.977–1.006) |

The [paired summaries](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-29_m1_two_caller_level3/comparisons.csv) include absolute times, paired medians, counts of wins and ties, estimates for each measurement order and estimates for the first and second halves of each run. For example, in the second process the order-128 triangular multiply took 66.67 µs with Fast and 29.77 µs with OpenBLAS. The order-128 solve took 55.25 µs with Fast and 78.76 µs with OpenBLAS.

The [driver comparison](drivers/README.md) isolates the effect of packing and the NEON profile on triangular multiplication.

## Measurement conditions

Each session included a control that timed Fast in both arms at the smallest order in that session. The first seed's small GEMM and small triangular controls were noisy. Their intervals spanned 0.862–1.050 and 0.857–1.123, respectively. The second seed's corresponding control intervals were within 0.7% of equal time. Both large-triangle control intervals were within 1.2%. The controls apply directly to those cases. They cannot quantify interference at every other size.

All six sessions exceeded the 5% calibration drift limit. Drift for seeds 2039 and 2063 was 23.17% and 6.16% for GEMM, 23.82% and 12.39% for the small triangles, and 18.34% and 9.76% for the large triangles. Power samples bracketing each process showed AC power and Low Power Mode off. Concurrent application load and clock frequency were unmeasured. The paired effects describe relative performance in these sessions. A quiet repeat is still needed for calibrated absolute throughput and for marginal differences.

Each process ran 30 paired blocks per case, half Fast-first and half OpenBLAS-first, with independent input and order seeds in the second process. Each arm used the median of 12 synchronized rounds of two concurrent calls, taking the slower caller's time for each round. Each caller had private dense operands generated from the same input seed. Arrays were allocated afresh for each arm, so their addresses could vary. The harness restored outputs outside timed intervals. All 1,800 arms passed the warmed allocation and two-caller numerical checks. Small operations used the harness's standard batch size. The shortest timed round was over 30 times the timer floor.

The 95% intervals use Student's t on 30 paired log ratios. They describe within-session sampling uncertainty. Each pair of input seeds has its own intervals. None of these runs changes kernel selection.

## Reproduction

Use the committed benchmark manifest and a native Julia 1.13.0 package image for Apple M1 with one image thread. Copy `level3_pairs.jl` outside the checkout and switch to revision `8450a370`. From the checkout root, set `script` to the copy's absolute path and run both seeds for each family. The input seed is the second argument and the order seed is the third. The three family arguments are `gemm`, `triangular-small` and `triangular-large`.

```sh
for family in gemm triangular-small triangular-large; do
    JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$script" "$family" 2039 2053
    JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$script" "$family" 2063 2069
done
```

From the report directory, run `python3 summarize.py | diff comparisons.csv -` to verify the archived data and reproduce every interval. The verifier checks record and experiment hashes, source identity, calibration, power samples, input coverage, measurement order, timer resolution and both callers' correctness and allocation checks.
