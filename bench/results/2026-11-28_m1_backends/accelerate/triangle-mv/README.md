# M1 SYMV and HEMV against Accelerate and OpenBLAS

OpenBLAS completed the real Float32 products in 0.756–0.889 times the Fast time across the four triangle/layout medians. Fast was quicker for the complex products across all qualifying session medians. The result depends on order. For dense lower Float32 at order 31, OpenBLAS took 0.424 times the Fast time and Accelerate took 0.520, taking the median over both beta values.

The three libraries ran in the same native Julia process with one caller. Each session used one element type, triangle and layout. The table gives the median library/Fast time ratio across ten cases, covering orders 31, 97, 128, 257 and 513 with beta zero and −0.3. Each case combines three paired passes. A dash marks a session above the 5% calibration limit.

| Type | Triangle | Layout | Drift | Accelerate/Fast | OpenBLAS/Fast |
|---|---|---|---:|---:|---:|
| ComplexF32 | L | dense | 3.95% | 1.279 | 2.137 |
| ComplexF32 | L | padded | 1.82% | 1.632 | 2.136 |
| ComplexF32 | U | dense | 3.73% | 1.947 | 2.309 |
| ComplexF32 | U | padded | 1.43% | 1.740 | 2.318 |
| ComplexF64 | L | dense | 0.40% | 1.848 | 1.700 |
| ComplexF64 | L | padded | 11.06% | — | — |
| ComplexF64 | U | dense | 4.65% | 1.962 | 1.756 |
| ComplexF64 | U | padded | 1.17% | 1.881 | 1.804 |
| Float32 | L | dense | 1.86% | 2.175 | 0.756 |
| Float32 | L | padded | 3.33% | 1.857 | 0.802 |
| Float32 | U | dense | 1.69% | 2.225 | 0.889 |
| Float32 | U | padded | 0.61% | 2.130 | 0.873 |
| Float64 | L | dense | 2.31% | 1.424 | 0.839 |
| Float64 | L | padded | 1.12% | 1.337 | 0.806 |
| Float64 | U | dense | 5.08% | — | — |
| Float64 | U | padded | 12.21% | — | — |

The dense lower ComplexF32 comparison illustrates how the Accelerate crossover changes with order.

| Order | Accelerate/Fast, beta zero | Accelerate/Fast, beta −0.3 |
|---:|---:|---:|
| 31 | 0.563 | 0.648 |
| 97 | 1.154 | 1.181 |
| 128 | 1.376 | 1.043 |
| 257 | 1.823 | 2.057 |
| 513 | 2.321 | 2.236 |

All 1,440 numerical and allocation checks passed. 13 of 16 sessions qualified. The unstored triangle contained NaNs and beta-zero cases started with NaNs in the output. Hermitian diagonals had complex values. The structured reference uses only the stored triangle and the real part of a Hermitian diagonal.

Accelerate used the macOS SDK ILP64 entry points. Across 96 half-second CPU checks at orders 512 and 1024, the largest process CPU time above caller CPU time was 0.001%. The allowed excess was 1%. Julia kept OpenBLAS as its BLAS backend throughout.

Use the Julia 1.13.0 native M1 image and a single Julia image partition. Extract the experiments archive at the repository root of each revision recorded in sessions.json. Set VECLIB_MAXIMUM_THREADS=1 and INNERBLAS_ACCELERATE_DIAGNOSTICS to a writable directory. Run the command in the session manifest with the benchmark environment. Run `python3 verify.py` in this directory to recheck all raw results and timing ratios.
