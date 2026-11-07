# Open work

This document lists the open work. `doc/design.md` describes the current
kernels and `bench/README.md` the harness. When an item is done, it is
deleted here and its description goes into those documents, the docstrings
or the guide; the document is empty when no work is open.

Changes preserve the bits of existing reproducible algorithms. A different
association needs a new explicit algorithm, or selection through `Fast`, with
a reference, depth bound and tests (`doc/design.md`, section 14). Performance
items are measured with the harness before and after the change.

## Correctness and validation priorities

- Derive a priori QR residual bounds for every supported panel and block
  schedule within an explicit range of safe reflector construction. The
  dimension-only `4 k (m + 4)` real depth (twice that for complex data) and
  equal underflow weight remain empirical regression budgets. The theory
  proves a posteriori residual and orthogonality certificates, checked
  with exact rational arithmetic; these do not prove the dimension-only
  constants. A universal finite bound on tiny columns is impossible for
  the current reciprocal-based reflector construction. Any scaled variant
  must be an explicit algorithm to preserve existing reproducible bits.
- **Resume CI when usage is available.** The account's CI allowance is
  exhausted. Validate the current main branch after usage is restored;
  startup failures with no jobs are not test results. Complete the parameter
  sweep interrupted by a runner shutdown signal in the October 26 weekly
  run, and bring the jobs under the 90-minute limit that cancelled three
  `structured` jobs of weekly run 40321224053 and the 4-thread products,
  structured, enzyme and other groups of push run 40323361150; the
  strided-view and widened TRSM forward items of the `enzyme` group compile
  for about 20 minutes with two local workers, and each ComplexF64 item of
  the Fast congruence rules for about 20 minutes with seven, most of it the
  routes of the Fast congruences that every rule compiles. Pushes and
  manual CI triggers require explicit authorization under the repository
  Git policy.
- Extend independently selectable sweep items to the rank-k and stride grids
  where their compilation memory warrants process isolation.

## Organization and derivative coverage

- Share policy resolution at the entry points. Separate the resolved compute
  type and scalar kinds, the supported schedule, and each operand's access
  capability. Execution, workspace queries, accuracy queries and derivative
  compositions must use the same decisions. Extend the shared GEMM/SYMM,
  TRSM side-selection and derivative helpers to other families; retain the
  public algorithm wrappers and avoid adding policy parameters to every tile
  type. A type-only query must still cover the cases that only an array-aware
  entry can distinguish.
- Extend derivative boundary coverage to shadow types and inactive inputs;
  mixed native types, batch directions and extreme norms have items. Extend
  the strided-view Enzyme item, which covers `axpy!`, `dot`, `gemv!`, `hemv!`,
  `gerc!`, `trsv!`, `gemm!`, `herk!`, `trsm!` and `getrs!`, to `trmv!`,
  `trmm!`, `symm!`, `potrf!`, `potrs!`, `trtri!`, `potri!`, `geqrf!` and the
  batches, in a CI group with time for their compilation. Extend
  the full Enzyme and shared-intermediate probes in `bench/ad_matrix_budget.jl`
  beyond order 32 with eight columns, to other precisions, flags, scalar activity
  and machines. Define explicit derivative scratch and tape lifetimes before
  moving the measured forward-congruence prototype into a rule. Cover full
  weighted and inverse-congruence AD calls as well. Use independent directional derivatives
  and adjoint identities alongside exact-composition tests. Test the
  documented QR zero-reflector branch separately from finite differences
  across its discontinuity.

## Measurements to repeat

- Close the calibrated comparison gaps in the [M1 simplification audit](../bench/results/2026-11-07_m1_simplification/README.md):
  two-caller Level 3 and the missing Level 1 type/caller pairs. Isolate real
  SYMV, TRMM and the Float32 64×64 batch-4 Fast regression before changing
  their schedules. The optional setup studies support persistent triangle
  reuse but show no consistent weighted-row-shape gain on the tested M1 grid.

- Extend the explicit Cholesky panel-width measurements to Float32/ComplexF32
  on the M1, additional layouts and concurrent callers before changing default
  panel selection. On x86 the four-column panel is slower from order 64 for
  every BLAS type, and for ComplexF32 at nearly every order ([x86
  results](../bench/results/2026-11-03_x86_level1_level2.md)). Repeat the
  disturbed Float64 lower-triangle M1 batch. For large matrices, profile the
  existing HERK/TRSM stages before changing their schedules.

- Compare every kernel with OpenBLAS and MKL on an x86 host and with OpenBLAS
  on an Apple M1, at one thread and with several callers, and restate the
  results with their revision and calibration limits. The exploratory M1
  [baseline](../bench/results/2026-10-24_m1_performance.md) and [QR/TRMM
  policy](../bench/results/2026-10-24_fast_policy.md) samples exceeded the
  drift gate; they do not establish a current-source cross-platform baseline.
  The bounded `level1_focus` and `level2_focus` grids have accepted x86
  comparisons with OpenBLAS and MKL ([x86
  results](../bench/results/2026-11-03_x86_level1_level2.md)); run the full
  `level1` and `level2` grids there with longer sampling. For Level 1, obtain
  stable paired M1 runs and extend beyond 65536 elements to streaming-store
  sizes ([measurement scope and calibration
  limits](../bench/results/2026-11-03_m1_level1.md)).
- Re-measure the profile tables of `src/tuning.jl` (tiles, row blocks, GEMM,
  rank-k and TRSM thresholds) on the current kernels. The x86 entries come
  from one Xeon W-2145; repeat them on a second x86 CPU. `TRSM_COLUMN_ORDERS`
  (`src/level3/trsm/unpacked.jl`) and the left entries of `TRSM_THRESHOLDS`
  depend on the cache sizes; they need a check on AArch64 and with the tiles
  of the NEON profile, and an AVX2 sweep: both profiles take the portable
  entries, which were not tuned for them. The thresholds `large` with `op(A)`
  transposed predate the AVX-512 entries and were not measured with its tiles,
  and Float64 left solves of 8 to 12 columns at order 1536 are slower than
  packed ([measurements](../bench/results/design_measurements.md#open-work)),
  which one more threshold would cover. Extend the NEON sweeps to strides,
  alignments, scalars and transpose variants, to a second AArch64 CPU and to
  concurrent callers. Validate caller-weighted ComplexF32 row blocks on
  held-out shapes. A profile needs held-out shapes, numerical checks and a
  bounded worst-case slowdown.
- Resolve the remaining [M1 TRSM caller calibration
  gaps](../bench/results/2026-10-30_m1_trsm_callers.md) before broader profile
  adoption: four-caller Float64 normal solves, four-caller ComplexF64 solves
  and padded two-caller Float64 normal solves at order 255. One/two dense
  callers and most view configurations passed; gains depend on precision and
  layout. The [32-bit profile and held-out
  checks](../bench/results/2026-10-30_m1_trsm_32.md) favor NEON for right-side
  Float32 and ComplexF32. Their [one/two-caller layout
  checks](../bench/results/2026-10-30_m1_trsm_callers_32.md) passed
  calibration, with layout-dependent gains and a small strided-A ComplexF32
  transposed regression. The [four-caller
  checks](../bench/results/2026-10-30_m1_trsm_four32.md) retain the Float32
  gains, but ComplexF32 remains unvalidated after failed calibration of
  originals and smaller repeats. Extend the [single-caller flag
  checks](../bench/results/2026-10-30_m1_trsm_flags.md) beyond the [two-caller
  upper-unit T/C view grid](../bench/results/2026-10-30_m1_trsm_flagviews.md)
  before broadening the claim. That grid shows a 17.8% worst slowdown for
  ComplexF64 unpacked with strided A; keep explicit choices bounded by layout
  and flags rather than adopting a blanket unpacked preference. The [packing
  diagnostic](../bench/results/2026-10-30_m1_trsm_packing_diagnostic.md)
  reproduces that regression at 48 right-hand sides while forced packing
  regresses at seven; evaluate both time and per-caller workspace capacity
  when extending the selection policy. Left-normal Float64 order 384 also
  lacks calibrated single-caller evidence.
- Check on the M1, and where noted with AVX2 code, the selections that were
  measured only on the Xeon: the elementwise heads of
  misaligned Level 1 operands (`ELEMENTWISE_HEAD_BYTES`), the NRM2 of views,
  the wide right TRSM tile and the small-order transposed TRSM rule, the
  remainder order of TRSM (`TRSM_REMAINDER_ORDER`), the small rank-k cuts
  (`rank_k_small`), the narrow GEMM tiles of one and two columns (AVX2:
  0.67 to 1.05 times), the byte bound of the Fast `gemv_batch!` route
  (`GEMV_BATCH_GEMM_BYTES`) and the footprint estimate that keeps the complex
  packed tile. A GEMV unroll of 8 in place of 4, with the same bits, took
  0.80 to 0.92 times for `'T'` and `'C'` with AVX-512 and AVX2 code but 1.00
  to 1.18 times for `'N'` with AVX2 code; it needs the M1 before a change.
- Extend the cache-block sweeps of `bench/tune_gemm.jl` to held-out shapes,
  all register profiles, layouts and several caller counts before changing
  profile blocks or packing thresholds. Record image-build costs alongside
  the sweep's loaded-image size and first-call compilation.

## Fast policy performance

- Evaluate persistent outer packing for repeated triple products against the
  fastest existing path. The dense prototype in `bench/triple_reuse.jl` reuses
  public PackedB and existing left micro-panels. Add equal-validation
  comparisons, measured end-to-end break-even counts, shared U cases,
  triangle-only congruences, layouts and concurrent callers before promoting
  it to a public API. If gains justify that API, share packed-left execution
  with GEMM, capture flags, compute type and packing parameters, retain
  caller-owned immutable buffers and separate per-call scratch, and cover
  scalar quick paths, generic fallbacks, accuracy and derivatives. Repeat the
  modest gains at larger shapes before claiming a speedup.

- Establish stable four-caller Float64 evidence before adopting the explicit
  M1 `Fast(trmm_pack_columns=32)` candidate in a broader profile. The
  [concurrent and layout
  measurements](../bench/results/2026-10-29_m1_trmm_callers.md) support dense
  and padded real TRMM, but the four-caller Float64 repeat exceeded
  calibration limits. Cross-machine validation remains open; these results do
  not justify changing portable defaults or the complex preference.
- Confirm the explicit ComplexF32 `gemm_dots_max=16` choice on additional
  shapes, concurrent callers and other CPUs using the
  [audit grid](../bench/results/2026-11-04_m1_audit_followup.md). Obtain qualified
  evidence for Float64 cutoff 31 and Float32 batch-row threshold 65, retaining
  the small-output dot route in the regression grid. `op(A) = A` takes the
  GEMM dot route for one row; two rows and strided rows took 0.26 to 0.9
  times on narrow shapes on the Xeon but need dot kernels of non-unit-stride
  rows (1.8 MB of serialized code and data).
- Measure QR crossovers and TRMM packing beyond the shapes of the Xeon and
  M1 policy reports, GEMM packing and whole-inner-dimension unpacked paths. Use held-out shapes and bounded regressions before
  adding thresholds.
- Measure a separate prototype for fused rank-2k. On the Xeon `syr2k!` takes
  0.98 to 1.03 times two `gemmt!` passes; one pass (`syrk!` with an inner
  dimension of 2k as a proxy) was 1.28 to 1.57 times faster for k = 16
  (Float64, n = 256 to 2048), 1.05 to 1.18 times for k = 64 and equal for
  k = 256, so only short inner dimensions gain. Reuse access, arithmetic
  and tile code; give new schedules valid accuracy bounds and record their
  compilation cost before extending the specialization grid (`doc/design.md`,
  section 14, rule 5).
- The blocked Fast TRSM (`TRSM_FAST_BLOCK`) covers the left side and the right
  side with `op(A)` transposed; at orders 256 to 384, with 16 right-hand sides
  and from the right with `op(A) = A` it was slower on the Xeon, and with the
  tiles of a measured profile it lost at single shapes
  ([measurements](../bench/results/design_measurements.md#open-work)). The
  distance of TRSM to MKL is mostly in the tile and the diagonal blocks, not
  in the order of the sums.
- Extend the Fast SYMV/HEMV lane sums (`FusedSymv`), the blocked Fast TRSV
  (`BlockedTrsv`), the shared-A `gemv_batch!` through `gemm!`
  (`GEMV_BATCH_GEMM_COLUMNS`), the left TRSM blocks (`TRSM_FAST_BLOCK`), the
  recursive LU (`RecursiveGetrf`), the lower POTRI copies (`TransposedLauum`)
  and the interleaved complex dot products and masked real tails
  (`Interleaved`, `Masked`) beyond the
  [current M1 one-caller studies](../bench/results/2026-11-04_m1_current.md),
  against MKL on x86 and with concurrent callers. On the Xeon the
  batch's column pairs took 1.18 to 1.51 times the time of the
  `gemv_batch!` route through `gemm!` for Float32 `'T'` of 80 to 128
  columns with 16 batch columns, which the size bounds give to the pairs. Extend the explicit
  shared-A batched GEMV row threshold beyond the paired M1 cases. Confirm the
  ComplexF32 dot cost with adjacent pairs before choosing an M1 profile.
  Fast SYMV/HEMV with nonzero β and no workspace keep the default's row
  blocks. Check the narrow
  vectors of transposed TRMV and TRSV (`FAST_NARROW_ORDERS`) on additional
  layouts and callers; M1's 128-bit registers split the vectors differently.
- Obtain stable M1 alignment-peeling measurements for Float64 and complex
  Level 1 kernels, and for GEMV/TRMV. Use the calibrated Float32 Level 1
  [cost bounds](../bench/results/2026-11-03_m1_level1.md) when comparing
  additional types and machines. Extend paired QR reflector-head
  measurements (`QR_PEEL_ROWS`) beyond the current Float32 M1 case; its
  sub-1% difference does not establish a broad gain.
- The explicit Float64 NRM2 candidates of the [held-out M1
  results](../bench/results/2026-11-03_m1_level1.md) do not transfer to x86,
  where both regress at dense lengths ([x86
  results](../bench/results/2026-11-03_x86_level1_level2.md)); a short/long
  selection would be per machine, through a profile. Obtain stable M1
  measurements for the remaining reductions and the cross-batch SIMD prototype
  in `bench/level1_study.jl`, which on x86 gains only for real types up to 16
  rows. On x86 more accumulators for transposed GEMV and the fused rank-2
  prototype are slower than the default. Keep first-index IAMAX ties and NaN rules,
  scaled norms, rounded AXPY_DOT inputs, triangular access and unit-diagonal
  rules. New schedules must preserve supported generic fallbacks and share
  execution, workspace and accuracy selection.
- Refine the M1 congruence route measurements with full calibration and
  held-out shapes. The [screening
  results](../bench/results/2026-11-01_m1_sycong.md) identify complex
  symmetric order 32 (composition faster than the unprofiled Fast tile) and
  real `N` at `(m,n)=(512,64)` (composition faster than Fast's split) as
  candidates. On the Xeon neither transfers
  ([measurements](../bench/results/design_measurements.md#open-work)). A route
  for the M1 would be a profile choice, not a portable one. Obtain stable
  measurements for large ComplexF64 cases in both orientations and small
  Float64 `N`, whose repeats exceeded the drift gate. Extend to Float32, upper
  triangles, strided views and concurrent callers; separate packing/setup from
  packed-operand reuse. Measure neighboring small orders before changing
  `congruence_profile_composition`.

## Performance experiments

The [historical profile
observations](../bench/results/historical_profile_observations.md) preserve
earlier timings and their provenance limits. Use them as hypotheses, not as
current baselines.

- Compare explicit update tiles in complex POTRF/GETRF and solve/update/panel
  choices in TRTRI/POTRI. Measure complete factorizations as well as their
  constituent products. POTRF with a power-of-two leading dimension takes
  1.08 to 1.14 times (Float64, orders 256 and 512) the time with a padded
  one on the Xeon.
- Fast real transposed left TRMM without a workspace takes the tiles of
  `op(A)` up to order 256 (`TRMM_FAST_TILES`) and packs for
  `n >= max(16, m ÷ 16)`. On the Xeon the tiles were 1.14 to 1.41 times
  faster than the lanes at orders 384 to 768, and packing 1.23 to 2.01 times
  faster from order 384 with 16 to 32 columns (Float64 1024 × 32: 1.90).
  Refit both bounds there with held-out shapes. The packed diagonal blocks
  of the default TRMM with a workspace take 0.28 to 0.65 of its time at a
  rate of about half of the rest (Float32 27 against 45 to 56
  multiply-adds per ns); a packed diagonal-block kernel would gain at most
  1.1 to 1.35 times.
- The recursive Fast LU (`RecursiveGetrf`) covers at most 128 columns (64
  for complex types): inside the blocked form, recursive panels were slower
  than the default from order 256 on the Xeon. A recursive
  panel with interchanges along rows, or for wide matrices, needs its own
  measurement.
- Measure unpacked GEMM/SYMM/HEMM cache traffic and row-load blocks at large
  square orders. Compare against packing while preserving the chosen schedule.
- Extend the public-entry SYMV/HEMV measurements to Float64/ComplexF64,
  concurrent callers and x86 libraries. Obtain a second qualified M1
  default/OpenBLAS pass and compare Fast directly with library backends.
  Repeat isolated row-driver comparisons with complete cache metadata before
  adopting further vector-store, tail or width changes. Reduce the measured
  small-call Fast fallback overhead.
- Evaluate packing thresholds with more than one shape alternative for thin
  products. Include Float64 outputs of 16–24 rows, ComplexF32 row multiples
  of 32, and the row-block path for stored A. The real `a_columns` entries
  pack thin products of 2048 and 4096 rows beyond L2 where the packed call
  took up to 1.81 (Float64) and 1.60 (Float32) times the unpacked one on the
  Xeon (`src/tuning.jl`). The AVX-512 profile's both-transposed tile without
  a workspace took 1.28 to 1.37 times the default for Float32 at orders 512
  and 1024; row blocks of half a vector, faster in cache, took 1.47 to 1.51
  times there. The real widened rank-k floor of `Fast` (Float32 computed in
  Float64, 8 to 47 rows: 1.3 to 3.7 times faster packed), a threshold of
  `gemmt!` with both operands transposed (0.44 to 0.97 times on most shapes,
  up to 1.11 on others) and complex small-triangle cuts that depend on the
  inner dimension remain unmeasured outside the Xeon.
- GER of unit-stride vectors, which a generic y also takes after its copy,
  is 1.03 to 1.14 times slower than a plain loop compiled by LLVM, for A of
  64 to 256 KiB on the Xeon (Float64 1024 × 16
  1.12). The default `gemv_batch!` declines its column pairs with `'N'`
  from `GEMV_COLUMNS_BYTES` when β is zero or a workspace is passed, so
  that the batch keeps the bits of single `gemv!` calls; a pair kernel with
  the bits of the column route would remove a factor of 1.6 to 2.0 there.
  Check the M1 for the strided-y column groups and the copy of a generic y.
- Measure lane-width masks in `rget_partial`, single loads in complex gathers
  and shared B broadcasts across row-block tiles.
- The transposed blocks of the multi-column left TRSM tile take 1.87
  (Float32) and 1.52 (Float64) times the time of a plain step on the Xeon,
  from the row-address reloads and permutes that LLVM generates; the whole
  transposed solve takes 1.19 to 1.57 times the plain one for Float32.
  Solving the leftover columns of the TRSM tile through one non-inlined
  solve padded to a power of two cut first-call compilation 1.4 to 2.6
  times with the same bits and made ComplexF32 leftovers 21 to 33%
  faster, but added 25.6 MB to the image.
- The package image is 434 MB on the Xeon and loads in 0.67 s. Measure
  fewer inline tile forwarders, substitution-direction specialization,
  the existing narrow column tiles and additional image preferences against
  compilation time, retained code size and steady-state performance. Preserve
  explicit algorithm semantics and the bounded specialization grid.
- Extend [first-use probes](../bench/results/2026-10-30_m1_choice_latency.md)
  to additional flag pairs, views and wrappers. Extend the full AD probes
  and measure reductions in specialization and retained compiler data before
  expanding precompilation. Extend exact right-solve preparation to other
  caller workloads, recording setup and per-caller workspace capacity. Choose target-specific CI budgets
  from repeated comparable records rather than one machine's observation.

## Kernels and interfaces

- Banded and packed-storage BLAS, each with its own storage mapping and a
  name without "Packed", when a caller needs them.
- Derivatives.
  - Pullback kernels of the triple products, with stated compositions,
    when a caller needs one outside Enzyme; the Enzyme rules differentiate
    their chains of factors by the product rule with `gemm!`.
  - Pullbacks of the level 1 and level 2 kernels, short compositions, when
    a caller needs them outside Enzyme.
  - A rule for `sumsq`, which returns scaled accumulators whose derivative
    depends on the accumulator that takes each element, when a caller needs
    it.
  - Derivatives of eigendecompositions need an eigensolver, which the
    package does not have.

## Tests

- Generate from the kernel contract table the remaining cross-cutting checks:
  the default call against the call with `default_algorithm`, allocation, GC
  frames, concurrent calls, the workspace offset and guard protocol, the
  exceptional values and the scalar rules. Until then, add the symmetric,
  triangular-product and factorization kernels to the guard-page reads, the
  workspace tests, the exceptional-value tests and the GC-frame items.
- Static checks: JET reports of method errors and runtime dispatch on the
  entry points, a lint of `src/` for `muladd`, `@fastmath`, `@simd` and
  reassociating sums, and IR checks of every reduction.
- A seeded differential fuzzing item behind a test argument, run weekly, over
  shapes, layouts, odd tiles, small blocks and scalars, with the NRM2
  group-kind oracle and `Nrm2Sequential` at other parameters.
- Committed digests of `dev/hash_outputs.jl`, checked in CI on x86 and on
  AArch64 and tied to a version of the arithmetic contract, so that the
  cross-machine promise has a test.
- More layouts in the test catalogue: complex reinterpretations of real
  matrices, `Memory` operands, read-only arrays, and the reversed and zero
  strides that `test/matrix_stride_tests.jl` covers outside the catalogue,
  with an allocation check per kernel over the variants.
- Projection checks of large products in the tests and the harness. Retain
  deterministic interior tile-edge checks: sampled high-precision rows and
  columns in `bench/check.jl` do not exhaustively cover those edges.
- A static check that default and table tiles fit the register budget or are
  listed exceptions.
- An automated check of local documentation links outside the Documenter site.
- Use a pinned profile in the remaining per-push `Tuned` items.

## Harness and CI

- On the Xeon (Skylake), images of unchanged source differ by up to 1.22
  times in right TRMM and TRSM at orders 128 to 512 and in Float32 TRSV
  `'T'`, with the code layout of the image; with
  `JULIA_LLVM_ARGS=-x86-branches-within-32B-boundaries` the
  [before-and-after comparison](../bench/results/2026-11-06_x86_audit.md)
  gave equal times. Decide whether x86 comparisons build their images with
  that option, record it, and check whether the option costs default calls
  on hosts without the erratum.
- Add power-of-two and odd leading dimensions to the `trsm` suite, and
  narrow and wide B beyond 512 × 16 and 16 × 512.
- The weekly smoke run of the `symm`, `triangular` and `factorization`
  suites, uploaded records and reports, and a budget gate.
- One declared output per benchmark kernel instead of per-method overloads
  of `output_bytes`; a record schema version with a validator and an
  end-to-end test of `bench/run.jl`.
- Cold-cache operand rings, and further backends (Accelerate, BLIS,
  Octavian, StaticArrays) in isolated processes with verified one-thread
  operation.
- CI jobs for the codegen items with named targets, an AArch64 tier, and a
  weekly run against the lower compatibility bounds of the dependencies.
  Complete a current-source M1 codegen, package-image inspection and allowance
  run; record Julia/LLVM and CPU target so host-dependent limits are testable.

## Documentation and release

- Reduce the generated HTML of `guide.md`, `reference/derivatives.md` and
  `reference/level3.md` below Documenter's 100 KiB warning threshold, while
  preserving public-name coverage, navigation and cross-references.
- Deployment of the Documenter site: the Docs workflow deploys to the
  gh-pages branch on a manual trigger, which needs GitHub Pages enabled for
  that branch.
- Registration: a version, a NEWS file and citation metadata.

## Research directions

Additional arithmetic contracts beyond the existing dot-form GEMM and Fast
policies (compensated and binned sums), each with its association, depth bound
and reproducibility limits stated and without changing the defaults; a
deterministic threading layer as a separate package; a per-caller
cache-blocking planner; machine-checked depth counts; a scaled complex
division option; vectorized dual arithmetic (`doc/design.md`, section 2);
matrix hardware such as Arm SME; small fixed-size products with a portable
contract; and package images without inlining-only IR in Julia itself.

## Design questions

These questions need evidence:

- Which workloads justify additional specializations or precompiled profiles?
  Measure first-call and package-image costs as well as steady-state gains.
- Can one portable register budget account for scalar broadcasts and compiler
  splitting consistently across x86 and AArch64? Use generated code and the
  multi-machine default sweep before changing reduction defaults.
- Can additional layout-specific fast paths preserve the same arithmetic?
  Require bitwise comparison with the selected algorithm across layouts,
  including transposed TRMV's lane grouping.
- Which additional element types justify optimized paths? Preserve generic
  correctness and the arithmetic-dependent allocation contract.
