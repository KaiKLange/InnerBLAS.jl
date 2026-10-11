# trsm! with the packed driver against OpenBLAS and MKL, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-05. Commit 5f38154. Machine: Intel Xeon W-2145 (Skylake-SP,
AVX-512, private 1 MiB L2), Julia 1.13.0, OpenBLAS 0.3.30 and MKL 2025.2 at
one thread, pinned to core 2 on an otherwise idle machine.

## Purpose

How does the packed driver of `trsm!` (implementation plan, section 3.12),
which the default takes with a workspace, compare with the unpacked tiles,
which it takes without one, and with the libraries?

## Method

`compare.jl` is the script of `trsm_unpacked_skylake-avx512_20261005` with a
second InnerBLAS call that passes a workspace of
`trsm_workspace_size(T, side, m, n)` bytes, and squares up to 2048 and the
panels 256 × 2048 and 2048 × 256 in addition (ComplexF64 without 2048 ×
2048). Each line of `openblas.txt` and `mkl.txt` holds the element type, the
flags, `m`, `n`, and the times of InnerBLAS without and with a workspace and
of the library, in seconds; the tables take the faster InnerBLAS times of the
two processes. From the root of a clone at the commit:

```sh
taskset -c 2 julia --project=bench doc/measurements/trsm_packed_skylake-avx512_20261005/compare.jl openblas > openblas.txt
taskset -c 2 julia --project=bench doc/measurements/trsm_packed_skylake-avx512_20261005/compare.jl mkl > mkl.txt
```

## Results

Time of InnerBLAS divided by that of MKL, without a workspace → with one:

| Type | flags | 16 | 64 | 256 | 512 | 1024 | 2048 | 1024 × 64 | 64 × 1024 | 2048 × 256 | 256 × 2048 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Float64 | L L N | 1.60 → 1.67 | 2.76 → 2.78 | 1.98 → 1.99 | 3.47 → 2.03 | 3.54 → 1.92 | 9.46 → 1.93 | 3.88 → 2.29 | 2.73 → 2.75 | 8.54 → 1.83 | 2.10 → 2.08 |
| Float64 | L L T | 2.06 → 1.77 | 3.98 → 2.74 | 3.30 → 2.05 | 4.34 → 2.04 | 4.19 → 1.91 | 5.53 → 1.90 | 4.24 → 2.49 | 4.15 → 2.67 | 4.68 → 1.95 | 3.45 → 1.99 |
| Float64 | R U N | 0.76 → 0.81 | 2.31 → 2.32 | 1.98 → 1.99 | 3.67 → 2.22 | 4.85 → 2.09 | 12.27 → 2.10 | 2.57 → 2.57 | 1.96 → 1.89 | 3.29 → 2.13 | 8.22 → 2.10 |
| Float64 | R L T | 0.75 → 0.78 | 2.41 → 2.41 | 2.51 → 2.51 | 5.06 → 2.85 | 6.16 → 2.47 | 15.80 → 2.30 | 2.49 → 2.50 | 3.68 → 2.42 | 3.12 → 2.42 | 10.85 → 2.09 |
| ComplexF64 | L L N | 2.18 → 2.20 | 3.10 → 3.10 | 3.36 → 3.37 | 6.03 → 2.81 | 8.37 → 2.63 |  | 7.88 → 2.90 | 3.01 → 2.98 | 17.63 → 2.48 | 2.91 → 2.76 |
| ComplexF64 | L L T | 2.45 → 2.44 | 3.28 → 3.28 | 3.14 → 3.06 | 3.24 → 3.03 | 3.72 → 2.63 |  | 3.79 → 3.21 | 3.17 → 3.17 | 3.70 → 2.54 | 2.63 → 2.95 |
| ComplexF64 | R U N | 1.88 → 1.89 | 3.48 → 3.48 | 3.32 → 3.48 | 5.82 → 3.07 | 9.41 → 2.84 |  | 3.82 → 3.80 | 3.42 → 2.52 | 4.13 → 2.86 | 16.74 → 2.68 |
| ComplexF64 | R L C | 1.90 → 1.91 | 3.47 → 3.47 | 4.54 → 4.10 | 6.08 → 3.52 | 11.72 → 3.21 |  | 3.71 → 3.71 | 7.20 → 2.79 | 4.89 → 2.93 | 18.43 → 2.71 |

The other flags of the files (L U N; R L T for ComplexF64) are within a few
percent of the rows above with the same side.

## Findings

- With a workspace, from 512 on and for the panels with a long dimension,
  InnerBLAS takes 1.8 to 2.9 times MKL's time in Float64 (1.9 to 2.5 for the
  squares from 1024), where the unpacked tiles took 3.5 to 15.8, and 2.5 to
  3.5 times in ComplexF64, where they took 3.2 to 18.4. OpenBLAS is 1.15 to
  1.5 times as fast as InnerBLAS for Float64 squares of 2048, and 2.1 to 2.5
  times for ComplexF64 squares of 1024.
- `gemm!` takes about 1.5 times the time of the faster library on large
  Float64 squares and 2.2 to 2.4 on complex ones
  (`libraries_skylake-avx512_20261005`), from its default tile; the solves
  of the diagonal blocks, a fraction `kc / k` of the work at the speed of
  the unpacked tiles, account for most of the rest.
- `op(A)` transposed on the left in Float64 takes the packed driver from an
  order of 16: 1.8 to 2.7 times MKL's time where the unpacked tiles took 2.1
  to 5.5.
- Below these sizes the default runs the unpacked tiles with and without a
  workspace, 1.5 to 4.5 times MKL's time from 16 to 256 (faster than MKL at
  8, and at 16 for real types on the right side). ComplexF64 L L T 256 ×
  2048, which the rule of the work packs, takes 2.95 against 2.63 unpacked.

## Budget

`budget_skylake-avx512_20261005_innerblas_c1_af9d4e49.toml` is `bench/budget.jl` at 5f38154, three repeats: a package image
of 66.7 MB, 79 s of precompilation and a load of 186 ms, against 63.6 MB,
71 s and 180 ms at 5ae7aa6 (`trsm_unpacked_skylake-avx512_20261005`).
