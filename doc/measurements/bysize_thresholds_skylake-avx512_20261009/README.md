# Thresholds of BySize against its unpacked fallback, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09. Source: the commit that adds this directory; the timings
ran at commit 2ddf90d, whose algorithms are those of this commit. Julia
1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private
1 MiB L2), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

`doc/measurements/bysize_thresholds_skylake-avx512_20261008` chose the
thresholds of `gemm!`, `syrk!` and `herk!` against the unpacked algorithm
alone, which computes the whole inner dimension in one block. Without a
workspace, or below its thresholds, `BySize` runs the unpacked tiles on the
blocks of `kc = 256` steps of its packed algorithm, so for `k > 256` the
record timed another computation than the one that the thresholds choose.
`doc/measurements/sizes_skylake-avx512_20261008`, which the search also
took, did the same for its inner dimensions of 480 to 560. Since then the
unpacked driver takes tiles of `n` columns for `n < NR`
(`gemm_narrow_skylake-avx512_20261008`) and tiles for the small triangles
of `syrk!` and `herk!` (`syrk_small_skylake-avx512_20261008`), which move
the shapes where packing pays. Which thresholds fit the fallback of this
commit?

## Method

`sweep.jl` times, for the default `BySize` and that of the profile of
AVX-512 (`gemm_profile(T, :avx512)`) of each BLAS type, `BySize` without a
workspace, which runs the unpacked tiles on the blocks of `kc` steps, and
its packed algorithm with a workspace, on the random shapes of the earlier
record: 200 per type, algorithm and case, `gemm!` with the four forms of
`A` and `B` and 1 to 768 rows, columns and inner dimension, `syrk!` and
`herk!` with both flags of `op(A)` and 1 to 768 rows and inner dimension;
two sets, `sample` and `validate`. From the root of a clone at 2ddf90d,
built with `JULIA_IMAGE_THREADS=1`, for `gemm` and `syrk`:

```sh
taskset -c 2 julia --project=bench sweep.jl gemm sample > gemm_sample.tsv
taskset -c 2 julia --project=bench sweep.jl gemm validate > gemm_validate.tsv
```

`search.jl` (with `thresholds.jl`) searches, for each group of kernel, type,
algorithm and form, every `PackThreshold` of a grid of rows, columns, inner
dimension and multiply-adds for the least geometric mean of the time of the
chosen algorithm divided by that of the faster one, preferring the simplest
within 0.001 of the best. It searches `sample` and scores the result on
`validate`, and the other way round; a group changes its threshold where
both gained at least 0.001 on the set that they did not see, to the
threshold of the search on both sets. The sizes record is not used.
`score.jl` scores the thresholds of 2ddf90d and the choices of the package:

```sh
julia search.jl gemm_sample.tsv gemm_validate.tsv
julia --project=../../.. score.jl gemm_sample.tsv gemm_validate.tsv
```

and the same for `syrk`.

## Thresholds

Changed (`PackThreshold(rows, cols, k, work)`), with the mean and largest
ratio over both sets before and after:

| algorithm | kernel | type | form | threshold | before | after |
|---|---|---|---|---|---|---|
| default | gemm | Float64 | `a_columns` | 24, 16, 0, `64^3` | 1.012 / 2.35 | 1.003 / 1.30 |
| default | gemm | Float64 | `a_rows` | 6, 6, 0, `16^3` | 1.035 / 2.13 | 1.016 / 1.44 |
| default | gemm | ComplexF32 | `a_columns` | 16, 6, 0, `24^3` | 1.010 / 1.91 | 1.005 / 1.22 |
| default | gemm | ComplexF32 | `a_rows` | 6, 24, 0, 0 | 1.050 / 2.45 | 1.018 / 1.62 |
| default | gemm | ComplexF64 | `a_columns` | 16, 6, 6, `24^3` | 1.033 / 2.80 | 1.008 / 1.37 |
| default | gemm | ComplexF64 | `a_rows` | 8, 8, 6, 0 | 1.050 / 2.06 | 1.007 / 1.37 |
| default | gemm | ComplexF64 | `both` | 24, 6, 0, 0 | 1.025 / 1.73 | 1.015 / 1.40 |
| AVX-512 | gemm | Float32 | `a_rows` | 12, 3, 0, `16^3` | 1.037 / 2.56 | 1.023 / 1.83 |
| AVX-512 | gemm | Float64 | `a_rows` | 12, 6, 0, `24^3` | 1.043 / 2.55 | 1.014 / 1.91 |
| AVX-512 | gemm | ComplexF32 | `a_rows` | 6, 24, 0, 0 | 1.065 / 2.53 | 1.017 / 1.57 |
| AVX-512 | gemm | ComplexF64 | `a_columns` | 48, 6, 0, `96^3` | 1.008 / 1.85 | 1.003 / 1.21 |
| AVX-512 | gemm | ComplexF64 | `a_rows` | 24, 24, 4, 0 | 1.027 / 1.68 | 1.016 / 1.68 |
| default | syrk | Float64 | `A` | 0, 0, 0, `160^3` | 1.010 / 1.38 | 1.003 / 1.41 |
| default | syrk | Float64 | transposed | 24, 0, 6, 0 | 1.008 / 1.45 | 1.003 / 1.19 |
| AVX-512 | syrk | Float32 | transposed | 0, 0, 3, `32^3` | 1.012 / 1.45 | 1.007 / 1.39 |
| AVX-512 | herk | ComplexF32 | `A` | 0, 0, 0, `192^3` | 1.008 / 1.35 | 1.002 / 1.16 |
| AVX-512 | herk | ComplexF64 | transposed | 96, 0, 6, 0 | 1.006 / 1.33 | 1.001 / 1.11 |

The other 23 groups keep their thresholds, where one search or both lost
on the set that it did not see or gained less: 1.001 to 1.054 on average.
With `A` by rows, packing pays from more columns than before: the unpacked
driver no longer computes fewer columns than `NR` one at a time. With both
operands transposed (`both`), the groups take 1.015 to 1.054 of the faster
time on average after the search, and no threshold of the grid fits them
better: the unpacked driver stores `transpose(C)` one element at a time,
which dominates for a small inner dimension, where packing pays, and the
packed algorithm copies long panels for few columns with a large inner
dimension. The AVX2 and NEON profiles take the thresholds of the default;
they were not measured.
