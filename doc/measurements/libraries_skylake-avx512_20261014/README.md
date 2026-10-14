# InnerBLAS, OpenBLAS and MKL at one thread, Xeon W-2145

Default algorithms of InnerBLAS at commit `bc20ad9` against OpenBLAS 0.3.30
and MKL 2025.2, one thread, Float64 for the harness suites and the element
types stated below for the scripts. All ratios are InnerBLAS time divided by
library time: below one, InnerBLAS is faster.

## Method

Every process ran pinned to core 2 with `JULIA_IMAGE_THREADS=1`,
`OPENBLAS_NUM_THREADS=1`, MKL sequential, turbo off and the performance
governor, Julia 1.13.0, one process at a time.

- `records/`: the harness (`bench/compare.jl`) with the three backends.
  `gemm` and `syrk` ran with the default settings and two passes in reversed
  backend order; `level2` with one pass, `--rounds=10` and `--seconds=0.05`.
  No record is disturbed, every check passed, and calibration drift is at
  most 4.5%. `analyze.py` (from the
  [2026-10-05 record](../libraries_skylake-avx512_20261005/REPORT.md))
  gives GEMM and SYRK against the faster library, the faster pass of each
  backend; `level2_summary.py` gives GEMV and GER against each library and
  against the faster one in each case (`faster`).
- `level1_compare.jl` (`level1_*.txt`): the minimum time of one call over a
  0.3-s Chairmarks sample for seven kernels, four types and five lengths,
  StableRNG inputs; `level1_summary.py`.
- `trsm_compare.jl` (`trsm_*.txt`) and `trsv_compare.jl` (`trsv_*.txt`): the
  scripts of the [TRSM](../trsm_packed_skylake-avx512_20261005/README.md) and
  [TRSV/TRMV](../trsv_trmv_skylake-avx512_20261006/README.md) records,
  Float64 and ComplexF64; `trsm_summary.py` (with a workspace) and
  `trsv_summary.py`, each also against the faster library in each case.

From the root of a clone at `bc20ad9`:

```sh
D=doc/measurements/libraries_skylake-avx512_20261014
export JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1
for s in gemm syrk; do
  taskset -c 2 julia --project=bench bench/compare.jl $s --backends=innerblas,openblas,mkl --passes=2 --out=$D/records
done
taskset -c 2 julia --project=bench bench/compare.jl level2 --backends=innerblas,openblas,mkl --passes=1 --rounds=10 --seconds=0.05 --out=$D/records
for lib in innerblas openblas mkl; do taskset -c 2 julia --project=bench $D/level1_compare.jl $lib level1 > $D/level1_$lib.txt; done
for lib in openblas mkl; do
  taskset -c 2 julia --project=bench $D/trsm_compare.jl $lib > $D/trsm_$lib.txt
  taskset -c 2 julia --project=bench $D/trsv_compare.jl $lib > $D/trsv_$lib.txt
done
```

## Level 1

OpenBLAS / MKL ratios at 32 elements (16 complex), then at operands that fit
L1, L2 and L3, and in memory:

| kernel | type | short | L1 | L2 | L3 | memory |
|---|---|---|---|---|---|---|
| dot | Float64 | 0.65 / 0.26 | 0.83 / 0.83 | 0.70 / 1.05 | 1.00 / 1.00 | 1.00 / 1.00 |
| axpy! | Float64 | 0.53 / 0.36 | 1.02 / 0.79 | 0.81 / 1.03 | 1.01 / 1.00 | 1.01 / 1.00 |
| nrm2 | Float64 | 1.09 / 0.51 | 0.32 / 0.30 | 0.27 / 0.31 | 0.88 / 0.99 | 0.78 / 0.97 |
| asum | Float64 | 0.70 / 0.54 | 0.71 / 1.11 | 1.03 / 0.98 | 1.00 / 1.00 | 1.02 / 1.02 |
| iamax | Float64 | 0.78 / 0.17 | 0.24 / 0.96 | 0.30 / 1.35 | 0.65 / 0.99 | 0.87 / 1.02 |
| scal! | Float64 | 0.73 / 0.40 | 0.52 / 1.01 | 1.00 / 1.00 | 0.98 / 0.98 | 1.00 / 1.00 |
| copy! | Float64 | 0.70 / 0.41 | 0.35 / 0.89 | 0.68 / 1.04 | 1.01 / 1.01 | 0.72 / 0.70 |
| dot | Float32 | 0.75 / 0.45 | 0.84 / 0.81 | 1.02 / 0.99 | 0.99 / 0.99 | 1.00 / 1.00 |
| axpy! | Float32 | 0.46 / 0.30 | 0.93 / 0.82 | 1.01 / 1.00 | 1.00 / 1.01 | 1.00 / 1.00 |
| nrm2 | Float32 | 1.13 / 1.08 | 0.22 / 0.71 | 0.17 / 0.69 | 0.60 / 1.00 | 0.67 / 1.02 |
| asum | Float32 | 0.72 / 0.64 | 0.54 / 0.97 | 1.03 / 0.96 | 1.02 / 1.00 | 1.03 / 1.02 |
| iamax | Float32 | 0.95 / 0.21 | 0.38 / 0.76 | 0.18 / 0.83 | 0.52 / 0.98 | 0.82 / 1.01 |
| scal! | Float32 | 0.59 / 0.54 | 0.60 / 0.85 | 1.00 / 1.00 | 0.98 / 0.97 | 0.99 / 0.99 |
| copy! | Float32 | 0.74 / 0.42 | 0.34 / 0.75 | 0.73 / 1.00 | 1.00 / 1.00 | 0.71 / 0.69 |
| dot | ComplexF64 | 0.54 / 0.42 | 0.74 / 1.17 | 0.80 / 1.23 | 1.00 / 0.99 | 1.01 / 1.03 |
| axpy! | ComplexF64 | 0.48 / 0.39 | 0.51 / 0.87 | 0.84 / 1.13 | 0.99 / 0.99 | 0.93 / 1.00 |
| nrm2 | ComplexF64 | 1.12 / 0.50 | 0.37 / 0.35 | 0.29 / 0.34 | 0.88 / 1.00 | 0.81 / 0.98 |
| asum | ComplexF64 | 0.69 / 0.46 | 0.99 / 0.99 | 0.90 / 0.96 | 1.00 / 1.00 | 0.95 / 0.98 |
| iamax | ComplexF64 | 0.91 / 0.42 | 0.46 / 0.65 | 0.18 / 1.36 | 0.78 / 0.99 | 0.49 / 1.02 |
| scal! | ComplexF64 | 0.55 / 0.69 | 0.68 / 1.12 | 1.00 / 1.00 | 1.00 / 1.00 | 1.00 / 0.99 |
| copy! | ComplexF64 | 0.69 / 0.35 | 0.34 / 0.78 | 0.79 / 1.11 | 1.00 / 0.99 | 0.72 / 0.70 |
| dot | ComplexF32 | 0.43 / 0.42 | 0.94 / 1.35 | 0.84 / 1.36 | 0.99 / 0.99 | 0.94 / 1.00 |
| axpy! | ComplexF32 | 0.30 / 0.31 | 0.45 / 0.90 | 0.88 / 0.99 | 1.01 / 1.01 | 0.96 / 1.02 |
| nrm2 | ComplexF32 | 0.97 / 0.98 | 0.24 / 0.71 | 0.19 / 0.71 | 0.67 / 0.98 | 0.66 / 0.97 |
| asum | ComplexF32 | 0.66 / 0.54 | 0.93 / 0.69 | 0.95 / 0.95 | 0.98 / 1.00 | 0.97 / 0.99 |
| iamax | ComplexF32 | 1.17 / 0.40 | 0.41 / 0.55 | 0.24 / 1.13 | 0.52 / 0.99 | 0.43 / 0.99 |
| scal! | ComplexF32 | 0.57 / 0.67 | 0.48 / 0.92 | 0.98 / 1.00 | 0.98 / 1.01 | 0.93 / 0.95 |
| copy! | ComplexF32 | 0.70 / 0.39 | 0.38 / 0.76 | 0.65 / 0.98 | 0.99 / 0.99 | 0.73 / 0.69 |

Against the faster library in each case, the ratio is 0.31 to 1.36, and 125
of the 140 cases are at most 1.05; in L3 and memory no ratio exceeds 1.03.
Above 1.1: the complex `dot` in L1 and L2 against MKL (1.17 to 1.36), whose
summation order differs from the stated order of InnerBLAS
([complex dot record](../zdot_tuning_skylake-avx512_20261001/REPORT.md)),
`iamax` in L2 against MKL (1.13 to 1.36), ComplexF64 `axpy!`, `scal!` and
`copy!` and Float64 `asum` in L1 or L2 against MKL (1.11 to 1.13), and
`nrm2` and ComplexF32 `iamax` at 16 or 32 elements against OpenBLAS (1.12
to 1.17).

## GEMV and GER

| kernel | class | library | cases | geometric mean | minimum | maximum |
|---|---|---|---:|---:|---:|---:|
| gemv! | latency | faster | 264 | 0.57 | 0.25 | 1.50 |
| gemv! | latency | mkl | 264 | 0.57 | 0.23 | 1.50 |
| gemv! | latency | openblas | 264 | 0.44 | 0.25 | 0.80 |
| gemv! | L1 | faster | 126 | 0.88 | 0.50 | 2.08 |
| gemv! | L1 | mkl | 126 | 0.88 | 0.50 | 2.08 |
| gemv! | L1 | openblas | 126 | 0.60 | 0.35 | 0.87 |
| gemv! | L2 | faster | 60 | 0.93 | 0.58 | 1.82 |
| gemv! | L2 | mkl | 60 | 0.93 | 0.58 | 1.82 |
| gemv! | L2 | openblas | 60 | 0.60 | 0.40 | 1.10 |
| gemv! | L3 | faster | 48 | 0.99 | 0.66 | 1.33 |
| gemv! | L3 | mkl | 48 | 0.98 | 0.66 | 1.33 |
| gemv! | L3 | openblas | 48 | 0.96 | 0.66 | 1.33 |
| gemv! | memory | faster | 30 | 1.01 | 0.86 | 1.16 |
| gemv! | memory | mkl | 30 | 0.99 | 0.85 | 1.16 |
| gemv! | memory | openblas | 30 | 0.98 | 0.84 | 1.14 |
| ger! | latency | faster | 35 | 0.57 | 0.31 | 0.82 |
| ger! | latency | mkl | 35 | 0.55 | 0.25 | 0.82 |
| ger! | latency | openblas | 35 | 0.37 | 0.27 | 0.55 |
| ger! | L1 | faster | 30 | 0.82 | 0.70 | 0.91 |
| ger! | L1 | mkl | 30 | 0.82 | 0.70 | 0.91 |
| ger! | L1 | openblas | 30 | 0.48 | 0.35 | 0.91 |
| ger! | L2 | faster | 10 | 0.99 | 0.86 | 1.09 |
| ger! | L2 | mkl | 10 | 0.92 | 0.57 | 1.02 |
| ger! | L2 | openblas | 10 | 0.90 | 0.55 | 1.09 |
| ger! | L3 | faster | 8 | 0.99 | 0.95 | 1.02 |
| ger! | L3 | mkl | 8 | 0.99 | 0.95 | 1.02 |
| ger! | L3 | openblas | 8 | 0.92 | 0.77 | 1.00 |
| ger! | memory | faster | 5 | 1.00 | 0.93 | 1.04 |
| ger! | memory | mkl | 5 | 1.00 | 0.93 | 1.04 |
| ger! | memory | openblas | 5 | 0.87 | 0.77 | 1.01 |

## GEMM and SYRK

Against the faster library, over all flags:

| gemm! shapes | cases | geometric mean | minimum | maximum |
|---|---:|---:|---:|---:|
| squares ≤ 64 | 260 | 1.24 | 0.38 | 2.34 |
| squares 96–512 | 64 | 1.48 | 1.11 | 1.82 |
| squares 544–2048 | 192 | 1.47 | 1.37 | 1.55 |
| L × L × s | 84 | 1.52 | 1.17 | 2.03 |
| L × s × s | 84 | 1.61 | 0.52 | 3.14 |
| s × s × L | 84 | 1.76 | 0.59 | 10.16 |

| syrk! shapes | cases | geometric mean | minimum | maximum |
|---|---:|---:|---:|---:|
| squares ≤ 64 | 260 | 0.70 | 0.39 | 1.27 |
| squares 96–512 | 64 | 1.42 | 1.18 | 2.01 |
| squares 544–2048 | 192 | 1.47 | 1.36 | 1.57 |
| n = L, k = s | 42 | 1.44 | 1.05 | 2.27 |
| n = s, k = L | 42 | 0.96 | 0.45 | 2.24 |

The largest GEMM ratios are products of a few rows and columns with a long
inner dimension (`s × s × L`, up to 10.2 times OpenBLAS for TN 2 × 2 × 4096):
the bitwise contract fixes one serial chain of fused operations per element
of C, where a library uses a dot form with several partial sums. The gap of
1.4 to 1.5 for larger products is that of the portable register tile, which
follows the register budget of the defaults; profile tiles are inputs
(`Tuned`, `gemm_profile`).

## TRSM

| type | side | shape | library | cases | geometric mean | minimum | maximum |
|---|---|---|---|---:|---:|---:|---:|
| ComplexF64 | L | panels | faster | 12 | 2.52 | 2.23 | 2.82 |
| ComplexF64 | L | panels | mkl | 12 | 2.52 | 2.23 | 2.82 |
| ComplexF64 | L | panels | openblas | 12 | 1.57 | 0.90 | 2.15 |
| ComplexF64 | L | squares ≤ 128 | faster | 15 | 2.01 | 1.07 | 2.91 |
| ComplexF64 | L | squares ≤ 128 | mkl | 15 | 2.02 | 1.10 | 2.91 |
| ComplexF64 | L | squares ≤ 128 | openblas | 15 | 0.91 | 0.77 | 1.10 |
| ComplexF64 | L | squares ≥ 256 | faster | 9 | 2.72 | 2.51 | 3.24 |
| ComplexF64 | L | squares ≥ 256 | mkl | 9 | 2.75 | 2.58 | 3.24 |
| ComplexF64 | L | squares ≥ 256 | openblas | 9 | 1.79 | 1.47 | 2.00 |
| ComplexF64 | R | panels | faster | 12 | 2.52 | 2.08 | 2.87 |
| ComplexF64 | R | panels | mkl | 12 | 2.52 | 2.08 | 2.87 |
| ComplexF64 | R | panels | openblas | 12 | 1.46 | 0.89 | 1.96 |
| ComplexF64 | R | squares ≤ 128 | faster | 15 | 1.69 | 0.61 | 2.85 |
| ComplexF64 | R | squares ≤ 128 | mkl | 15 | 1.69 | 0.58 | 2.85 |
| ComplexF64 | R | squares ≤ 128 | openblas | 15 | 0.73 | 0.58 | 1.11 |
| ComplexF64 | R | squares ≥ 256 | faster | 9 | 2.98 | 2.38 | 3.86 |
| ComplexF64 | R | squares ≥ 256 | mkl | 9 | 3.03 | 2.44 | 3.92 |
| ComplexF64 | R | squares ≥ 256 | openblas | 9 | 1.94 | 1.37 | 2.30 |
| Float64 | L | panels | faster | 12 | 2.02 | 1.72 | 2.49 |
| Float64 | L | panels | mkl | 12 | 2.03 | 1.72 | 2.50 |
| Float64 | L | panels | openblas | 12 | 0.60 | 0.25 | 1.20 |
| Float64 | L | squares ≤ 128 | faster | 15 | 1.48 | 0.74 | 2.37 |
| Float64 | L | squares ≤ 128 | mkl | 15 | 1.49 | 0.74 | 2.37 |
| Float64 | L | squares ≤ 128 | openblas | 15 | 0.38 | 0.22 | 0.77 |
| Float64 | L | squares ≥ 256 | faster | 12 | 1.88 | 1.75 | 1.99 |
| Float64 | L | squares ≥ 256 | mkl | 12 | 1.89 | 1.75 | 2.00 |
| Float64 | L | squares ≥ 256 | openblas | 12 | 0.70 | 0.34 | 1.23 |
| Float64 | R | panels | faster | 8 | 1.94 | 1.66 | 2.24 |
| Float64 | R | panels | mkl | 8 | 1.94 | 1.68 | 2.25 |
| Float64 | R | panels | openblas | 8 | 0.71 | 0.46 | 1.16 |
| Float64 | R | squares ≤ 128 | faster | 10 | 1.05 | 0.63 | 1.88 |
| Float64 | R | squares ≤ 128 | mkl | 10 | 1.02 | 0.58 | 1.91 |
| Float64 | R | squares ≤ 128 | openblas | 10 | 0.46 | 0.39 | 0.68 |
| Float64 | R | squares ≥ 256 | faster | 8 | 1.98 | 1.51 | 2.47 |
| Float64 | R | squares ≥ 256 | mkl | 8 | 2.02 | 1.54 | 2.47 |
| Float64 | R | squares ≥ 256 | openblas | 8 | 0.85 | 0.41 | 1.48 |

Float64 solves are faster than OpenBLAS in every group's geometric mean
(0.38 to 0.85) and take 1.0 to 2.0 times the MKL time; ComplexF64 solves take
0.73 to 1.94 times the OpenBLAS and 1.69 to 3.03 times the MKL time. Above
order 128 the time is that of the packed updates on the portable GEMM tile,
as for GEMM.

## TRSV and TRMV

| kernel | type | form | orders | library | cases | geometric mean | minimum | maximum |
|---|---|---|---|---|---:|---:|---:|---:|
| trmv! | ComplexF64 | N | 1024–4096 | faster | 4 | 0.97 | 0.95 | 0.99 |
| trmv! | ComplexF64 | N | 1024–4096 | mkl | 4 | 0.98 | 0.97 | 0.99 |
| trmv! | ComplexF64 | N | 1024–4096 | openblas | 4 | 0.91 | 0.84 | 1.00 |
| trmv! | ComplexF64 | N | 16–256 | faster | 6 | 0.93 | 0.81 | 1.16 |
| trmv! | ComplexF64 | N | 16–256 | mkl | 6 | 0.99 | 0.82 | 1.17 |
| trmv! | ComplexF64 | N | 16–256 | openblas | 6 | 0.61 | 0.50 | 0.75 |
| trmv! | ComplexF64 | T/C | 1024–4096 | faster | 8 | 0.97 | 0.94 | 1.01 |
| trmv! | ComplexF64 | T/C | 1024–4096 | mkl | 8 | 0.99 | 0.95 | 1.01 |
| trmv! | ComplexF64 | T/C | 1024–4096 | openblas | 8 | 0.91 | 0.85 | 1.00 |
| trmv! | ComplexF64 | T/C | 16–256 | faster | 12 | 1.15 | 0.84 | 1.35 |
| trmv! | ComplexF64 | T/C | 16–256 | mkl | 12 | 1.19 | 1.00 | 1.35 |
| trmv! | ComplexF64 | T/C | 16–256 | openblas | 12 | 0.77 | 0.70 | 0.92 |
| trmv! | Float64 | N | 1024–4096 | faster | 4 | 0.98 | 0.97 | 0.99 |
| trmv! | Float64 | N | 1024–4096 | mkl | 4 | 0.99 | 0.99 | 1.00 |
| trmv! | Float64 | N | 1024–4096 | openblas | 4 | 0.95 | 0.93 | 0.98 |
| trmv! | Float64 | N | 16–256 | faster | 6 | 0.88 | 0.59 | 1.28 |
| trmv! | Float64 | N | 16–256 | mkl | 6 | 0.90 | 0.60 | 1.33 |
| trmv! | Float64 | N | 16–256 | openblas | 6 | 0.51 | 0.44 | 0.72 |
| trmv! | Float64 | T/C | 1024–4096 | faster | 4 | 0.98 | 0.95 | 1.01 |
| trmv! | Float64 | T/C | 1024–4096 | mkl | 4 | 0.99 | 0.97 | 1.01 |
| trmv! | Float64 | T/C | 1024–4096 | openblas | 4 | 0.95 | 0.91 | 1.01 |
| trmv! | Float64 | T/C | 16–256 | faster | 6 | 1.25 | 0.94 | 1.90 |
| trmv! | Float64 | T/C | 16–256 | mkl | 6 | 1.27 | 0.95 | 1.90 |
| trmv! | Float64 | T/C | 16–256 | openblas | 6 | 0.77 | 0.65 | 1.10 |
| trsv! | ComplexF64 | N | 1024–4096 | faster | 4 | 0.96 | 0.94 | 0.98 |
| trsv! | ComplexF64 | N | 1024–4096 | mkl | 4 | 0.96 | 0.95 | 0.98 |
| trsv! | ComplexF64 | N | 1024–4096 | openblas | 4 | 0.89 | 0.83 | 0.95 |
| trsv! | ComplexF64 | N | 16–256 | faster | 6 | 0.73 | 0.58 | 0.94 |
| trsv! | ComplexF64 | N | 16–256 | mkl | 6 | 0.74 | 0.58 | 0.94 |
| trsv! | ComplexF64 | N | 16–256 | openblas | 6 | 0.60 | 0.55 | 0.73 |
| trsv! | ComplexF64 | T/C | 1024–4096 | faster | 8 | 1.20 | 1.03 | 1.39 |
| trsv! | ComplexF64 | T/C | 1024–4096 | mkl | 8 | 1.20 | 1.01 | 1.39 |
| trsv! | ComplexF64 | T/C | 1024–4096 | openblas | 8 | 1.19 | 1.03 | 1.29 |
| trsv! | ComplexF64 | T/C | 16–256 | faster | 12 | 1.00 | 0.81 | 1.32 |
| trsv! | ComplexF64 | T/C | 16–256 | mkl | 12 | 1.00 | 0.79 | 1.32 |
| trsv! | ComplexF64 | T/C | 16–256 | openblas | 12 | 0.96 | 0.81 | 1.18 |
| trsv! | Float64 | N | 1024–4096 | faster | 4 | 0.98 | 0.97 | 0.99 |
| trsv! | Float64 | N | 1024–4096 | mkl | 4 | 0.98 | 0.97 | 0.98 |
| trsv! | Float64 | N | 1024–4096 | openblas | 4 | 0.95 | 0.92 | 0.99 |
| trsv! | Float64 | N | 16–256 | faster | 6 | 0.63 | 0.56 | 0.91 |
| trsv! | Float64 | N | 16–256 | mkl | 6 | 0.55 | 0.40 | 0.91 |
| trsv! | Float64 | N | 16–256 | openblas | 6 | 0.62 | 0.57 | 0.77 |
| trsv! | Float64 | T/C | 1024–4096 | faster | 4 | 1.03 | 0.99 | 1.07 |
| trsv! | Float64 | T/C | 1024–4096 | mkl | 4 | 1.04 | 1.00 | 1.08 |
| trsv! | Float64 | T/C | 1024–4096 | openblas | 4 | 1.01 | 0.97 | 1.04 |
| trsv! | Float64 | T/C | 16–256 | faster | 6 | 1.06 | 0.74 | 1.46 |
| trsv! | Float64 | T/C | 16–256 | mkl | 6 | 1.01 | 0.75 | 1.47 |
| trsv! | Float64 | T/C | 16–256 | openblas | 6 | 0.84 | 0.55 | 1.21 |

Untransposed forms are at or below one in every group. The transposed forms
take up to 1.47 (TRSV) and 1.90 (TRMV) times the MKL time for orders up to
256: transposed TRSV keeps the order of `trsm!`, and transposed TRMV reads
column parts that start at different rows, as the
[TRSV/TRMV record](../trsv_trmv_skylake-avx512_20261006/README.md) states.
ComplexF64 transposed TRSV takes 1.01 to 1.39 times the library time from
order 1024.
