# Measurement reports

Reports describe the source revision, workload and environment actually
measured. Calibration failures are limits on timing claims, even when numerical
and allocation checks pass. Reproduction commands and raw-record identifiers
remain with each report. Use the [revision index](revisions.md) to find
the public commit for a recorded source ID. In these reports, “current”
and “default” refer to the code at the time of the measurement.

This directory holds the reports, the scripts and the environment files of
the records. Their data files are on the branch `records` under the same
paths; `dev/records.sh fetch bench/results/<record>` writes them beside the
scripts ([records](../README.md#15-records)).

| Evidence | Scope |
|:--|:--|
| [Kernel trials on an Apple M1, January 1, 2027](2027-01-01_kernel_trials/README.md) | Batched GEMV, triangular multiplication, thin transposed GEMM, TRSM dispatch and compilation, and Enzyme forward differentiation of symmetric congruence |
| [Remedies for Level 3 with 8 and 16 callers on a Xeon W-2145, December 24](2026-12-24_xeon_caller_remedies/README.md) | The busy period of the timed rounds of the harness and the timing modes of small cases after idle, without pinning and under 512-bit work; on x86-64 the store of a padded tile that executes nothing in its columns without lanes, by the state of the pages after the output; the block rules, the triangle orders and the copy threshold of `BySize`, and their entries for `:avx512`: the columns of left Float64 `trmm!` and the packing of complex left `trmm!` by the tile, the triangle route with a tile of 8 columns, the packed blocks of the products on a triangle and of `symm!` and `hemm!`; the blocks of the rows of `A` of the unpacked `:avx512` tiles; the blocks and diagonal blocks of `trsm!` with `Fast` and the row forms of left `trsm!`; the pass of 8 columns of the unpacked `gemm!` driver; for each the fit, the times with 1, 8 and 16 callers, the package image, the load and the first calls |
| [Fast kernels on an Apple M1, December 23](2026-12-23_m1_fast/README.md) | Narrow products, workspace queries, triangular solves, structured profiles, compilation and rank-two updates |
| [Level 3 with 8 and 16 callers on a Xeon W-2145, December 22](2026-12-22_xeon_callers/README.md) | The suite `level3_focus` for the four BLAS types with `Fast()` and the tuned profile against OpenBLAS and MKL, 8 callers on separate cores and 16 on all logical CPUs; the calibration drift of the records by the rule that skips an unmeasured cache level; timing modes of small cases, which the record of December 24 traces to the clock frequency of cores that were idle and to callers that are not pinned |
| [Molecular contraction shapes on M1, December 21](2026-12-21_m1_molecular/README.md) | Pair weights with a small transposed operand, large untransposed GEMV and orbital rotations with lazy adjoints |
| [Projection widths and complex rank-two updates on M1, December 21](2026-12-21_m1_projection_widths/README.md) | Complete projections with 9, 16, 18, 25 and 50 columns, isolated tall products, separate GERC calls and Hermitian updates with one and two callers |
| [The order of masked tile stores on a Xeon W-2145, December 21](2026-12-21_x86_masked_stores/README.md) | Updates and products of few rows with the wide and the default GEMM tile before and after the store of a tile with masked vectors takes its loads first, for real and complex types and scalars; a SIMD.jl model of the store orders; three orders not taken as patches, with library sizes and register counts |
| [`Fast()` with the timed tile on a Xeon W-2145, December 21](2026-12-21_x86_fast_tile/README.md) | `Fast()` with the tile choice of the process beside Fast with the default tile, the call without an algorithm, OpenBLAS and MKL, one and two callers; the entry point and the first calls before and after; the two tiles for products and updates of few rows |
| [Fast GEMM rules for x86-64 on a Xeon W-2145, December 20](2026-12-20_x86_fast_gemm/README.md) | Rank-one streams for the four BLAS types and exact tiles for the last columns of the packed schedule, with AVX-512 and AVX2 code, one and two callers; the plain call, OpenBLAS and MKL beside Fast; thin outputs with and without packing |
| [AArch64 GEMM choices on a Xeon W-2145, December 20](2026-12-20_xeon_projection/README.md) | The four-column packed edge, the complex rank-one stream, unpacked tall products and the tall Float64 update enabled on x86-64 with the full package image: unchanged public calls, every column remainder, and the tall update with eight-lane vectors against OpenBLAS and MKL |
| [Tall Float64 updates on M1, December 20](2026-12-20_m1_tall_update/README.md) | Packing A during its first use, four-column rank-one updates and complete Cholesky projections |
| [GEMM driver comparison on M1, December 19](2026-12-19_m1_projection_driver/README.md) | Complete projections, related products and focused image sizes before and after the AArch64 changes |
| [Tall GEMM and blocked Cholesky projection on M1, December 19](2026-12-19_m1_projection/README.md) | Packing, the final four columns of a six-column tile, rank-one updates and related products with one and two callers |
| [M1 shared N and T diagonal solve of complex TRSM, December 17](2026-12-17_m1_trsm_nt/README.md) | An experimental patch that shares the stored and transposed diagonal solve of left complex `trsm!` and keeps the conjugate transpose specialized: package library size, warm paired grids of the driver and public Fast calls, and first calls |
| [M1 compilation, package images and first calls, December 17](2026-12-17_m1_compilation_followup/README.md) | Explicit `Split` congruences after the driver specialization, the compilation budget harness, heap compression, stepped operands, Enzyme first calls and a shared complex TRSM solve |
| [M1 package images and first use, December 17](2026-12-17_m1_compilation/README.md) | Image contents and build cost by precompiled types, load and first-call costs, and the excess compilation of explicit `Split` congruences and Enzyme rules |
| [M1 Fast dispatch and rank-update derivatives on AC power, December 17](2026-12-17_m1_ac/README.md) | Paired AC grids for the AArch64 Float32 SYMV order, the TRSV and TRMV copy orders, SYMM and HEMM task-workspace borrowing for dense and stride-two operands, and one structured product in the dense double-precision rank-update pullbacks |
| [Native M1 checks for Fast and rank-update derivatives, December 16](2026-12-16_m1_native/README.md) | Numerical results, allocations and the direction of paired differences on battery power for the AArch64 Fast rules of SYMV, TRSV, TRMV, SYMM and HEMM and for the rank-update pullbacks |
| [M1 workspace reuse and Float32 SYMV, December 16](2026-12-16_m1_workspace_symv/README.md) | Warm and newly grown task workspace against the direct path for rectangular SYMM and HEMM on dense and stepped operands, and fused columns against row blocks for Float32 SYMV |
| [Xeon left TRSM packing thresholds, December 4](2026-12-04_xeon_trsm_left/README.md) | Packed against unpacked left `trsm!` with a workspace at orders 64–2048 and 8–1024 columns, default and `:avx512` tiles, four BLAS types, padded and dense operands, against the choice of `TRSM_THRESHOLDS`; refit of the left thresholds with held-out orders and column counts |
| [Xeon fused SYMV by blocks of rows, December 3](2026-12-03_xeon_symv_blocks/README.md) | Real `symv!` of Fast with the same blocks of rows for every pair of columns against vectors from the first row of each pair, against OpenBLAS and MKL at orders 8–512, and the orders of the fused columns |
| [Xeon small symmetric products, strided triangular vectors and complex TRMM tiles, December 3](2026-12-03_xeon_small_rules/README.md) | Task-workspace borrowing of SYMM by shape, copies of strided vectors for transposed TRMV and TRSV by order, and the default against the AVX-512 profile tile for left TRMM |
| [M1 lower Float32 SYMV on a second image, December 2](2026-12-02_m1_symv_second_image/README.md) | Fused columns against Fast and the 16-row remainder at orders 29–33 with one and two callers |
| [M1 lower Float32 SYMV remainder, December 2](2026-12-02_m1_symv_remainder/README.md) | Overlapping 8- and 16-row end blocks against Fast and fused columns around order 31 |
| [M1 rectangular kernels, December 2](2026-12-02_m1_rectangular_kernels/README.md) | Rectangular LU panel crossovers, lower Float32 SYMV remainders, concurrent triangular solves and two-caller NEON packing |
| [M1 precompile type preference, December 2](2026-12-02_m1_precompile_types/README.md) | Cache reuse, native image sizes and first-call costs for triangular solves, Cholesky and complex congruence |
| [M1 package image experiments, December 2](2026-12-02_m1_image_experiments/README.md) | Native image size, retained IR and warmed timings for TRSM and GEMM remainder variants, and first-call compilation with a Float64-only workload |
| [M1 weighted GEMM, QR and workspace comparisons, December 1](2026-12-01_m1_seven/README.md) | Cold and warm weighted GEMM, consecutive Float64 QR crossovers, batch GEMV, strided triangular calls, small structured products and unchanged-precision widening |
| [M1 product, indexed-view and first-call measurements, December 1](2026-12-01_m1_review/README.md) | Packed against unpacked left TRMM, batch GEMV packing, indexed output views, unchanged-precision widening and first calls with integer scalars |
| [M1 structured kernels, November 30](2026-11-30_m1_structured_followup/README.md) | Padded Float32 TRMM, order-31 SYMV, aligned strided triangular operations and held-out NEON GEMM profiles |
| [M1 matrix products and QR, November 30](2026-11-30_m1_product_followup/README.md) | Two-caller Float32 GEMM and TRSM, built TRMM candidate profiles and thin packing, and Float64 QR around 65 reflectors |
| [M1 Float32 triangular multiplication, November 30](2026-11-30_m1_trmm/README.md) | Narrow packed diagonal tile for left lower TRMM, its packing rule, first-call cost and matched OpenBLAS comparisons |
| [M1 two-caller Float32 Level 3 confirmation, November 30](2026-11-30_m1_level3_confirmation/README.md) | GEMM, TRMM and TRSM against OpenBLAS on three independent inputs |
| [M1 two-caller Float32 Level 3, November 29](2026-11-29_m1_two_caller_level3/README.md) | GEMM, triangular multiply and solve against single-threaded OpenBLAS with two callers |
| [M1 packed triangular factor reuse, November 29](2026-11-29_m1_triangle_reuse/README.md) | Break-even counts of a persistent packed factor against ordinary packed and Fast solves |
| [M1 task workspace threshold, November 29](2026-11-29_m1_task_workspace/README.md) | Supplied against automatic scratch at the allocation threshold, first-use bytes and retained scratch |
| [M1 Float32 GEMM packing at order 128, November 29](2026-11-29_m1_paired_packing/README.md) | Later packing with two simultaneous callers on dense and padded matrices |
| [M1 Float32 GEMM tiles and weighted tuning, November 29](2026-11-29_m1_float32_tiles/README.md) | Default, NEON and AVX-512 profile tiles on dense products, and weighted against micro-panel shape selection |
| [M1 arithmetic digest and weekly sweeps, November 28](2026-11-28_m1_validation/README.md) | 152,026 arithmetic digests of `c415069`, the eight sweep shards and the targeted selections |
| [M1 short norms and lower triangular vectors, November 28](2026-11-28_m1_short_norm/README.md) | Scalar NRM2 candidate at lengths 1–16 by layout, and checked norms |
| [M1 row-panel loads, November 28](2026-11-28_m1_row_tiles/README.md) | Inner load block of the Float32 GEMM tile on a transposed left operand |
| [M1 Cholesky panels and rectangular LU, November 28](2026-11-28_m1_panels/README.md) | Four-column Cholesky panels by order, callers and storage, and the tall LU crossover |
| [M1 NEON packing thresholds, November 28](2026-11-28_m1_neon_fit/README.md) | Float32 thresholds of the NEON profile on held-out shapes, with the other types and rank-k edges in subdirectories |
| [M1 dense kernels, November 28](2026-11-28_m1_kernels/README.md) | Aligned copies of strided vectors for transposed triangular solves, scalar LU panels, IAMAX repeats and batch GEMV |
| [M1 Float64 long vectors and symmetric products, November 28](2026-11-28_m1_float64_comparisons/README.md) | Eleven Level 1 operations at long lengths and SYMV by triangle and order against the libraries |
| [M1 whole-kernel comparisons, November 28](2026-11-28_m1_drivers/README.md) | Row-panel load block in complete unpacked products and Float64 right solves |
| [M1 compilation budget, November 28](2026-11-28_m1_compilation/README.md) | Image construction, load time, 268 first-call measurements and placement repeats on padded images |
| [M1 library validation, November 28](2026-11-28_m1_backends/README.md) | BLIS numerical failures, Accelerate comparisons and Cholesky panel checks |
| [M1 Enzyme budgets, November 28](2026-11-28_m1_ad_budgets/README.md) | Allocation and first-call cost of eight Enzyme matrix workloads at order 65 |
| [M1 IAMAX forms, November 27](2026-11-27_m1_iamax/README.md) | Maximum against select form of IAMAX by type, length and stride, and its image cost |
| [M1 native-code checks, November 27](2026-11-27_m1_codegen.md) | The eight native-code test items on the `apple-m1` target |
| [M1 indexed views and Fast dispatch, November 28](2026-11-28_m1_indexed_views.md) | Allocation-free descending indices, stride-two triangular operands and Float64 dot products |
| [Package image size, November 26](2026-11-26_image_size.md) | What the package image of `e2157bf` holds on a Xeon W-2145, its build time and memory by partitions, compression and debug level, its loading, the element types of the workload, first calls outside it, and Julia 1.14.0-beta1 |
| [Calls without an algorithm against OpenBLAS and MKL, November 24](2026-11-24_xeon_comparison.md) | Every kernel family of `985449a` against OpenBLAS and MKL at one thread on a Xeon W-2145, with the tuned profile, and the changes that followed |
| [Packing thresholds, November 22](2026-11-22_gemm_thresholds.md) | The packed against the unpacked driver of `gemm!` and the rank-k products on a Xeon W-2145 over shapes to 512 for the `default` and `:avx512` profiles, the 26 table entries changed, and their check on a third run |
| [Shapes of the wide tile, November 22](2026-11-22_plain_shapes.md) | Both tiles of `gemm!` without an algorithm on a Xeon W-2145 for 35,152 combinations of dimensions and flags, the rule of the shapes that run the wide tile, and the losses that remain |
| [Calls without an algorithm, November 21](2026-11-21_plain_calls.md) | `gemm!` without an algorithm on a Xeon W-2145: first call, warm calls, the workspace of the task, concurrent callers, the choice of the timed tile and its limits for transposed thin products |
| [Placement in the package image, November 20](2026-11-20_placement.md) | How far a Level 3 call time moves between images of one source, and the acceptance limits for same-bits changes |
| [M1 simplification audit, November 7](2026-11-07_m1_simplification/README.md) | Persistent triangle reuse, weighted row-shape tuning, paired Fast probes, library comparisons and compilation budgets; accepted and disturbed records retained |
| [x86 performance audit, November 6](2026-11-06_x86_audit.md) | The default kernels of `d5ead8d` against `079f9e8`, MKL and OpenBLAS on bounded Level 1–3 grids |
| [M1 audit follow-up, November 4](2026-11-04_m1_audit_followup.md) | Six audit actions with their measurements; SYMV/HEMV stepped-view allocation removed |
| [M1 performance changes, November 4](2026-11-04_m1_performance_fixes.md) | Explicit Fast shape controls, exact-bit SYMV/HEMV row-driver changes, cache-block screening and bounded real triangular image coverage; failed caller calibrations retained |
| [M1 Fast choices, November 4](2026-11-04_m1_current.md) | Level 1/2 at the recorded revision and factorization screens, adjacent paired ratio intervals, calibration flags and shape-specific gains/regressions |
| [x86 Level 1 and Level 2, November 3](2026-11-03_x86_level1_level2.md) | Calibrated Level 1/2 studies, Cholesky panel widths and bounded OpenBLAS/MKL comparisons on a Xeon W-2145 |
| [M1 Level 1, November 3](2026-11-03_m1_level1.md) | Calibrated held-out Float64 norm schedules and Float32 peeling; rejected cross-batch and baseline runs retained with their limits |
| [M1 triple-product operand reuse, November 2](2026-11-02_m1_triple_reuse.md) | Persistent packing of outer operands against the ordinary Fast selection |
| [Xeon alignment peeling, November 1](2026-11-01_xeon_alignment_peeling.md) | Sizes from which Fast peels a misaligned head for reductions, GEMV and TRMV |
| [M1 Cholesky panel widths, November 1](2026-11-01_m1_cholesky_panels.md) | Explicit vectorized diagonal panels for small dense factorizations |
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
