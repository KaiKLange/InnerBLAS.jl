# Thresholds of the BySize algorithms of trsm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-07. Source: the commit that adds this directory and
`TRSM_THRESHOLDS`; the sweep ran at commit 1c961a9. Julia 1.13.0 on an
Intel Xeon W-2145 (Skylake-SP, AVX-512, private 1 MiB L2), pinned to core 2
with `taskset` on an otherwise idle machine, turbo off, with a package image
of one partition (section 1.5 of the implementation plan).

## Purpose

`BySize` ran the packed algorithm of `trsm!` for an order of `A` above `kc`,
for `op(A)` transposed on the left for a real type from an order of 16, and
for more than `256^3` multiply-adds, whatever the element type, side, flag
of `op(A)` and tiles; commit 1c961a9 added a threshold for the left side of
the AVX-512 profiles. Where does packing pay, by type, algorithm, side and
flag of `op(A)`?

## Method

`sweep.jl` times, for the default algorithm and the profile of
`tuned_profile` of each BLAS type, the unpacked and the packed algorithm of
each side's `BySize`, which give the same bits, for `op(A) = A` forward and
backward on the left, `op(A) = A` and transposed on the right, and for
complex types `op(A)` conjugated and transposed on the left, on orders of
`A` of 16, 32, 64, 96, 128, 192 and 256 and 16, 64, 200, 256, 1000, 1024 and
4096 columns (left) or rows (right) of `B`: 1764 shapes. From the root of a
clone at 1c961a9, built with `JULIA_IMAGE_THREADS=1`:

```sh
taskset -c 2 julia --project=bench sweep.jl Float64,ComplexF64,Float32,ComplexF32 default > sweep_default.tsv
taskset -c 2 julia --project=bench sweep.jl Float64,ComplexF64,Float32,ComplexF32 tuned > sweep_tuned.tsv
```

`score.jl` scores candidate thresholds on these records: for each group of
type, algorithm, side and flag of `op(A)`, the time of the choice divided
by that of the faster algorithm, as the geometric mean and the largest
ratio over the group's shapes. The thresholds were chosen from a search of
every combination of the grid's values with the same score, preferring
simple ones. `validate.jl` then times shapes between those of the grid
(orders 48, 80, 160 and 224, and 100, 500, 2048 and 3000 rows or columns)
with the thresholds of this commit, and `score.jl validate.tsv` compares
their choices with those of 1c961a9.

## Thresholds

`TRSM_THRESHOLDS`: `TRSM_PACK_THRESHOLD`, more than `256^3` multiply-adds,
except:

| algorithm | type | side | `op(A)` | packs from | grid: before | grid: selected |
|---|---|---|---|---|---|---|
| default | ComplexF32 | left | transposed | 128 columns | 1.045 / 1.14 | 1.001 / 1.02 |
| default | ComplexF64 | left | transposed | never below `kc` | 1.019 / 1.18 | 1.010 / 1.16 |
| default | complex | right | both | 256 rows, order 64 | 1.022–1.051 / 1.86 | 1.002–1.008 / 1.10 |
| AVX-512 | Float32 | left | `A` | never below `kc` | 1.064 / 1.70 | 1.000 / 1.00 |
| AVX-512 | Float64 | left | `A` | order 128, 128 columns | 1.015 / 1.23 | 1.003 / 1.10 |
| AVX-512 | ComplexF32 | left | `A` | never below `kc` | 1.040 / 1.39 | 1.000 / 1.00 |
| AVX-512 | ComplexF64 | left | `A` | order 192, `160^3` multiply-adds | 1.010 / 1.40 | 1.002 / 1.15 |
| AVX-512 | ComplexF32 | left | transposed | order 96, 128 columns | 1.025 / 1.29 | 1.000 / 1.01 |
| AVX-512 | ComplexF64 | left | transposed | order 64, 128 columns | 1.039 / 1.36 | 1.000 / 1.00 |

The ratios are mean / worst, and "before" is the rule of 1c961a9. The other
groups keep `TRSM_PACK_THRESHOLD`, which was within 1.015 of the faster
algorithm on the grid. The AVX2 and NEON profiles take the left thresholds
of the default and `TRSM_PACK_THRESHOLD` on the right; they were not
measured.

## Validation

On the shapes of `validate.jl`, the choice of this commit against that of
1c961a9, mean / worst:

| algorithm | type | side | `op(A)` | 1c961a9 | selected |
|---|---|---|---|---|---|
| default | ComplexF32 | left | transposed | 1.058 / 1.15 | 1.012 / 1.07 |
| default | ComplexF64 | left | transposed | 1.050 / 1.21 | 1.007 / 1.04 |
| default | ComplexF32 | right | `A`, transposed | 1.023, 1.020 / 1.14 | 1.008, 1.007 / 1.07 |
| default | ComplexF64 | right | `A`, transposed | 1.057, 1.076 / 2.12 | 1.006, 1.035 / 1.44 |
| AVX-512 | Float32 | left | `A` | 1.143 / 1.86 | 1.000 / 1.00 |
| AVX-512 | Float64 | left | `A` | 1.019 / 1.24 | 1.003 / 1.06 |
| AVX-512 | ComplexF32 | left | `A` | 1.077 / 1.60 | 1.000 / 1.00 |
| AVX-512 | ComplexF64 | left | `A` | 1.006 / 1.10 | 1.008 / 1.08 |
| AVX-512 | ComplexF32 | left | transposed | 1.043 / 1.29 | 1.027 / 1.25 |
| AVX-512 | ComplexF64 | left | transposed | 1.050 / 1.19 | 1.023 / 1.12 |

The other groups are unchanged. On the right side, which keeps
`TRSM_PACK_THRESHOLD` for real types and the profiles, the choice took 1.012
to 1.070 of the faster algorithm's time on average and up to 1.49 times as
long: with 2048 rows of `B` packing took 0.67 to 0.79 of the time where the
threshold does not pack, and with 3000 rows 1.08 to 1.28 where it packs.
The gain of packing on the right comes from rows a power of two apart, which
the unpacked tiles read from cache sets that conflict; the 4096 rows of the
grid hid the loss with other numbers of rows. A choice by the stride of `B`
rather than its size would fit that better.
