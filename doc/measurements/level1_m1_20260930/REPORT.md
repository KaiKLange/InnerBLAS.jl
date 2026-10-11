# M1 level 1 parameter and arithmetic experiments

## Scope

Source identifiers: the source fingerprints and diffs in the metadata files. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

The experiments cover interleaved complex updates, IAMAX recovery, NRM2 group sizes, explicit reduction parameters, and streaming with immediate consumers. Prototype functions are local experimental controls, not public algorithms. The current package uses interleaved complex updates and an indexed/search IAMAX implementation. Defaults require evidence from multiple machines; a prototype timing alone does not justify one.

## Method and limits

Apple M1, Julia 1.12.7, target apple-m1, one Julia thread and one OpenBLAS thread. Low Power Mode is on; no affinity is imposed. StableRNG uses seed 20260930 plus vector length. Allocation, compilation, and output restoration are outside timed calls. Tables report medians of pass minima in microseconds, using four alternating passes for prototypes and six for parameter finalists. Budgets range from 12 to 80 ms; these are warm repeated-call measurements.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

Complex AXPY with interleaved arithmetic.

| Type | Coefficient | Elements | Recorded µs | Prototype µs | Speedup |
|---|---|---:|---:|---:|---:|
| ComplexF32 | real | 4096 | 1.583 | 0.792 | 2.00× |
| ComplexF32 | complex | 4096 | 1.708 | 1.041 | 1.64× |
| ComplexF64 | real | 4096 | 3.230 | 2.688 | 1.20× |
| ComplexF64 | complex | 4096 | 3.500 | 2.750 | 1.27× |
| ComplexF32 | complex | 65536 | 28.291 | 23.855 | 1.19× |
| ComplexF64 | complex | 65536 | 56.916 | 49.083 | 1.16× |

IAMAX compared with OpenBLAS and explicit vector parameters.

| Type | Elements | Recorded µs | OpenBLAS µs | Explicit W4/U2 µs |
|---|---:|---:|---:|---:|
| Float64 | 65536 | 24.875 | 12.750 | — |
| ComplexF64 | 65536 | 41.833 | 22.334 | 40.000 |
| Float64 | 1048576 | 357.563 | 192.459 | — |
| ComplexF64 | 1048576 | 676.125 | 382.771 | 647.146 |

IAMAX scalar-recovery block sizes and input profiles.

| Type/input | Recorded µs | Block 256 µs | Block 1024 µs |
|---|---:|---:|---:|
| Float64 random | 21.958 | 14.771 | 15.625 |
| Float64 increasing | 21.958 | 58.042 | 50.000 |
| Float64 repeated maxima | 21.958 | 13.969 | 12.938 |
| ComplexF64 random | 41.855 | 35.708 | 35.666 |
| ComplexF64 increasing | 41.834 | 85.458 | 81.416 |
| ComplexF64 repeated maxima | 41.855 | 35.041 | 34.291 |

NRM2 group sizes at 65,536 elements.

| Input, 65536 elements | Recorded µs | Group 32 µs | Group 64 µs |
|---|---:|---:|---:|
| Float64 random | 26.791 | 26.125 | 26.292 |
| ComplexF64 random | 53.416 | 52.354 | 52.562 |
| Float64 extreme magnitudes | 63.792 | 84.896 | 72.792 |
| ComplexF64 extreme magnitudes | 95.438 | 126.917 | 166.584 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [anomaly.jl](anomaly.jl), [explore.jl](explore.jl), [focused.jl](focused.jl), [iamax_experiment.jl](iamax_experiment.jl), [implementation.jl](implementation.jl), [implementation_paired.jl](implementation_paired.jl), [proto_axpy.jl](proto_axpy.jl), [proto_iamax.jl](proto_iamax.jl), [proto_nrm2.jl](proto_nrm2.jl), [split_updates_baseline.jl](split_updates_baseline.jl), [summarize.py](summarize.py).

Data and metadata: [anomaly.csv](anomaly.csv), [anomaly_metadata.toml](anomaly_metadata.toml), [baseline.csv](baseline.csv), [baseline_metadata.toml](baseline_metadata.toml), [consumer.csv](consumer.csv), [consumer_checks.csv](consumer_checks.csv), [finalists.csv](finalists.csv), [finalists_checks.csv](finalists_checks.csv), [iamax.csv](iamax.csv), [iamax_boxed_initial.csv](iamax_boxed_initial.csv), [iamax_boxed_initial_checks.csv](iamax_boxed_initial_checks.csv), [iamax_checks.csv](iamax_checks.csv), [implementation_after.csv](implementation_after.csv), [implementation_after_checks.csv](implementation_after_checks.csv), [implementation_after_metadata.toml](implementation_after_metadata.toml), [implementation_before.csv](implementation_before.csv), [implementation_before_checks.csv](implementation_before_checks.csv), [implementation_before_metadata.toml](implementation_before_metadata.toml), [implementation_paired.csv](implementation_paired.csv), [implementation_paired_checks.csv](implementation_paired_checks.csv), [implementation_paired_metadata.json](implementation_paired_metadata.json), [prototypes.csv](prototypes.csv), [prototypes_checks.csv](prototypes_checks.csv), [session_summary.toml](session_summary.toml), [streaming.csv](streaming.csv), [streaming_metadata.toml](streaming_metadata.toml), [sweep.csv](sweep.csv), [sweep_metadata.toml](sweep_metadata.toml).
