# Float32 GEMM and ComplexF64 HERK at the M1 task-workspace threshold

For lower transposed ComplexF64 HERK, supplied-workspace/automatic time ratios ranged from 0.9993 to 1.0002 across ten warm cases straddling the threshold. The timing differences were smaller than the 3.97% calibration drift. At the threshold, a fresh task allocated about half a megabyte. The earlier [ComplexF32 study](../README.md) found an 11–12% advantage for supplied scratch just below the same work threshold.

| Operation | Dimensions | First task allocation, bytes | Retained workspace, bytes |
|---|---|---:|---:|
| Float32 GEMM | 64 × 64 × 64 | 65,920 | 33,406 |
| Float32 GEMM | 128 × 32 × 64 | 65,920 | 42,110 |
| ComplexF64 HERK | Order 128, inner dimension 128 | 491,904 | 467,070 |
| ComplexF64 HERK | Order 64, inner dimension 512 | 557,440 | 532,606 |

The Float32 GEMM timing session had 7.20% drift. Its first-call allocation observations passed all checks. Both sessions used three fresh tasks per variant and shape, and all 120 warm numerical and allocation checks passed.

Use native Julia 1.13.0 on Apple M1, the benchmark environment and the source in sessions.json. Extract experiments.tar.gz at that repository root and run the recorded commands, replacing REPO with the root. Run `python3 verify.py` in this directory to recheck all raw observations and paired timings.
