# Left thresholds of trsm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Source: the commit that adds this directory; the timings
ran at commit 831abcd, whose algorithms are those of this commit. Julia
1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private
1 MiB L2), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

Commit 831abcd solves the columns of `B` after the groups of the left tiles
of `trsm!` by tiles of halving width, where they were solved one at a time:
a tile of one column of the left tiles, which have one vector of rows, took
about 4.7 times as long per column. The left thresholds of `TRSM_THRESHOLDS`
came from records of the code before that commit, in which packing paid
more on shapes with such columns. Where does packing pay on the left now?

## Method

`sweep.jl` times, for the default algorithm and the profile of
`tuned_profile` of each BLAS type, the unpacked and the packed algorithm of
the left `BySize`, which give the same bits, for `op(A) = A` forward and
backward and, for complex types, `op(A)` conjugated and transposed, with
`B` an array of its own, on three sets of shapes:

- `grid`: orders of `A` of 16, 32, 64, 96, 128, 192 and 256 and 16, 64,
  200, 256, 1000, 1024 and 4096 columns of `B`, the grid of
  `doc/measurements/trsm_thresholds_skylake-avx512_20261007`;
- `multiples`: orders of 40, 56, 72, 88, 112, 144, 176 and 240 and 80, 96,
  112, 144, 160, 320, 800 and 6000 columns, multiples of 8 and of 16, the
  columns of the left tile of the AVX-512 profile for real types;
- `others`: orders of 36, 60, 76, 90, 124, 140, 180 and 230 and 72, 90,
  100, 150, 200, 333, 1000 and 5000 columns, which are not.

From the root of a clone at 831abcd, built with `JULIA_IMAGE_THREADS=1`:

```sh
taskset -c 2 julia --project=bench sweep.jl grid > sweep_grid.tsv
taskset -c 2 julia --project=bench sweep.jl multiples > sweep_multiples.tsv
taskset -c 2 julia --project=bench sweep.jl others > sweep_others.tsv
```

The thresholds were chosen from a search over `PackThreshold`s of orders,
columns and multiply-adds on the values of the sets, by the geometric mean
over the three sets of the mean time of the choice divided by that of the
faster algorithm, preferring simple ones; groups whose mean would gain less
than 0.001 keep their thresholds. `score.jl` scores the choices of this
commit and of 831abcd, for each group of type, algorithm and flag of
`op(A)`, as the geometric mean and the largest ratio over the shapes of the
three sets:

```sh
julia --project score.jl sweep_*.tsv
```

## Findings

The default Float32 with `op(A) = A` took up to 1.17 times as long packed
with orders of 240 and 256 and 320 to 6000 columns, where
`TRSM_PACK_THRESHOLD` packs, and never packing took 1.002 on average. The
default ComplexF64 took 0.75 to 0.82 of the unpacked time packed with an
order of 256 and 200 or 256 columns, which `TRSM_PACK_THRESHOLD` does not
pack. With `op(A)` transposed, the AVX-512 profiles of ComplexF32 and
ComplexF64 took 0.83 to 0.92 of the unpacked time packed with orders of 124
to 256 and 64 to 112 columns, below the 128 columns of their thresholds, and the default
ComplexF32 took 0.93 to 0.95 with 112 columns.

## Thresholds

`TRSM_THRESHOLDS`, left side, where they changed:

| algorithm | type | `op(A)` | packs from | 831abcd |
|---|---|---|---|---|
| default | Float32 | `A` | never below `kc` | `256^3` multiply-adds |
| default | ComplexF64 | `A` | order 224, 200 columns | `256^3` multiply-adds |
| default | ComplexF32 | transposed | 64 columns | 128 columns |
| AVX-512 | ComplexF32 | transposed | order 80, 64 columns, `96^3` multiply-adds | order 96, 128 columns |
| AVX-512 | ComplexF64 | transposed | order 48, 64 columns | order 64, 128 columns |

The AVX2 and NEON profiles take the thresholds of the default; they were not
measured.

## Scores

Mean / worst over the three sets, this commit against 831abcd:

| algorithm | type | `op(A)` | selected | 831abcd |
|---|---|---|---|---|
| default | Float32 | `A` | 1.002 / 1.10 | 1.005 / 1.17 |
| default | Float64 | `A` | 1.002 / 1.04 | 1.002 / 1.04 |
| default | ComplexF32 | `A` | 1.003 / 1.07 | 1.003 / 1.07 |
| default | ComplexF32 | transposed | 1.002 / 1.08 | 1.008 / 1.07 |
| default | ComplexF64 | `A` | 1.002 / 1.12 | 1.005 / 1.33 |
| default | ComplexF64 | transposed | 1.005 / 1.10 | 1.005 / 1.10 |
| AVX-512 | Float32 | `A` | 1.000 / 1.00 | 1.000 / 1.00 |
| AVX-512 | Float64 | `A` | 1.005 / 1.13 | 1.005 / 1.13 |
| AVX-512 | ComplexF32 | `A` | 1.000 / 1.06 | 1.000 / 1.06 |
| AVX-512 | ComplexF32 | transposed | 1.001 / 1.07 | 1.013 / 1.20 |
| AVX-512 | ComplexF64 | `A` | 1.005 / 1.17 | 1.005 / 1.17 |
| AVX-512 | ComplexF64 | transposed | 1.002 / 1.08 | 1.014 / 1.15 |

The right side is unchanged.
