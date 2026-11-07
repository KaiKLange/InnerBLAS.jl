# Open work

This plan contains unfinished work only. Current contracts belong in
[the design](design.md), user instructions in [the guide](src/guide.md), and
measurement methods and evidence in [the benchmark documentation](../bench/README.md).
Performance changes require numerical checks, allocation checks, and qualified
before/after measurements. Changes to reproducible arithmetic require a new
explicit algorithm or an explicit `Fast` choice.

## Correctness and validation

- Derive a priori QR residual bounds for the supported panel and block
  schedules over a stated range of reflector inputs. Prove or replace the
  empirical dimension-only budgets; a posteriori certificates do not establish
  those constants. Any scaled reflector construction must be an explicit
  algorithm if it changes reproducible results.
- Validate the current branch on CI when a run is authorized and resources
  permit. Complete the full weekly sweep and verify that every shard fits the
  runtime limit. Profile the expensive AD items before changing shard sizes.
  [Earlier failures](history/ci_runtime_observations.md) are historical evidence.
- Extend independent process selection to rank-k and stride sweep items where
  compilation memory requires it.
- Generate the remaining default-selection, allocation, concurrent-call,
  workspace, exceptional-value, scalar-conversion and GC-frame checks from the
  kernel contract table. Extend physical triangle guards to `sycong!` and
  `hecong!`; keep their subprocess compilation bounded.
- Add targeted JET checks, a source audit for reassociation primitives, and IR
  checks for reductions. Add a weekly seeded differential-fuzzing grid over
  shapes, layouts, tiles, blocks and scalars, with independent norm oracles.
- Commit versioned arithmetic digests from `dev/hash_outputs.jl` and compare
  them on x86 and AArch64. Keep explicit `Fast` results outside the cross-machine
  bitwise contract.
- Extend the operand catalogue to complex reinterpretations, `Memory`,
  read-only arrays, reversed strides and zero strides, with per-kernel
  allocation checks. Add deterministic interior-tile checks and projection
  checks for large products.
- Check that default and table register tiles meet the stated register budget
  or appear in its exception list. Use pinned profiles in remaining default
  test items that otherwise run setup-time tuning.

## Shared policy resolution and derivatives

- Extend shared policy resolution beyond the existing GEMM/SYMM and TRSM role
  helpers. Resolve compute type, scalar kinds, algorithm support and operand
  access consistently in execution, workspace queries, accuracy queries and
  derivatives. Type-only queries must bound cases that need array information.
- Extend Enzyme boundary coverage for shadow types and inactive inputs. Add
  strided-view integration cases for `trmv!`, `trmm!`, `symm!`, `potrf!`,
  `potrs!`, `trtri!`, `potri!`, `geqrf!` and batched kernels. Check QR's
  zero-reflector derivative branch independently of finite differences across
  the branch boundary.
- Extend `bench/ad_matrix_budget.jl` beyond order 32 and eight columns to other
  precisions, flags, scalar activity and machines, including full weighted and
  inverse-congruence calls. Define scratch and tape lifetimes before promoting
  the forward-congruence prototype into an AD rule. Add independent directional
  derivatives and adjoint identities alongside composition checks.

## Measurements still needed

- Close the [M1 comparison gaps](../bench/results/2026-11-07_m1_simplification/README.md):
  two-caller Level 3 and the missing Level 1 type/caller pairs. Extend Level 1
  beyond 65,536 elements. Obtain independent accepted repeats where only one
  backend pair is available. Run full Level 1/2 grids on x86 with OpenBLAS and
  MKL, and extend cross-platform comparisons to the remaining kernel families.
- Isolate the real SYMV, TRMM and Float32 64×64 batch-4 Fast gaps identified by
  the M1 audit. Compare Fast directly with library backends, separate flags and
  layouts, and repeat isolated SYMV row-driver measurements with full cache
  metadata before changing stores, tails or vector widths.
- Re-measure profile tiles, row blocks and packing thresholds on current code,
  a second x86 CPU and a second AArch64 CPU. Validate cache-sensitive TRSM
  column-order and left-solve thresholds with NEON and AVX2 tiles; include
  transposed AVX-512 solves and narrow Float64 left solves near order 1536.
  Extend GEMM cache-block sweeps to held-out shapes, layouts and caller counts,
  and record package-image construction and first-call compilation costs.
- Close the outstanding [TRSM profile calibration gaps](../bench/results/2026-10-30_m1_trsm_callers.md):
  four-caller Float64 and complex cases, padded two-caller Float64 at order 255,
  and left-normal Float64 at order 384. Extend upper/unit/T/C view grids and
  measure the time and workspace tradeoff of forced packing with strided A.
- Extend Cholesky panel-width measurements to M1 Float32/ComplexF32, additional
  layouts and concurrent callers. Repeat the disturbed lower-triangle Float64
  batch. Profile HERK/TRSM stages for large matrices.
- Validate weighted row-shape tuning on additional training distributions,
  held-out shapes and CPUs before recommending it. Close the persistent
  triangle study's Float64 order-256 and ComplexF64 order-64 calibration gaps.
- Test the remaining Xeon-derived choices on M1 and, where missing, AVX2:
  elementwise alignment heads, norms of views, right TRSM tile width,
  transposed small-order solves, remainder order, small rank-k thresholds,
  one/two-column GEMM tiles, GEMV unroll counts, and Fast shared-A batch size
  bounds. Measure footprint assumptions for complex packed tiles.

## Candidate algorithms and thresholds

- Evaluate persistent outer packing for repeated triple products against the
  fastest existing path. Measure end-to-end reuse break-even counts, shared
  factors, triangle-only congruences, layouts and concurrent callers. A public
  API needs explicit flags, compute type, packing parameters, buffer ownership,
  scratch lifetime, generic fallbacks, accuracy and derivative support.
- Validate `Fast(trmm_pack_columns=32)` with four Float64 callers and on other
  CPUs. Refit real transposed-left TRMM tile and packing thresholds on held-out
  shapes. Evaluate a packed diagonal-block kernel separately from whole-call
  dispatch changes.
- Extend the ComplexF32 `gemm_dots_max=16`, Float64 cutoff 31 and Float32 batch
  row-threshold 65 experiments to additional shapes, layouts, callers and CPUs.
  Retain small-output dot-route regressions. Measure non-unit-stride row-dot
  kernels before adding their specializations.
- Extend QR crossover, reflector alignment-head and TRMM packing measurements.
  Compare whole-inner-dimension unpacked GEMM with packing. Do not infer a broad
  advantage from a single nearly tied QR case.
- Prototype fused rank-2k for short inner dimensions. Share access, arithmetic
  and register-tile code, derive accuracy bounds, and measure compilation cost.
- Extend blocked Fast TRSM, fused SYMV/HEMV, blocked TRSV, shared-A batched GEMV,
  recursive LU, transposed lower-POTRI copies, interleaved complex dots and
  masked tails to concurrent callers and x86 library comparisons. Measure
  narrow triangular vectors on more layouts; evaluate recursive LU panels
  separately from complete recursive factorizations.
- Extend M1 alignment-head measurements to Float64/complex Level 1 and GEMV/TRMV.
  Validate norm schedules and the cross-batch SIMD prototype across CPUs;
  preserve scaled arithmetic, IAMAX ties/NaNs and rounded `axpy_dot!` inputs.
- Extend congruence route studies with full calibration, held-out neighboring
  orders, Float32, upper triangles, strided views and concurrent callers.
  Separate setup/packing from reuse. Qualify the disturbed small Float64 and
  large ComplexF64 cases before changing profile composition thresholds.

## Kernel and compilation experiments

- Compare meaningful update, solve and panel choices in POTRF, GETRF, TRTRI
  and POTRI, measuring complete factorizations as well as constituent products.
  Include padded and power-of-two leading dimensions.
- Measure unpacked GEMM/SYMM/HEMM cache traffic and row blocks at large orders.
  Extend thin-product packing choices, both-transposed tiles, widened real
  rank-k cutoffs, and complex small-triangle cuts to other CPUs.
- Compare GER with a plain LLVM-compiled loop, including copied generic y and
  strided column groups. Evaluate a default batched-GEMV column-pair kernel
  that preserves the arithmetic of separate calls.
- Measure partial-load masks, complex gather loads and shared B broadcasts.
  Inspect transposed left-TRSM address reloads and permutations. Evaluate a
  shared padded remainder solve against both compilation and package-image cost.
- Measure reduced inlining, substitution-direction specialization, narrow
  column tiles and image preferences against startup, retained code and warmed
  execution. Extend first-use probes to flag pairs, views, wrappers and full AD
  calls before expanding precompilation. Select target-specific budgets from
  repeated comparable records.

## Harness, CI and documentation

- Decide whether x86 comparison images should use
  `-x86-branches-within-32B-boundaries`; record the setting and measure its cost
  on CPUs without the relevant erratum.
- Extend the TRSM suite to odd/power-of-two leading dimensions and more narrow
  and wide right-hand-side shapes.
- Add weekly smoke coverage and retained reports for symmetric, triangular and
  factorization suites, with meaningful budget limits.
- Define one output description per benchmark kernel, version the record
  schema, validate records, and test `bench/run.jl` end to end.
- Add cold-cache operand rings and isolated Accelerate, BLIS, Octavian and
  StaticArrays backends, verifying one-thread library operation.
- Add named-target codegen jobs, an AArch64 tier and dependency lower-bound
  jobs. Complete current-source M1 codegen, package-image and allowance checks,
  recording Julia, LLVM and CPU target.
- Add a persistent check of local documentation links outside Documenter.
  Configure GitHub Pages deployment when requested.
- Prepare package registration metadata: version, release notes and citation.

## Interfaces and research requiring a caller or a separate design

- Add banded and BLAS packed-storage interfaces when a caller needs them;
  distinguish their storage formats from packed algorithm operands.
- Add standalone Level 1/2 and triple-product pullback kernels when needed
  outside Enzyme. Define a derivative for `sumsq`'s scaled accumulators before
  adding its AD rule. Eigendecomposition derivatives require an eigensolver.
- Investigate compensated/binned sums, deterministic outer threading,
  per-caller cache planning, machine-checked depth counts, scaled complex
  division, vectorized dual arithmetic, Arm SME, fixed-size products and
  package images without inlining-only IR. Each requires a stated contract,
  independent validation and evidence that it serves a real workload.
