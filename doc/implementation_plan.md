# Open work

This plan contains unfinished work only. Current contracts belong in
[the design](design.md), user instructions in [the guide](src/guide.md), and
measurement methods and evidence in [the benchmark documentation](../bench/README.md).
Performance changes require numerical checks, allocation checks, and qualified
before/after measurements. Changes to reproducible arithmetic require a new
explicit algorithm or an explicit `Fast` choice.

## Correctness and validation

- Extend the [a priori QR panel bounds](theory/chapters/factorizations.tex)
  to compact block updates, inputs outside the medium range, and columns with
  more than 64 active tail entries. Relax the separation conditions for
  uncertain pivots and prove or replace the empirical dimension-only budgets. A change
  to reproducible reflector arithmetic requires an explicit algorithm.
- Verify that the new push and pull-request shards for the other, structured
  and Enzyme domains complete within 90 minutes on hosted Linux, and obtain a generic-x86 arithmetic and package-image
  result. The [November 28 run](history/ci_runtime_observations.md) records
  completed items, worker restarts and the interruption points. Measure each weekly shard on hosted Linux, including package-image
  construction, against the 90-minute job limit. The [M1 sweep after the NEON profile change](../bench/results/2026-11-28_m1_validation/README.md)
  took 65–103 minutes per shard.
  Choose `SHARD_OFFSET` again with `dev/shard_loads.jl` when the durations
  change. Profile the expensive AD items before changing shard sizes.
- Extend independent process selection to rank-k and stride sweep items where
  compilation memory requires it.
- Add targeted JET checks and a repeatable source audit for reassociation
  primitives. Extend reduction IR checks to the norm and matrix-vector loops.
  Add a weekly seeded differential-fuzzing grid over
  shapes, layouts, tiles, blocks and scalars, with independent norm oracles.
- Generate the Xeon arithmetic digest at revision `c415069` and compare it
  with the [archived Apple M1 baseline](../bench/results/2026-11-28_m1_validation/README.md).
  Compare full grids on Zen 4 and Sapphire Rapids, including BFloat16.
  Explicit `Fast` lies outside the cross-machine bitwise contract.
- Augment the large-product harness checks with tile-boundary samples and
  independent projections. The current sample already includes interior
  rows and columns.

## Shared policy resolution and derivatives

- Extend shared policy resolution beyond the existing GEMM/SYMM and TRSM role
  helpers. Resolve compute type, scalar kinds, algorithm support and operand
  access consistently in execution, workspace queries, accuracy queries and
  derivatives. Verify that type-only queries bound array-dependent choices.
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
  `potrs!`, `trtri!`, `potri!` and batched kernels.
- Extend the [65-by-17 M1 Enzyme probes](../bench/results/2026-11-28_m1_ad_budgets/README.md)
  and their [single-precision counterparts](../bench/results/2026-11-28_m1_ad_budgets/single-precision/README.md) to additional flags and scalar activity cases, and add full
  weighted and inverse-congruence calls. Define
  scratch and tape lifetimes before promoting the forward-congruence prototype into an AD rule. Add independent directional
  derivatives and adjoint identities alongside composition checks.

## Measurements still needed

- Confirm the aligned workspace-copy crossovers of Fast transposed TRMV and
  TRSV on new inputs and scales. Extend the [lower Float32 comparison](../bench/results/2026-11-28_m1_short_norm/README.md) to the other types. The
  upper-triangle Float32 batches still lack accepted calibration. Extend the
  unchanged-precision widened Fast comparison beyond dotc, GEMV and GEMM.
  [M1 workspace and widening measurements](../bench/results/2026-11-28_m1_kernels/README.md)

- Close the [M1 comparison gaps](../bench/results/2026-11-07_m1_simplification/README.md):
  obtain calibrated absolute times for two-caller Float32 GEMM at orders 32 and 64
  and for left TRMM and TRSM. Confirm the size of the order-64 transposed-left GEMM
  advantage and resolve the order-512 solve. Complete the remaining Level 3 grid.
  [Paired M1 timings and controls](../bench/results/2026-11-29_m1_two_caller_level3/README.md)
  Fill the missing Level 1 type/caller pairs and repeat the [one-caller Float64 grid](../bench/results/2026-11-28_m1_float64_comparisons/level1-focus/README.md) on new inputs. Extend the [long-vector comparison](../bench/results/2026-11-28_m1_float64_comparisons/README.md)
  to the other three BLAS types and repeat the [two-caller Float64 reductions](../bench/results/2026-11-28_m1_float64_comparisons/paired-long/README.md) on new dense inputs, qualify stride two and cover the modifying kernels. Repeat
  the long real norm comparisons that exceeded the drift limit, keeping the
  [failed OpenBLAS accuracy cases](../bench/results/2026-11-28_m1_kernels/README.md) separate.
  Obtain independent accepted repeats where only one backend pair is available. Run full Level 1/2 grids on x86 with OpenBLAS and
  MKL, and extend cross-platform comparisons to the remaining kernel families.
- Isolate the real SYMV and TRMM choices identified by the M1 audit. Confirm the
  [Float32 batch-four comparison](../bench/results/2026-11-28_m1_kernels/README.md) with
  independent inputs and callers. Repeat the lower Float64 SYMV slowdown near order 31 with independent inputs,
  obtain a calibrated two-caller Float32 pair and extend SYMV and TRMM to other layouts. Repeat the [Float32 upper SYMV crossover](../bench/results/2026-11-28_m1_backends/accelerate/triangle-mv/float32-crossover/README.md) on other inputs and qualify the lower triangle.
  Repeat isolated SYMV row-driver measurements with full cache metadata before changing
  stores, tails or vector widths.
- For left, lower Float32 TRMM, validate the narrower diagonal tile with one caller
  and on x86. Measure its package-image and first-call cost before choosing a profile.
  [Two-caller M1 diagonal tile results](../bench/results/2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/README.md)
  Test a change to the rectangular update at order 512. Locate the packing crossover
  between orders 65 and 128 on held-out inputs with different right-hand-side counts.
  [M1 driver timings and stack profiles](../bench/results/2026-11-29_m1_two_caller_level3/drivers/README.md)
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
- Obtain independent calibrated comparisons of dense Float32 upper Cholesky.
  Repeat the dense two-caller and padded one-caller ComplexF32 measurements. [M1 panel measurements](../bench/results/2026-11-28_m1_panels/README.md) Profile HERK/TRSM stages for large matrices.
- Validate weighted row-shape tuning on additional training distributions,
  held-out shapes and CPUs before recommending it. Repeat the Float64 order-256 right normal solve on independent inputs and qualify left and transposed solves. Extend the [ComplexF64 order-64 comparison](../bench/results/2026-11-29_m1_triangle_reuse/README.md) beyond left normal solves.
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
- Obtain a calibrated [short Float64 IAMAX repeat](../bench/results/2026-11-28_m1_kernels/iamax-repeats/README.md). Check the Float32 length and layout dependence before choosing a short-vector implementation.
  Repeat the checked scalar NRM2 measurements at large Float64 scales and
  confirm the Float64 crossover on fresh images and other CPUs before
  selecting it by length and layout.
  [M1 checked norms and scalar bound](../bench/results/2026-11-28_m1_short_norm/README.md)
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
- Fit stride thresholds on more leading dimensions and repeats, including
  the `:avx512` family. Test alternatives for its `a_rows` threshold and
  a multi-region rule for both-transposed products. Freeze candidate
  thresholds before testing new shapes around each crossover. Verify the [Float32 NEON fit](../bench/results/2026-11-28_m1_neon_fit/README.md)
  with calibrated public calls on the [held-out shapes](../bench/results/2026-11-28_m1_validation/two-caller-and-neon/README.md), including large outputs with short inner dimensions. Repeat the [dense Float64 normal/normal comparison](../bench/results/2026-11-28_m1_neon_fit/other-types/double-public/README.md) with fresh inputs, padding and concurrent callers. Obtain qualified public calls for the other [Float64 and ComplexF64 fits](../bench/results/2026-11-28_m1_neon_fit/other-types/README.md) and compare `a_block_bytes` with the shipped budget. Validate the [ComplexF32 NEON cutoff](../bench/results/2026-11-28_m1_neon_fit/other-types/rank-k-output/shipped/README.md) on a second AArch64 CPU. The [short and long inner-dimension checks](../bench/results/2026-11-28_m1_neon_fit/other-types/rank-k-edges/README.md) cover transposed HERK. Test narrower GEMM rules that avoid the [observed cutoff regressions](../bench/results/2026-11-28_m1_neon_fit/other-types/complex-public/README.md). On Zen 4 compare the
  measured profile with `:avx512` on packed and L2-sized products before
  changing the tile tie-break. [Xeon threshold study](../bench/results/2026-11-22_gemm_thresholds.md)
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
- Compare four- and six-column groups for complex transposed-left TRMM
  against package-image cost. Evaluate stride-aware packing of complex
  left `N` products at power-of-two orders, accounting for the workspace
  query's lack of layout information. Measure an explicit alternative for
  real transposed-left TRMM where regrouping with equal bits gives little gain.
- Measure three-column narrow complex GEMM tiles against the register
  budget on AVX2 and AVX-512. Try a tile along the output columns for
  products shorter than one row vector. Check stride-dependent packing
  when transposed ComplexF64 columns are at least 4 KiB apart, and isolate
  call overhead for orders 1–3 and ComplexF32 8×8×8 `NT`.
- Reduce SYMV column costs when the order is not a multiple of eight.
  Check misaligned upper columns, lower-group remainders and fixed
  per-column work with repeated package images.
- Compare a half-width ComplexF32 left TRSM tile at orders 8–20 with the
  added image size.
- Compare lower and upper POTRI with and without a workspace on the Xeon.
  For Float32 diagonal blocks below order 59, test 8- and 16-lane
  kernels against transposition. Profile the lower triangular inversion
  and block-row product with final blocks of 8–36 rows. Measure HERK on
  the transposed operand, Float64 column strides of 8 KiB, and the gathers
  in the lower path without workspace. Repeat the whole-call comparison
  with MKL from orders 192 for Float64 and 512 for Float32.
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
  orders and the fixed cost of the solve. Confirm the [M1 scalar-panel crossovers](../bench/results/2026-11-28_m1_kernels/README.md)
  for rectangular inputs and obtain independent public-entry repeats before
  choosing an order per type. Measure `GETRF_SCALAR_ORDER` on an AVX2 machine.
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
  repeated comparable records, using the [268 first-call measurements on the M1](../bench/results/2026-11-28_m1_compilation/README.md) as a baseline.
- Measure first-use latency and image cost for complex compositions and
  noncontiguous matrix operands. Include the canonical drivers used by
  `gemm!`, `syrk!` and `gemmt!`. At orders 2–4, compare complex
  canonical addressing with a direct call on the view.
- Measure image size, build time and peak memory on the current workload on x86.
  The earlier [Xeon image study](../bench/results/2026-11-26_image_size.md)
  used `e2157bf`, which precompiled implicit wide tiles for additional
  Level 3 kernels. Evaluate configurable workload element types, the image
  cost of one- through five-column tiles, and heap compression against
  first-call time, process memory and disk usage.
- Send Julia a reproducible case for duplicated inlined `llvmcall` bodies
  across image partitions, with the counts from the Xeon image study.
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
- Repeat the [Xeon comparison](../bench/results/2026-11-24_xeon_comparison.md)
  on a quiet host for the disturbed MKL Level 1 and composition records,
  the missing OpenBLAS composition pairs, the full factorization suite,
  and incomplete two-caller Level 3 and composition runs. Extend to
  non-focus grids and other CPUs.
- Check the [plain GEMM shape rule](../bench/results/2026-11-22_plain_shapes.md)
  on other x86 CPUs with `bench/plain_calls.jl grid`. Include transposed
  operands where the faster tile depends on the inner dimension.
- Add small contract cases for ignored components, zero scalars, mixed
  activity and workspace thresholds. The remaining compilation of the
  contract items is one entry specialization per kernel and array type: the
  item for offset axes takes 61 s and the item for abstract element types
  27 s on the Xeon, nearly all of it compilation.
- Extend the TRSM suite to odd/power-of-two leading dimensions and more narrow
  and wide right-hand-side shapes.
- Measure the limits of the acceptance rule for same-bits changes
  (`bench/placement.jl`, `LIMITS`) on padded M1 images with repeated qualified
  processes per image. Compare the [rebuilt unpadded image and type-specific process repeats](../bench/results/2026-11-28_m1_compilation/placement-zero-repeat/README.md) with additional paddings beyond the [seven-step image](../bench/results/2026-11-28_m1_compilation/placement-seven/README.md). The original [unpadded and first padded M1 images](../bench/results/2026-11-28_m1_compilation/placement-one/README.md) each have one qualified process. Repeat on a second x86 CPU, where
  `setarch -R` and huge pages have other equivalents, and extend its grid to
  Level 1 and Level 2 kernels and to views. The paddings shift the code by
  multiples of 16 bytes; compare with builds that differ by an unrelated
  source change. Building both trees into one image would leave the
  unchanged kernels at the same addresses and resolve smaller differences.
- Add weekly smoke coverage and retained reports for symmetric, triangular and
  factorization suites, with meaningful budget limits. Add pullback rows
  (time relative to the primal), widened GEMM/TRSM rows and first-call
  compilation per type to the composition and factorization suites. Ensure
  each composition row records the workspace actually passed, including
  when the CLI requests a method without workspace.
- Track the Enzyme items for strided views, factorizations, structured
  triple chains and multiple ComplexF64 directions on CI. Split an item
  if it approaches the 1,800-second timeout.
- Extend the timing protocol for in-place Level 1 operations to collect
  at least 50 clock ticks per sample without changing their inputs.
- Extend the [M1 comparison of Fast and the two measured-profile modes](../bench/results/2026-11-28_m1_validation/two-caller-and-neon/four-policies/README.md) beyond two-caller Float32 GEMM. Repeat the [M1 BLIS numerical check](../bench/results/2026-11-28_m1_backends/README.md)
  with a corrected native library before using it for throughput comparisons.
  Extend BFloat16 coverage beyond the small widened products. Smoke-test ArmPL on
  Graviton.
- Run the rented-machine measurements of
  [the harness](../bench/README.md#3-rented-machines) on a Zen 4 and a
  Graviton 3 or 4 bare-metal host, optionally Sapphire Rapids and Zen 5.
- Define one output description per benchmark kernel and validate the
  complete record schema independently of the timing protocol version.
  Exercise malformed records and CLI error exits alongside the existing
  weekly comparison smoke runs.
- Add cold-cache operand rings and isolated Accelerate, Octavian and
  StaticArrays backends, verifying one-thread library operation. Obtain calibrated [upper Float64 SYMV repeats](../bench/results/2026-11-28_m1_backends/accelerate/triangle-mv/repeats/README.md) for dense and padded inputs. Isolate the dense lower Float32 slowdown at order 31 on fresh inputs. Repeat the GEMM flag and layout combinations that exceeded the calibration limit with [one and two callers](../bench/results/2026-11-28_m1_backends/accelerate/gemm/callers/README.md).
- Add named-target codegen jobs, an AArch64 tier and dependency lower-bound
  jobs. Repeat the [padded Float32 row-panel comparison](../bench/results/2026-11-28_m1_drivers/README.md)
  with dense operands, two callers and fresh remainder shapes. Repeat the [M1 tile timings](../bench/results/2026-11-28_m1_row_tiles/README.md)
  for the other precisions and measure triangular tiles before setting stack-access limits. See the
  [M1 native-code checks](../bench/results/2026-11-27_m1_codegen.md).
- Add a persistent check of local documentation links outside Documenter.
  Verify repository-side Pages configuration when deployment is requested.
  The manual Docs workflow already builds and deploys the site.
- Measure the current bounds-checked image build on a 16 GB CI runner
  against the 90-minute job limit.
- Decide on the candidates that the
  [test review](history/2026-11-26_test_review.md) left: the Enzyme item of
  strided views through direct rule calls (980 s), the widened derivative
  items on arrays that are not widened (900 s), three storage types of one
  forwarding rule in the widened compositions (600 to 800 s), two of the
  four element types of the Level 3 allocation items under `:sweep` (up to
  2000 s), the Hermitian kernels on real element types in the grids outside
  `symm_tests.jl`, and the tests of the scripts of finished studies under
  `bench/` (9 minutes).
- Choose the registration version and add citation metadata.

## Defaults before publication

- Measure the defaults that follow the Xeon W-2145 on an M1 and an AMD
  machine before the first release: `TRMM_TRANSPOSED_TILES`,
  the remaining operand flags, type/kernel pairs and caller counts at [task workspace thresholds](../bench/results/2026-11-29_m1_task_workspace/other-types/README.md), including scratch reuse across calls, `QR_WIDE_BLOCK`, and the Fast thresholds of TRSM, GETRF, TRTRI,
  TRMM and the GEMM inner products.
- Right `trsm!` with a workspace: validate on the M1 and an AVX2 CPU the
  refitted right thresholds, the orders and rows from which a right solve
  above order `kc` packs (`trsm_right_order`), and the condition on columns
  nearly a multiple of 4 KiB apart (`near_page_stride`), for `trsm!` and
  for the real right `trmm!` (`trmm_near_packs`). Extend the [M1 Float64 right-solve
  comparison](../bench/results/2026-11-28_m1_drivers/README.md) to other types, triangle flags
  and fresh shapes around orders 191 and 513. Validate there also the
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
- Compare the timed GEMM tile and explicit wide-product profiles on Zen 4
  or Zen 5, an AVX-512 CPU with one FMA unit and an AVX2 CPU. Use
  `bench/plain_calls.jl grid` for GEMM and `bench/plain_kernels.jl` for
  the other Level 3 kernels. Extend the [dense Float32 M1 tile comparison](../bench/results/2026-11-29_m1_float32_tiles/README.md) to the other BLAS types, padded operands and concurrent callers.
- Validate explicit wide-product profiles for rectangular LU and QR and both
  triangles of the inverses on fresh shapes around the measured crossovers.
  Seed and record the inputs and alternate the order in which tiles are timed.
- Measure the QR blocked/unblocked crossover below the task workspace
  threshold on fresh inputs around order 65, where the [M1 Float64 comparison](../bench/results/2026-11-28_m1_drivers/README.md)
  found a slowdown on the first blocked square order.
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
