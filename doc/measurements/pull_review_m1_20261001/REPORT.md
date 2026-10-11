# M1 vector-kernel measurements

## Scope

Source identifiers: f4b7052 and 207e3e0, with isolated NRM2 variants. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

The comparisons cover NRM2 magnitude classes, reduction layouts, IAMAX input order, and elementwise alignment. Use paired rounds and their controls when assessing small differences. The current kernels isolate short NRM2 dispatch and use explicit alignment policies; these records do not measure the current tree.

## Method and limits

Apple M1, Julia 1.12.7, one Julia thread and one BLAS thread, native target, Low Power Mode on, without affinity. Times are nanoseconds per call: medians of four round minima, with ratios computed within each round. Chairmarks requests 12 ms per case after warm-up. The focused update repeat uses six alternating rounds and batches of 16 calls; restoration is outside timing.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

NRM2 time ratios for the named source variants relative to 0f29e79.

| Change, relative to 0f29e79 | Float64 normal | ComplexF64 normal |
| --- | ---: | ---: |
| c08565b, classified groups | 1.047–1.048 | 1.084 |
| 207e3e0, recorded | 1.070–1.071 | 1.107–1.108 |

Vector kernels at 4,096 elements, in nanoseconds per call.

| Kernel and input | Baseline | Candidate | Candidate / baseline |
| --- | ---: | ---: | ---: |
| nrm2 Float64, normal | 1771.5 | 1894.4 | 1.069 |
| nrm2 ComplexF64, normal | 3395.8 | 3755.9 | 1.106 |
| nrm2 Float64, very small components | 7156.2 | 5608.2 | 0.783 |
| nrm2 ComplexF64, very small components | 14020.5 | 11062.5 | 0.789 |
| dotc ComplexF64, contiguous | 2909.7 | 2907.4 | 0.999 |
| dotc Float64, stride 2 | 1746.1 | 1579.8 | 0.904 |
| dotc ComplexF64, stride 2 | 5875.0 | 3991.0 | 0.679 |
| iamax Float64, random | 1400.0 | 1197.0 | 0.855 |
| iamax ComplexF64, random | 2637.5 | 2298.6 | 0.872 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [compare.jl](compare.jl), [nrm2_assembly.jl](nrm2_assembly.jl), [nrm2_isolate.jl](nrm2_isolate.jl), [summarize.py](summarize.py), [updates_repeat.jl](updates_repeat.jl).

Data and metadata: [compare.csv](compare.csv), [compare_checks.csv](compare_checks.csv), [compare_metadata.toml](compare_metadata.toml), [nrm2_isolate.csv](nrm2_isolate.csv), [summary.csv](summary.csv), [updates_repeat.csv](updates_repeat.csv).
