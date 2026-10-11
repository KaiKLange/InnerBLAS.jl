# Small triangles of syrk! and herk!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Source: the commit that adds this directory; `before_*`
ran at afa1260, the commit before it, and `after_*` on this commit. Julia
1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private
1 MiB L2), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

The unpacked driver of `syrk!` and `herk!` computes a triangle of order
`n < max(W, NR)`, where its tiles of whole vectors and `NR` columns do not
fit, column by column: each column reads all of the inner dimension again.
In the record of every size (`doc/measurements/sizes_skylake-avx512_20261008`,
finding 1), a real triangle of 15 took up to 2.9 times as long as one of 16
in Float32. Do tiles of one vector of rows and up to `NR` columns, which
store only the elements of the triangle, do better?

## Algorithm

A small triangle takes groups of `NR` columns and then a group of the
columns left, with the tiles of `gemm!` of that many columns
(`rank_k_small!`); each group covers its rows of the triangle in pieces of
`W` rows by tiles that store only the elements of the triangle
(`gemm_tile_lanes!`). For `n < W`, the tile loads the `n` rows of a column
panel by masks, and from a row panel, for `op(A)` transposed, loads row `n`
again in the lanes after them. Each element receives the operations of the
reference kernel, so the bits are unchanged.

A row panel is read one element at a time, and its tile loads `W` elements
per step whatever `n`. With this path for every small triangle, 1 row of
Float32 took 7.4 times as long as the columns and only 9 or 10 rows took
less; Float64 took less from 5 rows with the default tile and from 3 with
the profile of AVX-512, complex types from 3 rows with `W` of 4 and 8 and
from 4 or 5 with `W = 16`. A row panel therefore takes the tiles for more
than `W / 2` rows of a real type and for at least 3 and more than `W / 4`
rows of a complex type, and the columns otherwise (`small_tiles`). One
element takes the columns with either panel, which took up to 15 ns less
than the tiles. The path is a call, not inlined: inlined, its code added 4
to 12 ns to triangles of 1 to 4 rows on every path. The package image grew
from 106.0 MB to 110.4 MB.

## Method

`sweep.jl` times the unpacked algorithms of the default and of the profile
of AVX-512 (`gemm_profile(T, :avx512)`) for orders 1 to 20, inner dimensions
96 and 16, both triangles and both flags of `op(A)`, for each BLAS type. The
profile is the one of the table, not `tuned_profile`, which times the tiles
of `GEMM_TILES` in each process, so that its algorithm can differ between
runs: in a first sweep with it, the tuned Float32 orders from 16 took 1.1 to
2.1 times as long in one run before as in the other. From the
root of a clone at each commit, built with `JULIA_IMAGE_THREADS=1`, two runs
each:

```sh
taskset -c 2 julia --project=bench sweep.jl > after_1.tsv
```

`compare.jl` takes the least of the two runs per shape and compares:

```sh
julia --project=../../.. compare.jl
```

## Findings

Time after divided by time before over the orders below `max(W, NR)`, both
triangles, both algorithms and both inner dimensions:

| type | `op(A) = A`: mean | range | transposed: mean | range |
|---|---|---|---|---|
| Float64 | 0.58 | 0.27–1.33 | 0.81 | 0.31–1.12 |
| Float32 | 0.49 | 0.25–1.06 | 0.88 | 0.61–1.06 |
| ComplexF64 | 0.65 | 0.38–1.15 | 0.62 | 0.26–1.04 |
| ComplexF32 | 0.59 | 0.38–1.09 | 0.58 | 0.29–1.05 |

The means are geometric. Over all small triangles the mean is 0.64; the
larger orders took 0.91 to 1.07 of their time before. The ratios above 1
are triangles of 1 to 3 rows with an inner dimension of 16, by 3 to 14 ns:
the 2 × 2 Float64 triangle took 57 ns against 43. With `op(A) = A` and an
inner dimension of 96, the order below `max(W, NR)` took 0.49 to 0.90 of
the time of `max(W, NR)` after, against 0.88 to 2.18 before.

## Limits

The rules of `small_tiles` come from this Xeon only. With `op(A) = A`, the
5 × 5 ComplexF64 triangle with an inner dimension of 16 gained least here,
0.96 to 0.98 of the time before, against 0.82 to 0.88 transposed; on an
Apple M1 it took 1.30 times as long as before. `sweep.jl` repeats the
measurement on another machine.
