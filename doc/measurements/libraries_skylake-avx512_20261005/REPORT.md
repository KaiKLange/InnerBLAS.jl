# gemm!, syrk! and herk! against OpenBLAS and MKL, and the level 1 defaults, Xeon W-2145

Date: 2026-10-05. Machine: Intel Xeon W-2145 (Skylake-SP, AVX-512, 8 cores,
private 1 MiB L2), Julia 1.13.0, OpenBLAS 0.3.30 and MKL 2025.2 at one
thread, one caller, pinned to core 2 with `taskset` on an otherwise idle
machine. Every record states its commit and calibration; none is marked
disturbed.

## Question

How do `gemm!`, `syrk!` and `herk!` compare with OpenBLAS and MKL over the
shapes of the harness suites, which problems does the comparison show, and
are the defaults of the level 1 kernels good on more than one code target?

## Method

1. A comparison of the full `gemm` and `syrk` suites in Float64 at
   bbddd54 (`records_before/`, one pass), to find the problems.
2. Fixes, each measured on its own and committed (next section).
3. At 7631654: the full suites in Float64 with two passes in reversed
   order of the backends (`records/gemm_*`, `records/syrk_*`), the suites
   on a reduced grid (`gemm_reduced.jl`, `syrk_reduced.jl`) for Float32,
   one pass (`records/*screen*`), and the sweep of the `Vectorized`
   defaults of the level 1 kernels with AVX-512 code and with AVX2 code
   (`sweep/`). At 071750b, which changes only the complex store,
   InnerBLAS on the reduced grid for the complex types, beside the library
   records of the complex types from the run at 7631654
   (`records_complex/`).

The commands, from the root of a clone at the commit (the reduced suites
copied to `bench/suites/gemmscreen.jl` and `bench/suites/syrkscreen.jl`):

```sh
taskset -c 2 julia --project=bench bench/compare.jl gemm \
    --backends=innerblas,openblas,mkl --eltypes=Float64 --passes=2
taskset -c 2 julia --project=bench bench/compare.jl syrk \
    --backends=innerblas,openblas,mkl --eltypes=Float64 --passes=2
taskset -c 2 julia --project=bench bench/compare.jl gemmscreen \
    --backends=innerblas,openblas,mkl --eltypes=Float32 --passes=1
# the same for syrkscreen, and for ComplexF64 and ComplexF32
taskset -c 2 julia --project=bench bench/sweep_defaults.jl run
taskset -c 2 julia -C haswell --compiled-modules=no --project=bench \
    bench/sweep_defaults.jl run
```

The records at 7631654 and 071750b state a modified tree
(`innerblas_dirty`): the two copied suite files, which the package does not
load. `analyze.py`, `beforeafter.py`, `sweepsum.py` and `sweepboth.py`
produce the tables below from the records; each states its usage.

## Problems found and fixed

| commit | problem | effect |
|---|---|---|
| b953d79 | The store of every register tile called a closure once per column, with the accumulators spilled to the stack: 30 ns per tile. | 11 ns per tile; `gemm!` of 256 × 256 × 1 from 42 to 15 µs. |
| 9d3b33c | The tiles of `syrk!` across the diagonal read the unused rows and columns of partial micro-panels; the harness passes an uninitialized workspace, and subnormal bytes there made `syrk!` 10 times as slow (n = 19, 26, 47, ...). | Packing writes zeros there. |
| 0d63882 | `syrk!` computed a triangle with `n` below the tile width one element at a time, each element a chain of `k` dependent fmas. | Column by column with the tiles of `gemm!`: n = 4, k = 4096 from 31 to 17 µs (MKL 10.5), 7 × 7 × 7 from 555 to 72 ns. |
| c1cfe28 | `BySize` packed products with both operands transposed only from `k = 2`; the grid of its thresholds started there. At `k = 1` the unpacked driver stores `transpose(C)` into the rows of `C` one element at a time: 7 times as slow as packed for a 4096 × 4096 `C`. | Packs at every `k`; record `gemm_thresholds2_skylake-avx512_20261005`. |
| 461fd45 | The columns left after the groups of `NR` took tiles of one column, whose single accumulator per vector waits for each step. | Tiles of `NR` columns that store only those columns: 0.73 to 0.95 of the time on such shapes. |
| 7631654, 071750b | b953d79 and 461fd45 grew the package image from 54.6 MB to 70.8 MB. | The complex store is inlined for real `α` and `β` only, and one lane tile serves whole and partial vectors: 59.1 MB. |

## Results

Time of InnerBLAS divided by that of the faster library, case by case,
geometric mean over the cases of each group (below 1: InnerBLAS is faster);
shapes as in the suites: `s × s × L` has a long inner dimension, `L × s × s`
many rows, `L × L × s` a small `k`; for `syrk!`, `n = s, k = L` and the
updates `n = L, k = s`.

### Float64, full suites (two passes)

| gemm! shapes | cases | after / before (InnerBLAS) | vs. best library, before | after | worst, before → after |
|---|---|---|---|---|---|
| squares ≤ 64 | 256 | 0.82 | 1.51 | 1.23 | 3.05 → 2.38 |
| squares 96–512 | 56 | 0.94 | 1.57 | 1.47 | 1.95 → 1.79 |
| squares 544–2048 | 192 | 0.96 | 1.54 | 1.47 | 1.63 → 1.54 |
| L × L × s | 84 | 0.69 | 2.00 | 1.40 | 10.07 → 2.54 |
| L × s × s | 84 | 0.64 | 2.91 | 1.88 | 11.54 → 4.13 |
| s × s × L | 84 | 0.91 | 2.39 | 2.18 | 11.12 → 10.91 |

| syrk! shapes | cases | after / before | vs. best library, before | after | worst, before → after |
|---|---|---|---|---|---|
| squares ≤ 64 | 256 | 0.71 | 0.94 | 0.68 | 6.33 → 1.39 |
| squares 96–512 | 56 | 0.95 | 1.48 | 1.42 | 1.75 → 1.52 |
| squares 544–2048 | 192 | 0.97 | 1.52 | 1.49 | 1.64 → 1.58 |
| n = L, k = s | 42 | 0.74 | 1.84 | 1.40 | 3.17 → 2.00 |
| n = s, k = L | 42 | 0.83 | 1.35 | 1.12 | 3.54 → 2.30 |

### Reduced grid, one pass

| type | kernel | squares ≤ 64 | squares 96–1056 | small k | many rows or n = L | long k |
|---|---|---|---|---|---|---|
| Float32 | gemm! | 1.18 | 1.43–1.47 | 1.53 | 2.13 | 2.31 |
| Float32 | syrk! | 0.52–0.86 | 1.34–1.43 | 1.21–1.50 | | 1.03–1.12 |
| ComplexF64 | gemm! | 1.54 | 2.32–2.37 | 1.94 | 1.92 | 2.06 |
| ComplexF64 | syrk!, herk! | 1.35–1.44 | 2.21–2.34 | 1.80–1.89 | | 1.57–1.70 |
| ComplexF32 | gemm! | 1.45 | 2.30–2.32 | 2.13 | 2.19 | 2.18 |
| ComplexF32 | syrk!, herk! | 1.17–1.29 | 2.14–2.28 | 1.77–1.89 | | 1.86–2.05 |

A range spans the forms of the kernel: the flag pairs of `gemm!` are one
group, and `syrk!` and `herk!` with each flag are four. The complex rows are
InnerBLAS at 071750b against the libraries of the run at 7631654: InnerBLAS
there took 0.88 times its time at 7631654 on the `gemm!` grid and 0.92 on
the `syrk!` grid (geometric means), and 0.39 to 1.13 case by case, the
gain of the inlined store for real scalars.

## Findings

- Large and mid-sized products, real types: 1.4 to 1.5 times the time of
  the faster library, MKL at most sizes. This is the budget tile of the
  default (one 64-byte vector by 6 columns, 6 accumulators where the FMA
  latency needs 8; plan, section 3.6), not the drivers: the profile tiles of
  `gemm_profile(T, :avx512)` reach 0.88 to 0.94 of peak on the same machine
  (`gemm_profiles_skylake-avx512_20261004`). The default follows the
  register budget of CLAUDE.md, which keeps it free of spills on AVX2 and
  NEON; changing it is a change of that rule.
- Complex types: 2.2 to 2.4 times on large products, for the same reason:
  the complex default tile is the 32-byte tile of the budget.
- Small squares: `syrk!` is faster than both libraries in Float64 and
  Float32 (0.52 to 0.86); `gemm!` is at 1.2 to 1.6, the unpacked tiles of
  the budget tile.
- A long inner dimension with few rows and columns (`s × s × L`, s ≤ 8):
  up to 11 times. Each element is one chain of `k` dependent fmas in the
  order of the reference kernel, which the bitwise contract fixes; the
  libraries split the sum. Only a different order, a dot form with several
  accumulators per element (plan, section 3.7), would change this, and it
  would change the bits.
- `L × s × s` with one or two columns, and complex products with both
  operands transposed and one column (4096 × 1 × 1: up to 36 times in
  ComplexF32), are vector operations in the form of products; the per-tile
  cost of the unpacked driver dominates.
- Float32 with both operands transposed and a tall `C` of 8 to 16 columns
  (4096 × 16 × 16: 7.8 times MKL) would pack 2 to 3.4 times faster, but the
  thresholds are minimums of each dimension and cannot state "32 columns
  or many rows" (`gemm_thresholds2_skylake-avx512_20261005`).

## Defaults of the level 1 kernels

`sweepboth.py` finds no candidate `Vectorized{W,U}` that is at least 3%
faster than the default, as a geometric mean over the sizes and offsets of
the sweep, with both AVX-512 and AVX2 code, without a case more than 10%
slower. With AVX-512 code alone, the largest gains are `nrm2` ComplexF64
with 128 bytes (0.90), `dot` ComplexF32 with U = 2 (0.90) and `iamax`
ComplexF64 with U = 4 (0.93); with AVX2 code, `asum` ComplexF32 with 32
bytes and U = 4 (0.90) and `iamax` ComplexF32 with U = 8 (0.93); each
loses on the other target or exceeds the register budget. The one
candidate that gains on one target and loses nothing on the other is
`iamax` ComplexF64 with U = 4 (0.93 and 0.99), whose accumulators exceed
the budget of 384 bytes and spilled in AVX2 code in an earlier review. The
defaults stay. The sweep on an Apple M1, the third register file, is still
to be run: `julia --project=bench bench/sweep_defaults.jl run`, and then
`summarize` with the three records.
