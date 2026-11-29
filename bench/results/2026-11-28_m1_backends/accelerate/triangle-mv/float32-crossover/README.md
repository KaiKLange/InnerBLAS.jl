# Float32 symmetric matrix–vector products around the M1 crossover

At order 63 for the upper triangle, the fused SYMV algorithm took 0.623 times the default time with beta zero and 0.626 times with beta −0.3. Fast selects the default through order 64 for this triangle. At order 29 the fused algorithm was 3.7–4.1% slower. These results use dense Float32 inputs and one M1 caller with a supplied workspace.

| Order | Fused/default, beta zero | Fused/default, beta −0.3 | Fast/default, beta zero | Fast/default, beta −0.3 |
|---:|---:|---:|---:|---:|
| 29 | 1.041 | 1.037 | 1.000 | 1.000 |
| 31 | 0.976 | 0.946 | 1.007 | 0.996 |
| 33 | 0.949 | 0.838 | 0.997 | 0.999 |
| 63 | 0.623 | 0.626 | 0.999 | 1.000 |
| 65 | 0.610 | 0.628 | 0.610 | 0.624 |
| 79 | 0.524 | 0.531 | 0.525 | 0.536 |
| 81 | 0.578 | 0.564 | 0.573 | 0.577 |

All 720 timing rows passed numerical and zero-allocation checks. The upper and lower 13-order runs had 7.72% and 11.65% drift. The upper seven-order run had 0.35% drift and supplied the table. The lower seven-order run exceeded the 5% limit at 7.86%. The crossover for the lower triangle and its dependence on callers and layout remain open.

Each timed interval used 64 separate output vectors and a shared input matrix. The unused triangle contained NaNs. Outputs started with NaNs for beta zero. Before timing, the benchmark checked all 64 outputs for equality and checked the result against a higher-precision reference. The table uses the geometric mean of within-pass median ratios across three passes.

Use native Julia 1.13.0 on the Apple M1. Extract experiments.tar.gz at the root of the recorded revision and run each command in sessions.json, substituting that path for REPO. Run `python3 verify.py` in this directory to verify the raw results and reproduce the table.
