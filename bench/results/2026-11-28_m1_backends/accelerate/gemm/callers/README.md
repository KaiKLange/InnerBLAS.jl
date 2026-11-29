# M1 GEMM on independent inputs with one and two callers

11 of 25 type, layout and flag batches met the 5% calibration limit. All 1,125 timing rows passed numerical and allocation checks. Each qualified cell gives the median across five shapes of library time divided by InnerBLAS Fast time. Each shape's ratio combines three paired passes. A ratio below one means the library took less time. A dash indicates a batch without qualified ratios.

| Callers | Type | Layout | Flags | Drift | Accelerate/Fast | OpenBLAS/Fast |
|---:|---|---|---|---:|---:|---:|
| 1 | ComplexF64 | padded | CC | 7.38% | — | — |
| 1 | ComplexF64 | padded | NN | 2.84% | 0.463 | 1.143 |
| 1 | ComplexF64 | padded | TN | 5.16% | — | — |
| 1 | Float32 | dense | NN | 3.03% | 0.224 | 1.095 |
| 1 | Float32 | dense | TN | 9.18% | — | — |
| 2 | ComplexF32 | dense | CC | 4.67% | 0.723 | 1.067 |
| 2 | ComplexF32 | dense | NN | 2.11% | 0.805 | 1.096 |
| 2 | ComplexF32 | dense | TN | 14.63% | — | — |
| 2 | ComplexF32 | padded | CC | 15.61% | — | — |
| 2 | ComplexF32 | padded | NN | 0.62% | 0.678 | 1.093 |
| 2 | ComplexF32 | padded | TN | 8.00% | — | — |
| 2 | ComplexF64 | dense | CC | 10.97% | — | — |
| 2 | ComplexF64 | dense | NN | 6.65% | — | — |
| 2 | ComplexF64 | dense | TN | 11.75% | — | — |
| 2 | ComplexF64 | padded | CC | 43.93% | — | — |
| 2 | ComplexF64 | padded | NN | 1.44% | 0.675 | 1.180 |
| 2 | ComplexF64 | padded | TN | 3.44% | 0.754 | 1.148 |
| 2 | Float32 | dense | NN | 3.46% | 0.397 | 1.132 |
| 2 | Float32 | dense | TN | 13.49% | — | — |
| 2 | Float32 | padded | NN | 9.84% | — | — |
| 2 | Float32 | padded | TN | 6.33% | — | — |
| 2 | Float64 | dense | NN | 6.79% | — | — |
| 2 | Float64 | dense | TN | 3.06% | 0.507 | 0.898 |
| 2 | Float64 | padded | NN | 2.32% | 0.420 | 0.915 |
| 2 | Float64 | padded | TN | 4.21% | 0.508 | 0.910 |

The inputs and order use seeds 1423 and 1427. All variants saw the same operands. The two-caller measurements use the slower caller's time per round. Both callers use private operands and workspaces. Padded views have unit row stride and a larger leading dimension.

With 1 caller, the maximum process CPU time above measured caller CPU time was 0.001% across 30 half-second controls.

With 2 callers, the maximum process CPU time above measured caller CPU time was 0.176% across 120 half-second controls. The lowest sum of caller CPU time divided by wall time was 1.80, which confirms overlapping execution.

The diagnostics use the macOS SDK ILP64 GEMM entry points at orders 512 and 1024. The timed grid uses 31×31×31, 64×64×64, 129×33×79, 255×17×129 and 128×128×128, with alpha 0.7 and beta −0.3. The CPU controls establish thread participation only for those tested paths. They do not measure helper activity continuously during timing.

Use native Julia 1.13.0 on Apple M1, one image partition and one BLAS thread. The session manifest retains each revision and launch command. Extract experiments.tar.gz at the repository root, set the diagnostic directory to a writable directory and run the corresponding script with the benchmark project. Run python3 verify.py in the result directory to recompute all calibration decisions and timing ratios from the archived records.
