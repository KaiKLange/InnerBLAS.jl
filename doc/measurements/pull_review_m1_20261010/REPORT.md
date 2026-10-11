# M1 GEMM row-load and edge comparisons

## Scope

Source identifiers: 4382a43, 203d1c7, and e367781. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

The paired measurements compare scalar and whole-vector row loads, complete vectors within partial tiles, and one both-transposed packing shape. Whole-vector real row blocks are not uniformly faster on M1. Current profiles expose precision-specific row-load settings; the separate every-KB sweep gives the corresponding block-size evidence.

## Method and limits

Apple M1 with 8 GB RAM, Julia 1.13.0, one Julia thread and one OpenBLAS thread, on AC power with Low Power Mode off. The tables use a same-process comparison of warmed source modules, with six rounds alternating source and case order. Times are medians of round minima in microseconds; ratios are medians of within-round ratios and need not equal ratios of displayed times. Separate package-image runs are retained as controls. Output restoration is outside timing.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

Three matched GEMM cases, in microseconds per call.

| Case | 203d1c7 | e367781 | Paired ratio | Conclusion |
|---|---:|---:|---:|---|
| Default ComplexF64 CN, 96×96×96 | 241.687 | 176.854 | 0.732 | Scalar row-load variant |
| NEON ComplexF32 NN, 9×24×96 | 6.4795 | 4.7500 | 0.736 | Unmasked full-vector variant |
| Float64 TT with workspace, 15×262×3 | 2.458 | 2.500 | 1.014 | Same packing decision |

Real GEMM with scalar and whole-vector row loads, in microseconds per call.

| Type | m×n×k | TN scalar row loads, 4382a43 (µs) | TN at e367781 (µs) | Paired block/scalar ratio | NN at e367781 (µs) | Recorded TN/NN |
|---|---|---:|---:|---:|---:|---:|
| Float64 | 96×96×96 | 51.291 | 67.875 | 1.311 | 44.125 | 1.538 |
| Float64 | 64×64×256 | 63.375 | 80.813 | 1.277 | 55.812 | 1.448 |
| Float32 | 96×96×96 | 32.208 | 41.875 | 1.294 | 22.083 | 1.896 |
| Float32 | 64×64×256 | 43.292 | 51.792 | 1.195 | 29.271 | 1.769 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [analyze.py](analyze.py), [analyze_paired.py](analyze_paired.py), [benchmark.jl](benchmark.jl), [correctness.jl](correctness.jl), [paired.jl](paired.jl), [paired.sh](paired.sh), [repeat.sh](repeat.sh), [run.sh](run.sh).

Data and metadata: [after_1.toml](after_1.toml), [after_1.tsv](after_1.tsv), [after_2.toml](after_2.toml), [after_2.tsv](after_2.tsv), [after_3.toml](after_3.toml), [after_3.tsv](after_3.tsv), [before_1.toml](before_1.toml), [before_1.tsv](before_1.tsv), [before_2.toml](before_2.toml), [before_2.tsv](before_2.tsv), [before_3.toml](before_3.toml), [before_3.tsv](before_3.tsv), [comparisons.tsv](comparisons.tsv), [control_passes.tsv](control_passes.tsv), [environment.json](environment.json), [environment_end.json](environment_end.json), [paired.toml](paired.toml), [paired.tsv](paired.tsv), [paired_summary.tsv](paired_summary.tsv), [preblocks_1.toml](preblocks_1.toml), [preblocks_1.tsv](preblocks_1.tsv), [preblocks_2.toml](preblocks_2.toml), [preblocks_2.tsv](preblocks_2.tsv), [preblocks_3.toml](preblocks_3.toml), [preblocks_3.tsv](preblocks_3.tsv), [real_rows.tsv](real_rows.tsv), [validation.json](validation.json).
