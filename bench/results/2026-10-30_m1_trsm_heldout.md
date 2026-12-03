# M1 right-side TRSM held-out measurements, 2026-10-30

The NEON profile improves all twelve held-out Float64 right-side solve cases.
Portable unpacked remains a candidate for ComplexF64, with smaller gains and
some effectively unchanged cases. These are explicit algorithm choices;
portable defaults are unchanged. The separate
[caller/layout report](2026-10-30_m1_trsm_callers.md) records that validation
and its remaining calibration gaps.

These measurements use clean source `fe69070`, Apple M1 on AC power with
low-power mode disabled, Julia 1.13.0, native `apple-m1` image, automatic bounds
checks, one caller and one BLAS thread. The benchmark manifest hash is
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Every batch prewarms its variants and calibrates before and after three shuffled
passes. Inputs are restored outside timing. All 288 rows pass residual and
allocation checks; numerical checks are reused after the first pass. No source
changed during measurement, and all four runs passed the 5% drift gate.

Inputs are dense, well-conditioned lower triangles with non-unit diagonals,
orders 255/513 and right-hand-side row counts 7/16/48, alpha 0.75. These shapes
were excluded from the [initial profile comparison](2026-10-29_m1_trsm_profiles.md).
T means unconjugated transpose. Ratios are median paired per-pass times divided
by the portable size-selected algorithm, then geometric mean / maximum across
six cases per group. Lower is better; means are not workload-weighted speedups.

| Type | op(A) | NEON | Portable unpacked | Portable packed |
|:--|:--|--:|--:|--:|
| Float64 | N | 0.587 / 0.705 | 1.001 / 1.004 | 1.112 / 1.252 |
| Float64 | T | 0.595 / 0.711 | 0.999 / 1.000 | 1.081 / 1.212 |
| ComplexF64 | N | 0.963 / 1.164 | 0.917 / 1.001 | 1.007 / 1.022 |
| ComplexF64 | T | 1.071 / 1.210 | 0.962 / 1.000 | 1.025 / 1.123 |

The ComplexF64 NEON worst-case slowdown remains a reason not to select NEON
uniformly. Results do not establish other precisions, upper triangles, unit
diagonals, conjugation, layouts, concurrent callers, compilers or CPUs. No new
arithmetic schedule was introduced. Per-case ratios are in the
[CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_heldout.csv).

| Type | op(A) | Record ID | Rows | Drift |
|:--|:--|:--|--:|--:|
| Float64 | N | 8df219a6 | 72 | 1.885% |
| Float64 | T | 85ca6a8a | 72 | 0.895% |
| ComplexF64 | N | 08011ce3 | 72 | 4.720% |
| ComplexF64 | T | d55bb875 | 72 | 3.543% |

IDs identify the raw TOML filename suffixes in ignored `doc/measurements/`.
All records are complete and source-stable. To reproduce, instantiate the
benchmark environment, start Julia 1.13 with one thread, automatic bounds
checks, `JULIA_IMAGE_THREADS=1` and `OPENBLAS_NUM_THREADS=1`, then run from the
repository root in a separate process for each type and flag:

```julia
include("bench/trsm_profiles.jl")
T, flag = Float64, 'N' # also ComplexF64 and 'T'
variants_main(trsm_profile_cases(T, 'R', flag; orders=(255, 513), widths=(7, 16, 48));
              suite="trsm-heldout-$(T)-R-$(flag)", prewarm=true)
```

Run heavy jobs serially and prevent idle sleep only while jobs run.
