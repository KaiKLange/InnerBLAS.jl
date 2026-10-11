# Default Float64 thresholds with 32-byte row blocks, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-11. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with a package image of one partition (section 1.5 of the
implementation plan), from a clone at 1fba138 and a depot of its own.

## Purpose

Since 4bb52bd the default Float64 `gemm!` and `syrk!` read the rows of `A`
in blocks of 32 bytes (`Unpacked{8,1,6,1,4}`) instead of whole vectors
(`doc/measurements/gemm_row_blocks_20261010`). The thresholds of `BySize`
for `A` by rows, `a_rows` of `gemm!` and `rank_k_transposed` of `syrk!`,
were chosen with whole vectors. Do they still fit?

## Method

`retime.jl` times the default Float64 shapes of `op(A)*B` (`a_rows`) of the
`gemm` sets and of `op(A)` transposed of the `syrk` sets of
`doc/measurements/bysize_thresholds_skylake-avx512_20261009`, 200 per set:
the unpacked fallback of the default `BySize` with blocks of 32 bytes
(`default`) and with whole vectors (`whole`), and the packed algorithm.
From the root of the clone:

```sh
D=doc/measurements/default_row_blocks_skylake-avx512_20261011
taskset -c 2 julia --project=bench $D/retime.jl gemm_sample.tsv > $D/a_rows_sample.tsv
taskset -c 2 julia --project=bench $D/retime.jl syrk_sample.tsv > $D/syrk_sample.tsv
```

and the same for `validate`. `search.jl` runs the search of the threshold
record for both algorithms against the thresholds at 1fba138, and gives
the time of `BySize` with blocks of 32 bytes divided by that with whole
vectors:

```sh
cd doc/measurements/default_row_blocks_skylake-avx512_20261011
julia search.jl a_rows_sample.tsv a_rows_validate.tsv
julia search.jl syrk_sample.tsv syrk_validate.tsv
```

## Findings

The unpacked fallback with blocks of 32 bytes, time divided by that with
whole vectors, geometric mean and range:

| kernel | shapes under 1 μs | shapes from 1 μs |
|---|---|---|
| `gemm!` `a_rows` | 0.963 (0.47–1.02), 124 | 0.909 (0.68–1.07), 275 |
| `syrk!` transposed | 0.973 (0.26–3.23), 145 | 0.891 (0.75–1.06), 249 |

Below 1 μs single runs vary by up to 3 times in either direction; two
shapes of `syrk!` took more than 1.1 times as long.

The search keeps `a_rows`, `PackThreshold(12, 8, 0, 16^3)`: the searches
on one set did not gain on the other. `rank_k_transposed` changes from
`PackThreshold(32, 0, 4, 32^3)` to `PackThreshold(48, 0, 6, 0)`: 1.007 and
1.009 times the time of the faster algorithm on the set that each search
did not see, against 1.011 and 1.021, and 1.008 over both sets against
1.016. With whole vectors the search kept both thresholds.

`BySize` with blocks of 32 bytes, time divided by that with whole vectors,
over both sets: 0.975 (0.47–1.03) in `gemm!`, and in `syrk!` 0.981 with
the thresholds at 1fba138 and 0.974 with `PackThreshold(48, 0, 6, 0)`.

## Limits

The algorithm with whole vectors was compiled at run time and that with
blocks came from the package image. One machine; the M1 and code for AVX2
were not measured with these shapes.
