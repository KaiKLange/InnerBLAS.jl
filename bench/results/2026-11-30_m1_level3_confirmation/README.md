# Independent two-caller Float32 Level 3 comparisons on Apple M1

For order-64 GEMM with the left operand transposed, single-threaded OpenBLAS used 92.7–93.2% of the time of InnerBLAS Fast over three independent input seeds. All three within-process intervals favored OpenBLAS. With both operands as stored at the same order, Fast was faster on all three seeds. The left triangular solve at order 512 was much closer. Its geometric mean OpenBLAS/Fast ratios were 0.968–0.974. At order 256 the solve consistently favored Fast.

| Operation | Order | OpenBLAS/Fast range across the three inputs |
| --- | ---: | ---: |
| GEMM, both as stored | 32 | 1.472–1.516 |
| GEMM, left transposed | 32 | 0.819–0.834 |
| GEMM, both as stored | 64 | 1.147–1.165 |
| GEMM, left transposed | 64 | 0.927–0.932 |
| TRMM, left/lower | 32 | 0.393–0.417 |
| TRMM, left/lower | 128 | 0.447–0.451 |
| TRMM, left/lower | 256 | 0.599–0.605 |
| TRMM, left/lower | 512 | 0.696–0.716 |
| TRSM, left/lower | 32 | 2.411–2.447 |
| TRSM, left/lower | 128 | 1.423–1.425 |
| TRSM, left/lower | 256 | 1.077–1.098 |
| TRSM, left/lower | 512 | 0.968–0.974 |

One of the nine four-case processes passed the 5% calibration limit. In that process the order-512 solve had a paired ratio of 0.974 (95% interval 0.954–0.993). Fast took 2.67 ms and OpenBLAS 2.53 ms by their separate block medians. The paired ratio estimates the relative change within adjacent blocks. At order 256, Fast took 380 µs and OpenBLAS 411 µs in the same process. The smaller-solve and GEMM sessions report relative effects under higher calibration drift. A separate [triangular multiply comparison](../2026-11-30_m1_trmm/library/README.md) has calibrated timings for all four TRMM orders. [Full session results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_level3_confirmation/comparisons.csv)

## Repeats of the two close comparisons

Three additional input seeds per operation ran each case alone with a Fast/Fast control at the same shape. This removes the other orders from the timing session. The 30-pair design, timer checks and calibration procedure stayed the same.

| Operation | Seed | OpenBLAS/Fast (95% interval) | Same-Fast control | Calibration drift |
| --- | ---: | --- | ---: | ---: |
| GEMM TN, 64 | 2687 | 0.932 (0.925–0.940) | 0.996 | 13.34% |
| GEMM TN, 64 | 2693 | 0.955 (0.948–0.962) | 1.004 | 11.93% |
| GEMM TN, 64 | 2707 | 0.939 (0.925–0.953) | 1.000 | 5.70% |
| TRSM, 512 | 2687 | 0.970 (0.954–0.987) | 1.007 | 12.86% |
| TRSM, 512 | 2693 | 0.960 (0.944–0.976) | 1.019 | 5.04% |
| TRSM, 512 | 2707 | 0.986 (0.966–1.007) | 1.006 | 3.92% |

All six GEMM intervals across the original grid and focused runs favored OpenBLAS. The point estimates imply 4.5–7.3% less time. All six GEMM sessions exceeded the 5% calibration limit, so their absolute timings still need a quieter repeat. For the order-512 solve, all six point estimates favored OpenBLAS by 1.4–4.0%. The two calibrated intervals were both wholly within 5% of equal time. One excluded equality and one included it. These sessions establish the size of the practical gap more precisely than a ranking of the two backends. Every focused Fast/Fast control interval included equality. All 720 additional timing arms passed the two-caller numerical and warm-allocation checks. [Focused results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_level3_confirmation/focus/comparisons.csv)

To repeat a focused comparison, copy the [focused driver](focus/focused_pairs.jl) outside the checkout. Set `study` to the directory holding the copy and use the recorded family and seeds. The other family is `solve512`. Run `python3 -B focus/verify.py | diff focus/comparisons.csv -` from the report directory to verify all six records. [Session list](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_level3_confirmation/focus/sessions.json)

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no \
    --compiled-modules=existing --project=bench -t2 "$study/focused_pairs.jl" gemm64-tn 2687 2689
```

## Reproduction

Use the [original paired driver](../2026-11-29_m1_two_caller_level3/level3_pairs.jl) from clean revision `be3e22b6143c76eb52b6f64f32482702a5f8c824`, its instantiated benchmark manifest, and native Julia 1.13.0 on M1 with one image thread. Each of two Julia application threads ran its own call on private dense arrays. OpenBLAS 0.3.30 used one thread. The machine ran on AC power with Low Power Mode off. The control pair ran Fast twice. Each case used 30 matched pairs in balanced order with 12 rounds per arm. All 2,700 timed arms passed the numerical and warmed allocation checks.

From the measured checkout, run the following for each input seed and measurement-order seed in [the session list](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_level3_confirmation/sessions.json). The families are `gemm`, `triangular-small` and `triangular-large`.

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no \
    --compiled-modules=existing --project=bench -t2 \
    bench/results/2026-11-29_m1_two_caller_level3/level3_pairs.jl gemm 2657 2659
```

From this report directory run `python3 -B verify.py | diff comparisons.csv -` to check the records, both application threads, calibration, timer resolution and measurement order, and reproduce the estimates. [Earlier inputs and controls](../2026-11-29_m1_two_caller_level3/README.md)
