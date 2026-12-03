# One-caller Float32 diagonal tile on Apple M1

The two sessions within the 5% calibration limit measured a 36.7% reduction in full TRMM time on dense matrices and 36.5% on padded matrices. Both timed a 128 × 128 Float32 left, lower, non-transposed multiply with a stored diagonal, a supplied workspace and α = 0.7. The candidate uses two four-lane vectors per column of the diagonal tile. The packed rectangular update and workspace query are shared with the current Fast path.

| Layout | Input seed | Fast (µs) | Candidate (µs) | Paired candidate/Fast ratio (95% interval) | Wins | Drift |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| Dense | 2179 | 65.58 | 41.75 | 0.664 (0.605–0.728) | 29/30 | 13.44% |
| Dense | 2207 | 65.65 | 41.65 | 0.633 (0.628–0.637) | 30/30 | 2.85% |
| Padded | 2179 | 66.21 | 42.19 | 0.635 (0.632–0.638) | 30/30 | 1.87% |
| Padded | 2207 | 66.17 | 42.21 | 0.637 (0.635–0.639) | 30/30 | 15.99% |

The candidate won 119 of 120 order-128 pairs. The largest difference between the median paired ratio and geometric mean was on dense seed 2179 (0.637 and 0.664). Every timed arm passed the numerical and warm-allocation checks. Source-loaded controls, rectangular shapes and split results for AB and BA order are in the [per-session estimates](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/diagonal/comparisons.csv).

Each time column is the median of 30 blocks, each comprising 12 restored calls. The interval uses the log ratio of adjacent arms within one process. AC power and Low Power Mode were sampled throughout. Run from clean parent revision `be3e22b6` with the native M1 Julia 1.13.0 benchmark environment as described in the [overnight report](../README.md). Pass the layout, input seed, order seed and fresh output path to `compare.jl` with `-t1`. The [session list](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/diagonal/sessions.json) gives both seeds for each layout.
