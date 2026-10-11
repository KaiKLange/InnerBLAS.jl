# trsv! and trmv! against OpenBLAS and MKL, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-06. Commit f2e88b7, which computes the transposed `trmv!` as
the vectorized `gemv!` computes its `'T'` form. The package image
has one partition (section 1.5 of the implementation plan). Machine: Intel Xeon W-2145 (Skylake-SP,
AVX-512, private 1 MiB L2), Julia 1.13.0, OpenBLAS 0.3.30 and MKL 2025.2 at
one thread, pinned to core 2 on an otherwise idle machine.

## Purpose

How do `trsv!` and `trmv!` with their default algorithm (implementation
plan, section 3.5) compare with the libraries, for `op(A) = A`,
which streams groups of columns, and for `op(A)` transposed, which takes
blocks of one vector with transposed loads?

## Method

`compare.jl` times one call on restored operands, the minimum over the
samples of 0.3 s (Chairmarks, `evals = 1`), for orders 16, 64, 256, 1024 and
4096, both triangles, every transpose flag and a diagonal that is read, with
a well-conditioned triangle (off-diagonal elements of size 1/n, diagonal of
modulus 1 to 2). Each library runs in its own process, with InnerBLAS timed in
both; the tables take the faster InnerBLAS time. From the root of a clone at
the commit, whose package image the first command compiles in one partition:

```sh
JULIA_IMAGE_THREADS=1 julia --project=bench -e 'using Pkg; Pkg.instantiate()'
taskset -c 2 julia --project=bench doc/measurements/trsv_trmv_skylake-avx512_20261006/compare.jl openblas > openblas.txt
taskset -c 2 julia --project=bench doc/measurements/trsv_trmv_skylake-avx512_20261006/compare.jl mkl > mkl.txt
```

Each line of `openblas.txt` and `mkl.txt` holds the kernel, the element
type, the flags, `n`, and the times of InnerBLAS and of the library in
seconds.

## Results

Time of InnerBLAS divided by that of OpenBLAS and of MKL, the range over the
triangles, flags and orders of each row:

| kernel | type | `trans` | orders | / OpenBLAS | / MKL |
|---|---|---|---|---|---|
| `trsv!` | Float64 | 'N' | 16–256 | 0.51–0.71 | 0.40–0.91 |
| `trsv!` | Float64 | 'N' | 1024–4096 | 0.93–0.99 | 0.95–0.97 |
| `trsv!` | Float64 | 'T', 'C' | 16–256 | 0.54–1.12 | 0.74–1.44 |
| `trsv!` | Float64 | 'T', 'C' | 1024–4096 | 0.96–1.07 | 0.99–1.06 |
| `trsv!` | ComplexF64 | 'N' | 16–256 | 0.55–0.72 | 0.57–0.82 |
| `trsv!` | ComplexF64 | 'N' | 1024–4096 | 0.82–0.94 | 0.89–0.97 |
| `trsv!` | ComplexF64 | 'T', 'C' | 16–256 | 0.77–1.16 | 0.75–1.33 |
| `trsv!` | ComplexF64 | 'T', 'C' | 1024–4096 | 1.03–1.22 | 1.01–1.38 |
| `trmv!` | Float64 | 'N' | 16–256 | 0.44–0.68 | 0.62–1.25 |
| `trmv!` | Float64 | 'N' | 1024–4096 | 0.93–0.97 | 0.97–0.98 |
| `trmv!` | Float64 | 'T', 'C' | 16–256 | 0.63–1.09 | 0.94–1.89 |
| `trmv!` | Float64 | 'T', 'C' | 1024–4096 | 0.92–0.99 | 0.91–1.00 |
| `trmv!` | ComplexF64 | 'N' | 16–256 | 0.48–0.78 | 0.81–1.12 |
| `trmv!` | ComplexF64 | 'N' | 1024–4096 | 0.82–0.94 | 0.89–0.99 |
| `trmv!` | ComplexF64 | 'T', 'C' | 16–256 | 0.66–0.86 | 0.94–1.29 |
| `trmv!` | ComplexF64 | 'T', 'C' | 1024–4096 | 0.82–0.99 | 0.94–1.01 |

## Findings

- With `op(A) = A`, the column forms take 0.40 to 0.99 of the time of
  OpenBLAS and of MKL at every order, except MKL's `trmv` at 64 and 256: up
  to 1.25 times in Float64 and 1.12 in ComplexF64. At 1024 and 4096 they read
  the matrix at about the bandwidth of the libraries (0.82 to 0.99).
- `trmv!` with `op(A)` transposed, in the lanes of the `'T'` form of `gemv!`:
  0.63 to 1.09 of the time of OpenBLAS and 0.94 to 1.89 of MKL's below 1024,
  and 0.82 to 1.01 of both from memory. At 2fb5d00, in the order of the
  reference kernel with transposes in registers, it took up to 2.19 times
  MKL's time. The largest ratio left, 1.89 for a lower triangle in Float64 at
  256, comes from the parts of the columns, which start at different rows,
  so that the columns of a group do not share their loads of `x`; an upper
  triangle takes 1.27.
- `trsv!` with `op(A)` transposed keeps the order of `trsm!`: 0.96 to 1.38
  of the time of both libraries from memory, and 0.54 to 1.16 of OpenBLAS's
  below.
- Package images of several partitions: the same source compiled in 8
  partitions, the default of a precompilation with `Pkg` on this machine,
  took 1.11 to 1.42 times as long for the ComplexF64 `trsv!` with `op(A)`
  transposed below 1024 (0.38 against 0.27 µs at 16), and 0.92 to 1.12 times
  for every other row, including that one from 1024. In that image the complex
  tile with transposed loads (`trsm_tile_left!` for `RegisterTile{8,1,1,1}`)
  loads a constant from memory, transposes with element loads instead of
  permutes and spills to the stack: 4811 bytes against 4465. Images of 2fb5d00
  are affected in the same way in 4 and 8 partitions, and images of f2e88b7 in
  8 but not in 4, so the source changes of f2e88b7 did not cause it. The first
  version of this record was measured in an image of 8 partitions. At 5cfabb8
  the tiles load the parts of complex elements against real zeros, and compile
  to the same code in images of 1 and 8 partitions.

## Budget

`budget_skylake-avx512_20261006_innerblas_c1_acae9bf3.toml` is `bench/budget.jl` at f2e88b7, three repeats, in an
image of one partition (it ran under `taskset`, so the precompilation saw one
CPU): a package image
of 76.4 MB, 86 s of precompilation and a load of 202 ms, against 66.7 MB, 79
s and 186 ms at 5f38154 (`trsm_packed_skylake-avx512_20261005`). The
transposed loads were kept for the tiles of one column only, and the blocks of
rows for `op(A) = A` were replaced by the column forms, which cut the growth
from 12.5 MB.
