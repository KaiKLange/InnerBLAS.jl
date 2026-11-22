# Shapes that run the wide tile in `gemm!` without an algorithm

The times of the default tile and of the wide tile of `gemm!` without an
algorithm (`InnerBLAS.PLAIN_WIDE_TILE`) over a grid of dimensions and
flags, the rule fitted to them, and the rule on a second measurement
(`bench/plain_calls.jl grid`, [harness](../README.md), "Calls without an
algorithm").

## Scope and method

The host is a Xeon W-2145 (Skylake-SP, AVX-512, 8 cores) running Linux 6.8
and Julia 1.13.4, governor `performance`, turbo off. Each case is a product
with dense operands, `α = 1`, `β = 0`, an explicit algorithm and a
workspace: `Fast()` for the default tile and `Fast` with the profile of the
`:avx512` register file for the wide tile. The dimensions `m`, `n` and `k`
each take the values 1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 96 and 200, and
the flags `NN`, `TN`, `NT` and `TT`: 8,788 cases per element type. A time
is the least of 5 batches of about 1 ms. The four element types ran at
once, each process pinned to one core (`taskset -c 4` to `7`), on an
otherwise idle machine.

Two measurements are in `2026-11-22_plain_shapes_runs.tar.gz`: `fit_*.tsv`
at `aa4635a`, to which the rule was fitted, and `grid_*.tsv` on the package
image of the commit of this report, whose kernels are the same and which
states the choice of the rule in `takes_wide`. The tables below are from
the second one. The loss of a rule in a case is the time of the tile that
it selects over that of the faster tile.

A ratio within about 5% between the tiles of one case is not resolved
([placement](2026-11-20_placement.md)).

## The dimension that decides

The earlier rule ran the wide tile where the columns of the output exceed
64 bytes, for every flag. The medians of the time of the wide tile over
the default tile in the first measurement, by the dimension that separates
the cases:

- `op(A) = A` (`NN`, `NT`): `m`. The wide tile takes 0.41 to 0.81 of the
  time where the columns exceed 64 bytes and 0.89 to 1.11 times below.
- Both transposed (`TT`): `n`. It takes 0.50 to 0.93 of the time where the
  rows of the output exceed 64 bytes (1.08 times for ComplexF32 at 24
  columns) and 0.97 to 1.36 times below.
- `op(A)` transposed alone (`TN`): `m`, from columns of 128 bytes (0.55 to
  0.97, and 1.11 for Float32 at 96 rows); at 65 to 127 bytes the default
  tile is as fast or faster (1.01 to 1.04). A Float32 product with fewer
  than 12 columns and at least 96 rows takes 1.8 times as long with the
  wide tile in the median, and up to 3.5 times.

## The rule

The wide tile runs for `m s > 64` with `op(A) = A`, for `n s > 64` with
both operands transposed, and for `m s ≥ 128` with a transposed `A` alone,
for Float32 with `n ≥ 12`; `s` is the size of an element in bytes.

| Element type | Flags | Earlier rule, mean loss | Cases over 1.15 | Rule, mean loss | Largest | Cases over 1.15 |
| --- | --- | --- | --- | --- | --- | --- |
| Float32 | NN | 1.006 | 10 | 1.006 | 1.29 | 10 |
| Float32 | NT | 1.008 | 14 | 1.008 | 1.96 | 14 |
| Float32 | TN | 1.062 | 203 | 1.018 | 1.95 | 82 |
| Float32 | TT | 1.068 | 317 | 1.027 | 1.94 | 31 |
| Float64 | NN | 1.006 | 5 | 1.006 | 1.29 | 5 |
| Float64 | NT | 1.004 | 6 | 1.004 | 1.72 | 6 |
| Float64 | TN | 1.021 | 108 | 1.019 | 1.76 | 109 |
| Float64 | TT | 1.102 | 521 | 1.021 | 1.68 | 83 |
| ComplexF32 | NN | 1.009 | 54 | 1.009 | 1.22 | 54 |
| ComplexF32 | NT | 1.005 | 3 | 1.005 | 1.17 | 3 |
| ComplexF32 | TN | 1.013 | 77 | 1.006 | 1.90 | 31 |
| ComplexF32 | TT | 1.208 | 869 | 1.070 | 2.72 | 322 |
| ComplexF64 | NN | 1.003 | 6 | 1.003 | 1.23 | 6 |
| ComplexF64 | NT | 1.004 | 8 | 1.004 | 1.24 | 8 |
| ComplexF64 | TN | 1.010 | 54 | 1.005 | 1.46 | 16 |
| ComplexF64 | TT | 1.125 | 506 | 1.003 | 1.29 | 7 |

Each of the 16 rows has 2,197 cases. Over all 35,152 cases the geometric
mean of the loss falls from 1.039 to 1.013, and the cases that take more
than 1.15 times the time of the faster tile from 2,761 to 787.

## Losses that remain

Of the 787 cases over 1.15, 320 are ComplexF32 products with both operands
transposed that run the wide tile, up to 2.72 times at an inner dimension
of 1; there the faster tile changes with the inner dimension and with `m`.
The others: Float64 `TN` with the wide tile (92, to 1.76 at an inner
dimension of at most 6 and 12 to 16 columns), Float64 `TT` with the default
tile (60), ComplexF32 `NN` with the default tile (54, outputs of at most 8
rows and inner dimensions 1 and 2), and Float32 `TN` (82).

## After the refit of the packing thresholds

The packing thresholds of both profiles changed after this measurement
([refit](2026-11-22_gemm_thresholds.md)). A third run of the grid on the
new tables (`refit/grid_*.tsv`, at `e9f9cd7`) gives the same picture, with
a mean loss of 1.014 over all cases, except for ComplexF32 with both
operands transposed (1.088): there the wide tile takes 1.1 to 2.3 times as
long in the median at inner dimensions below 8 for outputs of fewer than
96 rows. The rule therefore runs the wide tile for ComplexF32 products
with both operands transposed from an inner dimension of 8
(`transposed_inner`). That condition lowers the loss of the family on this
run from 1.088 to 1.030 and on the second measurement from 1.070 to 1.036;
for the other types it raises the loss. With it, on the third run:

| Element type | Flags | Mean loss | Largest | Cases over 1.15 |
| --- | --- | --- | --- | --- |
| Float32 | NN | 1.010 | 1.30 | 11 |
| Float32 | NT | 1.004 | 1.41 | 6 |
| Float32 | TN | 1.013 | 2.05 | 57 |
| Float32 | TT | 1.017 | 2.36 | 59 |
| Float64 | NN | 1.008 | 1.33 | 12 |
| Float64 | NT | 1.003 | 1.39 | 1 |
| Float64 | TN | 1.018 | 1.73 | 101 |
| Float64 | TT | 1.028 | 1.52 | 105 |
| ComplexF32 | NN | 1.006 | 1.19 | 5 |
| ComplexF32 | NT | 1.004 | 1.14 | 0 |
| ComplexF32 | TN | 1.007 | 1.88 | 33 |
| ComplexF32 | TT | 1.030 | 2.07 | 154 |
| ComplexF64 | NN | 1.004 | 1.18 | 5 |
| ComplexF64 | NT | 1.003 | 1.26 | 5 |
| ComplexF64 | TN | 1.004 | 1.48 | 19 |
| ComplexF64 | TT | 1.005 | 1.27 | 14 |

Over the 35,152 cases the mean loss is 1.010, and 587 cases take more than
1.15 times the time of the faster tile. The rows of the ComplexF32 `TT`
family apply the condition to the times of this run; the choice column of
its files states the rule without it.

## Limits

- One CPU, one package image and one process per element type. The rule is
  not measured on Zen 4, Zen 5, an AVX-512 CPU with one FMA unit or an AVX2
  CPU, where the process keeps the default tile unless the timed product
  selects the wide one.
- Dense operands, `β = 0` and one caller.
- The grid has 13 values per dimension; the thresholds of the rule lie
  between two of them (16 and 24 for the 64 bytes of Float32, 8 and 12 for
  Float64 and ComplexF32, 4 and 6 for ComplexF64).
