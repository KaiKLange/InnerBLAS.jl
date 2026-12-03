# M1 right-side TRSM flags, 2026-10-30

The measured real NEON benefits persist for upper triangles and unit diagonals
on this dense single-caller grid. Complex benefits depend on precision and
transpose: some cases are effectively ties. These results support explicit
algorithm choices on the measured shapes, not a change to portable defaults.

## Conditions and checks

Clean source `2a93633`, Julia 1.13.0, native `apple-m1` image, AC power,
low-power mode disabled, automatic bounds checks and one caller. Each process
prewarms the variants, calibrates before and after three shuffled passes, and
restores inputs outside timing. Numerical residual checks run once per
case/variant and are reused in subsequent passes; allocation checks run on
every row. All 1,188 rows across 13 records pass these checks, with no source
changes during runs. The benchmark manifest hash is
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.

The grid has right-side solves, orders 255/513, B row counts 7/16/48, alpha
0.75, and (triangle, diagonal) pairs (upper, non-unit), (lower, unit) and
(upper, unit). Real types use N/T and complex types N/T/C. T is unconjugated
transpose; C is conjugate transpose. Lower non-unit N/T measurements are in
the earlier held-out and caller reports.

The baseline is `gemm_profile(T, :default).trsm`. The candidate is
`gemm_profile(T, :neon).trsm` for Float32, Float64 and ComplexF32, and
`gemm_profile(ComplexF64, :default).trsm.right.unpacked` for ComplexF64.
Each variant uses its own required workspace.

## Calibrated comparisons

Ratios are candidate/default median time, paired per pass and reduced to the
median of three ratios per case. Each row summarizes 18 cases by geometric
mean and worst ratio; lower is better. These are not application-weighted
speedups. The original ComplexF32 T batch failed the 5% calibration gate.
Three smaller repeats, one triangle/diagonal pair per process, passed and
replace it in this table. The lower/unit repeat is close to the gate at 4.893%.

| Type | op(A) | Geometric mean | Worst |
|:--|:--|--:|--:|
| ComplexF32 | C | 0.683 | 0.932 |
| ComplexF32 | N | 0.935 | 0.997 |
| ComplexF32 | T | 0.704 | 0.998 |
| ComplexF64 | C | 0.977 | 1.002 |
| ComplexF64 | N | 0.926 | 1.000 |
| ComplexF64 | T | 0.966 | 1.011 |
| Float32 | N | 0.295 | 0.372 |
| Float32 | T | 0.296 | 0.373 |
| Float64 | N | 0.586 | 0.706 |
| Float64 | T | 0.589 | 0.713 |

The [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_flags.csv) retains every row, including the
excluded original. Do not pool disturbed measurements with calibrated repeats.
The separate [combined flag/view report](2026-10-30_m1_trsm_flagviews.md)
covers upper-unit T (real) and C (complex) with two callers and selected
views. The other combinations, shapes, scalars, conditioning and CPUs are
outside this timing evidence. No kernel arithmetic or defaults changed.

## Records

IDs are raw TOML filename suffixes under ignored `doc/measurements/`.

| Batch | ID | Rows | Drift | Use |
|:--|:--|--:|--:|:--|
| trsm-flags-ComplexF32-C | 0005ab79 | 108 | 0.625% | Calibrated |
| trsm-flags-ComplexF32-N | 8e299d62 | 108 | 1.664% | Calibrated |
| trsm-flags-ComplexF32-T | 5f978f0c | 108 | 5.587% | Exploratory |
| trsm-flags-ComplexF64-C | 4ca36e43 | 108 | 0.451% | Calibrated |
| trsm-flags-ComplexF64-N | 652827e7 | 108 | 0.703% | Calibrated |
| trsm-flags-ComplexF64-T | 999374b6 | 108 | 1.257% | Calibrated |
| trsm-flags-Float32-N | c2250175 | 108 | 1.874% | Calibrated |
| trsm-flags-Float32-T | b12bb044 | 108 | 0.255% | Calibrated |
| trsm-flags-Float64-N | 7a4fc3a1 | 108 | 1.861% | Calibrated |
| trsm-flags-Float64-T | 9f51a69a | 108 | 1.304% | Calibrated |
| trsm-flags-small-ComplexF32-T-L-U | 4879b0ef | 36 | 4.893% | Calibrated |
| trsm-flags-small-ComplexF32-T-U-N | 9f7fbc92 | 36 | 1.338% | Calibrated |
| trsm-flags-small-ComplexF32-T-U-U | 6e7ca768 | 36 | 0.533% | Calibrated |

## Reproduction

Instantiate the benchmark environment and run the following from the repository
root in a fresh Julia 1.13 process with `--project=bench --threads=1
--check-bounds=auto`, `JULIA_IMAGE_THREADS=1` and `OPENBLAS_NUM_THREADS=1`:

```julia
include(joinpath(pwd(), "bench", "trsm_callers.jl"))
T, trans = ComplexF32, 'T'
variants = collect(trsm_caller_variants(T))
pairs = (('U', 'N'), ('L', 'U'), ('U', 'U'))
list = [(Case(TrsmKernel('R', uplo, trans, diag), T, width, order;
              alpha=0.75), variants)
        for (uplo, diag) in pairs
        for order in (255, 513) for width in (7, 16, 48)]
variants_main(list; suite="trsm-flags-$(T)-$(trans)", prewarm=true)
```

Use a separate process for each type/transpose pair. For the smaller repeats,
set `pairs` to one of `(('U', 'N'),)`, `(('L', 'U'),)` or `(('U', 'U'),)`, and
`suite` to `"trsm-flags-small-$(T)-$(trans)-$(uplo)-$(diag)"` with that pair,
for example `"trsm-flags-small-ComplexF32-T-L-U"`.
Run heavy jobs serially and prevent idle sleep only while they run. Inspect
record completeness, source stability, calibration, numerical checks and
allocations: the variant runner records row errors without failing the process.
