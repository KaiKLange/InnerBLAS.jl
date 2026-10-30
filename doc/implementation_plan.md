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

1. **Restore CI execution.** Investigate the account or runner restriction
   behind `startup_failure` before jobs launch, then validate the current
   main branch. The latest recorded example is revision `36c1e8b`, run
   [40979361409](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/40979361409),
   with no jobs. This is not a passing run or evidence of a test failure.
   Check Actions billing/spending limits with an appropriately authorized
   account; the available CLI token could not inspect those settings. Also
   complete the parameter sweep interrupted by a runner shutdown signal in
   the October 26 weekly run. Pushes and manual CI triggers still require
   explicit authorization under the repository Git policy.

2. **Complete the complex Enzyme triple-product integration checks.** Run the
   product and congruence finite-difference items with a bounded test runner
   and a prepared Enzyme environment. The local product item exceeded its
   30-minute budget without a result; direct chain tests cover the algebra
   but do not replace compiler integration.

## Organization and derivative coverage

- Share policy resolution at the entry points. Separate the resolved compute
  type and scalar kinds, the supported schedule, and each operand's access
  capability. Execution, workspace queries, accuracy queries and derivative
  compositions must use the same decisions. Extend the shared GEMM/SYMM and
  derivative helpers to other families; retain the public algorithm wrappers
  and avoid adding policy parameters to every tile type. A type-only query must still
  cover the cases that only an array-aware entry can distinguish.
- Extend per-operand access only after the measurements listed below. Keep
  triangle selection and real/unit diagonal information in structural access,
  arithmetic in the tile primitives, and substitution order in the drivers.
- For future vectorized dual arithmetic, specify the value/partial register
  representation and load/store conversions before adding a kernel. Preserve
  all-component scalar quick-path tests and value-based branches. Continue
  using the scalar extension as the oracle. Keep integer overflow policy
  separate from floating-point precision and reassociation: checked and
  saturating operations cannot inherit floating-point Fast transformations.
- Extend derivative boundary coverage across native mixed types, shadow
  types, inactive inputs, batch directions and extreme finite magnitudes.
  Extend rule-level derivative-chain measurements to small and rectangular
  shapes, other machines and complete Enzyme calls, including first use.
  Use independent directional derivatives and adjoint identities alongside
  exact-composition tests. Test the documented QR zero-reflector branch
  separately from finite differences across its discontinuity.

## Measurements to repeat

- Compare every kernel with OpenBLAS and MKL on an x86 host and with OpenBLAS
  on an Apple M1, at one thread and with several callers, and restate the
  results with their revision and calibration limits. The exploratory M1
  [baseline](../bench/results/2026-10-24_m1_performance.md) and
  [QR/TRMM policy](../bench/results/2026-10-24_fast_policy.md) samples exceeded
  the drift gate; they do not establish a current-source cross-platform baseline.
- Re-measure the profile tables of `src/tuning.jl` (tiles, row blocks, GEMM,
  rank-k and TRSM thresholds) on the current kernels. `TRSM_COLUMN_ORDERS`
  and the left entries of `TRSM_THRESHOLDS` come from one Xeon and depend
  on the cache sizes; they need a check on AArch64 and with the tiles of
  the NEON profile, which takes the portable entries. The thresholds
  `large` with `op(A)` transposed predate the AVX-512 entries and were not
  measured with its tiles, and Float64 left solves of 8 to 12 columns at
  order 1536 take up to 1.3 times the packed time, which one more
  threshold would cover. Extend the NEON
  sweeps to strides, alignments, scalars and transpose variants, to a second
  AArch64 CPU and to concurrent callers. Validate caller-weighted ComplexF32
  row blocks on held-out shapes. A profile needs held-out shapes, numerical
  checks and a bounded worst-case slowdown.
- Resolve the remaining [M1 TRSM caller calibration gaps](../bench/results/2026-10-30_m1_trsm_callers.md)
  before broader profile adoption: four-caller Float64 normal solves,
  four-caller ComplexF64 solves and padded two-caller Float64 normal solves
  at order 255. One/two dense callers and most view configurations passed;
  gains depend on precision and layout. The [32-bit profile and held-out checks](../bench/results/2026-10-30_m1_trsm_32.md)
  favor NEON for right-side Float32 and ComplexF32. Their
  [one/two-caller layout checks](../bench/results/2026-10-30_m1_trsm_callers_32.md)
  passed calibration, with layout-dependent gains and a small strided-A
  ComplexF32 transposed regression. The [four-caller checks](../bench/results/2026-10-30_m1_trsm_four32.md)
  retain the Float32 gains, but ComplexF32 remains unvalidated after failed
  calibration of originals and smaller repeats. Extend the
  [single-caller flag checks](../bench/results/2026-10-30_m1_trsm_flags.md)
  beyond the [two-caller upper-unit T/C view grid](../bench/results/2026-10-30_m1_trsm_flagviews.md)
  before broadening the claim. That grid shows a 17.8% worst slowdown for
  ComplexF64 unpacked with strided A; keep explicit choices bounded by layout
  and flags rather than adopting a blanket unpacked preference. The
  [packing diagnostic](../bench/results/2026-10-30_m1_trsm_packing_diagnostic.md)
  reproduces that regression at 48 right-hand sides while forced packing
  regresses at seven; evaluate both time and per-caller workspace capacity
  when extending the selection policy.
  Left-normal Float64 order 384 also lacks calibrated single-caller evidence.
- Implement the reserved cache-block sweep of `bench/tune_gemm.jl` for `mc`,
  `kc`, `nc` and the thresholds, with several caller counts; `kc` stays
  explicit because it changes the association. Report image size and
  first-call compilation alongside throughput.

## Fast policy performance

- Establish stable four-caller Float64 evidence before adopting the explicit
  M1 `Fast(trmm_pack_columns=32)` candidate in a broader profile. The
  [concurrent and layout measurements](../bench/results/2026-10-29_m1_trmm_callers.md)
  support dense and padded real TRMM, but the four-caller Float64 repeat
  exceeded calibration limits. Cross-machine validation remains open; these
  results do not justify changing portable defaults or the complex preference.
- Obtain stable normal Float64 measurements near small-output, long-inner
  GEMM and extend transpose-dependent profile comparisons to concurrent callers
  and layouts before proposing a threshold. The
  [held-out M1 results](../bench/results/2026-10-29_m1_gemm_heldout.md) confirm
  transposed regressions from forced unpacked and NEON choices; normal
  Float64 batches and their smaller repeats exceeded calibration limits.
- Measure broader QR/TRMM choices, GEMM packing and whole-inner-dimension
  unpacked paths, blocked HEGST/SYGST and shared-A batched GEMV through GEMM.
  Use held-out shapes and bounded regressions before adding thresholds.
- Measure separate prototypes for GEMM trailing updates in TRSM, fused rank-2k
  and lane-grouped SYMV/HEMV. Reuse access, arithmetic and tile code; give new
  schedules valid accuracy bounds and record their compilation cost before
  extending the specialization grid.
- Measure alignment peeling and short/long reduction selection, additional
  accumulators for transposed GEMV, cross-batch SIMD, fused rank-2 updates,
  and long-inner-dimension triangle/Gram dot products. Keep first-index IAMAX
  ties and NaN rules, scaled norms, rounded AXPY_DOT inputs, triangular access
  and unit-diagonal rules. New schedules must preserve supported generic
  fallbacks and share execution, workspace and accuracy selection.
- Compare Split congruences and whole-matrix compositions on tall/narrow
  shapes, including M1, before choosing Split automatically. Compare
  packing/setup separately from repeated packed-operand reuse. No general
  crossover is established by the current square-matrix measurements.
- Before adding tile specializations, record a parent-tree baseline for
  first-call time, image/code size and peak compilation memory, and state an
  incremental budget. Validate selected thresholds on held-out shapes, all
  four BLAS types, relevant flags and independent callers, with a bounded
  worst-case regression.

## Performance experiments

The [historical profile observations](../bench/results/historical_profile_observations.md)
preserve earlier timings and their provenance limits. Use them as hypotheses,
not as current baselines.

- Compare explicit update tiles in complex POTRF/GETRF and solve/update/panel
  choices in TRTRI/POTRI. Measure complete factorizations as well as their
  constituent products.
- Measure real transposed left TRMM with narrow and wide right-hand sides,
  with and without workspace. Include the lower-POTRI use case and bounded
  register blocks; do not infer a crossover from square products alone.
- Measure unpacked GEMM/SYMM/HEMM cache traffic and row-load blocks at large
  square orders. Compare against packing while preserving the chosen schedule.
- Profile real SYMV's column-group width, transposes, loads and accumulator
  traffic. Compare workspace and no-workspace paths for nonzero beta.
- Measure small-output GEMM with long inner dimensions and both stored and
  transposed operands. Account for lane reductions and repeated matrix reads;
  keep a different association explicit or inside Fast.
- Evaluate packing thresholds with more than one shape alternative for thin
  products. Include Float64 outputs of 16–24 rows, ComplexF32 row multiples
  of 32, and the row-block path for stored A.
- Measure transposed GEMV with contiguous x and strided y, and GER with
  contiguous A and generic y, before extending per-operand access selection.
- Measure lane-width masks in `rget_partial`, single loads in complex gathers,
  short NRM2 schedules and shared B broadcasts across row-block tiles.
- Measure fewer inline tile forwarders, substitution-direction specialization,
  narrow column tiles and additional image preferences against compilation
  time, retained code size and steady-state performance. Preserve explicit
  algorithm semantics and the bounded specialization grid.
- Extend [first-use probes](../bench/results/2026-10-30_m1_choice_latency.md)
  to flag pairs, views, wrappers and derivative callers, and record both
  setup and per-caller workspace capacity. Choose target-specific CI budgets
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
  matrices, `Memory`, read-only arrays, reversed and zero strides, with an
  allocation check per kernel over the variants.
- Projection checks of large products in the tests and the harness. Retain
  deterministic interior tile-edge checks: sampled high-precision rows and
  columns in `bench/check.jl` do not exhaustively cover those edges.
- A static check that default and table tiles fit the register budget or are
  listed exceptions.
- An automated check of local documentation links outside the Documenter site.
- A shorter push suite: a pinned profile in the per-push `Tuned` items and
  reduced tile grids on push, the full grids weekly.

## Harness and CI

- Integrate TRSM into the standard suite catalogue; its residual checker,
  backend adapters and focused profile/caller harness already exist. Add
  TRSV/TRMV suites and cover applicable sides and flags, narrow and wide B,
  and power-of-two and odd leading dimensions.
- The weekly smoke run of the `symm`, `triangular` and `factorization`
  suites, uploaded records and reports, and a budget gate.
- One declared output per benchmark kernel instead of per-method overloads
  of `output_bytes`; a record schema version with a validator and an
  end-to-end test of `bench/run.jl`. Move pointer acquisition inside
  `GC.@preserve` in the stream kernels of `bench/calibration.jl`. Use
  `zdscal`/`csscal` for complex vectors with real scaling in the library backend.
- Cold-cache operand rings, and further backends (Accelerate, BLIS,
  Octavian, StaticArrays) in isolated processes with verified one-thread
  operation.
- CI jobs for the codegen items with named targets, an AArch64 tier, and a
  weekly run against the lower compatibility bounds of the dependencies.
  Complete a current-source M1 codegen, package-image inspection and allowance
  run; record Julia/LLVM and CPU target so host-dependent limits are testable.

## Documentation and release

- Split the large derivative and matrix reference pages by family to keep
  their generated HTML below Documenter's 100 KiB warning threshold, while
  preserving public-name coverage and cross-references.
- Deployment of the Documenter site: the Docs workflow deploys to the
  gh-pages branch on a manual trigger, which needs GitHub Pages enabled for
  that branch.
- Registration: a version, a NEWS file and citation metadata.

## Research directions

Additional arithmetic contracts beyond the existing dot-form GEMM and Fast
policies (compensated and binned sums), each with its association, depth bound and
reproducibility limits stated and without changing the defaults; a
deterministic threading layer as a separate package; a per-caller
cache-blocking planner; machine-checked depth counts; a scaled complex
division option; matrix hardware such as Arm SME; small fixed-size products
with a portable contract; and package images without inlining-only IR in
Julia itself.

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
