# M1 row-load, remainder, and packing measurements

## Scope

Source identifiers: fbe67a8 and 203d1c7. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

The comparisons isolate row-load blocks, partial-vector masks, and both-transposed packing decisions. Current row panels include scalar complex fallbacks, and partial tiles keep complete vectors unmasked. The current NEON packing table has its own M1 sweep; use the measurement index for that evidence. These timings use the environment captured here, including power-mode constraints.

## Method and limits

Apple M1 with 8 GB RAM, macOS 14.4.1, Julia 1.13.0, one Julia thread and one OpenBLAS thread. The machine is on battery with Low Power Mode on, no affinity, and substantial swap use. Each round uses a 12 ms Chairmarks budget. Times are medians of four round minima; short calls are batched and output restoration is outside timing.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

Geometric means of paired source-comparison time ratios by kernel and execution mode.

| Kernel | Cases | Default, no workspace | Default, workspace | NEON, no workspace | OpenBLAS control |
|---|---:|---:|---:|---:|---:|
| GEMM | 187 | 1.040 | 0.989 | 1.023 | 1.005 |
| SYRK/HERK | 49 | 1.066 | 0.987 | 1.059 | 1.026 |
| TRSM | 32 | 1.049 | 1.044 | 1.033 | 1.018 |

Selected matched cases, in microseconds per call.

| Case and mode | Before (microseconds) | After (microseconds) | Time ratio | Matching OpenBLAS ratio |
|---|---:|---:|---:|---:|
| ComplexF64 GEMM CN, 96×96×96, default | 283.792 | 387.938 | 1.367 | 1.000 |
| ComplexF64 GEMM CN, 32×24×96, default | 23.541 | 32.042 | 1.361 | 1.001 |
| ComplexF64 HERK C, n=5 k=96, default | 1.354 | 2.000 | 1.477 | 1.000 |
| ComplexF32 GEMM NN, 12×8×96, NEON | 2.500 | 3.625 | 1.450 | 1.019 |
| Float64 GEMM TT, 15×262×3, workspace | 2.833 | 3.875 | 1.368 | 1.000 |
| Float64 GEMM TT, 15×505×3, workspace | 5.458 | 7.333 | 1.344 | 0.996 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [allocations.jl](allocations.jl), [benchmark.jl](benchmark.jl), [correctness.jl](correctness.jl), [focused.jl](focused.jl), [focused.sh](focused.sh), [run.sh](run.sh), [summarize.py](summarize.py).

Data and metadata: [after_1.toml](after_1.toml), [after_1.tsv](after_1.tsv), [after_2.toml](after_2.toml), [after_2.tsv](after_2.tsv), [before_1.toml](before_1.toml), [before_1.tsv](before_1.tsv), [before_2.toml](before_2.toml), [before_2.tsv](before_2.tsv), [environment.json](environment.json), [environment_end.json](environment_end.json), [focused_after_1.toml](focused_after_1.toml), [focused_after_1.tsv](focused_after_1.tsv), [focused_after_2.toml](focused_after_2.toml), [focused_after_2.tsv](focused_after_2.tsv), [focused_before_1.toml](focused_before_1.toml), [focused_before_1.tsv](focused_before_1.tsv), [focused_before_2.toml](focused_before_2.toml), [focused_before_2.tsv](focused_before_2.tsv), [focused_ratios.tsv](focused_ratios.tsv), [ratios.tsv](ratios.tsv).
