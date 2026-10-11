# M1 reduction and matrix–vector measurements

## Scope

Source identifiers: 207e3e0 and d68a846, with f4b7052 NRM2 controls. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

The tables compare ordinary and realigned reduction loads and NRM2 schedules. Ordinary ASUM loads, short NRM2 dispatch, complete GEMV remainders, and checked workspace arithmetic are current contracts. The source and test files define those contracts; this directory supplies measurements for the recorded implementations.

## Method and limits

Apple M1, Julia 1.12.7, one Julia thread and one BLAS thread, native target, Low Power Mode on, without affinity. Absolute times are medians of per-round minima; ratios are medians of paired round ratios. The focused repeat requests 25 ms per timing. CSV files retain each round.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

ASUM alignment paths, in nanoseconds per call.

| Case, output-independent reduction | 207e3e0 ns | d68a846 ns | Paired ratio |
| --- | ---: | ---: | ---: |
| Float64 asum, n=4096, offset 8 bytes | 541.7 | 804.1 | 1.484 |
| Float64 asum, n=8192, offset 8 bytes | 1063.3 | 1588.0 | 1.493 |
| Float32 asum, n=8192, offset 4 bytes | 547.1 | 803.7 | 1.470 |
| Float32 asum, n=65536, offset 4 bytes | 5058.3 | 6323.0 | 1.250 |

NRM2 on ordinary inputs, in nanoseconds per call.

| Ordinary nrm2 input | f4b7052 ns | Recorded ns | Paired ratio |
| --- | ---: | ---: | ---: |
| Float64, n=4096 | 1770.8 | 1861.1 | 1.051 |
| Float64, n=16384 | 7000.0 | 7354.0 | 1.051 |
| ComplexF64, n=4096 | 3390.6 | 3656.3 | 1.078 |
| ComplexF64, n=16384 | 13479.2 | 14541.5 | 1.079 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [benchmark_common.jl](benchmark_common.jl), [gemv.jl](gemv.jl), [reductions.jl](reductions.jl), [repeat.jl](repeat.jl), [summarize.py](summarize.py).

Data and metadata: [gemv.csv](gemv.csv), [gemv_checks.csv](gemv_checks.csv), [gemv_summary.csv](gemv_summary.csv), [metadata.toml](metadata.toml), [nrm2_historical.csv](nrm2_historical.csv), [reductions.csv](reductions.csv), [reductions_checks.csv](reductions_checks.csv), [reductions_summary.csv](reductions_summary.csv), [repeat.csv](repeat.csv), [repeat_summary.csv](repeat_summary.csv).
