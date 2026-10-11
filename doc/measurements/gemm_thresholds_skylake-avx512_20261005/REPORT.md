# Thresholds of BySize by form of the unpacked driver, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-05. Source: the commit that adds this directory and
`pack_thresholds`. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512), pinned to core 6 with `taskset` on an otherwise idle machine.

## Purpose

`BySize` packed a product with one threshold for every pair of flags: at
least 64 rows along the tiles, 16 of the other dimensions and `64^3`
multiply-adds, measured with `A*B`
(`doc/measurements/gemm_bysize_skylake-avx512_20261004`). The unpacked
driver has three forms, which read `A` differently: by columns as vectors
(`op(A) = A`), by rows one element at a time (`op(A)` transposed,
`op(B) = B`), and with both operands transposed, where it computes
`transpose(C)` and its tiles run down the columns of `C`. In that record,
packing was faster for most of the shapes that the one threshold left to
the unpacked driver with the last two forms.

## Method

`validate.jl` times, for each BLAS type, the flags NN and NT (`A` by
columns), TN (`A` by rows), TT (both transposed), and for complex types also
CN and CC, the default algorithm without a workspace, which runs the
unpacked driver on blocks of 256 steps, and `BySize` with thresholds 0 and a
workspace, which runs the packed driver, on a grid of rows along the tiles,
columns across and `k` around the thresholds: 1760 cases. Both give the same
bits. It records whether the one threshold and the defaults of this commit
pack each case. The command, from the repository root, was:

```sh
taskset -c 6 julia --project=bench doc/measurements/gemm_thresholds_skylake-avx512_20261005/validate.jl \
    > doc/measurements/gemm_thresholds_skylake-avx512_20261005/validate.tsv
```

## Thresholds

A search of every combination of the grid's values, minimizing the mean
time of the chosen driver relative to the faster one, gave:

- `a_columns`: the one threshold, 64 rows, 16 columns, `k = 16` and `64^3`
  multiply-adds; the best combination of the grid was within 0.2% of it.
- `a_rows`: 16 rows, 4 columns and `k = 8`. The unpacked driver reads the
  rows of `A` one element at a time, so packing pays early.
- `both`: 32 rows, `k = 2`, and as many columns as the rows of a packed
  micro-panel, 8 for Float64, 16 for Float32, 4 for ComplexF64 and 8 for
  ComplexF32 with the default tiles. With fewer, the micro-panels of
  `op(A)` are mostly empty: one limit of 8 columns for every type left
  Float32 up to 2.4 times as slow.

The smallest columns and `k` are the smallest values of the grid, so the
defaults do not pack a shape smaller than any measured.

## Results

Time of the chosen driver divided by the time of the faster one, over the
cases of each form and type (1 is the best choice for every case):

| form | type | one threshold: mean | worst | per form: mean | worst |
|---|---|---|---|---|---|
| a_columns | Float64 | 1.014 | 1.17 | 1.014 | 1.17 |
| a_columns | Float32 | 1.010 | 1.35 | 1.010 | 1.35 |
| a_columns | ComplexF64 | 1.007 | 1.14 | 1.007 | 1.14 |
| a_columns | ComplexF32 | 1.021 | 1.19 | 1.021 | 1.19 |
| a_rows | Float64 | 1.235 | 1.91 | 1.024 | 1.40 |
| a_rows | Float32 | 1.319 | 3.25 | 1.014 | 1.41 |
| a_rows | ComplexF64 | 1.152 | 1.60 | 1.022 | 1.34 |
| a_rows | ComplexF32 | 1.032 | 1.30 | 1.025 | 1.40 |
| both | Float64 | 1.270 | 1.92 | 1.016 | 1.35 |
| both | Float32 | 1.389 | 2.57 | 1.000 | 1.00 |
| both | ComplexF64 | 1.259 | 2.07 | 1.003 | 1.11 |
| both | ComplexF32 | 1.296 | 1.96 | 1.000 | 1.00 |

The thresholds were chosen on an earlier run of this grid; this run, with
the final defaults, repeats the result. On the shapes of the earlier record,
which this grid does not repeat (squares from 8 to 1024, one dimension
small and the others 512, and corners of two small dimensions; 148 cases per
form), the same thresholds give a mean of 1.005 for `a_rows` and `both`,
against 1.266 and 1.152 with the one threshold, and 1.022 for `a_columns`
with either.
