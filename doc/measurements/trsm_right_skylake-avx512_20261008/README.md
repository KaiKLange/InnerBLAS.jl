# Packing of the right trsm! by the alignment of B, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Source: the commit that adds this directory and the
`unaligned` threshold of `TrsmThreshold`; the timings ran at commit 8b25a8b,
whose unpacked and packed algorithms are those of this commit. Julia 1.13.0
on an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and private 1 MiB
L2), pinned to core 2 with `taskset` on an otherwise idle machine, turbo
off, with a package image of one partition (section 1.5 of the
implementation plan).

## Purpose

The unpacked right `trsm!` reads and writes the columns of `B` as vectors of
rows. In the record of every size
(`doc/measurements/sizes_skylake-avx512_20261008`, finding 6), the default
Float64 with an order of 256 took 1.34 to 1.41 times as long for 481 or 487
rows of `B` as for 488, whose columns start at multiples of 64 bytes, and
the `BySize` of 08d29ea took 1.13 to 1.18 times the time of the faster
algorithm on average for 480 to 560 rows. Its thresholds came from records
whose columns were all a multiple of 64 bytes apart
(`trsm_thresholds_skylake-avx512_20261007`,
`trsm_stride_skylake-avx512_20261007`). When does packing pay for columns
that do not start at a multiple of 64 bytes?

## Method

`sweep.jl` times the unpacked and the packed algorithm of the right side's
`BySize` of the default and of `tuned_profile` for each BLAS type on 200
random shapes per type, algorithm and case: a lower and an upper triangle
with `op(A) = A` and a lower one with `op(A)` transposed, orders of `A` from
1 to 256 and 1 to 4096 rows of `B`, each from a log-uniform distribution. `B`
is a view into a 64-byte aligned buffer: its leading dimension is the number
of rows or, with probability 1/2, an odd multiple of `2^p` bytes for `p`
from log2 of the element size to 14; its first element is the first of the
buffer or, with probability 1/2, one of those of the first 64 bytes. Two
sets, `sample` and `validate`, from different seeds: 9600 shapes, of which
7229 have columns that do not all start at a multiple of 64 bytes. From the
root of a clone at 8b25a8b, built with `JULIA_IMAGE_THREADS=1`:

```sh
taskset -c 2 julia --project=bench sweep.jl sample > sample.tsv
taskset -c 2 julia --project=bench sweep.jl validate > validate.tsv
```

`search.jl` keeps the size and stride thresholds of 08d29ea and searches a
`PackThreshold` of rows of `B`, order of `A` and multiply-adds for the
shapes with columns that do not all start at a multiple of 64 bytes, for the
least geometric mean of the time of the chosen algorithm divided by that of
the faster one, preferring the simplest within 0.001 of the best. It
searches `sample` and scores the result on `validate`, and the other way
round. A group of type, algorithm and flag of `op(A)` takes the threshold of
the search on both sets where both folds gained at least 0.001 on the set
that they did not see; the others keep packing such columns by size and
stride only. `score.jl` scores the choices of the package, `trsm_packs`,
against those of 08d29ea:

```sh
julia search.jl sample.tsv validate.tsv
julia --project=../../.. score.jl sample.tsv validate.tsv
```

## Findings

With columns that do not all start at a multiple of 64 bytes, an order of
`A` of 128 or more and 256 rows or more, the default took 1.16 times as long
unpacked as packed in Float64 at the median, 1.05 in Float32, 1.06 in
ComplexF64 and 1.08 in ComplexF32. The profile of AVX-512 took 0.99 to 1.01
times as long unpacked in Float32, Float64 and ComplexF64 and 1.10 in
ComplexF32.

`TRSM_THRESHOLDS`, right side, `unaligned` (`PackThreshold(rows, cols, k,
work)`, with the rows of `B` as rows and the order of `A` as columns and
`k`), with the mean and largest ratio over both sets before and after, over
all shapes and over those with columns that do not all start at a multiple
of 64 bytes:

| algorithm | type | `op(A)` | `unaligned` | all, before | all, after | unaligned, before | unaligned, after |
|---|---|---|---|---|---|---|---|
| default | Float64 | `A` | 64, 96, 0, 0 | 1.010 / 1.50 | 1.005 / 1.49 | 1.012 / 1.50 | 1.006 / 1.49 |
| default | Float64 | transposed | 8, 128, 0, 0 | 1.017 / 1.49 | 1.007 / 1.37 | 1.022 / 1.49 | 1.009 / 1.37 |
| default | ComplexF64 | `A` | 0, 96, 0, 0 | 1.004 / 1.25 | 1.003 / 1.25 | 1.006 / 1.25 | 1.003 / 1.25 |
| default | ComplexF32 | transposed | 0, 64, 0, 0 | 1.005 / 1.17 | 1.002 / 1.12 | 1.007 / 1.17 | 1.002 / 1.12 |
| AVX-512 | ComplexF32 | transposed | 0, 0, 0, `160^3` | 1.012 / 1.24 | 1.007 / 1.24 | 1.013 / 1.24 | 1.006 / 1.24 |

The other eleven groups take 1.003 to 1.011 of the faster time on average,
as before. On the sizes of finding 6, with an order of 256 and 480 to 560
rows of `B` whose columns are as many elements apart, the default Float64
takes the faster algorithm at every size, where the `BySize` of 08d29ea
took 1.13 to 1.18 times its time on average. There, the default Float32
still took 1.04 to 1.07 and the profile of AVX-512 with complex types and
`op(A) = A` 1.06 to 1.12; on the random shapes, no threshold of these
groups passed the check.

The AVX2 and NEON profiles take the thresholds of the default; they were not
measured. The left side was not measured by alignment: its thresholds come
from shapes whose columns start at every alignment
(`bysize_thresholds_skylake-avx512_20261008`,
`trsm_left_skylake-avx512_20261008`).
