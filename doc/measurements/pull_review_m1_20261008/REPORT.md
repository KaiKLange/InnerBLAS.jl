# M1 narrow-tile and compilation measurements

## Scope

Source identifiers: eff4a3d and fbe67a8. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

Narrow column tiles trade additional specializations for fewer passes over operands. Measure package-image size and first-call compilation alongside steady-state time. Small rank-k triangles can favor different tile shapes depending on inner dimension; no single size-independent timing ratio describes them.

## Method and limits

Apple M1 with 8 GB RAM, macOS 14.4.1, Julia 1.12.7, one Julia thread and one BLAS thread, native target. Low Power Mode is on and the machine is on battery, without affinity, with an active desktop and 16.3–19.1 GB swap in use. Kernel ratios are medians of four paired rounds with alternating order. Each round uses the minimum Chairmarks sample from a 12 ms budget; updates are restored outside timed batches. Loading measurements use seven alternating processes.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

First-call compilation and execution time, in seconds.

| First call, all flags | eff4a3d | fbe67a8 | Ratio |
| --- | ---: | ---: | ---: |
| gemm!, Float64, `:neon` | 0.88 s | 1.79 s | 2.03 |
| syrk!, Float64, `:neon` | 0.26 s | 0.75 s | 2.93 |
| trsm!, Float64, `:neon` | 1.41 s | 2.57 s | 1.82 |
| gemm!, ComplexF64, `:neon` | 5.94 s | 8.92 s | 1.50 |
| trsm!, ComplexF64, `:neon` | 5.16 s | 7.56 s | 1.46 |
| trsm!, Float64, `:avx512` | 4.35 s | 13.38 s | 3.08 |
| gemm!, ComplexF64, `:avx512` | 9.21 s | 18.91 s | 2.05 |
| trsm!, ComplexF64, `:avx512` | 10.01 s | 21.80 s | 2.18 |

Geometric means of paired candidate/baseline time ratios over measured types, algorithms, sizes, and flags.

| Change | Candidate code: mean (range) | Unchanged sizes: mean |
| --- | ---: | ---: |
| gemm!, 2 to NR − 1 columns (afa1260) | 0.46–0.71 (0.24–0.83) | 0.96–1.00 |
| syrk!/herk!, small orders, `op(A) = A` (2ddf90d) | 0.36–0.75 | 0.99 |
| syrk!/herk!, small orders, transposed | 0.66–0.90 | 0.95–1.00 |
| left trsm!, changed column counts (fbe67a8) | 0.40–0.65 (0.19–0.89) | 0.95–0.97 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [bits.jl](bits.jl), [common.jl](common.jl), [compile.jl](compile.jl), [focus.jl](focus.jl), [guard.jl](guard.jl), [pairs.jl](pairs.jl), [run.sh](run.sh), [run2.sh](run2.sh), [run3.sh](run3.sh), [summarize.jl](summarize.jl), [thresholds.jl](thresholds.jl).

Data and metadata: [bits_gemm.csv](bits_gemm.csv), [bits_gemm_failures.csv](bits_gemm_failures.csv), [bits_syrk.csv](bits_syrk.csv), [bits_syrk_failures.csv](bits_syrk_failures.csv), [bits_trsm.csv](bits_trsm.csv), [bits_trsm_failures.csv](bits_trsm_failures.csv), [compile.csv](compile.csv), [focus.csv](focus.csv), [focus_before_image.csv](focus_before_image.csv), [focus_v1.csv](focus_v1.csv), [guard_ComplexF32_trsm.csv](guard_ComplexF32_trsm.csv), [guard_run1.csv](guard_run1.csv), [images.csv](images.csv), [load.csv](load.csv), [load3.csv](load3.csv), [metadata.toml](metadata.toml), [narrow.csv](narrow.csv), [narrow_checks.csv](narrow_checks.csv), [syrk.csv](syrk.csv), [syrk_checks.csv](syrk_checks.csv), [thresholds.csv](thresholds.csv), [trsm.csv](trsm.csv), [trsm_checks.csv](trsm_checks.csv).
