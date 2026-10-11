# Sizes between the grid points, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Source: the commit that adds this directory; the timings
ran at commit 8b25a8b, whose kernels are those of this commit. Julia 1.13.0
on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private 1 MiB
L2), pinned to core 2 with `taskset` on an otherwise idle machine, turbo off,
with a package image of one partition (section 1.5 of the implementation
plan).

## Purpose

The earlier records of the level 2 and level 3 kernels timed mostly powers
of two and multiples of 8 or 16, and the thresholds of `BySize` and
`TRSM_THRESHOLDS` were chosen on such grids. Sizes between them take the
paths for the rows and columns left after the tiles, vectors and blocks,
which those grids rarely reach. Which sizes take longer than a larger size,
and does `BySize` choose the faster of its algorithms there?

## Method

`sweep.jl` times each kernel at every size of one dimension from 1 to 160,
with the other dimensions 96, and from 480 to 560, with the other dimensions
256, for the four BLAS types:

- `gemm!` with `A*B`, `op(A)*B` and `A*op(B)`, where `op` transposes a real
  and conjugates and transposes a complex matrix, varying `m`, `n` and `k`;
- `syrk!` for real and `herk!` for complex types, both triangles, `op(A) = A`
  and transposed, varying `n` and `k`;
- `trsm!` on the left and on the right, with a lower triangle and with an
  upper one and `op(A) = A`, and with a lower one and `op(A)` transposed,
  varying the order of `A` and the other dimension of `B`;
- `trsv!` and `trmv!` with every triangle and flag, varying the order;
- `gemv!` with `'N'` and transposed, and `ger!`, varying `m` and `n`.

`gemm!`, `syrk!`, `herk!` and `trsm!` run the `BySize` algorithm of the
default and of `tuned_profile` (for `trsm!`, the `BySize` of the side) and
its unpacked and packed algorithms alone, all with a workspace; the others
run their default. From the root of a clone at 8b25a8b, built with
`JULIA_IMAGE_THREADS=1`, for each kernel:

```sh
taskset -c 2 julia --project=bench sweep.jl gemm > sweep_gemm.tsv
```

and the same for `syrk`, `trsm`, `trsv`, `gemv` and `ger`: 183,160 times in
about 80 minutes. `analyze.jl` divides the time of each size by the least
time of the next 32 sizes of the same series (kernel, type, algorithm, flags,
dimension, range and variant); a ratio above 1 means that a problem with
more work ran faster. It also divides the time of `BySize` by the lesser time
of its two algorithms:

```sh
julia analyze.jl sweep_*.tsv                    # sizes slower than a larger size
julia analyze.jl choices sweep_*.tsv            # choices of BySize, by series
julia analyze.jl groups sweep_gemm.tsv sweep_syrk.tsv sweep_trsm.tsv
```

The noise is small against the effects below: the time of `BySize` divided
by that of the algorithm it runs, which is 1 up to noise, was 0.985 or more
for 99% of the shapes.

## Findings: paths for the rows and columns left over

Ratios are the time of the smaller size divided by that of the larger one.

1. **Single columns.** `gemm!` computes the columns after the groups of
   `NR` one at a time when `n < NR`, and `syrk!` and `herk!` the whole
   triangle when `n < max(W, NR)`. A tile of one column has one accumulator per
   vector and runs at the latency of the fma. With the default and tuned
   tiles (`NR = 6`), 5 columns took 1.5 to 4.2 times as long as 6 in every
   type and form of `gemm!`; a real triangle of 15 took up to 2.9 times as
   long as one of 16 in Float32, and a complex one of 7 up to 2.0 times as
   long as one of 8.
2. **Halving columns of the left `trsm!`.** The groups of `NR`, `NR ÷ 2`,
   ..., 1 columns of 831abcd leave single columns: with the default
   `NR = 6`, the widths are 6, 3 and 1, and `n ≡ 2 (mod 3)` leaves two, so
   that 5 columns took 1.9 to 2.3 times as long as 6 (Float32 and Float64).
   With the tuned `NR = 16`, 15 columns, groups of 8, 4, 2 and 1, took up to
   2.2 times as long as 16.
3. **Tiles of fewer vectors.** After the tiles of `R` vectors of rows, the
   tuned tiles of `gemm!` (`R` from 2 to 4) solve the rows left with tiles of
   `R ÷ 2`, ..., 1 vectors and a masked one, each a pass over `B`. Unpacked,
   31 rows took 1.4 to 1.8 times as long as 32 with `A` by columns, and
   packed 1.2 to 1.3 times.
4. **Edges of `A` by rows.** `op(A)*B` with `op(A)` transposed solves the
   rows left after whole vectors by vectors of halving width; 15 rows took up
   to 2.3 times as long as 16 unpacked (ComplexF32, tuned).
5. **Edges of `gemv!` and `ger!`.** `gemv!` with `'N'` takes the rows after
   its blocks in vectors of halving width, each a pass over all columns, with
   one accumulator chain: 7 rows took 2.2 to 2.8 times as long as 8 and 23
   rows 1.8 to 2.2 times as long as 24. With `op(A)` transposed, the
   elements after the last vector of each column are added serially, as the
   bits of the dot form require: 15 rows took 1.6 to 2.9 times as long as
   16. `ger!` takes up to 1.9 times as long for 7 or 15 rows as for 8 or 16.
6. **Columns that do not start at a multiple of 64 bytes.** The unpacked
   right `trsm!` reads and writes the columns of `B` as vectors of rows. With
   481 to 560 rows and an order of 256, the default Float64 with 481 or 487
   rows took 1.34 to 1.41 times as long as with 488, and with 484 rows, whose
   columns start at multiples of 32 bytes, 1.2 times as long. The packed
   algorithm, which solves copies of the blocks of `B` with columns a
   multiple of 8 elements apart (64 bytes in Float64), took about the same
   time for every number of rows. `gemv!` with `'N'` took up to 2.1 times as
   long for 481 or 487 rows of Float32 as for 496, and `trsv!` and `trmv!`
   up to 1.5 times as long for an order of 495 as for 496. The record of the
   stride of `B` (`trsm_stride_skylake-avx512_20261007`) timed mostly
   columns a multiple of 64 bytes apart.
7. **Strides of a power of two.** `gemm!` with `A*op(B)` reads the rows of
   `B` at the stride of its columns; unpacked, 64 and 128 rows of `B`
   took 1.6 times as long as nearby sizes. `syrk!` with `op(A)` transposed,
   whose columns of `A` are then 4 KiB apart in Float64, took 1.8 to 2.1
   times as long unpacked with an inner dimension of 512 as with 511 or 513.
   `BySize` packs both.

## Findings: choices of BySize

Time of `BySize` divided by the lesser time of its two algorithms over the
sizes of both ranges and every varied dimension (`analyze.jl groups`), for
the groups with a mean above 1.02 or a largest ratio above 1.5; the other
groups gain less. A range covers the two triangles of `syrk!` and `herk!`,
and those of `trsm!` with `op(A) = A`.

| kernel | type | algorithm | flags | mean | worst | share above 1.1 |
|---|---|---|---|---|---|---|
| gemm | Float32 | default | `A*op(B)` | 1.085 | 1.92 | 0.35 |
| gemm | Float32 | default | `op(A)*B` | 1.017 | 4.10 | 0.03 |
| gemm | Float32 | tuned | `A*B` | 1.189 | 1.94 | 0.43 |
| gemm | Float32 | tuned | `A*op(B)` | 1.151 | 1.95 | 0.41 |
| gemm | Float32 | tuned | `op(A)*B` | 1.014 | 2.61 | 0.02 |
| gemm | Float64 | default | `A*B` | 1.011 | 1.52 | 0.05 |
| gemm | Float64 | default | `A*op(B)` | 1.045 | 1.40 | 0.25 |
| gemm | Float64 | default | `op(A)*B` | 1.011 | 2.33 | 0.03 |
| gemm | Float64 | tuned | `A*B` | 1.069 | 1.40 | 0.38 |
| gemm | Float64 | tuned | `A*op(B)` | 1.060 | 1.43 | 0.33 |
| gemm | Float64 | tuned | `op(A)*B` | 1.010 | 2.65 | 0.02 |
| gemm | ComplexF32 | default | `A*B` | 1.028 | 1.69 | 0.12 |
| gemm | ComplexF32 | default | `A*op(B)` | 1.033 | 1.67 | 0.14 |
| gemm | ComplexF32 | default | `op(A)*B` | 1.005 | 1.82 | 0.02 |
| gemm | ComplexF32 | tuned | `A*B` | 1.036 | 1.22 | 0.06 |
| gemm | ComplexF32 | tuned | `op(A)*B` | 1.017 | 2.21 | 0.03 |
| gemm | ComplexF64 | default | `A*B` | 1.028 | 1.82 | 0.08 |
| gemm | ComplexF64 | default | `A*op(B)` | 1.031 | 1.80 | 0.10 |
| gemm | ComplexF64 | default | `op(A)*B` | 1.018 | 2.01 | 0.03 |
| gemm | ComplexF64 | tuned | `op(A)*B` | 1.005 | 1.57 | 0.01 |
| syrk | Float32 | default | `op(A) = A` | 1.073–1.087 | 1.69 | 0.30–0.40 |
| syrk | Float32 | default | transposed | 1.015 | 2.48 | 0.03 |
| syrk | Float32 | tuned | `op(A) = A` | 1.184–1.185 | 1.96 | 0.47 |
| syrk | Float32 | tuned | transposed | 1.009 | 2.25 | 0.02 |
| syrk | Float64 | default | `op(A) = A` | 1.049–1.076 | 1.46 | 0.22–0.32 |
| syrk | Float64 | default | transposed | 1.001–1.002 | 1.59 | 0.01 |
| syrk | Float64 | tuned | `op(A) = A` | 1.178–1.211 | 2.02 | 0.47 |
| syrk | Float64 | tuned | transposed | 1.008–1.014 | 1.71 | 0.03–0.05 |
| herk | ComplexF32 | default | `op(A) = A` | 1.021–1.023 | 1.42 | 0.10 |
| herk | ComplexF32 | tuned | transposed | 1.005–1.007 | 1.72 | 0.02 |
| herk | ComplexF64 | tuned | `op(A) = A` | 1.012–1.021 | 1.26 | 0.02–0.04 |
| herk | ComplexF64 | tuned | transposed | 1.008–1.017 | 1.60 | 0.04–0.06 |
| trsm | Float32 | default | left, transposed | 1.006 | 1.96 | 0.02 |
| trsm | Float32 | default | right, `op(A) = A` | 1.046–1.047 | 1.30 | 0.19–0.20 |
| trsm | Float32 | default | right, transposed | 1.040 | 1.30 | 0.19 |
| trsm | Float32 | tuned | left, transposed | 1.123 | 2.61 | 0.41 |
| trsm | Float32 | tuned | right, `op(A) = A` | 1.031–1.035 | 1.30 | 0.14–0.15 |
| trsm | Float64 | default | left, transposed | 1.009 | 2.45 | 0.02 |
| trsm | Float64 | default | right, `op(A) = A` | 1.031–1.032 | 1.46 | 0.13 |
| trsm | Float64 | default | right, transposed | 1.025 | 1.37 | 0.12 |
| trsm | Float64 | tuned | left, transposed | 1.041 | 2.53 | 0.12 |

The thresholds behind the largest ratios:

- **`gemm!` with `A` by columns** packs from 64 rows, 16 columns, an inner
  dimension of 16 and `64^3` multiply-adds. With 96 rows and an inner
  dimension of 96, that is from 29 columns, where the tuned Float32 `A*B`
  took 1.4 to 1.9 times as long packed as unpacked up to 160 columns, the
  tuned Float64 1.1 to 1.4 times, and the default Float32 and Float64
  `A*op(B)` 1.1 to 1.5 times. The default Float64 `A*B` with 33 to 63 rows
  ran unpacked, which took 1.1 to 1.3 times as long as packed.
- **`gemm!` with `A` by rows** packs from 16 rows, 4 columns and an inner
  dimension of 8, points of the grid of
  `gemm_thresholds2_skylake-avx512_20261005`. Packing was faster below each
  of them: 15 rows took up to 2.7 times, 3 columns up to 4.1 times and an
  inner dimension of 7 up to 2.1 times as long unpacked as packed.
- **`syrk!` and `herk!`** take the thresholds of `gemm!` for their form. With
  `op(A) = A`, the form of `A*op(B)`, they pack from 64 rows with an inner
  dimension of 96 and from an inner dimension of 29 with 96 rows, where the
  packed algorithm took 1.2 to 2.0 times as long; with `op(A)` transposed,
  triangles of fewer than 16 rows ran unpacked, which took up to 2.5 times
  as long.
- **The right `trsm!`** does not pack a `B` whose columns do not start at
  multiples of 64 bytes (finding 6): with 481 to 560 rows and an order of
  256, the default Float64 took 1.17 times the time of the packed algorithm
  on average and up to 1.46 times.
- **The left `trsm!` with a real `op(A)` transposed** packs from an order of
  16 by a fixed rule, which `trsm_left_skylake-avx512_20261008` did not
  time: with 96 columns, the tuned Float32 took 1.4 to 1.9 times as long
  packed as unpacked at orders from 16 to 64 and 1.1 to 1.4 times up to 120,
  and with an order of 96, up to 2.6 times at 22 columns and fewer.

## Not covered

Leading dimensions larger than the number of rows, `β` other than 0, the
AVX2 and NEON profiles, other machines, and sizes between 160 and 480.
