# Order of the packed diagonal blocks

For one M1 caller at 128 × 128, reducing the diagonal block order from 64 to 32 cut a further 2.5–3.0% from the time with the narrow diagonal tile. On the neighboring 127 × 95 shape, the same change took 4.6–5.8% longer across all four processes. This tradeoff favors retaining 64 for mixed shapes.

| Shape | 32-row / 64-row blocks, dense one caller | Padded one caller | Dense two callers | Padded two callers |
| --- | ---: | ---: | ---: | ---: |
| 127 × 95 | 1.051 | 1.056 | 1.046 | 1.058 |
| 128 × 128 | 0.970 | 0.975 | 0.963 | 1.021 |
| 129 × 131 | 0.994 | 0.998 | 0.999 | 1.002 |
| 256 × 256 | 0.996 | 1.008 | 0.994 | 1.010 |
| 512 × 512 | 0.991 | 1.001 | 0.982 | 1.003 |

Both single-caller sessions passed the 5% calibration limit. On dense inputs at order 128 the full call went from 41.71 to 40.46 µs, giving a paired ratio of 0.9703 (95% interval 0.9697–0.9710). The two-caller processes had 10.15% and 32.47% drift. In the padded order-128 case the 32-row candidate won 29 of 30 pairs, with a median ratio of 0.974. One pair reached 3.995, giving a geometric mean of 1.021 (0.927–1.124). All pairs are retained. [Paired results and stock Fast comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/block32/comparisons.csv)

Both candidates use two four-lane row vectors in each diagonal tile. The smaller block sends more work to the existing rectangular update. The register tile, workspace size and per-element order are common to both. All 2,400 timing arms passed numerical and warm-allocation checks. A separate bounds-checked run passed 520 full-output reference comparisons. [32-row patch](candidate.patch) · [64-row patch](diagonal.patch) · [Reference checks](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/block32/reference-check.txt)
