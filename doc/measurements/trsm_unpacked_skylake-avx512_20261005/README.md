# trsm! on the unpacked tiles against OpenBLAS and MKL, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-05. Commit 5ae7aa6. Machine: Intel Xeon W-2145 (Skylake-SP,
AVX-512, private 1 MiB L2), Julia 1.13.0, OpenBLAS 0.3.30 and MKL 2025.2 at
one thread, pinned to core 2 on an otherwise idle machine.

## Purpose

How does `trsm!` with its default algorithm, the unpacked tiles of the budget
tile of `gemm!` (implementation plan, section 3.12), compare with the
libraries, and which shapes need the proposed packed driver?

## Method

`compare.jl` times one call on restored operands, the minimum over the
samples of 0.5 s (Chairmarks, `evals = 1`), for squares from 8 to 1024 and
the panel shapes 64 × 1024 and 1024 × 64, with a well-conditioned triangle
(off-diagonal elements of size 1/k, diagonal of modulus 1 to 2) and `α = 1`.
Each library runs in its own process, with InnerBLAS timed in both; the
tables take the faster InnerBLAS time. From the root of a clone at the
commit:

```sh
taskset -c 2 julia --project=bench doc/measurements/trsm_unpacked_skylake-avx512_20261005/compare.jl openblas > openblas.txt
taskset -c 2 julia --project=bench doc/measurements/trsm_unpacked_skylake-avx512_20261005/compare.jl mkl > mkl.txt
```

Each line of `openblas.txt` and `mkl.txt` holds the element type, the flags,
`m`, `n`, and the times of InnerBLAS and of the library in seconds.

## Results

Time of InnerBLAS divided by that of OpenBLAS / of MKL:

| Type | flags | 8 | 16 | 64 | 256 | 1024 | 64 × 1024 | 1024 × 64 |
|---|---|---|---|---|---|---|---|---|
| Float64 | L L N | 0.63 / 0.58 | 0.36 / 1.56 | 0.33 / 2.69 | 0.38 / 1.98 | 1.41 / 3.30 | 0.29 / 2.73 | 1.57 / 3.83 |
| Float64 | L L T | 0.68 / 0.75 | 0.72 / 2.07 | 0.69 / 3.91 | 0.76 / 3.32 | 1.95 / 4.29 | 0.61 / 4.14 | 1.84 / 4.10 |
| Float64 | R U N | 0.36 / 0.30 | 0.56 / 0.76 | 0.64 / 2.31 | 0.52 / 1.90 | 2.41 / 4.79 | 0.97 / 1.95 | 0.62 / 2.46 |
| Float64 | R L T | 0.36 / 0.30 | 0.54 / 0.75 | 0.64 / 2.38 | 0.62 / 2.32 | 3.18 / 6.42 | 1.45 / 3.72 | 0.61 / 2.50 |
| ComplexF64 | L L N | 0.93 / 0.97 | 0.99 / 2.14 | 1.01 / 2.99 | 1.66 / 3.23 | 6.93 / 8.98 | 0.96 / 2.89 | 5.47 / 7.65 |
| ComplexF64 | L L T | 1.06 / 1.06 | 1.15 / 2.36 | 1.03 / 3.22 | 1.55 / 3.08 | 2.54 / 3.29 | 0.96 / 3.11 | 2.41 / 3.45 |
| ComplexF64 | R U N | 0.71 / 0.67 | 0.85 / 1.82 | 1.03 / 3.34 | 1.67 / 3.36 | 6.13 / 8.16 | 2.40 / 3.28 | 1.10 / 3.65 |
| ComplexF64 | R L C | 0.71 / 0.67 | 0.85 / 1.87 | 1.04 / 3.44 | 1.87 / 3.73 | 8.21 / 10.62 | 4.67 / 6.73 | 1.19 / 3.81 |

The other flags of the files (L U N; R L T for ComplexF64) are within a few
percent of the rows above with the same side.

## Findings

- OpenBLAS's `trsm!` is slow below 512 in Float64: InnerBLAS takes 0.3 to
  0.8 of its time there, and 0.7 to 1.2 in ComplexF64 up to 64. MKL takes 0.2 to 0.5 of OpenBLAS's time from 16 on,
  and is the reference: InnerBLAS is faster than MKL only for the smallest
  sizes: 8, and 16 for real types on the right side.
- From 16 to 256, InnerBLAS takes 1.5 to 3.9 times MKL's time in Float64
  (from 32 on the right side) and 1.8 to 3.7 times in ComplexF64. This is the distance of the budget tile from
  the FMA peak, as for `gemm!` (1.4 to 1.5 times the faster library in
  Float64, 2.2 to 2.4 in ComplexF64; `libraries_skylake-avx512_20261005`),
  plus the solves of the tiles: the left side divides one lane at a time,
  and with `op(A)` transposed reads `A` one element at a time (L L T, up to
  3.9 times).
- From 512 on, and for the panels whose solved dimension is long, the time
  grows faster than the work: each tile reads its part of `op(A)` or `X`
  from beyond L2, and with a power-of-two leading dimension the columns of a
  tile's panel map to the same cache sets (Float64 L L N 512: 3.1, 1024: 3.3;
  ComplexF64 R L C 1024: 10.6). The proposed packed driver copies these
  panels once per block.

## Budget

`budget_skylake-avx512_20261005_innerblas_c1_ad26c052.toml` is `bench/budget.jl` at 5ae7aa6, three repeats: a
package image of 63.6 MB, 71 s of precompilation and a load of 180 ms. The
same measurement at 2a05260, with `trsm!` only the reference kernel and not
in the precompile workload (one repeat, not kept), gave 56.3 MB, 63 s and
171 ms.

