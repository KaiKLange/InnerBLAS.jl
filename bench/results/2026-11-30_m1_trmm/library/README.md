# Remaining gap to single-threaded OpenBLAS

At order 128, single-threaded OpenBLAS used 44.1–44.6% of the time of stock Fast and 69.6–69.9% of the time of the narrow-diagonal candidate. In a calibrated one-caller dense session, the candidate took 41.65 µs and OpenBLAS took 29.04 µs. In a calibrated two-caller dense session they took 42.57 and 29.54 µs. OpenBLAS won all 240 paired blocks against the candidate at this order.

At order 512 the remaining gap was smaller. With two callers on dense inputs, one calibrated session measured 2.48 ms for stock Fast, 2.04 ms for the candidate and 1.78 ms for OpenBLAS. The two OpenBLAS measurements were made in separate comparisons with each InnerBLAS variant.

| Square order | OpenBLAS / stock Fast, one caller | OpenBLAS / candidate, one caller | OpenBLAS / stock Fast, two callers | OpenBLAS / candidate, two callers |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 0.298–0.306 | 0.285–0.297 | 0.357–0.406 | 0.341–0.385 |
| 128 | 0.441–0.444 | 0.696–0.699 | 0.443–0.446 | 0.697–0.699 |
| 256 | 0.599–0.602 | 0.819–0.822 | 0.601–0.602 | 0.817–0.823 |
| 512 | 0.716–0.725 | 0.869–0.877 | 0.703–0.720 | 0.871–0.883 |

Each range covers two dense and two padded inputs. At order 32 the diagonal patch is inactive, so differences between the stock package and the source-loaded candidate there include code placement and timing variation. Independent OpenBLAS/OpenBLAS controls at order 128 gave ratios of 0.996–1.002. Six of the eight processes passed the 5% calibration limit. [Per-process timings and intervals](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/library/comparisons.csv)

All 4,320 timed arms passed the numerical and warm-allocation checks. Before timing, every InnerBLAS output element agreed bitwise between stock Fast and the candidate. Every OpenBLAS output was checked against a Float64 triangular product using a componentwise bound. Each Julia application thread ran its own call with private inputs, on OpenBLAS 0.3.30 using its `neoversen1` core and one BLAS thread. Ratios refer to square Float32, left/lower, non-transposed multiplies with a stored diagonal and α = 0.7. [Recorded sessions](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/library/sessions.json)
