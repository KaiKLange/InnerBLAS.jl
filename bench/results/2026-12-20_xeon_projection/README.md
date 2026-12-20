# AArch64 GEMM choices on a Xeon W-2145

The M1 records of [December 19](../2026-12-19_m1_projection_driver/README.md)
and [December 20](../2026-12-20_m1_tall_update/README.md) added four choices
that apply on AArch64 only: a four-column tile for the last columns of a
six-column packed schedule, a streaming complex rank-one product, real
products of 2,048 to 4,096 rows without packing, and the tall Float64 update
that packs A during its first tile. This record measures them on x86-64 with
the full package image.

- The public calls on x86-64 did not change. Across 240 cases the new tree
  took 0.998 of the time of the tree before the changes.
- With the four conditions enabled on x86-64, the complex rank-one stream
  took 0.29 to 0.37 of the default time. The exact edge and the unpacked real
  products took 0.82 to 0.92. The four-column Float64 rank-one update took
  0.84 to 0.87.
- The tall Float64 update with its two-lane vectors took 1.9 to 2.6 times
  the default time. The same kernel with eight-lane vectors and 40 rows per
  tile took 0.65 to 0.86 of the default time with one caller, which is 0.9
  to 1.3 times the time of OpenBLAS.
- An exact tile took less time than the padded six-column tile for every
  column remainder, 0.81 to 0.95, with full and with partial row vectors.

## Trees and method

Three source trees were built with the full precompile workload, one build
each, in private depots:

| Tree | Source |
|:--|:--|
| `base` | `4ee38281`, before the AArch64 changes |
| `new` | `b423f08d` |
| `forced` | `b423f08d` with `Sys.ARCH === :aarch64` replaced by `true` in the four new conditions of `src/fast_level3.jl` and `src/level3/gemm/packed.jl` |

| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |
|:--|--:|--:|--:|
| base | 16:50 | 9.57 | 662,818,368 |
| new | 16:50 | 9.60 | 662,959,536 |
| forced | 16:39 | 9.56 | 663,849,272 |

The library of `new` is 141,168 bytes (0.02%) larger than that of `base`.
Three or four builds ran at the same time, so the build times are upper
limits and do not compare the trees.

Each timing process ran the [December 19 study](../2026-12-19_m1_projection/study.jl)
or the [December 20 study](../2026-12-20_m1_tall_update/study.jl) unchanged:
numerical and allocation checks, four warmup rounds and 11 measured rounds
in a new random method order per round. A process had two threads on two
physical cores (`taskset -c 2,3`), no address randomization and one thread in
the library. Two callers time the slower completion of each round. Times are
medians of the 11 rounds. A ratio within one process is the median of the 11
paired ratios.

The comparison of trees needs separate processes. Each tree ran twice, in
both orders and with different inputs, and a tree's time is the geometric
mean of its two process medians. Between `base` and `new`, whose sources
differ only in AArch64 branches, single cases differed by 0.86 to 1.31, and
220 of 240 by less than 5%. A repeat of the same call inside a process
stayed within 2% in 947 of 960 comparisons. Cross-tree ratios near one are
therefore not resolved by this record; the remainder, tall-update and
wide-vector comparisons are paired within a process.

## Public calls on x86-64

Geometric means of the ratios of Fast times over the cases of each group of
the December 19 study:

| Group | Cases | new / base | forced / base |
|:--|--:|--:|--:|
| edge | 48 | 1.004 | 0.844 |
| focus | 48 | 0.991 | 0.726 |
| mirror | 8 | 0.973 | 0.883 |
| projection | 8 | 1.002 | 1.063 |
| pullback | 8 | 0.983 | 0.893 |
| triple | 8 | 1.006 | 0.957 |
| weighted | 8 | 1.004 | 0.902 |
| width | 104 | 0.999 | 0.984 |

The 32 width cases with 12, 18, 24 or 48 columns fill every six-column tile.
Their mean ratio was 0.995 for `new` and 0.989 for `forced`: the exact edge
does not change full tiles.

## The AArch64 rules enabled on x86-64

Isolated products with 16 output columns, one caller and scalars of the
matrix type. Default is the Fast call of `base` and `new`. The MKL column
comes from one process of the `forced` tree.

| Type | Rows | Inner steps | Default (µs) | AArch64 rules (µs) | OpenBLAS (µs) | MKL (µs) | Rules / default |
|:--|--:|--:|--:|--:|--:|--:|--:|
| ComplexF32 | 4,096 | 1 | 85.7 | 27.5 | 21.3 | 12.9 | 0.32 |
| ComplexF32 | 4,096 | 32 | 320.1 | 289.8 | 225.6 | 140.8 | 0.91 |
| ComplexF32 | 16,384 | 1 | 383.0 | 111.0 | 112.3 | 85.3 | 0.29 |
| ComplexF32 | 16,384 | 32 | 1,328.3 | 1,195.2 | 917.0 | 574.3 | 0.90 |
| ComplexF64 | 4,096 | 1 | 175.4 | 64.6 | 51.3 | 40.9 | 0.37 |
| ComplexF64 | 4,096 | 32 | 658.2 | 603.5 | 368.0 | 279.9 | 0.92 |
| ComplexF64 | 16,384 | 1 | 695.4 | 253.6 | 238.7 | 172.6 | 0.36 |
| ComplexF64 | 16,384 | 32 | 3,111.8 | 2,645.9 | 1,655.8 | 1,698.5 | 0.85 |
| Float32 | 4,096 | 1 | 7.9 | 8.1 | 7.7 | 4.2 | 1.03 |
| Float32 | 4,096 | 32 | 60.8 | 49.6 | 86.7 | 30.4 | 0.82 |
| Float32 | 16,384 | 1 | 45.7 | 48.3 | 44.7 | 39.5 | 1.06 |
| Float32 | 16,384 | 32 | 303.0 | 263.0 | 375.4 | 196.3 | 0.87 |
| Float64 | 4,096 | 1 | 16.4 | 16.1 | 16.2 | 12.7 | 0.99 |
| Float64 | 4,096 | 32 | 140.0 | 119.5 | 102.8 | 75.4 | 0.85 |
| Float64 | 16,384 | 1 | 99.4 | 86.3 | 101.3 | 84.1 | 0.87 |
| Float64 | 16,384 | 32 | 602.2 | 1,132.5 | 429.5 | 419.6 | 1.88 |

The rule that applies differs by row. Complex products with one inner step
take the rank-one stream. Real products of 4,096 rows and 32 steps run
without packing. The other products of 32 steps gain from the four-column
edge alone, except Float64 at 16,384 rows, which takes the tall update.
Float64 with one step at 16,384 rows takes the four-column stream. The
Float32 rows with one step and the Float64 row with one step at 4,096 rows
have no rule and show the process variation.

Complete projections of the December 19 study, which reset the output,
gather coefficients, copy one panel and apply two 32-step products and a
rank-one update:

| Type | Rows | Callers | Default (µs) | AArch64 rules (µs) | OpenBLAS (µs) | MKL (µs) | Rules / default |
|:--|--:|--:|--:|--:|--:|--:|--:|
| ComplexF64 | 4,096 | 1 | 1,714 | 1,491 | 1,045 | 857 | 0.87 |
| ComplexF64 | 4,096 | 2 | 1,868 | 1,651 | 1,188 | 1,134 | 0.88 |
| ComplexF64 | 16,384 | 1 | 9,403 | 7,864 | 5,540 | 5,868 | 0.84 |
| ComplexF64 | 16,384 | 2 | 10,081 | 8,521 | 6,032 | 7,377 | 0.85 |
| Float64 | 4,096 | 1 | 395 | 335 | 324 | 267 | 0.85 |
| Float64 | 4,096 | 2 | 430 | 363 | 341 | 290 | 0.84 |
| Float64 | 16,384 | 1 | 2,107 | 3,967 | 1,664 | 2,111 | 1.88 |
| Float64 | 16,384 | 2 | 2,648 | 5,926 | 2,105 | 3,330 | 2.24 |

The default Float64 projection takes 1.22 to 1.27 times the time of
OpenBLAS, and the ComplexF64 projection 1.57 to 1.70 times.

## The tall Float64 update

The December 20 grid covers 8,192 to 24,576 rows, 16 columns and zero or
three elements of padding. Within each process of the `forced` tree, the
explicit default schedule is compared with the library and with the AArch64
kernel. Geometric means over rows and padding, two processes for OpenBLAS
and one for MKL:

| Library | Callers | Inner steps | Default / library | AArch64 kernel / default |
|:--|--:|--:|--:|--:|
| OpenBLAS | 1 | 1 | 1.01 | 0.84 |
| OpenBLAS | 1 | 24 | 1.29 | 2.04 |
| OpenBLAS | 1 | 32 | 1.31 | 2.02 |
| OpenBLAS | 1 | 39 | 1.35 | 2.06 |
| OpenBLAS | 1 | 48 | 1.32 | 2.11 |
| OpenBLAS | 2 | 1 | 1.02 | 0.87 |
| OpenBLAS | 2 | 24 | 1.25 | 2.54 |
| OpenBLAS | 2 | 32 | 1.28 | 2.60 |
| OpenBLAS | 2 | 39 | 1.50 | 2.27 |
| OpenBLAS | 2 | 48 | 1.51 | 2.35 |
| MKL | 1 | 1 | 1.18 | 0.84 |
| MKL | 1 | 24 | 1.40 | 1.96 |
| MKL | 1 | 32 | 1.40 | 2.06 |
| MKL | 1 | 39 | 1.34 | 2.03 |
| MKL | 1 | 48 | 1.37 | 2.06 |
| MKL | 2 | 1 | 1.16 | 0.87 |
| MKL | 2 | 24 | 1.10 | 2.53 |
| MKL | 2 | 32 | 1.06 | 2.63 |
| MKL | 2 | 39 | 1.19 | 2.28 |
| MKL | 2 | 48 | 1.25 | 2.27 |

The kernel in `src/level3/gemm/tall_update.jl` uses 20 accumulators of two
lanes, which fill the NEON registers. On AVX-512 the same accumulators hold
a quarter of a register each. [proto.jl](proto.jl) writes the kernel with
the vector width, the row vectors per tile and the columns per group as
parameters. Every shape keeps one fused sum from zero per element and gives
the bits of the default schedule. The script compiles these kernels in the
timing process; they are not in the package.

Time relative to the default Fast call of `base` in the same process, means
of the two paddings and two processes, one caller unless stated:

| Inner steps | Rows | Default (µs) | OpenBLAS | MKL | 2 lanes, 10 rows | 8 lanes, 16 rows | 8 lanes, 24 rows | 8 lanes, 40 rows | 40 rows, two callers |
|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| 24 | 4,096 | 105 | 0.74 | 0.56 | 1.55 | 0.66 | 0.68 | 0.66 | 0.65 |
| 24 | 8,192 | 228 | 0.67 | 0.56 | 1.45 | 0.63 | 0.62 | 0.65 | 0.70 |
| 24 | 16,384 | 470 | 0.69 | 0.65 | 1.86 | 0.84 | 0.75 | 0.70 | 0.95 |
| 24 | 24,576 | 760 | 0.70 | 0.82 | 2.27 | 1.02 | 0.90 | 0.83 | 1.02 |
| 32 | 4,096 | 140 | 0.73 | 0.54 | 1.82 | 0.68 | 0.69 | 0.65 | 0.65 |
| 32 | 8,192 | 296 | 0.69 | 0.56 | 1.75 | 0.70 | 0.65 | 0.65 | 0.72 |
| 32 | 16,384 | 604 | 0.69 | 0.61 | 2.02 | 0.89 | 0.80 | 0.74 | 0.96 |
| 32 | 24,576 | 945 | 0.72 | 0.86 | 2.29 | 1.06 | 0.94 | 0.86 | 0.99 |
| 48 | 4,096 | 195 | 0.77 | 0.56 | 1.90 | 0.71 | 0.72 | 0.68 | 0.69 |
| 48 | 8,192 | 405 | 0.73 | 0.57 | 1.85 | 0.73 | 0.68 | 0.68 | 0.80 |
| 48 | 16,384 | 963 | 0.65 | 0.68 | 2.11 | 0.92 | 0.83 | 0.77 | 0.79 |
| 48 | 24,576 | 1,666 | 0.63 | 0.72 | 2.40 | 0.98 | 0.89 | 0.83 | 0.78 |

Five row vectors of eight lanes with four columns per group keep the 20
accumulators of the AArch64 kernel and were the fastest shape: 0.72 of the
default time on average over this grid, against 0.76 for three row vectors,
0.81 for two, 0.85 to 0.90 for eight columns per group and 1.12 for four
lanes. With two callers from 16,384 rows and at most 32 inner steps the mean
gain is within 5%, and single padded cases of 24,576 rows lost up to 7%.

The rank-one stream of four columns, relative to the default call:

| Rows | Default (µs) | OpenBLAS | MKL | 4 lanes | 8 lanes | 8 lanes, two callers |
|--:|--:|--:|--:|--:|--:|--:|
| 4,096 | 16.4 | 1.07 | 0.64 | 0.63 | 0.54 | 0.55 |
| 8,192 | 45.8 | 1.01 | 0.81 | 0.78 | 0.76 | 0.80 |
| 16,384 | 99.1 | 1.06 | 0.82 | 0.82 | 0.81 | 0.86 |
| 24,576 | 151.9 | 1.07 | 0.81 | 0.83 | 0.82 | 0.85 |

## Column remainders and partial rows

[remainder.jl](remainder.jl) runs the packed schedule for stored A and
adjoint B with 13 to 17 columns and 32 inner steps. The last column group
then holds one to five columns. The padded form runs the six-column tile on
it and stores the existing columns. The exact form runs a tile of the
remainder. The row counts are 4,096 and 4,096 plus one vector less one row,
so that the last row vector is full or partial. Both forms give the bits of
the packed default. Time of the exact form relative to the padded form:
median and range over two row counts, one and two callers and two processes.

| Type | 1 column | 2 columns | 3 columns | 4 columns | 5 columns |
|:--|--:|--:|--:|--:|--:|
| Float64 | 0.85 (0.63–0.88) | 0.88 (0.86–0.91) | 0.88 (0.87–0.91) | 0.83 (0.80–0.94) | 0.94 (0.91–0.96) |
| ComplexF64 | 0.81 (0.80–0.82) | 0.84 (0.83–0.86) | 0.86 (0.82–0.87) | 0.90 (0.89–0.92) | 0.94 (0.93–0.96) |
| Float32 | 0.84 (0.59–0.89) | 0.88 (0.87–0.90) | 0.89 (0.69–0.93) | 0.93 (0.92–0.94) | 0.93 (0.93–0.94) |
| ComplexF32 | 0.82 (0.81–0.82) | 0.84 (0.84–0.85) | 0.87 (0.87–0.88) | 0.91 (0.90–0.92) | 0.95 (0.94–0.95) |

A repeat of the padded form stayed within 0.980 to 1.012 over the 160
cases. The partial row counts gave the same ratios as the full ones. The
ratios below 0.7 are single cases in which the padded form was slow in one
process.

## Checks and limits

The two test items of `test/gemm_projection_tests.jl` passed against the
`forced` image, where the calls reach the four-column edge, the complex
stream and the tall kernels, and against the `new` image. The
[driver sweep](../2026-12-19_m1_projection_driver/check.jl) matched in all
6,156 comparisons with the `forced` image. Every timed method passed the
checks of the studies: agreement with the library result within the
size-scaled tolerance, equal bits where a study requires them, and no
allocation after warmup.

The FMA calibration stayed between 29.50 and 29.52 GF/s over all 21
processes. The copy calibration ranged from 25.6 to 27.1 GB/s.

The record has one machine, one build per tree and two processes per
comparison, and one process for each MKL column. The MKL columns of the
product and projection tables compare different processes. The enabled
rules keep the AArch64 conditions and vector widths: the complex stream
uses 32-byte vectors, and the thresholds are those measured on the M1. The
wide-vector kernels cover 16 columns with coefficients −1 and 1 and have no
selection rule. The record does not measure the generic x86-64 target or
AVX2.

## Reproduction

The machine is a Xeon W-2145 (8 cores, AVX-512) with turbo disabled and the
performance governor, Linux 6.8 with transparent huge pages enabled, Julia
1.13.4 with its OpenBLAS 0.3.30, and MKL 2025.2.0 from the `bench`
environment. From the repository root at the commit that adds this record,
with the root and `bench` environments instantiated:

```sh
out=$(mktemp -d)
sh bench/results/2026-12-20_xeon_projection/run.sh "$out"
```

[run.sh](run.sh) builds the three trees, then runs the 21 timing processes
one at a time. The CSV files and logs go to `$out`. The `records` branch
holds those of this record under the same directory: `dev/records.sh fetch
bench/results/2026-12-20_xeon_projection` writes them beside the scripts,
and `python3 bench/results/2026-12-20_xeon_projection/summarize.py` prints
the tables above from them. The archived logs name the output directory
`OUT` and the checkout `REPOSITORY`. The archived build logs come from a
build command that also printed the image path and its CPU targets.
