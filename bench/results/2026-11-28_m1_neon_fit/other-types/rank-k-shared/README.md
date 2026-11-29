# M1 packing across triangular products

The explicit ComplexF32 NEON profile was timed with the shipped packing rule and with packing from order 96 for small transposed products. Each row below combines only the shapes whose driver changes. Both candidates used the workspace returned by their own query. Across the five affected shapes, the candidate requested 4,734 to 530,526 bytes per caller. The shipped rule requested zero. The timings measure calls made after that storage was supplied.

| Product | Triangle and layout | Callers | Drift | Changed cases | Geometric mean candidate/shipped | Largest ratio |
|---|---|---:|---:|---:|---:|---:|
| GEMMT | L, dense | 1 | 1.52% | 5 | 0.744 | 0.857 |
| GEMMT | U, padded | 2 | 9.45% | — | — | — |
| HER2K | L, dense | 1 | 1.98% | 5 | 0.759 | 0.862 |
| HER2K | U, padded | 2 | 10.97% | — | — | — |
| HERK | L, dense | 1 | 9.18% | — | — | — |
| HERK | U, padded | 2 | 1.36% | 5 | 0.739 | 0.849 |
| SYR2K | L, dense | 1 | 14.52% | — | — | — |
| SYR2K | U, padded | 2 | 3.11% | 5 | 0.748 | 0.861 |
| SYRK | L, dense | 1 | 0.58% | 5 | 0.753 | 0.877 |
| SYRK | U, padded | 2 | 4.84% | 5 | 0.748 | 0.865 |

All 420 rows passed numerical and warm allocation checks. 6 of 10 sessions met the 5% limit. The candidate was faster in 30 of 30 calibrated comparisons with a changed driver. Orders 95 and 128 used the shipped driver under both rules. All outputs had unit row stride.

Source 813bf18a limits small-driver workspace sizing to the orders at which the driver can run. At order 128 with 63 inner terms, both policies requested zero bytes. This corrects the workspace discrepancy in the earlier extreme-dimension study. The two-caller sessions used private inputs and workspaces.

Run `python3 verify.py` in this directory to verify the source identity, calibration, operand layouts, test results and paired times. To repeat the measurements, extract experiments.tar.gz at the recorded source revision and run the commands in sessions.json. Use native Julia 1.13.0 on the M1. The input seed was 1597 and the ordering seed was 1601.

The [exact workspace check](check_workspace.jl) uses small complex integers whose products and sums are exactly representable. It checks the stored triangle, the untouched triangle and both workspace queries at orders 95, 96, 127, 128 and 129. At source 813bf18a, all 140 checks passed. From the repository root, run `julia --project=bench bench/results/2026-11-28_m1_neon_fit/other-types/rank-k-shared/check_workspace.jl`.
