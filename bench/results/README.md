# Measurement reports

Reports describe the source revision, workload and environment actually
measured. Calibration failures are limits on timing claims, even when numerical
and allocation checks pass. Reproduction commands and raw-record identifiers
remain with each report.

| Evidence | Scope |
|:--|:--|
| [M1 lower Float32 SYMV on a second image, December 2](2026-12-02_m1_symv_second_image/README.md) | Fused columns against Fast and the 16-row remainder at orders 29–33 with one and two callers |
| [M1 lower Float32 SYMV remainder, December 2](2026-12-02_m1_symv_remainder/README.md) | Overlapping 8- and 16-row end blocks against Fast and fused columns around order 31 |
| [M1 rectangular kernels, December 2](2026-12-02_m1_rectangular_kernels/README.md) | Rectangular LU panel crossovers, lower Float32 SYMV remainders, concurrent triangular solves and two-caller NEON packing |
| [M1 precompile type preference, December 2](2026-12-02_m1_precompile_types/README.md) | Cache reuse, native image sizes and first-call costs for triangular solves, Cholesky and complex congruence |
| [M1 package image experiments, December 2](2026-12-02_m1_image_experiments/README.md) | Native image size, retained IR and warmed timings for TRSM and GEMM remainder variants, and first-call compilation with a Float64-only workload |
| [M1 weighted GEMM, QR and workspace comparisons, December 1](2026-12-01_m1_seven/README.md) | Cold and warm weighted GEMM, consecutive Float64 QR crossovers, batch GEMV, strided triangular calls, small structured products and unchanged-precision widening |
| [M1 structured kernels, November 30](2026-11-30_m1_structured_followup/README.md) | Padded Float32 TRMM, order-31 SYMV, aligned strided triangular operations and held-out NEON GEMM profiles |
| [M1 matrix products and QR, November 30](2026-11-30_m1_product_followup/README.md) | Two-caller Float32 GEMM and TRSM, built TRMM candidate profiles and thin packing, and Float64 QR around 65 reflectors |
| [M1 indexed views and Fast dispatch, November 28](2026-11-28_m1_indexed_views.md) | Allocation-free descending indices, stride-two triangular operands and Float64 dot products |
| [Package image size, November 26](2026-11-26_image_size.md) | What the package image of `e2157bf` holds on a Xeon W-2145, its build time and memory by partitions, compression and debug level, its loading, the element types of the workload, first calls outside it, and Julia 1.14.0-beta1 |
| [Packing thresholds, November 22](2026-11-22_gemm_thresholds.md) | The packed against the unpacked driver of `gemm!` and the rank-k products on a Xeon W-2145 over shapes to 512 for the `default` and `:avx512` profiles, the 26 table entries changed, and their check on a third run |
| [Shapes of the wide tile, November 22](2026-11-22_plain_shapes.md) | Both tiles of `gemm!` without an algorithm on a Xeon W-2145 for 35,152 combinations of dimensions and flags, the rule of the shapes that run the wide tile, and the losses that remain |
| [Calls without an algorithm, November 21](2026-11-21_plain_calls.md) | `gemm!` without an algorithm on a Xeon W-2145: first call, warm calls, the workspace of the task, concurrent callers, the choice of the timed tile and its limits for transposed thin products |
| [M1 simplification audit, November 7](2026-11-07_m1_simplification/README.md) | Persistent triangle reuse, weighted row-shape tuning, paired Fast probes, library comparisons and compilation budgets; accepted and disturbed records retained |
| [M1 performance changes, November 4](2026-11-04_m1_performance_fixes.md) | Explicit Fast shape controls, exact-bit SYMV/HEMV row-driver changes, cache-block screening and bounded real triangular image coverage; failed caller calibrations retained |
| [M1 Fast choices, November 4](2026-11-04_m1_current.md) | Level 1/2 at the recorded revision and factorization screens, adjacent paired ratio intervals, calibration flags and shape-specific gains/regressions |
| [x86 Level 1 and Level 2, November 3](2026-11-03_x86_level1_level2.md) | Calibrated Level 1/2 studies, Cholesky panel widths and bounded OpenBLAS/MKL comparisons on a Xeon W-2145 |
| [M1 Level 1, November 3](2026-11-03_m1_level1.md) | Calibrated held-out Float64 norm schedules and Float32 peeling; rejected cross-batch and baseline runs retained with their limits |
| [M1 sycong screening, November 1](2026-11-01_m1_sycong.md) | Dense real and complex symmetric congruence routes, explicit NEON profiles, calibration limits and CPU samples |
| [M1 summary, October 30](2026-10-30_m1_summary.md) | Calibrated QR/TRMM choices, GEMM/TRSM profiles, callers, views, flags and packing tradeoffs; links to each dataset |
| [M1 baseline, October 24](2026-10-24_m1_performance.md) and [Fast policy](2026-10-24_fast_policy.md) | Exploratory samples that exceeded the drift gate |
| [Xeon Fast policy](2026-10-26_xeon_fast_policy.md) | Calibrated QR/TRMM comparisons on a Xeon W-2145 |
| [M1 derivative chains](2026-10-29_m1_derivative_chains.md) | Rule-level timings and allocations for dense and structured chain representations |
| [M1 compilation](2026-10-29_m1_compilation.md) and [first-use probes](2026-10-30_m1_choice_latency.md) | Image construction and cached-image first-use observations, with separate measurement boundaries |
| [Design measurements](design_measurements.md) | Measurements behind the choices of `doc/design.md`, by its sections, mostly Xeon W-2145 without stored records; not current performance guarantees |
| [Historical profile observations](historical_profile_observations.md) | Preserved measurements with incomplete source or calibration metadata; not current performance guarantees |

Unresolved validation, experiments and implementation work are listed only in
[the implementation plan](../../doc/implementation_plan.md).

## Historical observations without complete records

These notes preserve the provenance of comments and planning evidence moved
out of the current documentation. Their timing and code-size observations
are hypotheses for new measurements, not current performance guarantees.

- [Planning observations](2026-11-07_plan_context.md)
- [Core kernel observations](prose_core_notes.md)
- [Matrix and derivative observations](prose_matrix_ad_notes.md)
- [Manual observations](prose_manual_notes.md)
- [Harness and test observations](prose_harness_notes.md)

CI failures and local test runtimes are recorded separately in
[the CI history](../../doc/history/ci_runtime_observations.md).
