# trsv! and trmv! against OpenBLAS and MKL, Xeon W-2145

Date: 2026-10-06. Commit f2e88b7, which computes the transposed `trmv!` as
the vectorized `gemv!` computes its `'T'` form; the first version of this
record, at 2fb5d00, is in the history of the repository. Machine: Intel Xeon W-2145 (Skylake-SP,
AVX-512, private 1 MiB L2), Julia 1.13.0, OpenBLAS 0.3.30 and MKL 2025.2 at
one thread, pinned to core 2 on an otherwise idle machine.

## Question

How do `trsv!` and `trmv!` with their default algorithm (implementation
plan, section 3.5, item 4) compare with the libraries, for `op(A) = A`,
which streams groups of columns, and for `op(A)` transposed, which takes
blocks of one vector with transposed loads?

## Method

`compare.jl` times one call on restored operands, the minimum over the
samples of 0.3 s (Chairmarks, `evals = 1`), for orders 16, 64, 256, 1024 and
4096, both triangles, every transpose flag and a diagonal that is read, with
a well-conditioned triangle (off-diagonal elements of size 1/n, diagonal of
modulus 1 to 2). Each library runs in its own process, with InnerBLAS timed in
both; the tables take the faster InnerBLAS time. From the root of a clone at
the commit:

```sh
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
| `trsv!` | Float64 | 'N' | 16–256 | 0.54–0.71 | 0.40–0.86 |
| `trsv!` | Float64 | 'N' | 1024–4096 | 0.93–0.99 | 0.97–0.99 |
| `trsv!` | Float64 | 'T', 'C' | 16–256 | 0.53–1.20 | 0.76–1.47 |
| `trsv!` | Float64 | 'T', 'C' | 1024–4096 | 0.96–1.08 | 1.00–1.07 |
| `trsv!` | ComplexF64 | 'N' | 16–256 | 0.55–0.73 | 0.58–0.93 |
| `trsv!` | ComplexF64 | 'N' | 1024–4096 | 0.83–0.94 | 0.90–0.97 |
| `trsv!` | ComplexF64 | 'T', 'C' | 16–256 | 1.09–1.31 | 1.07–1.50 |
| `trsv!` | ComplexF64 | 'T', 'C' | 1024–4096 | 1.04–1.22 | 1.03–1.40 |
| `trmv!` | Float64 | 'N' | 16–256 | 0.45–0.71 | 0.60–1.31 |
| `trmv!` | Float64 | 'N' | 1024–4096 | 0.94–0.97 | 0.98–0.99 |
| `trmv!` | Float64 | 'T', 'C' | 16–256 | 0.64–1.09 | 0.92–1.88 |
| `trmv!` | Float64 | 'T', 'C' | 1024–4096 | 0.92–1.01 | 0.93–1.01 |
| `trmv!` | ComplexF64 | 'N' | 16–256 | 0.49–0.77 | 0.82–1.15 |
| `trmv!` | ComplexF64 | 'N' | 1024–4096 | 0.84–0.93 | 0.95–0.99 |
| `trmv!` | ComplexF64 | 'T', 'C' | 16–256 | 0.69–0.88 | 0.86–1.35 |
| `trmv!` | ComplexF64 | 'T', 'C' | 1024–4096 | 0.85–1.01 | 0.94–0.99 |

## Findings

- With `op(A) = A`, the column forms take 0.40 to 0.99 of the time of
  OpenBLAS and of MKL at every order, except MKL's `trmv` at 64 and 256: up
  to 1.31 times in Float64 and 1.15 in ComplexF64. At 1024 and 4096 they read
  the matrix at about the bandwidth of the libraries (0.83 to 0.99).
- `trmv!` with `op(A)` transposed, in the lanes of the `'T'` form of `gemv!`:
  0.64 to 1.09 of the time of OpenBLAS and 0.86 to 1.88 of MKL's below 1024,
  and 0.85 to 1.01 of both from memory. At 2fb5d00, in the order of the
  reference kernel with transposes in registers, it took up to 2.19 times
  MKL's time. The largest ratio left, 1.88 for a lower triangle in Float64 at
  256, comes from the parts of the columns, which start at different rows,
  so that the columns of a group do not share their loads of `x`; an upper
  triangle takes 1.29.
- `trsv!` with `op(A)` transposed keeps the order of `trsm!`: 0.96 to 1.40
  of the time of both libraries from memory, and 0.53 to 1.31 of OpenBLAS's
  below. Its ComplexF64 calls of order 16 and 64 took 30 to 40% longer than at
  2fb5d00 in the package image, 0.38 against 0.27 µs at 16, although their
  source did not change; compiled at run time (`--pkgimages=no`) both
  commits take 0.27 µs, and the compiled tile has the same 902 instructions.
  The code of the package image differs in its placement, not in its
  instructions; the cause was not established.

## Budget

`budget_skylake-avx512_20261006_innerblas_c1_acae9bf3.toml` is `bench/budget.jl` at f2e88b7, three repeats: a package image
of 76.4 MB, 86 s of precompilation and a load of 202 ms, against 66.7 MB, 79
s and 186 ms at 5f38154 (`trsm_packed_skylake-avx512_20261005`). The
transposed loads were kept for the tiles of one column only, and the blocks of
rows for `op(A) = A` were replaced by the column forms, which cut the growth
from 12.5 MB.
