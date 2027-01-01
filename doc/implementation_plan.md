# Open work

This plan contains unfinished work only. Current contracts belong in
[the design](design.md), user instructions in [the guide](src/guide.md), and
measurement methods and evidence in [the benchmark documentation](../bench/README.md).
Performance changes require numerical checks, allocation checks, and qualified
before/after measurements. Changes to reproducible arithmetic require a new
explicit algorithm or an explicit `Fast` choice.

## Correctness and validation

- Extend the [QR bounds](theory/chapters/factorizations.tex) to complete
  multi-block factorizations with uncertain interior pivots and to columns
  with mixed extreme scales. Find tighter usable bounds for wide compact
  blocks. The two-entry finite complex counterexample rules out a general
  dimension-only stability guarantee for the current reflector. A scaled
  construction would need an explicit algorithm and independent bounds.
- Confirm that the generic-x86 job completes on a hosted runner with the
  Float64-only workload. Inspect peak memory in the `/usr/bin/time -v` log.
  Leave enough time for each domain shard to finish within 90 minutes even
  on slower runners ([observations](history/ci_runtime_observations.md)).
  Check how moving the extra Enzyme activity cases and factorization
  signatures to sweeps affects both tiers on hosted runners. Verify the
  Julia 1.13.0 entry checks and the ARM digest on hosted runners. Check
  that all twelve sweep shards and both harness jobs finish within 90 minutes.
  Choose `SHARD_OFFSET` again with `dev/shard_loads.jl` when the durations
  change.
- Verify that hosted shards load the shared package image for each Julia
  version and bounds setting. Compare image hashes, worker restarts and
  shard durations against the 90-minute limit. Decide whether the weekly matrix keeps
  three full configurations (Julia 1.13.0 with one and four threads, the
  current release with one thread) or one full configuration plus the
  concurrency items at four threads.
- Extend independent process selection to rank-k and stride sweep items where
  compilation memory requires it.
- Add a repeatable source audit for reassociation primitives. Extend
  reduction IR checks to the norm and matrix-vector loops.
  Extend the weekly seeded differential items (`test/fuzz_tests.jl`), which
  cover the matrix products, the structured Level 3 kernels and Level 2
  with the four standard algorithms, to Level 1, the factorizations and the
  compositions, to every `GEMM_TILES` tile and explicit blocks, to widened
  algorithms with bounds that count stores, to pullbacks and `sumsq`, and to
  nonfinite scalars and elements with the class rules of the design.
- Generate Xeon and M1 arithmetic digests at one current revision and
  compare them; the [archived Apple M1 baseline](../bench/results/2026-11-28_m1_validation/README.md)
  is at `c415069`. Confirm the first result of the weekly digest comparison.
  Compare full grids on Zen 4 and Sapphire Rapids, including BFloat16.
  Explicit `Fast` lies outside the cross-machine bitwise contract.
- Keep a real scalar real when multiplying a tangent or cotangent. A
  complex scalar with zero imaginary part puts NaN beside an infinite
  component. Check the direct branch of reverse `symv!` and `hemv!`,
  reverse `syr!`, `syr2!` and `her2!`
  (`ext/enzyme/symv.jl`), reverse `syr2k!` and `her2k!`
  (`ext/enzyme/triangle_products.jl`) and forward `rot!`
  (`ext/enzyme/vector_updates.jl`). Reproduce each with a nonfinite seed
  before changing it.

## Shared policy resolution and derivatives

- Extend the [M1 integer-scalar first-call comparison](../bench/results/2026-12-01_m1_review/README.md)
  beyond AXPY, SYR and weighted GEMM. Investigate the residual
  first-call cost of workspace-free plain GEMM on x86. Extend shared operand
  access and algorithm-support checks to compositions and their derivatives,
  with mixed storage types and inactive operands.
- Check the [dense double-precision rank-update rules](../bench/results/2026-12-17_m1_ac/README.md)
  on a second architecture before extending the structured product to
  other layouts. Include tape copies, conjugation and active scalars.
- Extend the [65-by-17 M1 Enzyme probes](../bench/results/2026-11-28_m1_ad_budgets/README.md)
  and their [single-precision counterparts](../bench/results/2026-11-28_m1_ad_budgets/single-precision/README.md) to additional flags and scalar activity cases, and add full
  weighted and inverse-congruence calls. Define
  scratch and tape lifetimes before using the buffered forward-congruence
  prototype in the existing rule. Check its directional derivatives and
  adjoint identities against independent oracles.

## Measurements still needed

- Validate the x86-64 orders from which Fast copies a strided vector for
  transposed TRMV and TRSV (`fast_copy_order`,
  [Xeon grid](../bench/results/2026-12-03_xeon_small_rules/README.md)) on an
  AVX2 CPU and a Zen CPU, and measure orders above 1024; the Float64 solve
  with the copy lost at orders 640 and 1024. Check the [AArch64
  copy thresholds](../bench/results/2026-12-17_m1_ac/README.md) on a second
  CPU, including negative steps and both complex transpose flags.
- Check the [matching-type strided AXPBY gains](../bench/results/2026-12-01_m1_seven/README.md)
  on another architecture before specializing unchanged-precision widening.
- Validate the x86-64 shapes at which small SYMM and HEMM borrow the task
  workspace (`symm_task_shape`,
  [Xeon grid](../bench/results/2026-12-03_xeon_small_rules/README.md)) on an
  AVX2 CPU. Check a shape condition above the general work threshold for
  thin right products of orders 64 and 96 on Xeon. On a second AArch64 CPU,
  check [dense and stepped borrowing](../bench/results/2026-12-17_m1_ac/README.md)
  with fresh and reused task buffers.
- Complete the remaining Level 3 shapes and layouts beyond the
  [dense two-caller Float32 comparisons](../bench/results/2026-11-30_m1_product_followup/README.md).
  Fill the missing Level 1 type/caller pairs and repeat the [one-caller Float64 grid](../bench/results/2026-11-28_m1_float64_comparisons/level1-focus/README.md) on new inputs. Extend the [long-vector comparison](../bench/results/2026-11-28_m1_float64_comparisons/README.md)
  to the other three BLAS types and repeat the [two-caller Float64 reductions](../bench/results/2026-11-28_m1_float64_comparisons/paired-long/README.md) on new dense inputs, qualify stride two and cover the modifying kernels. Repeat
  the long real norm comparisons that exceeded the drift limit, keeping the
  [failed OpenBLAS accuracy cases](../bench/results/2026-11-28_m1_kernels/README.md) separate.
  Obtain independent accepted repeats where only one backend pair is available. Run full Level 1/2 grids on x86 with OpenBLAS and
  MKL, and extend cross-platform comparisons to the remaining kernel families.
- Repeat the [M1 rectangular batch GEMV workspace comparison](../bench/results/2026-12-01_m1_seven/README.md)
  on Xeon and a second AArch64 machine. Check the unpacked AArch64 ranges
  with one and two callers, including odd leading dimensions.
  Confirm the [Float32 batch-four comparison](../bench/results/2026-11-28_m1_kernels/README.md)
  with independent inputs and callers.
- Confirm the [Float32 SYMV crossover](../bench/results/2026-12-17_m1_ac/README.md)
  on a second AArch64 CPU. Check orders 29–32 separately before adding a
  remainder rule for incomplete blocks.
- Measure the narrow diagonal tile for left, lower Float32 TRMM on x86 and a
  second AArch64 CPU before choosing a profile. Validate a packing rule that distinguishes order remainders and right-hand-side
  counts beyond the [M1 padded grid](../bench/results/2026-12-01_m1_review/README.md). For dense squares,
  prioritize diagonal arithmetic at order 128 and rectangular updates at 512.
  [M1 tile, packing and compilation measurements](../bench/results/2026-11-30_m1_trmm/README.md)
- Re-measure profile tiles, row blocks and packing thresholds on current code,
  a second x86 CPU and a second AArch64 CPU, with `bench/fit_thresholds.jl` and
  `bench/tune_gemm.jl --profile=measured`. Validate cache-sensitive TRSM
  column-order and left-solve thresholds with NEON and AVX2 tiles, and the
  left thresholds of the default and of the `:avx512` profile, refitted on
  the Xeon W-2145, on a second AVX-512 CPU.
  Extend GEMM cache-block sweeps to held-out shapes, layouts and caller counts,
  and record package-image construction and first-call compilation costs.
- Extend the [M1 TRSM comparisons](../bench/results/2026-12-02_m1_rectangular_kernels/README.md)
  to upper and unit triangles and transposed or conjugated views. Measure
  the time and workspace tradeoff of forced packing with strided A.
- Obtain independent calibrated comparisons of dense Float32 upper Cholesky.
  Repeat the dense two-caller and padded one-caller ComplexF32 measurements. [M1 panel measurements](../bench/results/2026-11-28_m1_panels/README.md) Profile HERK/TRSM stages for large matrices.
- Repeat the Float64 order-256 right normal solve on independent inputs and qualify left and transposed solves. Extend the [ComplexF64 order-64 comparison](../bench/results/2026-11-29_m1_triangle_reuse/README.md) beyond left normal solves.
- Test the remaining Xeon-derived choices on M1 and, where missing, AVX2:
  elementwise alignment heads, norms of views, right TRSM tile width,
  transposed small-order solves, remainder order, small rank-k thresholds,
  one/two-column GEMM tiles, GEMV unroll counts, and Fast shared-A batch size
  bounds. Measure footprint assumptions for complex packed tiles.

- Validate on the M1 and a rented x86 and AArch64 CPU the choices fitted only
  on the Xeon W-2145: `TRSV_REFERENCE_ORDERS`, `TRSV_FAST_BLOCK`,
  `FAST_SYMV_DEFAULT_ORDERS`, the Float64 `SYMV_ROW_VECTORS`, the narrow left
  TRSM tiles, the partial row blocks of TRSM and TRMM tiles, the leftover
  blocks of the right TRMM groups, `TRTRI_FAST_UNBLOCKED_ORDER`,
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
  `a_rows` and `rank_k_small` thresholds.
- Validate on a second AVX-512 CPU the orders from which a complex left TRMM
  with `op(A) = A` keeps the default tile under a profile with the first
  unpacked tile of `:avx512` (`TRMM_WIDE_PROFILE_ORDERS`,
  [Xeon grid](../bench/results/2026-12-03_xeon_small_rules/README.md)), and
  measure the other tiles of `:avx512`, the `:avx2` and `:neon` profiles, an
  explicit `BySize` and `Tuned()`, which keep the profile's tile, in the same
  way. `Fast(Tuned())` without a workspace below the work of the task
  workspace also keeps the tile of the tuned profile: measure whether the
  dispatch on the stored profile costs less than the tile gains at orders 32
  to 63. At order 8 the `:avx512` tile
  took 1.2 to 1.4 times the time of the default tile for Float64 and
  ComplexF32, with one order and one seed measured: measure orders 2 to 16
  for every type.
- Complex left TRMM that packs by the tile on x86-64 (`TRMM_LEFT_TILE_PACK`,
  [record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#left-trmm-under-the-avx512-profile)):
  validate the orders on a second AVX-512 CPU, and measure the other two
  complex tiles of `:avx512`, which keep the rule of the default tile.
  Measure a rule for the ComplexF64 shapes with a transposed or conjugated
  `op(A)` that the rule leaves unpacked: with 8 callers the products with
  four times as many columns as rows took 0.61 to 0.91 of the unpacked time
  at orders 192 to 320 and the squares of orders 192 to 256 0.82 to 0.93,
  while the conjugated upper product took 1.02 to 1.06 at 320 × 320 and
  0.97 to 1.06 with a quarter as many columns as rows at orders 192 to 500.
  Measure `op(A) = A` at orders 768 to 959 with every flag and shape (at
  768 × 768 the packed driver took 0.91 and 0.97 of the time of the default
  tile with 8 callers for ComplexF64 and 0.87 for ComplexF32). For
  ComplexF32 measure orders below 192 and products with fewer columns than
  a quarter of the rows. In a second measurement with 8 callers the packed
  driver took, of the time of the route that the rule selects, 0.70 for the
  transposed lower product of ComplexF64 of 448 × 448, 0.68 at 480 × 479,
  where the time steps at `n = m` (12.8 ms against 8.7 ms at 480 × 480),
  0.84 at 512 × 127, and with `op(A) = A` 0.88 at 896 × 896 and 0.80 at
  960 × 239; for ComplexF32 0.72 at 160 × 160, 0.79 at 192 × 47 and 0.84
  to 0.86 with `op(A) = A` at 896 × 896; the conjugated upper product of
  ComplexF64 of 320 × 320 took 1.05 to 1.06. Measure the default packed
  tile for the transposed
  products with 8 callers, where one measurement at order 1024 took 120 ms
  packed against 158 ms.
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
  thresholds before testing new shapes around each crossover. Check the
  Float64 NN packing boundary on another AArch64 CPU. For Float32 TN, test
  a rule that keeps large shallow outputs packed and admits thin deeper
  products. Use held-out output sizes and inner dimensions around 36 for the
  [129×24 case](../bench/results/2026-12-02_m1_rectangular_kernels/README.md).
  Obtain qualified public calls for the other [Float64 and ComplexF64 fits](../bench/results/2026-11-28_m1_neon_fit/other-types/README.md) and compare `a_block_bytes` with the shipped budget. Validate the [ComplexF32 NEON cutoff](../bench/results/2026-11-28_m1_neon_fit/other-types/rank-k-output/shipped/README.md) on a second AArch64 CPU. The [short and long inner-dimension checks](../bench/results/2026-11-28_m1_neon_fit/other-types/rank-k-edges/README.md) cover transposed HERK. Investigate the cost of packing near the ComplexF32 TN and TT cutoffs before testing another rule. On Zen 4 compare the
  measured profile with `:avx512` on packed and L2-sized products before
  changing the tile tie-break. [Xeon threshold study](../bench/results/2026-11-22_gemm_thresholds.md)
- Block rules of `BySize`: the entries `triangle` and `symmetric` of
  `PACKED_BLOCKS` for `:avx512` hold the orders at which every product of
  the fit met the bounds of the
  [record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#packed-blocks-of-the-triangle-and-symmetric-products).
  Inside the range of ComplexF64 on a triangle the orders 258 to 287 were
  timed at order 272 only, where `her2k!` and `gemmt!` took up to 1.024
  times the time with one caller for 0.88 to 0.91 with 8: time the other
  orders, and end the range at 257 if they leave the bound of one caller
  by more than the measurement resolves.
  Outside the entries the measured products are open. For Float64 on a triangle
  the blocks of the entry took 0.77 to 0.97 of the time with 8 callers at
  the orders 500 to 1024, but 1.02 times the time with one caller for
  `syr2k!` at order 500 and up to 1.13 at order 1024; blocks of `op(A)` of
  128 KiB without blocks of columns met the bounds at the orders 288 to 500
  with 0.86 to 0.98 and gained nothing from order 768. For ComplexF64 the
  blocks of the entry took 0.85 to 0.96 with 8 callers at the orders 320 to
  512 and 1.02 to 1.04 with one caller for 14 of 54 products. For Float32
  blocks of columns as well took 0.84 to 0.97 with 8 callers at the orders
  288 to 500, against 0.88 to 0.96 for the entry, and lost 2 to 8% with one
  caller at the orders 256, 512 and 768 to 1024. A rule has one range and
  one form of blocks: measure a rule with a second range, and one that
  selects the kernel, since `syr2k!`, `her2k!` and `gemmt!` set most of the
  one-caller limits. The products `syr2k!` of Float64 and `her2k!` of
  ComplexF64 at order 512 keep the blocks of the packed algorithm for that
  reason. Inside the triangle orders of Float64 the transposed products,
  which run the packed driver there, took 0.77 to 0.83 of the time with 8
  callers at the orders 192 to 256 with the blocks of the entry; the ranges
  on a triangle start above the triangle orders, and a range from 192 needs
  the products with `op(A) = A` that pack there by their layout measured as
  well. Not measured: order 2048, products on a triangle with an inner
  dimension below the first order of a range (64 to 128 steps, as in the
  updates of a factorization), which keep the blocks of the packed
  algorithm, and the profiles measured with another tile than the first of
  `:avx512`, which take no rule of the two families. The entry `left` holds
  in a measured profile with every tile and was fitted with the first tile
  of `:avx512` only: measure it with the second and third tiles, or give it
  the test of the tile (`measured_blocks`). For the symmetric
  products the left products with a wide output gained least (Float64
  192 × 384: 0.97 to 0.98 with 8 callers and 1.02 with one; Float32
  288 × 480, 288 × 512: 0.97 to 0.98), which ends the ranges; the squares of
  Float64 at 384 and of Float32 at 288 and 320 gained 3 to 8%: measure a
  rule by the ratio of the dimensions or by the side. `hemm!` of ComplexF32
  at the orders 192 to 288 and of ComplexF64 at 192 to 256 gained 2 to 9%
  with 8 callers with a median of 4.6%, below the bound of 5%, and has no
  entry; blocks of 192 KiB gained less. The `left` entries, a
  cap of the columns of the left packed `trmm!`, were fitted the same way
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#left-trmm-under-the-avx512-profile)),
  and only Float64 passed, at orders 768 to 1000. At order 704 two blocks
  took 0.89 to 0.92 of the time with 8 callers and 0.96 to 0.98 with one
  caller for four flags in two processes, and no other order between 512
  and 768 was timed: measure orders 512 to 767 with every flag before the
  range starts lower. For Float64 blocks of at
  most 512 columns also take 0.79 to 0.91 of the time with 8 callers at
  orders 1024 to 2048 and for 512 × 1024 and 1000 × 2000, and every
  measured product but one meets the bounds there: the transposed upper
  product of order 1024 that `Fast` packs takes 1.02 times the time with
  one caller, by the least of six processes, for 0.89 to 0.90 with 8; a
  second measurement of two processes gave 1.03 for it and for the lower
  product with `op(A) = A`.
  Measure a rule with a second range, or one that keeps one block for the
  transposed products that `Fast` packs at orders whose columns are a
  multiple of 4 KiB apart. For Float32 blocks of 512 columns gain 6 to 21%
  with 8 callers for `op(A) = A` and lose 5 to 10% with one caller for the
  transposed products that `Fast` packs from order 1024: measure a rule of
  `Fast` that keeps one block for those. For ComplexF64 blocks of 512 lose
  up to 3% with one caller for the conjugated upper products at orders 768
  and 1000 and were not measured for `op(A) = A`; for ComplexF32 no order
  has every flag measured. The ComplexF64 products with four times as many
  columns as rows take 0.80 to 0.90 of the time with blocks of 512 columns
  with 8 callers at orders 192 to 1024, and 0.73 to 0.85 with blocks of
  192, and the Float64 and Float32 products with twice as many 0.79 to
  0.93 with blocks of 512; a rule by the least and the largest dimension
  cannot select them without the squares of the same orders: measure a
  rule by the ratio of columns to rows. Repeat the structured-profile
  record of the Apple M1, whose candidates include the `:avx512` profile:
  its left `trmm!` of Float64, its products on a triangle and its symmetric
  products take the blocks of the rules there, and its products on a
  triangle the route of the triangle orders. The dense copy of `symm!` and `hemm!` at a small order and the thin
  products read no rule: measure the dense copy at order 256 for Float64
  and the complex types against the packed driver with the blocks of a
  rule. Measure rules for the default tile, for
  `:avx2` and for `:neon` before entering any.
- Triangle orders of the `:avx512` profiles (`TRIANGLE_ORDERS`): the
  entries are the orders at which every measured product on a triangle met
  the bounds on the Xeon W-2145 with the first tile of `:avx512`
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#triangle-route)).
  Open:
  - The orders next to the entries, at which only some products gain with
    the narrow tile: Float64 at 24 to 96 (at 96 `syrk!` on the upper
    triangle gains less than 2% with 8 callers in three of six processes)
    and at 288 to 352
    (rank-2k products and `gemmt!` lose with one and with 16 callers);
    Float32 at 24 to 120 (at 120 the upper triangle gains nothing) and from
    256 (`syr2k!` loses with one caller); ComplexF32 at 64 to 136 (at 64 a
    `herk!` on padded operands gains 1 to 2%, at 96 and 128 the products
    gain nothing with 8 callers); ComplexF64 at 96 to 128 (`herk!` on the
    upper triangle and `gemmt!` gain 2% or less).
    The orders above the entries were timed against the packed driver with
    the blocks of `packed`; from order 288 for Float64 and 256 for Float32
    that driver takes the blocks of `triangle_blocks`, so time the route
    against those blocks there.
    One range serves both triangles and the three families; a rule by
    triangle or by family needs fields of its own and their measurement.
  - The products with `op(A)` transposed keep the selection by
    `rank_k_transposed` and `rank_k_small`; no remedy is measured for them.
  - The tiles of the packed driver that cross the diagonal compute whole
    tiles. A change of these tiles is not measured; from order 256 the gap
    of the products on a triangle to MKL is that of the packed driver of
    `gemm!`.
  - Float32 at order 128 takes more time for its work than at 120 and 136
    on both routes: `syrk!` on the lower triangle with `k = n` and one
    caller takes 20.8 µs at 128, 9.9 ps per unit of `n^3`, against 16.1 µs
    at 120 (9.3 ps) and 21.2 µs at 136 (8.4 ps) by the thresholds, and 9.5
    ps against 8.6 and 7.5 on the route. The cause is not known.
  - A measured profile with the second or third tile of `:avx512` holds no
    order (`measured_triangle_orders`). Measure the route with these tiles
    before such a profile takes orders.
  - The least stride of the conflict rule on the route
    (`RANK_K_TRIANGLE_CONFLICT_BYTES`) is one value for the four BLAS types.
    For Float64 with a workspace of the packed blocks, the unpacked driver
    was faster than the packed one also where the rule packs, as the
    products outside the range do: with 8 callers it took 0.77 to 0.90 of
    the time at columns 3072 bytes apart and 0.89 to 0.99 at 4096 bytes, at
    orders 120 to 248. Measure a least stride by element type.
  - The workspace query of the products on a triangle with a `BySize` is
    below `gemm_workspace_size(T, n, n, k, packed)`, the size from which the
    conflict rule and the rule for operands without unit-stride columns
    (`packs_strided`) pack, where the thresholds do not pack: with the
    `:avx512` profile for Float64 from order 200, for ComplexF64 at 128 and
    for Float32 at 480. A caller who sizes the workspace by the query never
    takes those routes there; the bits are the same. This holds outside the
    triangle orders as well. Decide whether the query grows to the packed
    blocks at these orders or the rules stay those of a larger workspace,
    and state the choice in the docstrings of the queries.
  - Measure orders for the default tile, for `:avx2` and for `:neon` before
    entering any.
- Copy threshold of `BySize`: no algorithm or profile holds an `a_copy`.
  On the Xeon W-2145 the copy was timed against the selection of the
  `:avx512` profile for `gemm!` with a transposed `A` and a stored `B`,
  with 1 and 8 callers
  ([Xeon record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#copy-threshold-a_copy)),
  and no range of lower bounds, which is what a `PackThreshold` holds,
  keeps every measured shape inside the bounds of the record. For
  ComplexF32 the copy takes 0.54 to 0.97 of the time for squares of orders
  16 to 80 and rectangles of 16 to 64 rows, and up to 1.07 at orders 90
  and 95 and 1.11 for 1024 × 16 with 16 steps, which the lower bounds
  admit; for Float64 0.85 to 0.99 for squares of 64 to 128 whose rows are
  a multiple of 8 and 1.05 to 1.23 at orders 100 and 126; for Float32 0.73
  to 0.98 with 1.08 at order 126 with 8 callers; for ComplexF64 0.82 to
  0.92 at orders 28 to 40 and 1.16 at order 90. Give the threshold an
  upper bound on the rows (ComplexF32: 16 to 80 rows) or on the bytes of
  `op(A)` below `GEMM_COPY_A_BYTES`; find the cost of the rows that do not
  fill a vector in the unpacked driver on the copy for the real types;
  then fit entries with 1, 8 and 16 callers and measure the products of
  the compositions that the threshold reaches (the updates of the blocked
  `trsm!`, LU and QR). An entry raises the mandatory workspace of the
  kernels that size an inner `gemm!` by `gemm_workspace_size` with
  dimensions and require their own query (`gemm3!`, the congruences, the
  blocked LU and QR): state the growth in NEWS and include these kernels
  in the acceptance. Decide where the profiles hold the threshold (a
  table per register file, as `TRIANGLE_ORDERS`, with an accessor and a
  keyword of `gemm_profile` and `measure_gemm_profile`), whether a copy of
  both operands serves `op(A)` and `op(B)` transposed, and whether `Fast`
  with such a profile takes the workspace of the task for the copy below
  `TASK_WORKSPACE_WORK`, which is a new condition of `task_workspace`:
  such a call does not copy, so the ComplexF32 products of orders 16
  to 63 without a workspace would keep their time.
- Thin products with `op(A)` transposed and few inner steps under the
  `:avx512` profile
  ([Xeon record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#inner-step-bound-of-a_rows)).
  The packed driver that `a_rows` selects is slow where the steps do not
  fill a block of rows of the tile (16 steps for Float32, 8 for
  ComplexF32): for 1024 and 4096 rows of ComplexF32 with 8 to 16 columns
  and 4 to 12 steps the unpacked driver takes 0.49 to 0.83 of its time,
  and the copy of `op(A)` 0.46 to 0.68 for 1024 rows. A bound on the inner
  steps of `a_rows` was measured and not entered: the unpacked driver
  takes 1.04 to 1.41 times as long at 16 steps and 1.07 to 1.88 times
  with one caller from 64 columns at every step count (4096 × 4096 with 8
  steps: 1.35), and for Float32 it is slower at every shape with the
  blocks of 16 steps of the table (1.3 to 3.0 times for 4096 rows) and
  has the pattern of ComplexF32 with blocks of 4 steps. Candidates: a
  threshold with an upper bound on the columns and the steps; the shorter
  blocks for the steps that do not fill a block of the entry on the blocks
  of the rows of `A` below, which also remove the cost for the portable
  default and for `Fast()` where the wide tile is not selected; and a
  clause of
  `plain_wide_shape` for these shapes, which is a new timed route of
  unprofiled `Fast()`. Check each on AVX2 code and on Zen.
- Pass of 8 columns of the unpacked driver for outputs of few rows
  ([Xeon record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#verification-of-the-pass)).
  The first real tile of `:avx512` takes the pass for exactly 8 columns
  and at most one vector of rows, and a call of its driver outside the
  rule runs one more test. Open for Float32: a cost of at most about 1 ns
  per call of the driver outside the rule is neither shown nor excluded,
  because builds of one source differ by 2 to 4 ns for products of orders
  2 to 7 at fixed addresses and two builds per tree do not resolve it
  (Float64 shows none). Time more builds per tree, or count the
  instructions and cycles of the driver. The shapes not served: 2 and 3
  vectors of rows, for which a pass of the tile of 3 vectors by 8 columns
  took 0.76 to 0.98 of the time, with 0.99 to 1.01 for Float64 with 16
  rows and 4,096 steps in one process and 1.14 in one cell of 8 callers,
  and one and a half vectors (12 rows of Float64, 24 of Float32), which
  gained with the tile as an explicit algorithm (0.82 to 0.92) and not on
  the routes of `BySize` and `Fast` from 256 steps (0.92 to 1.05): find
  the cost of the masked tile of two vectors there before a rule for more
  rows. Further: 13, 14 and 20 columns with one vector of rows, for which
  a leading pass of 8 columns took 0.79 to 0.94 of the time from 64 inner
  steps and 1.13 to 1.24 times with 8 steps as two calls of the driver,
  so measure them inside the driver, with a bound on the inner steps if
  the loss stays; 16 columns, 0.81 to 0.96 with one vector of rows; a
  complex tile of 8 columns; a transposed `B`; and the shapes of
  unprofiled `Fast()`, whose wide tile takes the pass only where
  `plain_wide_shape` selects it (not for these outputs of one vector of
  rows): a clause for them is a new timed route. Check the rule with AVX2
  code and on Zen, and the profile on the Apple M1.
- Left `trsm!` with a workspace, after the refit of the left thresholds
  of `TRSM_THRESHOLDS`
  ([Xeon record](../bench/results/2026-12-04_xeon_trsm_left/README.md)):
  a Float64 `B` of 8 columns with `op(A) = A` at orders 1664 to 1920 stays
  unpacked at up to 1.8 times the packed time, because packing 8 columns
  loses from order 2048, where the unpacked solve takes the column form;
  test the column form below order 2048 and an upper order for the
  packing rule. Time the other three types between 8 and 16 columns at
  orders 1280 to 2048, where the Float64 solves changed most. Examine the
  single orders at which the packed solve wins by more than at their
  neighbors (448 for Float64 and ComplexF32, 640 for Float32). Validate
  the refitted thresholds on the M1 and on an AVX2 CPU.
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
- Extend reflector alignment-head and TRMM packing measurements.
  Compare whole-inner-dimension unpacked GEMM with packing.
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
  profile, on the tiles on the columns of `B`. `Float32` runs on the rows
  of `B` (`TRSM_LEFT_ROWS`). `Float64` does so with the first `:avx512`
  tile from order 96 only (`TRSM_PROFILE_ROWS`); with the default right
  tile, which reaches 24 GF/s only, the form took 0.8 to 1.9 times the time
  of the left tile. A complex `B` runs on its rows under `Fast` with a
  workspace for the orders of `TRSM_FAST_ROWS`, and not in `potrs!`,
  `getrs!` or with an explicit algorithm: repeat the comparison with MKL
  for the complex types. Measure the register solve of orders 8 and 16 on
  x86-64, and extend the M1 trials to other orders and double-precision
  complex solves.
- The row form of left solves (`TRSM_LEFT_ROWS`) runs the tile of the
  algorithm only for the first `:avx512` tile on x86-64, with chunks of
  whole tiles. Measure the other tiles of `GEMM_TILES`, AArch64, and chunks
  of whole tiles for the default right tile
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
- The row form of Float64 left solves with the first `:avx512` tile
  (`TRSM_PROFILE_ROWS`) leaves out the shapes that did not take 0.93 of the
  time of the tiles on the columns of `B` or less in every operand
  placement on the Xeon W-2145: a solve of 16 × 512 took 1.12 to 1.20 times
  that time, solves with `op(A) = A` and more columns than rows 0.87 to
  1.07, square solves with `op(A) = A` at orders 240 and 256 0.94 to 0.96,
  and transposed solves of orders 64 and 80 with 32 to 64 columns 0.92 to
  1.00. The solves inside the rule take 0.79 to 1.47 times the time of MKL,
  and a solve of 16 × 512 with the profile 1.7 to 2.0 times. The remedy to
  measure is a left kernel that solves the rows of `B` in place, without
  the copy to the buffer. With `op(A) = A` the orders 160 and 192 took 0.80
  to 0.90 of that time by the least times of five processes, and a solve of
  160 × 160 with 8 callers 1.15 to 1.19 times that time in two of the five,
  with MKL and `Fast()` at their usual times in the same cells: find the
  cause, such as the address of the buffer on the stack of a caller, before
  the range takes these orders. `Fast()` without a profile keeps the tiles
  on the columns of `B` for Float64
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
- The row form of complex left solves with `Fast` (`TRSM_FAST_ROWS`) needs
  a workspace, passed or borrowed from the task. Measure the call that
  borrows none (ComplexF32 of 64 × 32 with `op(A)` transposed: 14.4 µs
  against 9.7 µs with a workspace), the explicit algorithms and the solves
  of `potrs!` and `getrs!`, which keep the tiles on the columns of `B`.
  Left out by the times of the Xeon W-2145 with 8
  callers: ComplexF64 with `op(A) = A` and the default tile, ComplexF64
  with the tile of the profile and `op(A) = A` below order 96 (0.92 to
  0.96) and with `op(A)` transposed below order 48 (0.85 to 1.01 at orders
  24 and 32)
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
- With `Fast()` and the default tiles, the blocks of Float32 left solves
  with `op(A) = A` take 1.02 to 1.21 times the time of the solve without
  blocks with 8 callers on the Xeon W-2145 at orders 768 to 896 for a `B`
  of 32 and 48 columns, and 1.02 to 1.05 at 960 × 32. These are the shapes
  whose solve without blocks is the block solve in place of the unpacked
  driver (`TRSM_BLOCK_ORDERS`), and both rules of `trsm_blocks` take them:
  `TRSM_FAST_SINGLE` and the rule from `TRSM_FAST_ORDER`. From 64 columns,
  at order 704, with `op(A)` transposed and with the `:avx512` profile the
  blocks take 0.49 to 0.90, and at 960 × 48 and at orders 1024 and 1280
  with 32 and 48 columns 0.83 to 0.98. Decide between two
  remedies: no blocks for these shapes with every tile, in the manner of
  `trsm_thin_blocks`, by which the `:avx512` profile loses its 0.55 to
  0.75 there; or a rule that also tests the tile (`first_avx512_tile`), by
  which `Fast()` and a profile differ in bits at these shapes, where the
  tests of `Fast` hold that a profile gives the bits of `Fast()`
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#blocks-against-the-solve-without-blocks)).
- `getrf!` of orders 2 to 8 takes 1.5 to 3 times the time of MKL on the
  Xeon with the scalar panel (`GETRF_SCALAR_ORDER`): 54 ns at order 2 and
  122 ns at order 4 against 24 and 39 ns for `Float32`. `potrf!` takes 1.2
  times, and a real `getrs!` of orders 1 and 2 with one right-hand side 55
  to 65 ns against 28 to 31 ns. Measure a panel in registers for these
  orders and the fixed cost of the solve. Fit the scalar-panel crossover by row count,
  column count and type. Validate it beyond the [M1 rectangular LU cases](../bench/results/2026-12-02_m1_rectangular_kernels/README.md)
  on held-out shapes and padded matrices. Measure `GETRF_SCALAR_ORDER` on an AVX2 machine.
- Further gaps to MKL of calls without an algorithm in the Xeon comparison
  of 985449a ([measurements](../bench/results/2026-11-24_xeon_comparison.md)): complex `trmv!` and `trsv!` held in L2 (1.3 to 1.7 times),
  `ger!`, `her!` and `syr!` held in L2 (1.2 to 1.5), and Float64 `dot` held
  in L1 (1.2 times OpenBLAS).
- Diagonal blocks and blocks of `trsm!` with `Fast` on x86-64
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#blocks-and-diagonal-blocks-of-trsm-with-fast)).
  The packed right solves outside the ranges of `TRSM_FAST_DIAGONAL` keep
  the `kc` of the profile: with blocks of 128 unknowns and 8 callers the
  squares of orders 960 and 1000 took 0.97 to 1.07 of their time, the
  ComplexF64 squares of order 704 with `op(A) = A` 0.97 to 0.99, and a `B`
  of 64 rows at order 512 0.93 to 1.01 for the real types. With
  `op(A) = A` the rule ends at a `B` of as many rows as the order: with a
  `B` of 2048 by 512 and of 1500 by 640 and 8 callers, Float64 took 0.99 to
  1.06 of its time with blocks of 128 unknowns and the complex types 0.96
  to 1.00, and Float32 0.95 to 0.96; a `B` of 512 by 480 or 640 by 576,
  1.07 to 1.11 times as many rows as the order, took 0.85 to 0.95 for
  every type. Rows between 1.11 and 2.3 times the order were not measured:
  measure them and fit the bound of the rows by type. The squares of
  order 1024 took 0.79 to 0.93 for the complex types with `op(A)`
  transposed, where the columns of `A` are a multiple of 4 KiB apart:
  measure a rule by the stride of `A`. Real right solves with `op(A)`
  transposed below the shapes of the blocks of `TRSM_FAST_BLOCK` were not
  measured. The thin complex left solves that the `:avx512` profile runs
  unpacked gain nothing from the diagonal blocks of 64 unknowns: with 8
  columns below order 960, for ComplexF32 below order 512, and with `op(A)`
  transposed. The explicit packed algorithm with `kc = 64` took 0.60 to
  0.89 of their time for ComplexF64 with 8 columns at orders 448 to 512,
  0.59 to 0.84 for ComplexF32 with 24 and 31 columns at orders 448 to 500
  and 0.70 to 0.73 for ComplexF64 with 31 columns and `op(A)` conjugated
  (1.01 to 1.16 with 16 columns): refit the left packing thresholds of the profile
  for thin complex `B` with this block. A ComplexF32 `B` of 16 columns at
  order 2048 took 0.97 to 0.98 with the block of 64 unknowns, and a
  ComplexF64 `B` of 8 to 31 columns 0.92 to 0.96: measure the orders above
  1536 by type. With 32 and 64 columns and the same block, the packed complex
  left solves of orders 448 to 1024 took 0.59 to 0.96, with and without
  the blocks of `TRSM_FAST_BLOCK`. The Float32 left solves of orders 960
  to 1024 keep the solve without blocks: with 8 callers the blocks took
  0.92 to 1.10 of its time with `Fast()` and 0.95 to 1.19 with the
  `:avx512` profile for a `B` of as many columns as the order, and 0.82 to
  0.93 for a `B` of half as many: measure a bound by the columns of `B`.
  The thin Float64 left solves outside `TRSM_FAST_THIN` keep the
  solve without blocks. With `op(A) = A` and 24 or 31 columns the blocks
  took 0.55 to 0.83 of the time with the `:avx512` profile at orders 512
  and 768 and 0.99 to 1.01 at orders 960 to 1024 with 8 callers, and with
  `Fast()` 1.04 to 1.05 at order 512 and 0.83 to 0.94 from order 768: the
  rule needs the algorithm or a row form of the 64-row solves. With 16
  columns they took 0.67 to 1.50 with `op(A)` transposed, and with 8 and 12
  columns and `op(A) = A` 0.64 to 0.97 with `Fast()` and 0.73 to 0.99
  with the profile, and up to 2.6 times the time with `op(A)` transposed. At order 1536 an upper transposed
  `op(A)` took 0.99 to 1.04 with `Fast()`.
- Level 3 with 8 and 16 callers on the Xeon W-2145
  ([record](../bench/results/2026-12-22_xeon_callers/README.md)). With
  `Fast()` the complex `symm!`, `hemm!` and rank-k products run the default
  tile and take 1.45 to 2.0 times the time of MKL; the tuned profile takes
  0.89 to 1.31. Validate the setup-time structured profile choice for these
  kernels with 8 and 16 callers on x86-64. With the tuned profile of that
  record, `potrs!` took 1.15 to 1.37 times the time of MKL, the rank-2k
  products 1.09 to 1.31, complex `trmm!` 1.16 to 1.31, and `gemm!` of
  4096 × 8 with 8 inner steps and a transposed `A` 1.6 to 2.8 for the
  single-precision types. A profile with the first `:avx512` tile takes
  other routes for the first three than that record timed: the row forms
  and diagonal blocks of the left solves (`TRSM_LEFT_ROWS`,
  `TRSM_PROFILE_ROWS`, `TRSM_FAST_DIAGONAL`), the triangle orders and block
  rules of the rank-2k products (`TRIANGLE_ORDERS`, `PACKED_BLOCKS`) and
  the packing of complex left `trmm!` by the tile (`TRMM_LEFT_TILE_PACK`).
  Repeat them with 8 and 16 callers. Repeat the tuned records of
  `Float64` and `ComplexF64` with 8 callers, which were outside the drift
  threshold. Repeat the cases held in L1 with the busy period of the rounds
  and with pinned callers (`JULIA_EXCLUSIVE=1`): in that record their
  rounds could end before the cores had left their lowest clock frequency
  ([measurements](../bench/results/2026-12-24_xeon_caller_remedies/README.md#busy-period-of-the-timed-rounds)),
  the L1 ratios hold that mode where both passes of a backend had it, and
  callers that are not pinned keep slow results in 1 to 3% of the calls with
  the busy period. The cause of those is not measured, nor the busy period
  that removes them (0.1 s left none in 80 calls).
  The rounds of that record also ended before the clock frequency falls
  under sustained 512-bit arithmetic: `gemm!` of order 128 takes 5 to 12%
  longer after the busy period with 8 and 16 callers, and `gemm!` of order
  32 takes 5% longer with 16, for InnerBLAS and for MKL. Only 23 `Float64`
  cases were compared with and without the period; repeat the record with
  it before a time of the current harness is compared with one of that
  record. The calibration of the harness starts its callers without a busy
  period; measure whether its results with several callers have the modes.
- Real `symv!` takes 1.2 to 1.7 times the time of MKL on the lower triangle
  for `Float64` at orders 17 to 384 on the Xeon W-2145, 1.1 to 1.6 times for
  `Float32` from order 33 and 1.1 to 1.5 times on the upper triangle, with
  the blocks of rows of the fused columns
  ([measurements](../bench/results/2026-12-03_xeon_symv_blocks/README.md));
  it is at or below the time of OpenBLAS except for the `Float64` lower
  triangle (up to 1.08 at the multiples of 8 and up to 1.3 at other
  orders). `Float32` orders 28 to 31 keep the default and take 1.4 to 2.3
  times MKL. Two costs
  remain in the lower kernel: the rows of a pair of columns are updated one
  element at a time before the first block of the pair loads them, and at
  an order that is not a multiple of 8 most loads of a column cross a cache
  line. Measure the same blocks for `hemv!` and the complex `symv!`, which
  keep the vectors from the first row of each pair.

## Kernel and compilation experiments

- Compare meaningful update, solve and panel choices in POTRF, GETRF, TRTRI
  and POTRI, measuring complete factorizations as well as constituent products.
  Include padded and power-of-two leading dimensions.
- Measure unpacked GEMM/SYMM/HEMM cache traffic and row blocks at large orders.
  Extend thin-product packing choices, both-transposed tiles, widened real
  rank-k cutoffs, and complex small-triangle cuts to other CPUs.
- Blocks of the rows of `A` in the unpacked tiles
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#blocks-of-the-rows-of-a-under-the-avx512-profile)).
  A tile loads elements when the inner dimension is below its block and for
  the steps after the last whole block. With the 64-byte blocks of the
  `:avx512` profile and 8 callers on the Xeon W-2145, `transpose(A)*B` of
  4096 × 8 with 8 inner steps takes 27 µs for `Float32` against 13 µs with
  blocks of 4 steps and 13 µs for MKL, and with 4 inner steps 18 µs for
  `Float64` against 12 µs. No entry of the table removes this: blocks of 4
  steps take up to 1.2 (`Float64`) and 1.8 (`Float32`) times as long as
  64-byte ones where the rows of `A` are a multiple of 4 KiB apart
  (`Float64`) or of 1 KiB (`Float32`), and 1.2
  times as long for `Float32` outputs of 8 rows. Measure, with the size of
  the image and on AArch64, whose default has the same blocks: shorter
  blocks for the steps that do not fill a block; and a choice between two
  blocks by the spacing of the rows of `A`, the row count and the inner
  dimension, since blocks of 4 steps also take 0.79 to 0.90 of the time of
  64-byte ones for products of order 64 to 500 at other spacings. For
  `Float64` blocks of 4 steps fail only the shapes with rows a multiple of
  4 KiB apart; decide whether the table takes them. The unpacked route of
  thin `Float32` products with short inner dimensions depends on this.
  `tuned_profile(Float32)` takes blocks of 4 steps on that machine, with
  which the transposed rank-k thresholds of `:avx512` pack orders 64 and 80
  with 8 to 24 inner steps that run unpacked in 0.73 to 0.96 of the packed
  time. With the blocks of the table and 8 callers, the thresholds leave
  `Float32` orders 48 and 56 with 8 inner steps unpacked at 1.18 and 1.15
  of the packed time, and pack `ComplexF32` order 40 with 24 inner steps at
  1.05 of the unpacked time. The thin `ComplexF32` products with
  `transpose(A)` on the routes of `gemm!` (4096 × 8 with 8 inner steps)
  take 55, 63 or 72 µs by the build of the image, also between builds of
  one source, with `adjoint(A)` 57 µs in each: find the loop that the placement moves, and judge the measured
  `ComplexF32` block with `bench/placement.jl`.
- x86-64 GEMM rules after the
  [Xeon W-2145 record](../bench/results/2026-12-20_x86_fast_gemm/README.md#choices-not-taken).
  Check the complex packing rule on AVX2 and Zen and fit the ranges
  below 4,096 rows and 32 steps and above 16,384 rows and 64 steps. Fit the real
  outputs of about 8 columns with 16 to 32 inner steps, where the unpacked
  driver took 0.9 of the packed time that Fast selects. Check the stream
  thresholds and the exact edges on an AVX2 CPU and on Zen; the record has
  AVX2 code on the AVX-512 CPU only. With AVX2 code a `Float64` stream of
  65,536 rows and 2 columns took 1.09 of the default time. The tall
  Float64 update of AArch64 gains only with eight-lane vectors and 40 rows
  per tile
  ([record](../bench/results/2026-12-20_xeon_projection/README.md)) and is
  not ported.
- The tile choice of unprofiled Fast GEMM on x86-64
  ([record](../bench/results/2026-12-21_x86_fast_tile/README.md)). For real
  products of 16,384 rows, 16 columns and 32 inner steps the wide tile took
  1.15 to 1.22 of the default tile's time. Check the choice with AVX2 code
  and on Zen.
- Masked tile stores on x86-64
  ([record](../bench/results/2026-12-21_x86_masked_stores/README.md)).
  Complex tiles of several vectors and stores with a complex scalar keep
  the order of the columns, in which the load of a column waits for the
  masked store of the column before it when the product has fewer rows
  than one tile: the wide tile takes 0.81 to 0.85 of the default tile's
  time for these updates and 0.60 to 0.65 for the products with
  `beta = 0`. Storing a column after the values of the next one took 0.76
  of the time for complex tiles of two vectors with real scalars, but the
  tile of 2 vectors of 8 ComplexF64 elements by 6 columns then moves
  registers through the stack, and ComplexF64 products with `beta = 0` took
  1.08 of their time. The store with a complex scalar calls a function per
  column; an order of its loads and stores needs another form of that
  store. The ComplexF32 tile of 2 vectors of 16 elements by 6 columns moves
  registers through the stack in every order (76 instructions). Measure
  the order of the real tiles with AVX2 code and on Zen. Check the masked
  stores of the other tiled kernels for the same wait.
- Columns without lanes in padded tiles on x86-64
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#columns-without-lanes-in-padded-tiles)).
  The second store of a tile is inline: the image grew by 5.7 MB and the
  first call of `gemm!` with a packed tile outside the image takes 0.67 s
  against 0.54 s for `Float32` and 0.81 s against 0.66 s for `Float64`.
  Measure the second store out of line for the tiles of several vectors in
  a full image, and one store with its tests for `gemm!` alone, whose
  image is 3.5 MB smaller but whose rank-k products of small orders take
  2 to 6% longer. The row block of the unpacked tile that `tuned_profile`
  selects for `Float64`, 4 or 8, differs between processes, and with the
  profile the product of 4096 × 8 with 8 inner steps takes 16.7 or 18.4 µs:
  make the choice stable, and establish whether the skipped columns change
  its frequency (the shorter time in 4 of 12 processes before them and in
  none of 12 after them; in 7 and 1 of 24 measurements of the profile).
  The masks of a range of lanes compare 64-bit lane indices
  (`lane_range`), four 512-bit compares for 16 `Float32` lanes; computed
  twice per column they cost 2 to 10% of a thin `Float32` product:
  measure 32-bit indices. Measure an exact final
  tile for the tiles of several vectors or steps and for the products of a
  triangle (`rank_k_macro!`), with the image size: with the profile tile a
  `Float32` product of 4096 × 8 takes 17.5 µs against 17.2 µs for
  4096 × 12, and a product of 1024 × 13 5.2 µs against 5.9 µs for
  1024 × 16. A masked vector of the last rows that reaches past the output
  keeps the dependence on the pages after it: squares of orders 30 to 46
  take up to 1.12 times their time when no memory backs those pages,
  `syrk!` of order 20 with the packed tiles up to 1.08 times, and `syrk!`
  and `herk!` with the default algorithm up to 1.17 times. Measure the
  store with AVX2 code and on Zen, the dependence on AArch64, and a
  product on pages marked free (`MADV_FREE`).
- On the M1, compare exact final tiles of the six-column GEMM driver
  for Float32 and complex types. Measure real rank-one streams outside
  the tall Float64 update and complex streams on shorter columns.
  Check the full package image for the
  [packed edge and rank-one update](../bench/results/2026-12-19_m1_projection_driver/README.md)
  and [packing during the first tile](../bench/results/2026-12-20_m1_tall_update/README.md).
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
- Compare reduced inlining and substitution-direction specialization against
  startup, retained code and warmed execution. Extend first-use probes to flag
  pairs, wrappers and full AD calls before expanding precompilation. Select target-specific budgets from
  repeated comparable records, using the [268 first-call measurements on the M1](../bench/results/2026-11-28_m1_compilation/README.md) as a baseline.
- Measure the incremental image cost of covering complex compositions and
  noncontiguous matrix operands. Compare sharing [stepped index types](../bench/results/2026-12-17_m1_compilation_followup/README.md#stepped-operands)
  for additional layouts, including operands backed by workspace storage.
  At orders 2–4, compare complex canonical addressing with direct view access.
  Check the [order-2 ComplexF64 Split timings](../bench/results/2026-12-17_m1_compilation_followup/README.md#explicit-split)
  across code placements and input alignments in fresh processes.
- Measure the [Enzyme rule boundary](../bench/results/2026-12-17_m1_compilation_followup/README.md#enzyme)
  on larger matrices, complex types and nested Enzyme calls. Evaluate
  reverse-mode compilation separately from the typed tape.
- Archive the measured files of the two M1 compilation studies of December 17
  ([images and first use](../bench/results/2026-12-17_m1_compilation/README.md),
  [follow-up](../bench/results/2026-12-17_m1_compilation_followup/README.md))
  on the branch `records`, from the measuring host or from a repeat of
  their commands. The branch holds no data for them.
- Measure the [shared N/T diagonal solve](../bench/results/2026-12-17_m1_trsm_nt/README.md)
  on x86. Check the image saving and warmed public TRSM calls, including
  ComplexF32 with two and six right-hand sides.
- Repeat the breakdown of the [Xeon image study](../bench/results/2026-11-26_image_size.md)
  on the current workload: that study used `e2157bf`, which precompiled
  implicit wide tiles for additional Level 3 kernels, and the current native
  image builds in 16 minutes with a peak of 9.7 GB and takes 0.66 GB.
  Compare the remaining tile variants and heap compression on Xeon
  against first-call time, process memory and disk usage.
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
  non-focus grids and other CPUs. Its factorization cell for Float64
  `potrf!` of order 1024 (1.41 times MKL, a mean over both triangles in a
  disturbed pass) did not reproduce on a quiet core at `a25cbd52`: 1.20 for
  the upper and 0.77 for the lower triangle.
- Add small contract cases for ignored components, zero scalars, mixed
  activity and workspace thresholds.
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
  StaticArrays backends, verifying one-thread library operation. Obtain calibrated [upper Float64 SYMV repeats](../bench/results/2026-11-28_m1_backends/accelerate/triangle-mv/repeats/README.md) for dense and padded inputs. Repeat the GEMM flag and layout combinations that exceeded the calibration limit with [one and two callers](../bench/results/2026-11-28_m1_backends/accelerate/gemm/callers/README.md).
- Add native-code checks for named CPU targets, run the correctness suite
  on AArch64 beyond the weekly digest check, and test dependency lower bounds. Repeat the [padded Float32 row-panel comparison](../bench/results/2026-11-28_m1_drivers/README.md)
  with dense operands, two callers and fresh remainder shapes. Repeat the [M1 tile timings](../bench/results/2026-11-28_m1_row_tiles/README.md)
  for the other precisions and measure triangular tiles before setting stack-access limits. See the
  [M1 native-code checks](../bench/results/2026-11-27_m1_codegen.md).
- Deploy the documentation again: the Docs workflow has a manual trigger
  only, and the published site predates the GEMM rules of the Fast policy
  for AArch64 and x86-64. Decide whether a push that changes `doc/src` or a
  docstring should deploy it.
- Add citation metadata before registering version 0.1.0.

## Defaults before the first release

- Measure the defaults that follow the Xeon W-2145 on an M1 and an AMD
  machine before the first release: `TRMM_TRANSPOSED_TILES`,
  the remaining operand flags, type/kernel pairs and caller counts at [task workspace thresholds](../bench/results/2026-11-29_m1_task_workspace/other-types/README.md), including scratch reuse across calls, `QR_WIDE_BLOCK`, and the Fast thresholds of TRSM, GETRF, TRTRI,
  TRMM and the GEMM inner products.
- Right `trmm!` of Float32 with `op(A) = A` under the `:avx512` profile
  below order 1024, the order of `TRMM_RIGHT_PACK`
  ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#right-products-of-float32)).
  With 8 callers the unpacked route takes 1.21 to 1.43 times the time of
  MKL at orders 500 and 512 and 1.14 to 1.63 times at orders 896 to 1000,
  and the packed driver of the profile 0.84 to 1.11 and 0.96 to 1.07. The
  packed driver gains at each of four placements at 500 × 500 (0.69 to
  0.83 of the unpacked time with 8 callers) and at the squares from order
  704 (0.29 to 0.96), takes 0.69 to 1.33 at 512 × 512, gains less than 2%
  at one placement at orders 544 to 640, and takes up to 1.53 times the
  unpacked time with 256 rows at orders 448 to 640. Fit a rule of the
  first `:avx512` tile by the order, the rows and the bytes of `B` with
  six placements and 20 rounds: rows between 384 and the order, more rows
  than the order, the upper products with fewer rows than the order, and
  the default packed tile. Find why 500 × 500 gains at every placement
  and 480 × 480 and 512 × 512 do not.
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
  buffer on the stack (`SYMV_STACK_BYTES`). On the M1, measure the blocks
  of rows of the real fused `symv!` (`fused_by_blocks`), which only x86-64
  takes, with the orders of the fused columns that they give there.
- Compare the timed GEMM tile and explicit wide-product profiles on Zen 4
  or Zen 5, an AVX-512 CPU with one FMA unit and an AVX2 CPU. Use
  `bench/plain_calls.jl grid` for GEMM, which also checks the
  [plain GEMM shape rule](../bench/results/2026-11-22_plain_shapes.md) and
  the transposed operands where the faster tile depends on the inner
  dimension, and `bench/plain_kernels.jl` for the other Level 3 kernels.
  On the Xeon W-2145 at `a25cbd52` the calls of those kernels without an
  algorithm take 1.4 to 2.3 times the time of MKL for Float64 (`syrk!`, left
  `trsm!`, left `trmm!`) and 2.1 to 2.7 times for ComplexF64, and the
  `:avx512` profile takes 0.48 to 0.84 of the plain time. Decide whether the
  package image holds a second tile for them: the image of `e2157bf`, which
  did, was 966 MB against 746 MB, and the calls then read the process tile
  choice of `gemm!`. A first call with the `:avx512` profile compiles for 2 s
  (`syrk!`) to 42 s (`symm!`, left `trsm!`) at order 96, because the image
  holds no profile forms: measure a startup workload with explicit profiles
  ([compilation guide](src/compilation.md)). Extend the [dense Float32 M1 tile comparison](../bench/results/2026-11-29_m1_float32_tiles/README.md) to the other BLAS types, padded operands and concurrent callers.
- Validate explicit wide-product profiles for rectangular LU and QR and both
  triangles of the inverses on fresh shapes around the measured crossovers.
  Seed and record the inputs and alternate the order in which tiles are timed.
- Compare Float64 QR panel-tail cutoffs on x86 and check the other BLAS
  types before changing the common Fast cutoff. Include the
  [M1 held-out square, tall, wide and padded shapes](../bench/results/2026-12-01_m1_seven/README.md).
- Decide whether a target without hardware fused multiply-add gets a
  vectorized error-free emulation of the fused product for Float64, with the
  bits of the library routine, in place of one call of the software routine
  per lane ([design](design.md), section 3).
- Before the tag of 0.1.0, compare the [release notes](../NEWS.md) with the
  source: the table of reproducible defaults with `default_algorithm`, the
  image cost and the known limits. A test that compares the table with
  `default_algorithm` would keep it current.

## Measurements by machine

Group the experiments below into one session per machine
([rented machines](../bench/README.md#3-rented-machines)).

- Xeon W-2145 on a quiet host: the repeats of the Xeon comparison and the
  full Level 1 and 2 grids against OpenBLAS and MKL; lower real SYMV; small
  left solves with many right-hand sides and LU of orders 2 to 8; POTRI with
  and without a workspace; the rectangular batch GEMV workspace comparison;
  copy orders above 1024 and the general task-workspace shapes of SYMM; the
  `:avx512` tile at orders 2 to 16; image size, build time and first-call
  cost of the tile variants and of a startup workload with profiles.
- Apple M1: the defaults and Fast thresholds fitted on the Xeon (the lists
  under "Measurements still needed" and "Defaults before the first release");
  the Level 1 pairs, long vectors and two-caller Level 3 shapes still
  missing; alignment heads; the limits of the same-bits acceptance rule on
  padded images; the small `sycong!` and `hecong!` routes.
- An AVX2 CPU: the x86-64 rules set on the Xeon (`fast_copy_order`,
  `symm_task_shape`, right TRSM and TRMM packing, `TRSM_LEFT_ROWS`,
  `TRSM_FAST_SINGLE`, `TRSM_FAST_THIN`, the default orders of
  `TRSM_FAST_ROWS`, the store of padded tiles that skips columns without
  lanes, `TRSV_FAST_ORDER`, `SYMV_STACK_BYTES`, `GETRF_SCALAR_ORDER`,
  `fused_by_blocks` with the x86-64 orders of `FAST_SYMV_DEFAULT_ORDERS`,
  whose blocks load `A` under masks); the `:avx2`
  profile's tiles, thresholds and stride rules; three-column narrow complex
  tiles; the timed GEMM tile.
- Zen 4 or Zen 5: the arithmetic digests with BFloat16; the timed GEMM tile
  and the wide-product profiles; the measured profile against `:avx512`;
  the complex choices fitted on the Xeon; the ComplexF64 `nrm2` placement
  question; the placement limits on a second x86 CPU.
- A second AVX-512 CPU (Sapphire Rapids, or one with a single FMA unit): the
  digests; the left TRSM thresholds of the default and of the `:avx512`
  profile; `TRMM_WIDE_PROFILE_ORDERS`; the rules of the first `:avx512`
  tile (`TRMM_LEFT_TILE_PACK`, `TRIANGLE_ORDERS`, `PACKED_BLOCKS`,
  `TRSM_PROFILE_ROWS`, `TRSM_FAST_DIAGONAL`, the pass of 8 columns); the
  GEMM tile comparison.
- Graviton 3 or 4, or another Neoverse CPU: the lowering of masked loads and
  stores to SVE; the NEON profile's cutoffs (ComplexF32, the Float64 NN
  packing boundary) and TRSM column-order thresholds; the narrow diagonal
  tile of left lower Float32 TRMM; the complex choices fitted on the Xeon;
  the ArmPL smoke test.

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
