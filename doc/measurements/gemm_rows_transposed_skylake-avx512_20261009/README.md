# Blocks of steps from the rows of A in gemm! and syrk!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with package images of one partition (section 1.5 of the
implementation plan). `before_*` and `ratio_before.tsv` ran at 4382a43; the candidate outputs use 02a069e.

## Purpose

With `op(A)` transposed, the tiles of `gemm!` (`op(A)*B`) and of `syrk!`
and `herk!` read the rows of `op(A)`, rows of `A`, from a row panel: one
element per lane and step, at the stride of the columns of `A`. The unpacked
`transpose(A)*B` took 1.9 to 2.0 times the time of `A*B` in Float64 and 3.0
to 3.1 in Float32, and transposed `syrk!` on few rows with a long inner
dimension 3 to 6 times the time of `op(A) = A`, where the packed algorithm
took longer still. The steps of a row of `op(A)` are contiguous in a column
of `A`: does a transpose in registers do better?

## Algorithm

For a row panel, the tile takes blocks of `W` steps: for each vector of the
tile, `W` contiguous elements of each of its rows, transposed in registers
(`transpose_square`) into the vectors of the steps, and then the steps in
order (`gemm_tile_accumulate`, `gemm_tile_block`); the steps after the
blocks load one element at a time. Each element receives the same
operations in the same order, so the bits are those of the reference
kernel. A tile with `rows` loads its last row again in the lanes after it,
as the loads of one element do. One element at a time remains for fewer
than `W` steps, which make no block (up to 1.4 times as long with the
blocks), for a complex tile of several vectors, whose accumulators of parts
fill the registers (up to 1.9 times), and for a complex tile whose rows of a
block exceed 64 bytes (up to 1.6 times, the small triangles of the profile
of AVX-512 in ComplexF32).

## Method

`retime.jl` times the shapes of `op(A)*B` (`a_rows`) of the `gemm` sets
and of `op(A)` transposed of the `syrk` sets of
`doc/measurements/bysize_thresholds_skylake-avx512_20261009`, 200 per type
and algorithm (the default and `gemm_profile(T, :avx512)`), as its
`sweep.jl` does: `BySize` without a workspace (the unpacked fallback) and
the packed algorithm. From the root of a clone at each version:

```sh
taskset -c 2 julia --project=bench doc/measurements/gemm_rows_transposed_skylake-avx512_20261009/retime.jl gemm_sample.tsv > a_rows_sample.tsv
taskset -c 2 julia --project=bench doc/measurements/gemm_rows_transposed_skylake-avx512_20261009/retime.jl syrk_sample.tsv > syrk_sample.tsv
```

and the same for `validate`. `search.jl` runs the search of the threshold
record against the thresholds at 4382a43 (`current.jl`), `effect.jl` gives
the time of `BySize` after divided by before, and `ratio.jl` times
`transpose(A)*B` against `A*B`:

```sh
julia search.jl a_rows_sample.tsv a_rows_validate.tsv
julia search.jl syrk_sample.tsv syrk_validate.tsv
julia effect.jl
taskset -c 2 julia --project=bench doc/measurements/gemm_rows_transposed_skylake-avx512_20261009/ratio.jl > ratio_after.tsv
```

## Findings

`transpose(A)*B` against `A*B`, unpacked default (`ratio_*.tsv`), time of
`transpose(A)*B` divided by that of `A*B` on 96 × 96 × 96, 256 × 256 × 64
and 64 × 64 × 256:

| type | before | after |
|---|---|---|
| Float64 | 1.93–2.01 | 1.22–1.29 |
| Float32 | 2.98–3.11 | 1.35–1.43 |
| ComplexF64 | 1.20–1.24 | 1.00–1.12 |
| ComplexF32 | 0.94–1.05 | 0.84–0.93 |

The unpacked fallback on the shapes of both sets, time after divided by
time before, geometric mean: 0.78 to 0.83 for Float32, 0.85 to 0.91 for
Float64, and 0.92 to 1.01 for the complex types, whose tiles of several
vectors keep the loads of one element. Shapes under 1 μs vary by up to 3
times between single runs of the sweep in either direction, with a median
change of −2 to 2 ns. On shapes from 1 μs, at most 27 of 264 per group took
more than 1.1 times as long, the profile of AVX-512 in Float64 with an inner
dimension of 1 to 3 (up to 1.31 times), which runs the loads of one element
in a function compiled with the blocks; `BySize` packs most of these.

The search selects eight thresholds for larger products:

| algorithm | kernel | type | form | before | after | mean before / after |
|---|---|---|---|---|---|---|
| default | gemm | Float32 | `a_rows` | 6, 0, 0, `16^3` | 6, 12, 0, `12^3` | 1.066 / 1.027 |
| default | gemm | Float64 | `a_rows` | 6, 6, 0, `16^3` | 12, 8, 0, `16^3` | 1.027 / 1.016 |
| AVX-512 | gemm | Float32 | `a_rows` | 12, 3, 0, `16^3` | 12, 12, 0, 0 | 1.061 / 1.023 |
| AVX-512 | gemm | Float64 | `a_rows` | 12, 6, 0, `24^3` | 12, 6, 0, 0 | 1.027 / 1.015 |
| default | syrk | Float32 | transposed | 6, 0, 0, `12^3` | 24, 0, 0, `24^3` | 1.040 / 1.006 |
| default | syrk | Float64 | transposed | 24, 0, 6, 0 | 32, 0, 4, `32^3` | 1.007 / 1.002 |
| AVX-512 | syrk | Float32 | transposed | 0, 0, 3, `32^3` | 64, 0, 3, 0 | 1.059 / 1.005 |
| default | herk | ComplexF64 | transposed | 16, 4, 8, 0 | 24, 0, 4, `24^3` | 1.007 / 1.001 |

The means are those of the time of the chosen algorithm divided by the
faster one over both sets. `BySize` with these thresholds took, against the
code and thresholds before: 0.92 to 0.95 (Float32) and 0.93 to 0.94
(Float64) of the time with the default, 0.89 to 0.93 and 0.94 to 0.95 with the
profile of AVX-512, 0.94 to 0.97 for the default ComplexF64 `herk!`, and
0.97 to 1.01 for the other complex groups.

## Compile costs

`first_calls.tsv` is the output of
`doc/measurements/first_calls_skylake-avx512_20261009/first_calls.jl` with
the code of this record, against that of
`doc/measurements/gemm_both_skylake-avx512_20261009/first_calls.tsv`. The
package image grew from 140.0 MB to 152.6 MB, precompilation from 159 s to
171 s and loading from 257 ms to 265 ms. The first call with the
algorithms of `:avx512` took, for `gemm!`, 32.1 s in Float32 (26.2 s
before) and 21.8 s in Float64 (18.8 s), and for `syrk!` 8.2 s (5.1 s) and
6.1 s (4.6 s); the complex types and `trsm!` took the time before.

## Limits

The rules for the loads of one element at a time come from this machine
only. The left `trsm!` with `op(A)` transposed reads the rows of `A` with
its own tiles, which this record does not change.
