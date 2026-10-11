# M1 GEMM row-block measurements

Source: 258a35b. Results describe the recorded source and environment.
The current row-block settings and packing rules are documented in the
[implementation guide](../../implementation_plan.md), sections 3.7 and 3.10.

## Method

Apple M1, 8 GB RAM, Julia 1.13.0, one Julia thread and one image partition;
`OPENBLAS_NUM_THREADS=1`. AC power, Low Power Mode off. This is an interactive
desktop with substantial swap use, not an isolated performance laboratory.
See `environment.txt` for captured metadata.

`blocks.txt` and `blocks.stderr` are the unmodified requested script's
output, run from the repository root. It reports the least of five
Chairmarks runs of 0.05 seconds each; the input matrices are not seeded.
The `avx512` label specifies tile dimensions; execution is native M1 code.

`paired.jl` uses seed 25835, checks exact agreement with `Reference`, warms
every wrapper before recording times, and alternates the order of all cases
over six rounds. Each recorded result is the Chairmarks minimum of 0.03
seconds of samples. It asserts no allocations in every measurement. The
real TN threshold probe uses `k <= 256`, so unpacked and packed calls have
the same accumulation block and can be compared bit for bit. Packing is
included in the timings; workspace allocation is outside them.

Run `sh doc/measurements/gemm_row_blocks_m1_20261010/run.sh` from the
repository root to reproduce with Julia 1.13. This overwrites the recorded
outputs. The script runs benchmarks and tests sequentially.

## Validation

The recorded source has a passing Linux CI run:
https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/38072659779

The local bounds-checked run passed all **22,174 assertions in five test
items**: row blocks for GEMM/rank-k, GEMM quick paths/errors, the profile
table, profile bitwise agreement, and measured profile selection. See
`tests.log`. This was a targeted run, not a full local suite. The test-item
run took 4m18s, largely compilation, after 129s of package precompilation.

## Sweep of every KB

Times of `op(A)*B` in microseconds. Each pair is 96 × 96 × 96 /
64 × 64 × 256. Complex types use conjugate transpose.

| Type | Tile | KB | Time (µs), two shapes |
|---|---|---:|---:|
| Float64 | default | 1 | 50.958 / 63.250 |
| Float64 | default | 2 | 57.625 / 69.708 |
| Float64 | default | 4 | 55.584 / 69.750 |
| Float64 | default | 8 | 66.833 / 80.666 |
| Float64 | avx512 | 1 | 115.291 / 143.333 |
| Float64 | avx512 | 2 | 108.334 / 134.917 |
| Float64 | avx512 | 4 | 96.250 / 120.958 |
| Float64 | avx512 | 8 | 106.167 / 132.125 |
| Float32 | default | 1 | 32.083 / 42.667 |
| Float32 | default | 2 | 35.666 / 43.750 |
| Float32 | default | 4 | 26.583 / 32.916 |
| Float32 | default | 8 | 33.583 / 41.792 |
| Float32 | default | 16 | 41.416 / 50.958 |
| Float32 | avx512 | 1 | 68.375 / 95.750 |
| Float32 | avx512 | 2 | 54.541 / 72.916 |
| Float32 | avx512 | 4 | 60.666 / 77.666 |
| Float32 | avx512 | 8 | 61.583 / 77.916 |
| Float32 | avx512 | 16 | 62.125 / 78.208 |
| ComplexF32 | default | 1 | 96.000 / 116.875 |
| ComplexF32 | default | 2 | 109.291 / 134.750 |
| ComplexF32 | default | 4 | 92.916 / 111.958 |
| ComplexF32 | default | 8 | 98.125 / 120.208 |
| ComplexF32 | avx512 | 1 | 125.625 / 155.042 |
| ComplexF32 | avx512 | 2 | 125.542 / 155.083 |
| ComplexF32 | avx512 | 4 | 125.583 / 154.833 |
| ComplexF32 | avx512 | 8 | 125.625 / 155.000 |
| ComplexF32 | avx512 | 16 | 125.583 / 155.000 |
| ComplexF64 | default | 1 | 176.708 / 213.916 |
| ComplexF64 | default | 2 | 176.708 / 213.958 |
| ComplexF64 | default | 4 | 176.541 / 213.833 |
| ComplexF64 | avx512 | 1 | 236.667 / 289.875 |
| ComplexF64 | avx512 | 2 | 236.708 / 289.791 |
| ComplexF64 | avx512 | 4 | 236.625 / 289.666 |
| ComplexF64 | avx512 | 8 | 236.625 / 290.000 |

`measure_gemm_profile` returned:

- Float64: `InnerBLAS.Unpacked{4, 3, 4, 1, 2}`
- Float32: `InnerBLAS.Unpacked{8, 3, 4, 1, 1}`
- ComplexF32: `InnerBLAS.Unpacked{8, 1, 6, 1, 8}`
- ComplexF64: `InnerBLAS.Unpacked{4, 1, 6, 1, 4}`

The Float32 measured profile has a different tile from either tile in the
sweep, so its `KB=1` choice does not contradict the default tile’s `KB=4`
result. These are single invocations of the chooser, not stable guarantees.

The requested command loaded the user’s Julia startup file. Its setup
installed missing REPL tools in the default Julia 1.13 environment before
the benchmark; `blocks.stderr` retains that output. The repository dependency
files were unchanged. The loaded InnerBLAS image reports `apple-m1`.

## Alternating-order confirmation

Each time below is the median of six round minima, in microseconds.
Ratios are the median of within-round ratios. All 576 measurements passed
the zero-allocation assertion; all 96 candidate/shape setups agreed
exactly with `Reference`, starting from NaN-filled outputs with beta zero.

| Type | Shape | KB=1 | KB=2 | KB=4 | KB=8 | KB=16 |
|---|---|---:|---:|---:|---:|---:|
| Float64 | 96×96×96 | 51.020 | 57.666 | 55.500 | 66.895 | — |
| Float64 | 64×64×256 | 63.791 | 69.750 | 69.917 | 80.833 | — |
| Float32 | 96×96×96 | 32.083 | 35.708 | 26.625 | 33.625 | 41.584 |
| Float32 | 64×64×256 | 42.479 | 43.750 | 32.916 | 41.792 | 50.895 |

With the default tile, Float32 `KB=4` (16-byte blocks) takes 0.830 and
0.775 of the time of `KB=1`, and wins in all six rounds for both shapes.
Float64 `KB=4` (32-byte blocks) takes 0.830 and 0.865 of whole-vector
time, but 1.088 and 1.102 of one-element time.

The larger real `avx512` tile prefers Float64 `KB=4` and Float32 `KB=2`
on both shapes. Even those best choices are slower than the smaller
default tile on this M1. See `summary.txt` for every six-round result and
ratio range.

## Packing probes and interpretation

The recorded small-TN probes compare packed and unpacked execution including
packing time and excluding workspace allocation. The table's BySize column is
the selection at the recorded source, not a current selection claim.

| Type | Shape | Unpacked (µs) | Packed (µs) | BySize (µs) | BySize / unpacked |
|---|---|---:|---:|---:|---:|
| Float64 | 12×8×43 | 0.421 | 1.039 | 1.043 | 2.48× |
| Float64 | 12×8×96 | 0.909 | 2.170 | 2.173 | 2.39× |
| Float32 | 6×12×24 | 0.144 | 0.460 | 0.464 | 3.22× |
| Float32 | 6×12×96 | 0.501 | 1.462 | 1.463 | 2.92× |
| Float32 | 6×13×96 | 0.703 | 2.340 | 2.343 | 3.33× |

The current NEON table uses scalar Float64 row loads and 16-byte Float32 blocks.
The chooser includes row-block candidates from the requested profiles and the
portable default. NEON GEMM and rank-k packing thresholds use the separate
[M1 threshold sweep](../bysize_thresholds_apple-m1_20261011/README.md).
TRSM thresholds remain a separate measurement need. Broadening shapes, layouts,
scalars, and caller counts is more informative than repeating only these two
square/panel cases.
