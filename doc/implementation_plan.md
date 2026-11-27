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
  permit. Complete the full weekly sweep and verify that each of its eight
  shards (`--shard=k/8`) fits the runtime limit: on the Xeon W-2145 their
  items take 18 to 46 minutes with other jobs running, besides the build of
  the package image, and the speed of the CI runners is not measured.
  Choose `SHARD_OFFSET` again with `dev/shard_loads.jl` when the durations
  change. Profile the expensive AD items before changing shard sizes.
  [Earlier failures](history/ci_runtime_observations.md) are historical evidence.
- Extend independent process selection to rank-k and stride sweep items where
  compilation memory requires it.
- Add targeted JET checks, a source audit for reassociation primitives, and IR
  checks for reductions. Add a weekly seeded differential-fuzzing grid over
  shapes, layouts, tiles, blocks and scalars, with independent norm oracles.
- Commit the Xeon and Apple M1 arithmetic digests (`dev/digests/README.md`) at
  the commit to be measured on rented machines (about 19 MB of text per CPU;
  decide whether to commit them compressed), and compare the digests of every
  rented CPU with the committed files. On CPUs with AVX512-BF16 (Zen 4,
  Sapphire Rapids), the BFloat16 cases must equal the Xeon's. Keep explicit
  `Fast` results outside the cross-machine bitwise contract.
- Add deterministic interior-tile checks and projection checks for large
  products.

## Shared policy resolution and derivatives

- Extend shared policy resolution beyond the existing GEMM/SYMM and TRSM role
  helpers. Resolve compute type, scalar kinds, algorithm support and operand
  access consistently in execution, workspace queries, accuracy queries and
  derivatives. Type-only queries must bound cases that need array information.
  The entry points with a workspace and the level 1, rank-one and
  composition entry points without an algorithm pass their scalars
  unconverted (`plain_scalar` serves the others), so their first call with
  integer scalars compiles the checked entry point (5 to 17 ms). The first
  call of `gemm!` without an algorithm and without a workspace with integer
  scalars also compiles its entry point (7 to 11 ms on the Xeon W-2145,
  against 0.3 to 2.2 ms with scalars of the element type).
- Evaluate one structured matrix–vector product with a diagonal correction
  for the cotangents of `syr!`, `her!`, `syr2!` and `her2!`, in place of the
  two triangular products of `triangle_sum_product`.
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
  a second x86 CPU and a second AArch64 CPU, with `bench/fit_thresholds.jl` and
  `bench/tune_gemm.jl --profile=measured`. Validate cache-sensitive TRSM
  column-order and left-solve thresholds with NEON and AVX2 tiles, and the
  left thresholds of the default and of the `:avx512` profile, refitted on
  the Xeon W-2145, on a second AVX-512 CPU.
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

- Validate on the M1 and a rented x86 and AArch64 CPU the choices fitted only
  on the Xeon W-2145: `TRSV_REFERENCE_ORDERS`, `TRSV_FAST_BLOCK`,
  `FAST_SYMV_DEFAULT_ORDERS`, the Float64 `SYMV_ROW_VECTORS`, the narrow left
  TRSM tiles, the partial row blocks of TRSM and TRMM tiles, `TRMM_RIGHT_PACK`
  and the leftover blocks of the right TRMM groups, `TRTRI_FAST_UNBLOCKED_ORDER`,
  `SYMM_DENSE_PANELS` and `SYMM_DENSE_THIN`, `SWAP_GROUP_BYTES`, the column
  blocks of the GETRF panel, and the stride thresholds of the default and
  `:avx2` GEMM families. Time the small default `sycong!`/`hecong!` routes
  on the M1.
- Validate on the M1, an AVX2 CPU, Zen 4 and a Neoverse CPU the complex
  choices fitted on the Xeon W-2145: the complex left TRMM tiles of 64-byte
  vectors (2×4 for `op(A) = A` from order 2W, 1×6 groups for `op(A)`
  transposed from 4W; on NEON a 64-byte vector takes four registers, so
  their accumulators may spill), `TRMM_LEFT_PACK_ORDER`, the narrow complex
  GEMM tiles (`NARROW_COMPLEX_VECTORS`), the split masked complex edge load,
  the ComplexF64 row-panel gathers in pairs, `SYMM_THIN`, and the ComplexF64
  `a_rows` and `rank_k_small` thresholds. Measure `BySize` and `Tuned()`
  complex left TRMM, which keep the profile's tile for `op(A) = A`, against
  the default tiles.
- On the M1, time the `Val(:maximum)` IAMAX form against `Val(:select)` for
  the four types, n = 16 to 8192, unit stride and stride 2, and keep the
  faster form for AArch64. Time `nrm2` for n = 1 to 16 against OpenBLAS and
  test a short path without the masked partial load.
- Measure on a Graviton whether LLVM lowers fixed-width masked loads and
  stores to SVE predicated instructions (`--codegen` and the native code of a
  masked GEMV and AXPY remainder), with masked edges on and off.
- Find the cause of the time ratio of ComplexF64 `nrm2` on non-`Vector`
  unit-stride operands to a `Vector` on the Xeon: 1.25–1.33 in one package
  image and 0.86–0.90 at n = 256 to 4096 in a later one, with identical IR,
  which suggests code placement. Use hardware counters (on the Xeon they
  need `kernel.perf_event_paranoid` of at most 1, which is 4) or a Zen 4 or
  Sapphire Rapids comparison.

## Candidate algorithms and thresholds

- Evaluate persistent outer packing for repeated triple products against the
  fastest existing path. Measure end-to-end reuse break-even counts, shared
  factors, triangle-only congruences, layouts and concurrent callers. A public
  API needs explicit flags, compute type, packing parameters, buffer ownership,
  scratch lifetime, generic fallbacks, accuracy and derivative support.
- The shape thresholds of the `default` and `:avx512` families are refitted
  on the Xeon W-2145
  ([measurements](../bench/results/2026-11-22_gemm_thresholds.md)). Open
  there: the stride thresholds, whose candidates were not stable between
  runs (fit them on more leading dimensions and repeats, for `:avx512`
  too, which has none); `a_rows` of `:avx512`, whose packed choices take up
  to 2.1 times the unpacked time in single shapes; and a rule with more
  than one region for the products with both operands transposed (mean
  loss 1.01 to 1.05). Fit the `:neon` family on the M1, and sweep
  `a_block_bytes`: `mc = 96` was 3–5% faster than 192 on two shapes. Refit
  the spans and stride thresholds on the rented CPUs. On Zen 4, compare the
  measured profile with the `:avx512` profile on packed and L2-sized
  products before changing the tile tie-break of `measure_gemm_profile`.
- Measure the register-tile column blocks of the GETRF panel in the lower
  POTRF panel.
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
- The groups of complex left TRMM with `op(A)` transposed add 19.7 MB to
  the package image; groups of 4 columns instead of 6 take 1.1–1.2 times as
  long. Complex left `'N'` at power-of-two orders runs unpacked up to 1.1
  times the packed time at order 1024 for ComplexF64; a stride rule would
  need the stride in the workspace query. Regrouping the lane dot products
  of real transposed left TRMM with the same bits gains at most about 15%
  for Float32; a larger gain needs an explicit algorithm.
- Complex GEMM edge cases: three-column narrow complex tiles took 0.83–0.87
  of the time with AVX-512 code but 0.94–1.08 with AVX2 code, and need a
  register-budget rule or a profile parameter. Products of fewer than W rows
  compute a masked vector of W rows per tile (ComplexF64 1×128×128 takes
  1.14 times 4×128×128); a form with vectors along `n` needs row-panel loads
  of B. ComplexF64 `op(A)` transposed with columns of A a power of two of at
  least 4 KiB apart runs unpacked up to 1.17 times the packed time from 40
  rows, depending on the placement of the operands; `BySize` has no stride
  threshold for these flags. Orders 1–3 of complex products cost 2–4 ns more
  per call since the narrow tiles, and ComplexF32 8×8×8 `NT` 10 ns.
- Reduce the remaining cost of n mod 8 ≠ 0 in the default SYMV column form:
  misaligned upper columns (14–17%), the scalar rows after each lower group
  (5–27%) and about 40 cycles per column of fixed cost. Same-bits masked
  tails measured 0.91–1.10 and moved ±7% between builds.
- Evaluate a whole-order half-width ComplexF32 left TRSM tile at 8–20 rows
  (0.67–0.85) against its image size.
- The default lower `potri!` with a workspace takes 1.01 to 1.16 (Float32),
  1.02 to 1.05 (Float64), 1.01 to 1.12 (ComplexF32) and 1.01 to 1.07
  (ComplexF64) times the time of the upper one at orders 128 to 1024 on the
  Xeon W-2145. At orders 16 to 112 it takes 1.16 to 1.45 (Float32), 1.01 to
  1.17 (Float64), 1.08 to 1.20 (ComplexF32) and 1.03 to 1.09 (ComplexF64)
  times. Three costs remain there:
  - The product of a Float32 diagonal block below order 59 runs on the
    block with vectors of 8 lanes and takes 1.5 to 1.8 times the time of
    the upper one. Vectors of 16 lanes with groups of 16 rows took 0.82 to
    0.91 of its time at orders 32, 48 and 64 and 1.0 to 1.5 times at the
    other orders. The transposed copies of the larger blocks cost 0.6 of
    the time of the upper product.
  - The lower `trtri!` takes 1.21 to 1.27 (Float32) and 1.13 to 1.16
    (ComplexF32) times the time of the upper one at order 72 and 1.07 to
    1.12 at order 100, where the last block has 8 and 36 rows; Float64 and
    ComplexF64 take 0.89 to 1.03. Find the cost in the product and the
    solve of that block row.
  - With a last block of 8 to 36 rows, the product of the block row
    through its adjoint takes 1.6 to 2.7 times the time of the product of
    the block column of the upper triangle, and `herk!` with that inner
    dimension on a transposed operand 1.0 to 1.5 times.
  The product of the block rows gains nothing for
  Float64 at order 1024, whose columns are 8 KiB apart, and at order 2048.
  Compare the call with MKL again: it took 1.1 to 1.5 times as long from
  order 192 (Float64) and 512 (Float32), and `gemm!` takes 70% of the time
  of the product at order 1024. Without a workspace, the product of the block row still
  gathers the rows of the diagonal block.
- Extend blocked Fast TRSM, fused SYMV/HEMV, blocked TRSV, shared-A batched GEMV,
  transposed lower-POTRI copies, interleaved complex dots and
  masked tails to concurrent callers and x86 library comparisons. Measure
  narrow triangular vectors on more layouts.
- Extend M1 alignment-head measurements to Float64/complex Level 1 and GEMV/TRMV.
  Validate norm schedules and the cross-batch SIMD prototype across CPUs;
  preserve scaled arithmetic, IAMAX ties/NaNs and rounded `axpy_dot!` inputs.
- Extend congruence route studies with full calibration, held-out neighboring
  orders, Float32, upper triangles, strided views and concurrent callers.
  Separate setup/packing from reuse. Qualify the disturbed small Float64 and
  large ComplexF64 cases before changing profile composition thresholds.

- Left solves of a small order with many right-hand sides (`potrs!`,
  `getrs!`, `trsm!`; 8 × 256 to 64 × 2048) take 1.8 to 3.8 times the time of
  MKL for `Float64` and the complex types on the Xeon W-2145 (10.7 against
  33 GF/s for a `Float64` `potrs!` of 16 × 1024), also with the `:avx512`
  profile. `Float32` runs on the rows of `B` (`TRSM_LEFT_ROWS`); for
  `Float64` the same form took 0.8 to 1.9 times the time of the left tile,
  because the right tile reaches 24 GF/s only. Measure a tile with a
  right-hand side per lane that holds the solved rows in registers.
- `getrf!` of orders 2 to 8 takes 1.5 to 3 times the time of MKL on the
  Xeon with the scalar panel (`GETRF_SCALAR_ORDER`): 54 ns at order 2 and
  122 ns at order 4 against 24 and 39 ns for `Float32`. `potrf!` takes 1.2
  times, and a real `getrs!` of orders 1 and 2 with one right-hand side 55
  to 65 ns against 28 to 31 ns. Measure a panel in registers for these
  orders and the fixed cost of the solve. Measure `GETRF_SCALAR_ORDER` on
  the M1 and on an AVX2 machine.
- A workspace query of `trsm!` with the size-based algorithm takes 24 ns on
  the Xeon, for the tests of its twelve thresholds, and the kernel tests
  the thresholds of the call again. `potrs!` and `getrs!` with a workspace
  run one query and take 99 ns at order 1 against 53 ns without a
  workspace. One saturating product for all thresholds saved 4 ns. Order
  the tests so that a small call leaves early.
- Further gaps to MKL of calls without an algorithm in the Xeon comparison
  of 985449a ([measurements](../bench/results/2026-11-24_xeon_comparison.md)): complex `trmv!` and `trsv!` held in L2 (1.3 to 1.7 times),
  `symv!` with β = 0 at order 127 (1.2 to 1.4), `ger!`, `her!` and `syr!`
  held in L2 (1.2 to 1.5), and Float64 `dot` held in L1 (1.2 times
  OpenBLAS). A call with `Fast` and strided vectors of length 0 takes 32 ns
  against 18 ns with the default algorithm.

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
  Check with the native code whether other kernels whose masked loads have
  256-bit compute vectors emit 512-bit masked loads on AVX-512 (complex
  Level 1 and 2 remainders, `gather_raw` for strided complex elements), as
  the complex GEMM edge load did.
  Inspect transposed left-TRSM address reloads and permutations. Evaluate a
  shared padded remainder solve against both compilation and package-image cost.
- Measure reduced inlining, substitution-direction specialization, narrow
  column tiles and image preferences against startup, retained code and warmed
  execution. Extend first-use probes to flag pairs, wrappers and full AD
  calls before expanding precompilation. Select target-specific budgets from
  repeated comparable records.
- Complex compositions remain outside the package image. Their kernels run
  on canonical operands (`CanonicalMatrix`); first calls at order 48 on the
  Xeon take, for ComplexF64, 9.0 s for `hecong!`, 10.2 s for Fast `hecong!`,
  5.2 s for `hegst!`, 5.6 s for `herkw!`, 5.4 s for `gemmw!`, 4.7 s for
  `pocong!`, 4.4 s for `trsm_pullback!`, 4.1 s for `potrf_pullback!` and
  2.6 s for `gemm3!`. For the real types, `syrkw!` takes 1.4 s and the
  others at most 0.7 s. The complex canonical drivers that views of complex
  matrices also run are not in the image: first calls of complex `gemm!`,
  `syrk!` and `gemmt!` on views take 0.23, 0.17 and 1.26 s. Measure the
  image size and build time of complex composition and view calls in the
  workload, the package-image size and build time on the M1, and the
  bounds-checked image's build memory on CI.
- Complex `gemm!` on views of order 2 to 4 runs 6–17 ns (10–17%) slower on
  canonical operands than on the views; real views are equal or faster.
  Find the cost in the complex addressing of the canonical driver at small
  orders.
- The package image takes 857 MB, and its build 24 minutes and 12.7 GB, on
  the Xeon W-2145 with Julia 1.13.4
  ([report](../bench/results/2026-11-26_image_size.md)). Decide what the
  image holds: the element types of the workload behind a preference
  (Float64 alone gives 194 MB in 3 minutes, and a type left out costs 25 to
  46 s at the first `gemm!`), the unpacked wide tile of `symm!` and `hemm!`
  (1,248 native specializations), and the tiles of 1 to 5 columns (120 MB of
  stored IR and debug information against 59 MB for 6 columns). Decide
  whether the package stores the heap of its image compressed, which it can
  set for its own precompilation: 660 MB less on disk, and 520 MB more
  memory in every process.
- Report to Julia that an image of several partitions keeps a copy of every
  inlined `llvmcall` body, 882,307 functions in this image, with the
  measurements of the report.
- On Julia 1.14.0-beta1 the workload of Float64 takes 47 minutes to build
  in place of 3, and that of `gemm!` alone 5 minutes in place of 49 s, in
  native code generation and not in inference. Find the pass and report it.
  Build the full image and run the suite on a release candidate of 1.14: its
  results agree with the reference in a check of sixteen kernels, and SIMD.jl
  and Enzyme have open work for 1.14.

## Harness, CI and documentation

- Decide whether x86 comparison images should use
  `-x86-branches-within-32B-boundaries` and measure its cost on CPUs without the
  relevant erratum. With Julia 1.13.2 the option crashed LLVM
  (`MCAssembler::layout`) while building the package image.
- Run the `innerblas-plain` backend, which calls without an algorithm and
  without a workspace, in the comparisons with `innerblas-fast` and the
  libraries for the suites other than `gemm!`. The rule of the shapes for
  which `gemm!` without an algorithm runs the wide tile (`PLAIN_WIDE_TILE`)
  is fitted on the Xeon W-2145 only
  ([measurements](../bench/results/2026-11-22_plain_shapes.md)): measure
  `bench/plain_calls.jl grid` on the other x86 CPUs. Its largest losses
  left are products with a transposed `A` whose faster tile changes with
  the inner dimension and the rows (Float64 with both operands transposed,
  1.03 times the faster tile in the mean and to 1.5 times; ComplexF32, 1.03
  and to 2.1 times); they follow the routes of the two profiles.
- Add small contract cases for ignored components, zero scalars, mixed
  activity and workspace thresholds. The remaining compilation of the
  contract items is one entry specialization per kernel and array type: the
  item for offset axes takes 61 s and the item for abstract element types
  27 s on the Xeon, nearly all of it compilation.
- Extend the TRSM suite to odd/power-of-two leading dimensions and more narrow
  and wide right-hand-side shapes.
- Measure the limits of the acceptance rule for same-bits changes
  (`bench/placement.jl`, `LIMITS`) on the M1 and on a second x86 CPU, where
  `setarch -R` and huge pages have other equivalents, and extend its grid to
  Level 1 and Level 2 kernels and to views. The paddings shift the code by
  multiples of 16 bytes; compare with builds that differ by an unrelated
  source change. Building both trees into one image would leave the
  unchanged kernels at the same addresses and resolve smaller differences.
- Add weekly smoke coverage and retained reports for symmetric, triangular and
  factorization suites, with meaningful budget limits. Add pullback rows
  (time relative to the primal), widened GEMM/TRSM rows, no-workspace
  composition rows and first-call compilation per type to the composition
  and factorization suites. The slowest default test items take 720 to
  790 s on the Xeon W-2145 with six workers and bounds checks (the Enzyme
  rules of strided views, of the factorizations and of the structured
  triple chains, and the rules of several directions for ComplexF64);
  split them if a CI runner comes near the limit of 1800 s per item.
- Time the in-place Level 1 rows above 50 clock ticks per sample; they are
  now flagged and excluded from ratios, and raising their batch needs a
  protocol change.
- Run the `innerblas-fast`, `innerblas-tuned` and `innerblas-profile` backends
  on the Xeon and the M1 as a baseline. On macOS, run `dev/test_run_queue.py`,
  the M1 queue and `Pkg.instantiate()` of the bench environment with the
  AOCL, BLISBLAS and BFloat16s entries. Smoke-test the ArmPL backend on a
  Graviton.
- Run the rented-machine measurements of
  [the harness](../bench/README.md#3-rented-machines) on a Zen 4 and a
  Graviton 3 or 4 bare-metal host, optionally Sapphire Rapids and Zen 5.
- Define one output description per benchmark kernel, version the record
  schema, validate records, and test `bench/run.jl` end to end.
- Add cold-cache operand rings and isolated Accelerate, Octavian and
  StaticArrays backends, verifying one-thread library operation.
- Add named-target codegen jobs, an AArch64 tier and dependency lower-bound
  jobs. Complete current-source M1 codegen, package-image and allowance checks,
  recording Julia, LLVM and CPU target.
- Add a persistent check of local documentation links outside Documenter.
  Configure GitHub Pages deployment when requested.
- CI builds the package image on runners of 16 GB. One partition takes 12.7
  GB at its peak on the Xeon W-2145 with automatic bounds checks: measure the
  bounds-checked build on a runner, and its time against the 90-minute limit
  of a job.
- Decide on the candidates that the
  [test review](history/2026-11-26_test_review.md) left: the Enzyme item of
  strided views through direct rule calls (980 s), the widened derivative
  items on arrays that are not widened (900 s), three storage types of one
  forwarding rule in the widened compositions (600 to 800 s), two of the
  four element types of the Level 3 allocation items under `:sweep` (up to
  2000 s), the Hermitian kernels on real element types in the grids outside
  `symm_tests.jl`, and the tests of the scripts of finished studies under
  `bench/` (9 minutes).
- Prepare package registration metadata: version, release notes and citation.

## Defaults before publication

- Measure the defaults that follow the Xeon W-2145 on an M1 and an AMD
  machine before the first release: `TRMM_TRANSPOSED_TILES`,
  `TASK_WORKSPACE_WORK` and its factor of eight for the products on a
  triangle, `QR_WIDE_BLOCK`, and the Fast thresholds of TRSM, GETRF, TRTRI,
  TRMM and the GEMM inner products.
- Right `trsm!` with a workspace: validate on the M1 and an AVX2 CPU the
  refitted right thresholds, the orders and rows from which a right solve
  above order `kc` packs (`trsm_right_order`), and the condition on columns
  nearly a multiple of 4 KiB apart (`near_page_stride`), for `trsm!` and
  for the real right `trmm!` (`trmm_near_packs`). Validate there also the
  sizes of `TRMM_RIGHT_PACK` per type and the sizes from which a right
  `trmm!` packs when columns of `B` or of a transposed `A` are a multiple of
  4 KiB apart (`trmm_page_packs`, `trmm_a_page_packs`) or columns of `B` do
  not start at multiples of 64 bytes (`trmm_unaligned_packs`).
- Measure on the M1 and an AVX2 CPU the defaults fitted on the Xeon in
  November 2026: the orders of the row form of `Float32` left solves
  (`TRSM_LEFT_ROWS`), the orders of the blocked transposed `trsv!` of `Fast`
  (`TRSV_FAST_ORDER`), and the fused `symv!` and `hemv!` of `Fast` with a
  buffer on the stack (`SYMV_STACK_BYTES`), whose lower `Float64` product
  takes 1.17 times the earlier time at order 32 on the Xeon.
- The timed tile of the Level 3 kernels without an algorithm
  (`PLAIN_WIDE_TILE`) and the shapes for which the kernels other than
  `gemm!` run it (`PLAIN_WIDE_ORDERS`) are measured on one Xeon W-2145
  only. Measure them on Zen 4 or Zen 5, on an AVX-512 CPU with one FMA unit
  and on an AVX2 CPU (`bench/plain_calls.jl grid`,
  `bench/plain_kernels.jl`), and measure whether an Apple M-series CPU
  needs a tile of its own.
- `trsm!` below order 512, `potrs!` and `getrs!` without an algorithm keep
  the default tile and take 1.2 to 2.9 times the time of MKL on the Xeon;
  with the tile of `trsm!` of the `:avx512` profile they take 0.5 to 0.85
  of their time. That tile adds 310 MB to the package image (1271 MB
  against 962 MB). Decide whether to include it, or find the part of its
  specializations that the gain needs.
- The wide tile of the other kernels adds 220 MB to the package image (966
  MB against 746 MB in clones of one path, in images of eight partitions),
  of which the unpacked tile of `symm!` and `hemm!` takes about 90 MB by
  the size of its native code; with the packed wide
  tile only, a real `symm!` of orders 64 to 256 keeps the time of the
  default tile. The compositions (`gemm3!`, `gemmw!`, `syrkw!`, the
  congruences, `sygst!`) and the triangular wrappers of `trsm!` and `trmm!`
  without an algorithm keep the default tile.
- The unblocked `geqrf!` below the work of the
  task workspace is slower than the blocked form.
- Decide whether a target without hardware fused multiply-add gets a
  vectorized error-free emulation of the fused product for Float64, with the
  bits of the library routine, in place of one call of the software routine
  per lane ([design](design.md), section 3).
- Write release notes that state the reproducibility rule per release and
  list the schedules of the defaults that depend on dimensions.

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
