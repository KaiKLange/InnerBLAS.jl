# Float32 GEMM packing with two M1 callers

Delaying packing reduced elapsed time by about 10% on the four calibrated shapes where the normal/normal packing decision changed. The comparison kept the portable Fast tiles, cache blocks, stride thresholds and all other size thresholds fixed. The candidate used the explicit NEON profile's `a_columns` threshold. Each caller owned its inputs, output and workspace.

| Output rows × columns × inner dimension | NEON threshold / portable threshold | Packing |
| --- | ---: | --- |
| 177 × 177 × 177 | 0.902 | Portable only |
| 191 × 191 × 191 | 0.901 | Portable only |
| 192 × 192 × 192 | 0.988 | Both |
| 193 × 193 × 193 | 1.021 | Both |
| 95 × 256 × 128 | 1.000 | Neither |
| 97 × 256 × 128 | 0.891 | Portable only |
| 192 × 96 × 121 | 0.892 | Portable only |
| 256 × 160 × 191 | 1.000 | Both |

The two square cases immediately below order 192 qualified at 1.77% drift. The rectangular grid qualified at 4.16%. The batch at orders 127, 128, 129 and 160 passed its numerical and allocation checks but exceeded the 5% limit with 10.06% drift. A [fresh lower-crossover comparison](lower/README.md) found a 12.6% reduction at order 128 with two callers and padded inputs. The dense comparisons at that order exceeded the calibration limit. All 72 rows passed their result and warm allocation checks. These timings apply to dense operands and a supplied workspace on this M1.

The portable criterion requires at least 96 rows, six columns, twelve inner terms and `128^3` elementary products. The candidate requires `192^3` elementary products. The table reports the geometric mean over three ratios of the slowest caller's time using identical inputs in each pass.

Run native Julia 1.13.0 on the M1 at revision aab22c41, extract experiments.tar.gz at the checkout root, and run the commands in sessions.json after replacing REPO with the repository path. The input and order seeds are 1931 and 1933. Run `python3 verify.py` here to check the dimensions, layouts, caller counts, calibration and matched timings.
