# Rows after the blocks of gemv!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-08. Baseline source: 8b25a8b (`before_*`).
Candidate source: eff4a3d (`after_*`). Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512, 32 KiB L1 and private 1 MiB L2), pinned to core 2 with `taskset` on
an otherwise idle machine, turbo off, with a package image of one partition
(section 1.5 of the implementation plan).

## Purpose

The `'N'` form of the vectorized `gemv!` computes blocks of `U` vectors of
`W` rows, each a pass over all columns, and took the rows after them in
blocks of `U ÷ 2, ..., 1` vectors and then vectors of halving width, each
another pass. In the record of every size
(`doc/measurements/sizes_skylake-avx512_20261008`, finding 5), 7 rows took
2.2 to 2.8 times as long as 8 and 23 rows 1.8 to 2.2 times as long as 24.
Does one pass with a masked vector for the rows after the whole vectors
remove that, with the same bits?

## Algorithm

On a unit-stride matrix, the rows left after the blocks of `U` vectors that
the narrower blocks and vectors would take in more than one pass, other than
whole vectors, take one pass over the columns (`gemv_n_rest_call!`): the
whole vectors left and a masked vector of the rows after them, or, without
whole vectors, a vector of the least width of `W, W ÷ 2, ..., 1` that holds
them. Each element still collects its terms in the order of the columns
from zero, so the bits are those of `Reference`. Rows that the old path
takes in one pass, whole vectors and 1, 2, 4, ... rows, keep it: through
the call, which is not inlined, they took 4 to 9 ns longer. Inlined, the
pass changed the register allocation of the other loops of the kernel: with
AVX-512 code for the Xeon, the block loop of Float32 then read the stack in
every iteration (`dev/asm.jl`). With the call, the loops of the kernel
access the stack as before with code for the Xeon, Haswell and Zen 4,
except one loop of the column form of Float64 for Zen 4, which accesses it
4 times per iteration instead of 3. The loops of the pass have no stack
accesses, except the complex pass of one whole vector and a masked one with
AVX2 code, which has 3, as the method that it replaces had.

## Method

`sweep.jl` times the default `gemv!` with `'N'` for every number of rows
from 1 to 160 with 96 and 16 columns and from 480 to 560 with 256 columns,
for each BLAS type, with `β = 0` and `β = 0.5`. From the root of a clone at
each commit, built with `JULIA_IMAGE_THREADS=1`, two runs each:

```sh
taskset -c 2 julia --project=bench sweep.jl > before_1.tsv
```

`compare.jl` takes the least of the two runs per size and compares:

```sh
julia compare.jl
```

## Findings

Time after divided by time before, as the geometric mean over the rows of
each range, and the largest ratio of the time of a size to the least time
of the next 32 sizes, with `β = 0`:

| type | columns | after / before | over whole vectors | largest ratio before | after |
|---|---|---|---|---|---|
| Float64 | 96 | 0.803 | 0.998 | 4.13 | 2.02 |
| Float64 | 16 | 0.869 | 1.017 | 2.40 | 1.44 |
| Float32 | 96 | 0.632 | 1.021 | 5.06 | 1.87 |
| Float32 | 16 | 0.787 | 1.011 | 2.48 | 1.39 |
| ComplexF64 | 96 | 0.832 | 0.934 | 2.98 | 1.40 |
| ComplexF64 | 16 | 0.893 | 0.978 | 2.32 | 1.25 |
| ComplexF32 | 96 | 0.706 | 0.938 | 4.03 | 1.39 |
| ComplexF32 | 16 | 0.758 | 0.951 | 2.93 | 1.19 |

With 96 columns, 7 rows took 0.44 (Float64) and 0.46 (Float32) of the time
before and 0.36 for both complex types, and 63 rows 0.25 to 0.69. `β = 0.5`
gives the same picture. From 480 to 560 rows with 256 columns, the means
are 0.949 to 0.997. Sizes that run the same code differ by up to 1.38 times
between the two runs before, so single ratios near 1 are noise.

The largest ratios left, about 2 for real types with 96 columns, are
columns that do not start at multiples of 64 bytes (finding 6 of the record
of every size): 159 rows of Float64 took 1566 ns and 160 rows 776 ns (1821
and 778 before), with the same number of passes. With 159 rows the columns
are 1272 bytes apart, and the vectors of 7 columns in 8 span two cache
lines. `aligned.jl` times the same rows as views of matrices of 160 and 64
rows:

```
159 rows, leading dimension 159: 1577 ns
159 rows, leading dimension 160: 778 ns
160 rows, leading dimension 160: 786 ns
63 rows, leading dimension 63: 573 ns
63 rows, leading dimension 64: 331 ns
```
