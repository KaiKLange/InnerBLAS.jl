# Thresholds of BySize on random shapes, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Timed source: 8b25a8b, with the algorithms of 08d29ea. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512,
32 KiB L1 and private 1 MiB L2), pinned to core 2 with `taskset` on an
otherwise idle machine, turbo off, with a package image of one partition
(section 1.5 of the implementation plan).

## Purpose

The thresholds of `BySize` were chosen on grids of powers of two and
multiples of 8 or 16, and the record of every size between such points
(`doc/measurements/sizes_skylake-avx512_20261008`) found that they chose
the slower algorithm on up to 47% of the sizes of a group, by up to 4.1
times. Which thresholds fit shapes between the grid points?

## Method

`sweep.jl` times the unpacked and the packed algorithm of the `BySize` of
the default and of `tuned_profile` for each BLAS type on 200 random shapes
per type, algorithm and case, each dimension drawn from a log-uniform
distribution: `gemm!` with the four forms of `A` and `B` and 1 to 768 rows,
columns and inner dimension; `syrk!` and `herk!` with both flags of `op(A)`
and 1 to 768 rows and inner dimension; the left `trsm!` with `op(A) = A` and
transposed, orders of 1 to 256 and 1 to 2048 columns. Two sets of shapes,
`sample` and `validate`, from different seeds. From the root of a clone at
8b25a8b, built with `JULIA_IMAGE_THREADS=1`, for each of `gemm`, `syrk` and
`trsm`:

```sh
taskset -c 2 julia --project=bench sweep.jl gemm sample > gemm_sample.tsv
taskset -c 2 julia --project=bench sweep.jl gemm validate > gemm_validate.tsv
```

`search.jl` (with `thresholds.jl`) takes the records of both sets and of
the sizes record. For each group of kernel, type, algorithm and form, it
searches every `PackThreshold` of a grid of rows, columns, inner dimension
and multiply-adds for the least geometric mean of the time of the chosen
algorithm divided by that of the faster one, preferring the simplest within
0.001 of the best. It searches `sample` with the sizes and scores the
result on `validate`, and the other way round. A group changes its
threshold only where both folds gained at least 0.001 on the set that they
did not see, to the threshold of the search on all three records; the
others keep theirs. `score.jl` scores the thresholds of 08d29ea and the new
ones:

```sh
julia search.jl gemm_sample.tsv gemm_validate.tsv ../sizes_skylake-avx512_20261008/sweep_gemm.tsv
julia score.jl gemm_sample.tsv gemm_validate.tsv ../sizes_skylake-avx512_20261008/sweep_gemm.tsv
```

and the same for `syrk`.

## gemm!

The thresholds of 08d29ea were the same for every type and profile: 64
rows, 16 columns, `k = 16` and `64^3` multiply-adds with `A` by columns
(`a_columns`); 16 rows, 4 columns and `k = 8` with `A` by rows
(`a_rows`); 32 rows of `transpose(C)` and the rows of a packed micro-panel
with both transposed (`both`). The candidate `GEMM_THRESHOLDS` entries distinguish register
file and type. Selected entries (`PackThreshold(rows, cols, k, work)`), with the mean
and largest ratio over all three records before and after:

| algorithm | type | form | threshold | before | after |
|---|---|---|---|---|---|
| default | Float32 | `a_rows` | 6, 0, 0, `16^3` | 1.047 / 4.10 | 1.009 / 1.62 |
| default | Float32 | `both` | 0, 32, 0, 0 | 1.077 / 2.98 | 1.042 / 4.01 |
| default | Float64 | `a_columns` | 12, 0, 0, `64^3` | 1.026 / 2.88 | 1.019 / 1.78 |
| default | Float64 | `a_rows` | 6, 2, 0, `16^3` | 1.027 / 2.33 | 1.009 / 1.89 |
| default | ComplexF32 | `a_columns` | 16, 4, 0, `24^3` | 1.038 / 2.21 | 1.003 / 1.20 |
| default | ComplexF32 | `a_rows` | 6, 3, 0, `24^3` | 1.021 / 2.00 | 1.012 / 2.00 |
| default | ComplexF32 | `both` | 12, 6, 0, `8^3` | 1.043 / 2.10 | 1.024 / 1.78 |
| default | ComplexF64 | `a_columns` | 16, 3, 6, 0 | 1.029 / 2.38 | 1.003 / 1.48 |
| default | ComplexF64 | `a_rows` | 8, 2, 0, `12^3` | 1.017 / 2.24 | 1.006 / 1.46 |
| AVX-512 | Float32 | `a_columns` | 0, 0, 0, `128^3` | 1.109 / 2.10 | 1.006 / 2.10 |
| AVX-512 | Float32 | `a_rows` | 8, 0, 0, `16^3` | 1.051 / 4.44 | 1.011 / 2.51 |
| AVX-512 | Float32 | `both` | 0, 48, 0, 0 | 1.136 / 5.26 | 1.051 / 3.75 |
| AVX-512 | Float64 | `a_columns` | 128, 0, 0, `96^3` | 1.044 / 1.71 | 1.006 / 1.71 |
| AVX-512 | Float64 | `a_rows` | 12, 2, 0, `12^3` | 1.028 / 2.74 | 1.006 / 1.85 |
| AVX-512 | ComplexF32 | `both` | 0, 32, 0, 0 | 1.076 / 2.76 | 1.031 / 2.18 |
| AVX-512 | ComplexF64 | `a_columns` | 48, 0, 0, `64^3` | 1.007 / 2.50 | 1.004 / 1.49 |
| AVX-512 | ComplexF64 | `a_rows` | 12, 16, 0, 0 | 1.016 / 2.19 | 1.012 / 1.87 |

Kept: the default Float32 `a_columns`, the default Float64 and ComplexF64
`both`, the AVX-512 ComplexF32 `a_columns` and `a_rows`, and the AVX-512
Float64 and ComplexF64 `both`, where one fold or both lost on the set that
they did not see. The AVX2 and NEON profiles take the thresholds of the
default; they were not measured.

With `A` by columns, packing pays from fewer rows than 64 for the default
tiles and only from much more work for the tuned real tiles. With `A` by
rows, packing pays from 6 to 12 rows. No single threshold fits `a_rows`
and `both` well: the mean stays at 1.006 to 1.051 after the search. The
unpacked driver computes single columns for fewer columns than its tile and,
with both transposed, stores `transpose(C)` one element at a time, which
dominates for a small inner dimension; packing pays there, and loses for few
columns with a large inner dimension, which it copies into long panels.

## syrk! and herk!

At 08d29ea, `syrk!` and `herk!` packed by the thresholds of the forms of
`gemm!` that their products take: `a_columns` for `op(A) = A` and `a_rows`
for `op(A)` transposed, with `n` rows and columns. They have thresholds
of their own, `rank_k` and `rank_k_transposed` of `BySize` and of
`GEMM_THRESHOLDS`; where they did not change, they keep those of 08d29ea.
Changed, with the mean and largest ratio over all three records:

| algorithm | kernel | type | `op(A)` | threshold | before | after |
|---|---|---|---|---|---|---|
| default | syrk | Float32 | `A` | 64, 0, 128, 0 | 1.060 / 1.69 | 1.005 / 1.51 |
| default | syrk | Float32 | transposed | 6, 0, 0, `12^3` | 1.022 / 2.47 | 1.003 / 1.42 |
| default | herk | ComplexF32 | `A` | 24, 0, 8, 0 | 1.022 / 1.42 | 1.002 / 1.18 |
| default | herk | ComplexF32 | transposed | 32, 0, 3, `32^3` | 1.013 / 1.72 | 1.003 / 1.22 |
| default | herk | ComplexF64 | `A` | 24, 0, 6, 0 | 1.016 / 1.32 | 1.002 / 1.18 |
| AVX-512 | syrk | Float32 | `A` | 0, 0, 0, `256^3` | 1.141 / 2.09 | 1.000 / 1.02 |
| AVX-512 | syrk | Float32 | transposed | 8, 0, 4, `12^3` | 1.018 / 2.26 | 1.004 / 1.45 |
| AVX-512 | syrk | Float64 | `A` | 0, 0, 0, `256^3` | 1.146 / 2.16 | 1.000 / 1.13 |
| AVX-512 | syrk | Float64 | transposed | 48, 0, 4, `48^3` | 1.021 / 1.92 | 1.002 / 1.20 |
| AVX-512 | herk | ComplexF32 | transposed | 32, 0, 0, `32^3` | 1.016 / 1.75 | 1.009 / 1.71 |
| AVX-512 | herk | ComplexF64 | `A` | 128, 0, 8, 0 | 1.013 / 1.22 | 1.002 / 1.13 |
| AVX-512 | herk | ComplexF64 | transposed | 48, 0, 6, 0 | 1.021 / 1.75 | 1.005 / 1.39 |

Kept: the default Float64 `syrk!` with both flags, the default ComplexF64
`herk!` with `op(A)` transposed and the AVX-512 ComplexF32 `herk!` with
`op(A) = A`. With `op(A) = A` and the tuned real tiles, packing did not pay
below `256^3` multiply-adds; with the thresholds of `gemm!`, which packed
from 64 rows, it took up to 2.2 times as long as unpacked.

## The left trsm!

At 08d29ea, the left `trsm!` packed a real type with `op(A)` transposed from
an order of 16 by a fixed rule, besides its `TrsmThreshold`s
(`trsm_left_skylake-avx512_20261008` timed the other cases only). The rule
is gone; the thresholds of the four real groups with `op(A)` transposed in
`TRSM_THRESHOLDS` replace it. Changed, with the mean and largest ratio over
all three records (orders of `A` up to 256, since larger ones pack
whatever the thresholds):

| algorithm | type | threshold | before | after |
|---|---|---|---|---|
| default | Float32 | 0, 8, 0, `32^3` | 1.029 / 2.45 | 1.002 / 1.13 |
| default | Float64 | 0, 24, 0, `32^3` | 1.029 / 2.52 | 1.001 / 1.08 |
| AVX-512 | Float32 | 160, 6, 0, 0 | 1.176 / 3.68 | 1.004 / 1.30 |
| AVX-512 | Float64 | 64, 0, 0, `64^3` | 1.100 / 3.16 | 1.004 / 1.32 |

The other twelve groups of the left side, of the record of the left side
of the same day, gained less than 0.001 on the set that a fold did not see,
or lost, and keep their thresholds; over all three records they take 1.000
to 1.005 of the faster time on average.

## Limits

`sweep.jl` times the unpacked algorithm alone, which computes the whole
inner dimension in one block, and so does the sizes record for its inner
dimensions of 480 to 560. `BySize` runs its unpacked tiles on blocks of
`kc = 256` steps, so for `k > 256` these records time another computation
than the one that the thresholds choose.
`doc/measurements/bysize_thresholds_skylake-avx512_20261009` times the
fallback of `BySize` and chose the thresholds of `gemm!`, `syrk!` and
`herk!` again.
