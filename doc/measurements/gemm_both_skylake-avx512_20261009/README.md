# The store of transpose(C) in gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with package images of one partition (section 1.5 of the
implementation plan). `before_*` ran at 78c7ca7; `both_*` uses the transposed-store candidate at 96a99cb.

## Purpose

With both operands transposed, the unpacked driver of `gemm!` computes
`transpose(C) = B*A` and stored each element of the tile into the rows of
`C` one at a time. With the default tile, the unpacked `transpose(A) *
transpose(B)` took 2.5 times as long as `A*B` for 96 × 96 × 1 in Float64 and
5.8 times in Float32, and 1.5 and 2.1 times for 16 × 16 × 16, where packing
took longer still; the thresholds of `both` took 1.015 to 1.054 times the
time of the faster algorithm on average
(`doc/measurements/bysize_thresholds_skylake-avx512_20261009`). The NR
elements of a row of the tile are contiguous in a column of `C`: does a
transpose in registers, with vector stores of the rows, do better?

## Algorithm

The tile transposes blocks of P × P lanes, P = min(W, nextpow2(NR)), with
`transpose_square`, and stores each row of the block under a mask of the
elements that it keeps (`row_store!`, `transposed_store!`). A complex tile
with real `α` and `β`, whose operations are those of each part, interleaves
the parts of each column and transposes elements of two lanes. Each element
receives the operations of the store of one element at a time, so the bits
are those of the reference kernel. The store of one element at a time
remains for complex `α` or `β`, whose operations combine the parts, and
where the transpose costs more than it saves (below).

## Method

`retime.jl` times the shapes of `op(A)*op(B)` of the sets `sample` and
`validate` of the threshold record, 200 per type and algorithm (the default
and `gemm_profile(T, :avx512)`), as its `sweep.jl` does: `BySize` without a
workspace (the unpacked fallback) and the packed algorithm, `α = 1` and
`β = 0` of the element type; and the unpacked fallback with real scalars.
From the root of a clone at each version:

```sh
taskset -c 2 julia --project=bench doc/measurements/gemm_both_skylake-avx512_20261009/retime.jl gemm_sample.tsv > both_sample.tsv
```

`search.jl` runs the search of the threshold record on the groups of `both`
against the baseline thresholds (`both.jl`), and `effect.jl`
gives the time of `BySize` with those thresholds, after divided by before:

```sh
julia search.jl both_sample.tsv both_validate.tsv
julia effect.jl
```

## Findings

The unpacked fallback, time after divided by time before over both sets,
geometric mean, range, and the shapes of 400 that took more than 1.1 times
as long:

| type | algorithm | scalars of `T` | real scalars | above 1.1 |
|---|---|---|---|---|
| Float32 | default | 0.853 (0.49–1.58) | | 13 |
| Float32 | AVX-512 | 0.776 (0.26–1.16) | | 2 |
| Float64 | default | 0.925 (0.57–1.14) | | 5 |
| Float64 | AVX-512 | 0.833 (0.28–1.24) | | 6 |
| ComplexF32 | default | 0.991 (0.77–1.14) | 0.883 (0.61–1.15) | 3 |
| ComplexF32 | AVX-512 | 1.021 (0.90–1.44) | 0.907 (0.56–1.16) | 6 |
| ComplexF64 | default | 0.983 (0.79–1.18) | 0.980 (0.75–1.21) | 5 |
| ComplexF64 | AVX-512 | 1.002 (0.84–1.11) | 0.946 (0.47–1.32) | 21 |

For a complex type, the scalars of `T` keep the store of one element at a
time; their ratios, 0.98 to 1.02, show the variation of the same code
between images. The column "above 1.1" counts the real scalars of complex
types. The packed algorithm took 0.97 to 1.01 of its time.

The store of one element at a time remains where the transpose cost more:

- rows of parts of fewer than 32 bytes, `P sizeof(real(T)) < 32`, which the
  tiles of fewer columns than `NR` of products with 1 to 4 rows of `C` have:
  the transposed store took 2.5 to 5 times as long with rows of 4 to 16
  bytes, and 0.35 to 0.8 of the time with 32 and 64;
- a complex tile with P < 8 of W > P lanes: 1.6 to 1.7 times as long for
  ComplexF64 with the tile of the profile and 3 or 4 rows of `C`;
- fewer than P / 2 rows or columns of the tile to store: up to 1.35 times as
  long with 1 to 3 columns of Float64 `C`, and 1.18 times for the last tile
  of a row that stores one column.

With the baseline thresholds, `BySize` took 0.95 (Float32), 0.96
to 0.99 (Float64), 0.91 (AVX-512 Float32) and 0.88 to 0.89 (AVX-512 Float64) of its time
before; the complex types, with scalars of `T`, 0.97 to 1.03. The search
kept every threshold of `both` except the default Float64, which changed
from `PackThreshold(32, 8, 1, 0)` to `PackThreshold(32, 16, 0, 0)`, from
1.023 to 1.015 of the faster time over both sets. The groups took 1.011 to
1.051 of the faster time on average: no threshold fits the few columns of
`C` with a large inner dimension, where the packed algorithm copies long
panels, and the small products, where it pays.

## Compile costs

`first_calls.tsv` is the output of
`doc/measurements/first_calls_skylake-avx512_20261009/first_calls.jl` with
the code of this record, against its `after.tsv` at 78c7ca7. The store
compiles in every tile of the form, with the store of one element at a time
for the cases above: the package image grew from 126.1 MB to 140.0 MB,
precompilation from 151 s to 159 s and loading from 245 ms to 256 ms. The
first call of `gemm!` with the algorithms of `:avx512` took 26.2 s in
Float32 (13.9 s before), 18.8 s in Float64 (11.6), 37.0 s in ComplexF32
(25.8) and 25.1 s in ComplexF64 (22.0); `syrk!`, `herk!` and `trsm!` took
the time before.

## Limits

The ComplexF64 tile of the profile with real scalars took up to 1.32 times
as long on 21 of 400 shapes. The rules for the store of one element at a
time come from this machine only.
