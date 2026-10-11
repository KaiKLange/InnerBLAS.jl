# trsm! with the solve by rows and the Sided default, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-07. Commit f98c461, which holds the solve of the left tiles by
rows (ab2f843) and the default `Sided` algorithm with a tile of 2 vectors of
rows by 3 columns on the right (f98c461). The package image has one
partition (section 1.5 of the implementation plan). Machine: Intel Xeon
W-2145 (Skylake-SP, AVX-512, private 1 MiB L2), Julia 1.13.0, OpenBLAS 0.3.30
and MKL 2025.2 at one thread, pinned to core 2 on an otherwise idle machine,
turbo off.

## Purpose

How do the two changes of the solves of `trsm!` (implementation plan, section
3.12) change its time against MKL and OpenBLAS, against the record of the
packed driver (`trsm_packed_skylake-avx512_20261005`, commit 5f38154)?

## Method

The script of `trsm_packed_skylake-avx512_20261005`, unchanged: the default
algorithm without a workspace and with one of `trsm_workspace_size` bytes,
and the library, each the minimum over the samples of 0.5 s of one call on
restored operands (Chairmarks, `evals = 1`). The tables take the faster
InnerBLAS time of the four (two calls, two processes). From the root of a
clone at the commit:

```sh
JULIA_IMAGE_THREADS=1 julia --project=bench -e 'using Pkg; Pkg.instantiate()'
taskset -c 2 julia --project=bench doc/measurements/trsm_packed_skylake-avx512_20261005/compare.jl openblas > openblas.txt
taskset -c 2 julia --project=bench doc/measurements/trsm_packed_skylake-avx512_20261005/compare.jl mkl > mkl.txt
```

The files hold the element type, the flags, `m`, `n`, and the times of
InnerBLAS without and with a workspace and of the library, in seconds.

## Results

Time of InnerBLAS divided by that of MKL, the record of 5f38154 → this one:

| Type | flags | 16 | 64 | 256 | 512 | 1024 | 2048 | 64 × 1024 | 1024 × 64 | 256 × 2048 | 2048 × 256 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Float64 | L L N | 1.63 → 1.48 | 2.76 → 2.38 | 1.98 → 1.85 | 2.03 → 1.92 | 1.93 → 1.84 | 1.93 → 1.91 | 2.73 → 2.31 | 2.29 → 2.23 | 2.08 → 1.93 | 1.83 → 1.81 |
| Float64 | L U N | 1.46 → 1.36 | 2.57 → 2.41 | 1.93 → 1.88 | 2.00 → 1.97 | 1.88 → 1.86 | 1.90 → 1.87 | 2.68 → 2.46 | 2.24 → 2.22 | 2.02 → 1.96 | 1.79 → 1.80 |
| Float64 | L L T | 1.77 → 1.64 | 2.74 → 2.61 | 2.09 → 1.99 | 2.04 → 1.98 | 1.91 → 1.94 | 1.90 → 1.90 | 2.67 → 2.48 | 2.53 → 2.41 | 2.00 → 1.94 | 1.97 → 1.95 |
| Float64 | R U N | 0.76 → 0.46 | 2.31 → 1.51 | 1.99 → 1.44 | 2.22 → 1.76 | 2.14 → 1.79 | 2.10 → 1.82 | 1.89 → 1.34 | 2.57 → 1.60 | 2.10 → 1.79 | 2.14 → 1.57 |
| Float64 | R L T | 0.76 → 0.47 | 2.41 → 1.60 | 2.72 → 1.88 | 2.93 → 2.00 | 2.47 → 2.10 | 2.32 → 2.07 | 2.42 → 2.06 | 2.49 → 1.63 | 2.09 → 1.88 | 2.79 → 1.80 |
| ComplexF64 | L L N | 2.18 → 1.84 | 3.10 → 2.57 | 3.85 → 3.81 | 2.81 → 2.72 | 2.63 → 2.65 |  | 2.98 → 2.41 | 2.90 → 2.74 | 2.96 → 2.64 | 2.53 → 2.39 |
| ComplexF64 | L U N | 2.20 → 1.81 | 3.20 → 2.59 | 3.68 → 2.91 | 2.86 → 2.76 | 2.68 → 2.50 |  | 3.12 → 2.44 | 2.90 → 2.76 | 2.77 → 2.50 | 2.42 → 2.32 |
| ComplexF64 | L L T | 2.44 → 1.84 | 3.28 → 2.61 | 3.06 → 2.66 | 3.06 → 2.73 | 2.64 → 2.55 |  | 3.17 → 2.42 | 3.22 → 2.99 | 2.63 → 2.34 | 2.60 → 2.49 |
| ComplexF64 | R U N | 1.88 → 1.24 | 3.48 → 2.74 | 4.03 → 2.97 | 3.07 → 2.54 | 2.84 → 2.30 |  | 2.52 → 2.08 | 3.85 → 3.19 | 2.68 → 2.20 | 3.07 → 2.69 |
| ComplexF64 | R L T | 1.92 → 1.28 | 3.48 → 2.75 | 4.38 → 3.72 | 3.52 → 3.33 | 3.19 → 2.98 |  | 2.80 → 2.48 | 3.77 → 3.06 | 2.71 → 2.39 | 3.84 → 2.91 |
| ComplexF64 | R L C | 1.90 → 1.27 | 3.47 → 2.74 | 4.38 → 3.09 | 3.52 → 3.30 | 3.21 → 2.97 |  | 2.79 → 2.53 | 3.78 → 2.99 | 2.71 → 2.39 | 3.86 → 2.86 |

Time of InnerBLAS divided by that of OpenBLAS:

| Type | flags | 16 | 64 | 256 | 512 | 1024 | 2048 | 64 × 1024 | 1024 × 64 | 256 × 2048 | 2048 × 256 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Float64 | L L N | 0.33 | 0.29 | 0.36 | 0.54 | 0.80 | 1.14 | 0.25 | 0.92 | 0.35 | 1.18 |
| Float64 | L U N | 0.44 | 0.41 | 0.43 | 0.61 | 0.88 | 1.21 | 0.36 | 1.00 | 0.41 | 1.24 |
| Float64 | L L T | 0.58 | 0.46 | 0.46 | 0.62 | 0.91 | 1.21 | 0.37 | 1.08 | 0.42 | 1.26 |
| Float64 | R U N | 0.34 | 0.42 | 0.40 | 0.64 | 0.91 | 1.21 | 0.67 | 0.42 | 1.03 | 0.46 |
| Float64 | R L T | 0.33 | 0.44 | 0.51 | 0.70 | 1.06 | 1.37 | 0.82 | 0.42 | 1.02 | 0.51 |
| ComplexF64 | L L N | 0.84 | 0.88 | 1.96 | 1.76 | 2.06 |  | 0.81 | 2.02 | 1.52 | 2.13 |
| ComplexF64 | L U N | 0.84 | 0.83 | 1.47 | 1.80 | 1.99 |  | 0.76 | 1.95 | 1.45 | 2.14 |
| ComplexF64 | L L T | 0.88 | 0.84 | 1.35 | 1.76 | 2.01 |  | 0.76 | 2.15 | 1.36 | 2.16 |
| ComplexF64 | R U N | 0.57 | 0.84 | 1.50 | 1.63 | 1.79 |  | 1.56 | 1.02 | 1.74 | 1.59 |
| ComplexF64 | R L T | 0.57 | 0.85 | 1.86 | 2.10 | 2.30 |  | 1.73 | 0.98 | 1.91 | 1.72 |
| ComplexF64 | R L C | 0.56 | 0.83 | 1.52 | 2.07 | 2.30 |  | 1.77 | 0.94 | 1.90 | 1.70 |

## Findings

- The right side gains most: the solve of a tile of 2 vectors of rows runs
  two independent chains of divisions where the tile of 1 vector ran one.
  Float64 takes 0.46 to 2.10 of MKL's time (0.76 to 2.93 before), and
  ComplexF64 1.24 to 3.72 (1.88 to 4.38). At order 8, not in the tables,
  Float64 takes 0.39 of MKL's time against 0.31 before, as the tile of 16
  rows has 8 of them, and ComplexF64 0.55 against 0.70.
- The left side gains from 16 to 64 rows, where the solve of the tiles is
  most of the work: Float64 1.36 to 2.61 of MKL's time (1.46 to 2.76), and
  ComplexF64 1.81 to 2.61 (2.18 to 3.28). For Float64 squares from 256 on
  the ratio changes by less than 0.15: the update, on the default tile of
  `gemm!`, is most of the work there, and InnerBLAS still takes 1.8 to 2.0
  times MKL's time.
- ComplexF64 L L N at 256 took 3.81 of MKL's time here and 3.20 in a run of
  the same code the day before, against 2.91 for L U N at 256; its variation
  between runs is not explained.

## Budget

`budget_skylake-avx512_20261007_innerblas_c1_c49efbfc.toml` is `bench/budget.jl` at f98c461, three repeats, in one partition: a
package image of 83.9 MB, 97 s of precompilation and a load of 214 ms, against
76.0 MB and 87 s before ab2f843. The solve by rows, unrolled for both
directions, added 4.8 MB; the right-side algorithms 2.6 MB, with the side
passed to the drivers as a type.
