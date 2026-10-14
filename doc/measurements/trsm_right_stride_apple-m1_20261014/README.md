# Right TRSM diagonal strides on Apple M1

The production path retains direct diagonal reads from A. A copied-diagonal
candidate reuses the idle broadcast buffer when nc >= kb, without increasing
workspace. It copies op(A), including conjugation, and solves with NoTrans.
`copy.patch` records the candidate; it is not part of the production kernel.

## Method and results

StableRNG seed 935 supplies four BLAS types, orders 128/256/512, 16/192 rows,
A leading dimensions k and k+1, and N/T/C. Every solve is forward: N uses an
upper stored triangle, T/C use lower. Diagonals are 2k+2, alpha is 0.75, and
the default right packed algorithm is explicit. Each process checks 144 calls
bitwise against Reference and for zero warm allocation. Four 25-ms Chairmarks
trials per case include resetting B; bounds checks are automatic.

Baseline T/N ratios have type/padding medians 0.99–1.02, so this grid does not
reproduce a substantial transpose gap. Candidate/baseline ratios follow;
values below one favor copying. N is an unchanged-work control.

| Type | Form | Minimum | Median | Maximum |
|---|---|---:|---:|---:|
| Float32 | N | 0.997 | 1.000 | 1.028 |
| Float32 | T | 1.022 | 1.086 | 1.248 |
| Float32 | C | 1.022 | 1.078 | 1.250 |
| Float64 | N | 0.932 | 0.997 | 1.086 |
| Float64 | T | 1.010 | 1.097 | 1.569 |
| Float64 | C | 0.940 | 1.090 | 1.573 |
| ComplexF32 | N | 0.948 | 0.999 | 1.003 |
| ComplexF32 | T | 1.007 | 1.070 | 1.331 |
| ComplexF32 | C | 0.917 | 1.043 | 1.283 |
| ComplexF64 | N | 0.978 | 1.001 | 1.010 |
| ComplexF64 | T | 0.965 | 1.052 | 1.235 |
| ComplexF64 | C | 0.930 | 0.993 | 1.175 |

Copying generally costs more than it saves. Retain the direct diagonal path
and current A-stride-independent selection. This is a measured M1 disposition,
not evidence that the earlier Xeon observation is fixed. Larger orders, more
row blocks and x86 measurements are future criteria for reconsidering a copy.
The candidate has not received full unit-diagonal, backward, workspace-fallback
or forced-bounds validation and must not be adopted on these timings alone.

The records include every trial, source/script hashes, CPU/Julia and load
snapshots. CPU name describes the host, not the loaded code variant. No
hostname, affinity, thermal control or hardware counters are collected.
No benchmark ran concurrently with other local checks.

## Reproduction

From the repository root with benchmark dependencies instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/trsm_right_stride_apple-m1_20261014/probe.jl baseline-repeat
```

Apply `copy.patch` in a separate checkout to measure the candidate, with a
new output label. Preserve records before rerunning and verify source hashes.
