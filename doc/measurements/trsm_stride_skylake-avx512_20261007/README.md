# Packing of trsm! by the stride of B, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-07. Source: the commit that adds this directory and
`TrsmThreshold`; the timings ran at commit 8fb4eff, whose algorithms are
those of this commit. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512, 32 KiB L1 and private 1 MiB L2), pinned to core 2 with `taskset` on
an otherwise idle machine, turbo off, with a package image of one partition
(section 1.5 of the implementation plan).

## Purpose

At commit 8fb4eff, the `BySize` algorithms of `trsm!` chose between their
unpacked and packed algorithm by the size of `B` only
(`doc/measurements/trsm_thresholds_skylake-avx512_20261007`). On shapes
between the points of that record, the right side took up to 1.49 times as
long as the faster algorithm: packing paid for 2048 rows of `B` and lost for
3000. How does the stride of the columns of `B` decide?

## Method

`sweep.jl` times, for the default algorithm and the profile of
`tuned_profile` of each BLAS type, the unpacked and the packed algorithm of
each side's `BySize`, which give the same bits, with `B` the first rows of a
larger array whose columns are an odd multiple of 2^p bytes apart, for p of
6, 8, 10, 11, 12, 13 and 14: `op(A) = A` and transposed on the right,
`op(A) = A` and, for complex types, conjugated and transposed on the left,
orders of `A` of 16, 32, 64, 96, 128, 192 and 256, and 100, 500, 1000 and
3000 rows (right) or columns (left) of `B`; 5488 shapes. From the root of a
clone at 8fb4eff, built with `JULIA_IMAGE_THREADS=1`:

```sh
taskset -c 2 julia --project=bench sweep.jl Float64,ComplexF64,Float32,ComplexF32 default > sweep_default.tsv
taskset -c 2 julia --project=bench sweep.jl Float64,ComplexF64,Float32,ComplexF32 tuned > sweep_tuned.tsv
taskset -c 2 julia --project=bench validate.jl > validate.tsv
```

`validate.jl` times shapes between those of the sweep: orders of 48, 80, 160
and 224, and 100, 640, 1000, 2048, 3000 and 4096 rows or columns, with `B`
an array of its own and with its columns the next multiple of 4096 bytes
apart; 1216 shapes, with strides up to 2^16 bytes. The rules were chosen
from searches over both records, and `score.jl` scores the choices of this
commit and of 8fb4eff on them: for each group of type, algorithm, side and
flag of `op(A)`, the time of the choice divided by that of the faster
algorithm, as the geometric mean and the largest ratio over the group's
shapes:

```sh
julia --project score.jl sweep_*.tsv
julia --project score.jl validate.tsv
```

## Findings

On the right, the unpacked tiles read the columns of a block of rows of `B`
again for each group of columns that they solve, and the packed algorithm
solves the same tiles on a copy of the block whose columns are not a power
of two apart. Packing pays when the columns of `B` are a large power of two
times an odd number of bytes apart, and more so for a larger power and a
larger order of `A`: in the sweep, the default took 0.37 to 1.20 of the
unpacked time packed for real types with columns a multiple of 4096 bytes
apart and orders from 96, and 0.92 to 1.45 with columns an odd multiple of
64 or 256 bytes apart. Columns 2^p bytes apart fall into a part of the
cache sets that shrinks as p grows: the 1 MiB L2 has 16 ways and 1024 sets
of 64 bytes, and for p up to 16 the lines at one offset of such columns
fall into 2^(16 - p) sets, which hold 2^20 / 2^p of them; the columns of an
order of `A` of k overflow them once k 2^p exceeds 1 MiB, and those of the
32 KiB L1 once it exceeds 32 KiB. A rule on this product, the span, fit
both records better than one on a minimum stride with a minimum order: on
the validation shapes, whose strides reach 2^16 bytes, a minimum stride of
4096 bytes with an order of 96 took up to 1.74 times as long in Float64,
where packing took 0.57 of the time for an order of 80 and columns 2^15
bytes apart.

On the left the stride matters little: the rules by span that the searches
found pack from an order of 96 (64 for ComplexF64 with `op(A)` transposed)
whatever the stride, which is a matter of the size thresholds; the left side
keeps those of 8fb4eff. With `op(A)` transposed, the tuned ComplexF32 and
ComplexF64 took 1.017 to 1.022 of the faster time on average, and Float32
with the default 1.021 to 1.031, where never packing took 1.000.

## Thresholds

`TRSM_THRESHOLDS`, right side, for both flags of `op(A)`: a span of the
stride of `B` (`TrsmThreshold`) and a minimum order of `A`.

| algorithm | type | packs by stride from | by size |
|---|---|---|---|
| default | Float32 | span 1 MiB, order 64 | never |
| default | Float64 | span 512 KiB, order 64 | never |
| default | complex | span 64 KiB, order 48 | 256 rows, order 64 |
| AVX-512 | real | span 1.5 MiB, order 96 | never |
| AVX-512 | complex | span 1 MiB | never |

The AVX2 and NEON profiles take the thresholds of the default; they were not
measured.

## Scores

Right side, mean / worst, this commit against 8fb4eff:

| algorithm | type | `op(A)` | sweep | sweep 8fb4eff | validation | validation 8fb4eff |
|---|---|---|---|---|---|---|
| default | Float32 | `A` | 1.008 / 1.20 | 1.043 / 2.55 | 1.007 / 1.16 | 1.038 / 1.18 |
| default | Float32 | transposed | 1.004 / 1.10 | 1.050 / 2.17 | 1.007 / 1.21 | 1.065 / 1.39 |
| default | Float64 | `A` | 1.007 / 1.20 | 1.037 / 2.67 | 1.004 / 1.05 | 1.026 / 1.24 |
| default | Float64 | transposed | 1.006 / 1.22 | 1.025 / 1.72 | 1.007 / 1.06 | 1.029 / 1.24 |
| default | ComplexF32 | `A` | 1.002 / 1.11 | 1.019 / 1.63 | 1.002 / 1.05 | 1.018 / 1.15 |
| default | ComplexF32 | transposed | 1.001 / 1.05 | 1.014 / 1.55 | 1.001 / 1.03 | 1.014 / 1.10 |
| default | ComplexF64 | `A` | 1.004 / 1.10 | 1.027 / 1.89 | 1.001 / 1.04 | 1.028 / 1.20 |
| default | ComplexF64 | transposed | 1.007 / 1.11 | 1.018 / 1.95 | 1.005 / 1.06 | 1.024 / 1.16 |
| AVX-512 | Float32 | `A` | 1.006 / 1.24 | 1.069 / 2.05 | 1.001 / 1.05 | 1.062 / 1.28 |
| AVX-512 | Float32 | transposed | 1.006 / 1.25 | 1.071 / 1.90 | 1.014 / 1.27 | 1.077 / 1.33 |
| AVX-512 | Float64 | `A` | 1.008 / 1.31 | 1.047 / 1.69 | 1.005 / 1.13 | 1.044 / 1.33 |
| AVX-512 | Float64 | transposed | 1.011 / 1.29 | 1.050 / 1.50 | 1.005 / 1.08 | 1.054 / 1.36 |
| AVX-512 | ComplexF32 | `A` | 1.003 / 1.13 | 1.023 / 1.63 | 1.003 / 1.04 | 1.014 / 1.18 |
| AVX-512 | ComplexF32 | transposed | 1.002 / 1.12 | 1.026 / 1.62 | 1.002 / 1.03 | 1.018 / 1.14 |
| AVX-512 | ComplexF64 | `A` | 1.003 / 1.09 | 1.024 / 1.46 | 1.002 / 1.07 | 1.024 / 1.17 |
| AVX-512 | ComplexF64 | transposed | 1.006 / 1.11 | 1.029 / 1.24 | 1.003 / 1.07 | 1.034 / 1.33 |

The left side is unchanged.
