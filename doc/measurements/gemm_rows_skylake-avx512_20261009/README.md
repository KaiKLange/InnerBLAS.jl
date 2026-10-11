# Rows after the tiles of R vectors in gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09. Source: the commit that adds this directory; `before_*`
ran at fbe67a8, the commit before it, and `after_*` on this commit. Julia
1.13.0 on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private
1 MiB L2), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

The register tiles of `gemm!` take `R` vectors of `W` rows; the tiles of
the profile of AVX-512 have `R` of 2 to 4. The rows after the last tile of
`R` vectors took tiles of `R ÷ 2, ..., 1` vectors as many as fit and then
a masked tile of one vector, each a pass over `B`: 31 rows took 1.4 to 1.8
times as long as 32 unpacked and 1.2 to 1.3 times packed
(`doc/measurements/sizes_skylake-avx512_20261008`, finding 3). Does one
tile of as many vectors as the rows need, masked to them, do better?

## Algorithm

With `A` by columns, and in the micro-panels of the packed algorithm, the
rows after the tiles of `R` vectors take one tile of `cld(rows, W)`
vectors (`gemm_row_edge!`, `gemm_row_last!`): masked to the rows
(`gemm_tile_edge!`, `gemm_tile_lanes!`), whose row count counts the
rows of all vectors of a tile, and unmasked for whole vectors. With `A` by
rows, whose rows a mask cannot load together, the rows keep the tiles of
fewer vectors and halving width. Each element receives the operations of
the reference kernel, so the bits are unchanged. The default tile has one
vector, so its path is the same; the package image grew from 124.2 MB to
125.4 MB.

## Method

`sweep.jl` times the unpacked and the packed algorithm of the default and of
the profile of AVX-512 (`gemm_profile(T, :avx512)`) for 1 to 100 rows, 96
columns and an inner dimension of 96, each BLAS type and the four pairs of
flags. From the root of a clone at each commit, built with
`JULIA_IMAGE_THREADS=1`, two runs each:

```sh
taskset -c 2 julia --project=bench sweep.jl > after_1.tsv
```

`compare.jl` takes the least of the two runs per shape and compares:

```sh
julia compare.jl
```

## Findings

Time after divided by time before, geometric mean over 1 to 100 rows, and
the largest ratio of the time of a number of rows to the least time of the
next 32, before and after, for the profile of AVX-512:

| type | variant | `A` by columns | inversion | `A` by rows | inversion |
|---|---|---|---|---|---|
| Float64 | unpacked | 0.83 to 0.87 | 1.69–1.84 → 1.32–1.39 | 0.97 | 1.63 → 1.70 |
| Float32 | unpacked | 0.85 to 0.88 | 1.54–1.60 → 1.31 | 0.97 | 1.58 → 1.69 |
| ComplexF64 | unpacked | 0.93 to 0.96 | 1.37–1.38 → 1.16–1.21 | 1.00 | 2.21 → 2.24 |
| ComplexF32 | unpacked | 0.94 to 0.95 | 1.36–1.43 → 1.18 | 1.01 | 2.26 → 2.27 |
| Float64 | packed | 0.94 | 1.32–1.38 → 1.19–1.23 | | |
| Float32 | packed | 0.95 | 1.39–1.42 → 1.31–1.32 | | |
| ComplexF64 | packed | 0.97 to 0.98 | 1.21–1.25 → 1.16–1.18 | | |
| ComplexF32 | packed | 0.97 | 1.26–1.29 → 1.22–1.25 | | |

The packed algorithm packs `A` for every pair of flags; its rows are those
of a micro-panel. With both operands transposed, the driver computes
`transpose(C)`, whose rows are the 96 columns, the same for every row of
`C`; these groups took 0.98 to 1.00 of the time before unpacked. Masked
also for whole vectors, the tuned Float32 took 1.12 times as long there,
where the tile stores into the rows of `C` one element at a time; the tile
is unmasked for whole vectors.

The default algorithm took 0.95 to 1.01 of the time before, except
ComplexF32 with the packed algorithm and with `op(A)` conjugated and
transposed unpacked: 1.05 to 1.06 at every number of rows, where the two
runs before differed by up to 1.04 for the same code. `check.jl` times these
for 64 and 33 rows in a process of its own, in each clone in turn, three
times: unpacked and packed, after and before, within 1% of each other (for
64 rows with `op(A)` transposed, 74.1 to 74.5 μs unpacked against 74.1 to
74.2, and 58.1 to 58.6 μs packed against 58.1 to 58.3). The difference of
the sweep does not come from this change.
