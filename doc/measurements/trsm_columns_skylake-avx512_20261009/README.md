# Columns after the groups of the left trsm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09. Source: the commit that adds this directory; `before_*`
ran at b2c9ab4, the commit before it, and `after_*` on this commit. Julia
1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private
1 MiB L2), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

The unpacked tiles of the left `trsm!`, which also solve the diagonal
blocks of its packed algorithm, take the columns of `B` in groups of `NR`
and then in groups of `NR ÷ 2, NR ÷ 4, ..., 1` columns, each while it fits.
With `NR = 6` the widths are 6, 3 and 1, and 5 columns took 1.9 to 2.3
times as long as 6 in Float32 and Float64; with the tuned `NR = 16`, 15
columns, groups of 8, 4, 2 and 1, took up to 2.2 times as long as 16
(`doc/measurements/sizes_skylake-avx512_20261008`, finding 2). A tile of one
column runs one chain per vector. Does one group of the columns left, by the
tile of their width, do better?

## Algorithm

The columns after the groups of `NR` take one group, by the tile of their
number of columns (`column_groups`). The columns of `B` are solved
independently, so the grouping does not change the operations of any
element, and the bits are those of `Reference`. The tiles of 2 to 5
columns of the default are compiled for both drivers, every form and type:
the package image grew from 110.4 MB to 124.2 MB. The tiles of the profile
of AVX-512, of up to 15 columns, are not in the image, which holds the
default only, and compile on their first use.

## Method

`sweep.jl` times the unpacked algorithms of the left side of the default
and of the profile of AVX-512 (`gemm_profile(T, :avx512)`) for 1 to 20
columns, orders of 96, 16 and 21, each BLAS type, a lower and an upper
triangle with `op(A) = A` and a lower one with `op(A)` transposed. From the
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

The column counts whose columns after the groups of `NR` took more than one
group before took 0.27 to 0.98 of their time, 0.68 on average; the other
counts run the same groups and took 0.91 to 1.12, 1.00 on average, the
noise of the two runs. With `op(A)` transposed in Float32 and an order of
16, 2 columns took 0.27 of the time before, where two groups of one column
each read the rows of `A` one element at a time.
