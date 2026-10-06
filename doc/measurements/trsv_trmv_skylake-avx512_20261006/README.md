# trsv! and trmv! against OpenBLAS and MKL, Xeon W-2145

Date: 2026-10-06. Commit 2fb5d00. Machine: Intel Xeon W-2145 (Skylake-SP,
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
| `trsv!` | Float64 | 'N' | 16–256 | 0.56–0.71 | 0.39–0.84 |
| `trsv!` | Float64 | 'N' | 1024–4096 | 0.92–0.99 | 0.95–0.99 |
| `trsv!` | Float64 | 'T', 'C' | 16–256 | 0.54–1.19 | 0.76–1.43 |
| `trsv!` | Float64 | 'T', 'C' | 1024–4096 | 0.97–1.04 | 0.99–1.07 |
| `trsv!` | ComplexF64 | 'N' | 16–256 | 0.52–0.72 | 0.57–0.93 |
| `trsv!` | ComplexF64 | 'N' | 1024–4096 | 0.83–0.95 | 0.94–0.98 |
| `trsv!` | ComplexF64 | 'T', 'C' | 16–256 | 0.77–1.18 | 0.76–1.38 |
| `trsv!` | ComplexF64 | 'T', 'C' | 1024–4096 | 0.98–1.24 | 1.06–1.35 |
| `trmv!` | Float64 | 'N' | 16–256 | 0.45–0.71 | 0.62–1.28 |
| `trmv!` | Float64 | 'N' | 1024–4096 | 0.90–0.98 | 0.98–0.99 |
| `trmv!` | Float64 | 'T', 'C' | 16–256 | 0.83–1.16 | 1.16–2.19 |
| `trmv!` | Float64 | 'T', 'C' | 1024–4096 | 0.99–1.03 | 1.01–1.05 |
| `trmv!` | ComplexF64 | 'N' | 16–256 | 0.49–0.78 | 0.82–1.16 |
| `trmv!` | ComplexF64 | 'N' | 1024–4096 | 0.83–0.95 | 0.89–0.99 |
| `trmv!` | ComplexF64 | 'T', 'C' | 16–256 | 1.07–1.20 | 1.42–2.08 |
| `trmv!` | ComplexF64 | 'T', 'C' | 1024–4096 | 0.96–1.11 | 0.97–1.27 |

## Findings

- With `op(A) = A`, the column forms take 0.39 to 0.99 of the time of
  OpenBLAS and of MKL at every order, except MKL's `trmv` at 64 and 256: up
  to 1.28 times in Float64 and 1.16 in ComplexF64. At 1024 and 4096 they read
  the matrix at about the bandwidth of the libraries (0.83 to 0.99).
- With `op(A)` transposed, the transposed blocks of one vector take 0.97 to
  1.07 of the time of both libraries at 1024 and 4096 in Float64 and 0.96 to
  1.35 in ComplexF64. Below 1024 they take 0.54 to 1.20 of OpenBLAS's time,
  but MKL is faster there, up to 2.2 times for `trmv!` at 64 and 256: the libraries
  compute these elements as dot products whose terms are added in several
  accumulators, an order that the bits of the reference kernels exclude; the
  transposed blocks add the terms of each element one at a time.

## Budget

`budget_skylake-avx512_20261006_innerblas_c1_9a7ed523.toml` is `bench/budget.jl` at 2fb5d00, three repeats: a package image
of 75.8 MB, 87 s of precompilation and a load of 201 ms, against 66.7 MB, 79
s and 186 ms at 5f38154 (`trsm_packed_skylake-avx512_20261005`); the
transposed loads were kept for the tiles of one column only, and the blocks
of rows for `op(A) = A` were replaced by the column forms, which cut the
growth from 12.5 MB.
