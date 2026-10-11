# Tiles of fewer columns than NR in gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Source: the commit that adds this directory; `before_*`
ran at eff4a3d, the commit before it, and `after_*` on this commit. Julia
1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private
1 MiB L2), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

The unpacked driver of `gemm!` takes the columns after its groups of `NR`
by a tile of `NR` columns over the group before them, which needs
`n >= NR`. A product of fewer columns took them one at a time: each column
read all of `A` again, and each step of a tile of one column waits for the
latency of the previous one. In the record of every size
(`doc/measurements/sizes_skylake-avx512_20261008`, finding 1), 5 columns
took 1.5 to 4.2 times as long as 6 with `NR = 6`. What do tiles of `n`
columns gain, and what do they cost?

## Algorithm

For `n < NR`, the driver takes the tiles of `n` columns (`gemm_narrow!`):
tiles of whole vectors of rows, then, for `A` by columns, the masked tile of
`n` columns, and for `A` by rows the tiles of one column, which need no
tiles of `n` columns for each width of their vectors. The tiles give every
element the operations of the reference kernel, so the bits are unchanged.
With both operands transposed, the driver computes `transpose(C)`, whose
columns are the rows of `C`: the number of rows of `C` chooses these tiles
there.

The tiles of 2 to 5 columns are compiled for every form of the products,
layout, type and edge: 200 more specializations of the tile functions in
the package image, which grew from 91.4 MB to 106.0 MB; `using InnerBLAS`
took about 15 ms longer (the least of 5 to 7 loads: 220 to 225 ms before,
233 to 242 ms after). With tiles of `n` columns also for the rows after the
whole vectors with `A` by rows, it grew to 111.4 MB. A tile of `NR` columns
whose columns after `n` repeat column `n`, which adds one specialization per
form, grew it to 93.8 MB, but took up to 1.6 times as long as single
columns for 3 columns with `A` by columns, since it computes all `NR`
columns.

## Method

`sweep.jl` times the unpacked algorithms of the default and of
`tuned_profile` for 1 to 7 columns, `m = k` of 96, 16 and 21, each BLAS type
and the four pairs of flags. From the root of a clone at each commit, built
with `JULIA_IMAGE_THREADS=1`, two runs each:

```sh
taskset -c 2 julia --project=bench sweep.jl > after_1.tsv
```

`compare.jl` takes the least of the two runs per shape and compares them:

```sh
julia compare.jl
```

## Findings

Time after divided by time before, over the types, algorithms, sizes and
the pairs of flags other than both transposed:

| columns | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| least | 0.81 | 0.50 | 0.35 | 0.28 | 0.25 | 0.96 | 0.96 |
| largest | 1.10 | 0.81 | 0.74 | 0.71 | 0.69 | 1.06 | 1.08 |

One, 6 and 7 columns run the same code as before; their ratios are the
noise of the shortest shapes. With 96 rows, 5 columns took 0.83 to 1.02 of
the time of 6 after, against 1.46 to 4.28 before. The largest ratios to 6
columns left are those of `A` by rows with 21 rows, whose rows after the
whole vectors take the tiles of one column: 5 columns took 1.06 to 1.66
times as long as 6, against 2.18 to 3.27 before.
