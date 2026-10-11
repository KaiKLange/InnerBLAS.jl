# M1 IAMAX recovery experiments

## Scope

Source identifiers: the source base and diff in recovery_metadata.toml. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

The scripts compare scalar, vector-mask, and hybrid recovery of the first maximum. The index must be the first maximum or first NaN for ties and exceptional inputs. Random and increasing inputs exercise different recovery costs. The experiments do not establish a uniform replacement for the current search algorithm. Calibration output is an execution check, not a calibrated throughput claim.

## Method and limits

Apple M1, Julia 1.12.7, Low Power Mode on, without affinity. IAMAX uses one Julia thread and one BLAS thread; calibration uses two Julia threads. Main comparisons use StableRNG seed 20260930 plus vector length. Times are medians of four per-pass medians in microseconds for 65,536 elements, with alternating order and a 25 ms budget per timing.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

IAMAX scalar and vector recovery at 65,536 elements, in microseconds per call.

| Recovery run | Recorded default | Scalar recovery, B=256 | Vector recovery, B=256 |
| --- | ---: | ---: | ---: |
| Float64, random | 22.13 | 14.88 | 14.47 |
| Float64, increasing | 22.17 | 58.33 | 29.27 |
| ComplexF64, random | 64.88 | 38.35 | 38.33 |
| ComplexF64, increasing | 42.00 | 85.74 | 73.65 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [measure.jl](measure.jl), [measure_calibration.jl](measure_calibration.jl), [measure_hybrid.jl](measure_hybrid.jl), [measure_tails.jl](measure_tails.jl), [proto_iamax_recovery.jl](proto_iamax_recovery.jl).

Data and metadata: [calibration.toml](calibration.toml), [hybrid.csv](hybrid.csv), [hybrid_checks.csv](hybrid_checks.csv), [recovery.csv](recovery.csv), [recovery_checks.csv](recovery_checks.csv), [recovery_metadata.toml](recovery_metadata.toml), [tails.csv](tails.csv).
