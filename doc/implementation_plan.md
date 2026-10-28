# Open work

This document lists the open work. `doc/design.md` describes the current
kernels and `bench/README.md` the harness. When an item is done, it is
deleted here and its description goes into those documents, the docstrings
or the guide; the document is empty when no work is open.

Each item keeps the bits of the existing algorithms unless it says otherwise;
an item that changes association is a new explicit algorithm with its own
reference, depth bound and tests (`doc/design.md`, section 14). Performance
items are measured with the harness before and after the change.

## Correctness and validation priorities

1. **Preserve real unit-diagonal arithmetic in grouped TRTRI (P2).**
   In `src/level3/trtri.jl`, `trtri_triangle_load` represents the unit
   diagonal as complex `1 + 0im`, and `trtri_masked_steps` passes it to
   `split_fma`. The extra imaginary product `0 * Inf` produces a NaN where
   the reference's real unit diagonal gives a zero imaginary component.
   This affects the vectorized inverse and the default blocked inverse
   with unit-stride complex columns. A minimal example is:

   ```julia
   using InnerBLAS
   A = zeros(ComplexF64, 5, 5)
   A[4, 5] = Inf
   r = first(InnerBLAS.trtri!('U', 'U', copy(A), InnerBLAS.Reference()))
   v = first(InnerBLAS.trtri!('U', 'U', copy(A), InnerBLAS.Vectorized{4,1}()))
   # r[4, 5] == -Inf - 0.0im; v[4, 5] has a NaN imaginary component.
   ```

   Use one real FMA per component on the unit diagonal, as the reference
   and packed TRMM do. Cover both complex BLAS types, both triangles
   (the lower example has `A[2, 1] = Inf`), vector/group boundaries and
   both infinite components. Keep the unused diagonal unread.

2. **Resolve widened GEMM reverse dispatch for mixed storage (P2).**
   The GEMM reverse rule in `ext/InnerBLASEnzymeCoreExt.jl` passes an
   explicit widened tiled primal algorithm directly to the public
   pullbacks. The primal accepts a storage type mixed with its compute
   type, but those pullbacks require homogeneous storage. Consequently,
   the reverse pass raises an `ArgumentError` for a valid primal call.
   Resolve the derivative policy for the operands, as the SYMM and TRSM
   rules do, retaining the primal compute precision. This direct-rule
   reproduction requires EnzymeCore in the active test environment:

   ```julia
   using InnerBLAS, EnzymeCore
   ER = EnzymeCore.EnzymeRules
   alg = InnerBLAS.Widened{Float64}(InnerBLAS.default_algorithm(InnerBLAS.gemm!, Float64))
   A = Duplicated(ones(Float32, 2, 2), zeros(Float32, 2, 2))
   B = Const(fill(2.0, 2, 2))
   C = Duplicated(zeros(Float32, 2, 2), ones(Float32, 2, 2))
   args = (Const('N'), Const('N'), Const(1.0), A, B, Const(0.0), C, Const(alg))
   cfg = ER.RevConfig{true,false,1,ntuple(_ -> false, length(args) + 1),false,false}()
   aug = ER.augmented_primal(cfg, Const(InnerBLAS.gemm!), Duplicated{Matrix{Float32}}, args...)
   ER.reverse(cfg, Const(InnerBLAS.gemm!), Duplicated{Matrix{Float32}}, aug.tape, args...)
   # The primal fills C.val with 4; reverse throws instead of filling A.dval with 4.
   ```

   Widened `Fast()` and `Reference()` succeed on this example. Add actual
   Enzyme reverse tests for the explicit tiled algorithms, with either
   operand in the compute type, a compute-type output, active scalars and
   transpose/conjugation variants.

3. **Preserve native mixed-type precision in AXPBY derivative scaling.**
   The reverse rule in `ext/InnerBLASEnzymeCoreExt.jl` scales the output
   cotangent through SCAL, which derives its native compute type from the
   shadow alone. With Float32 `x`, Float16 `y` and `ybar = [65504]`, and
   `beta = 1e-8`, the primal computes a representable nonzero result but the
   reverse beta contribution becomes zero. Explicit Float32 widening already
   fixes this example. Resolve the primal compute type and converted beta
   before scaling, and audit the analogous forward rule and other vector
   scalar contributions. This direct-rule reproduction requires EnzymeCore
   in the active test environment:

   ```julia
   using InnerBLAS, EnzymeCore
   ER = EnzymeCore.EnzymeRules
   y = Duplicated(Float16[65504], Float16[65504])
   args = (Const(0.0), Const(Float32[1]), Const(1e-8), y, Const(InnerBLAS.Reference()))
   cfg = ER.RevConfig{true,false,1,ntuple(_ -> false, length(args) + 1),false,false}()
   aug = ER.augmented_primal(cfg, Const(InnerBLAS.axpby!), Duplicated{Vector{Float16}}, args...)
   ER.reverse(cfg, Const(InnerBLAS.axpby!), Duplicated{Vector{Float16}}, aug.tape, args...)
   # y.val[1] == Float16(0.000655); y.dval[1] == 0
   # Expected cotangent: Float16(Float32(1e-8) * Float32(65504))
   ```

4. **Use an independent failed-pivot oracle for optimized Cholesky panels.**
   The panel-boundary item in `test/potrf_tests.jl` compares failed partial
   outputs with `Blocked(..., Reference(), Reference())`, whose panel still
   selects the optimized implementation. Use `cholesky_oracle!` or
   `potrf_reference!` for the entire partial output and failure index. Keep
   the existing vector/block boundary grid and both triangles.

5. **Diagnose the CI startup failure.**
   [Push run 40712249929](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/40712249929)
   for `593e171` completed with `startup_failure` and no jobs or check-run
   annotations. It provides no test validation. Determine the startup
   error before treating CI as a check of the current changes; the workflow
   files were unchanged in `c1a8181..593e171`.

## Organization and derivative coverage

- Split `ext/InnerBLASEnzymeCoreExt.jl` and `src/level3/pullback.jl` by kernel
  family, retaining common compute-type, scalar-conversion, projection,
  saved-state and buffer helpers. Move `workspace_matrix` from
  `geqrf_blocked.jl` to the shared workspace layer, and move/rename the
  cross-family `generalized_product_algorithm` adapter beside algorithm
  capability resolution. Preserve arithmetic and dispatch behavior.
- Replace dense diagonal matrices and explicit triangular inverses in the
  triple-product derivative chain (`factor_matrix`) with weighting and solve
  operations. Retain the dense chain as a correctness oracle, reuse repeated
  factors, and measure memory and time on tall/narrow shapes.
- Extend derivative boundary coverage across native mixed types, shadow
  types, inactive inputs, batch directions and extreme finite magnitudes.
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
- Implement the reserved cache-block sweep of `bench/tune_gemm.jl` for `mc`,
  `kc`, `nc` and the thresholds, with several caller counts; `kc` stays
  explicit because it changes the association. Report image size and
  first-call compilation alongside throughput.

## Fast policy performance

- Define a Fast-only exception to portable bit identity before adding schedules
  that need it. Preserve precision, robust arithmetic, exceptional-value and
  structural contracts, and the guarantees of existing algorithms. Permit
  trailing-bit differences between targets, layouts and package versions only
  under that explicit exception. Do not infer permission for lower precision,
  approximate division, ignored NaNs, flushed subnormals or unscaled norms.
  Integer overflow and dual-number tangent/branch rules are separate contracts.
- Run `bench/trmm_pack.jl` and `bench/fast_policy.jl` on an Apple M1 to check
  the real TRMM packing rule of `Fast` (from order 16 with at least
  `min(128, order ÷ 4)` columns) and its complex default
  (`trmm_unpacked_max = 0`), which come from the Xeon records of
  [2026-10-26](../bench/results/2026-10-26_xeon_fast_policy.md); the M1 has
  packed TRMM data at orders 128 and 512 only.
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

## Performance

- **Factorization updates.** A complex `potrf!` takes 0.92 to 1.54 times as
  long as OpenBLAS at orders 128 to 256 in either triangle (0.52 to 0.87 at
  orders 16 to 64), and a complex `getrf!` 1.0 to 1.6 times, mostly in the
  updates by the default complex tile, whose packed `gemm!` takes 1.8 to 2.2
  times OpenBLAS from order 128 where the tile of the AVX-512 profile takes
  0.85 to 1.0: `Blocked` with `Tuned()` updates covers it.
- **TRMM.** The vectorized left product with `op(A)` transposed keeps the
  inner products in lanes of TRMV for a real type, one reduction per
  element: with 240 columns of `B`, 1.8 to 4.2 times OpenBLAS at orders 512
  to 1024 (Float64 and Float32) and 3.2 to 11 times at orders 64 to 128,
  where the lane sums and the vectors left of each element take most of
  the time; `Packed`, with the bits of the reference, takes 1.8 to 2.1
  times with the default tile; the in-place tiles of the complex types,
  which read `op(A)` by W×W transposes, took up to 1.7 times the inner
  products from order 512 for the real types. Without a workspace the lane
  sums cannot be blocked along the inner dimension, so the columns of `A`
  and `B` stream from L2; blocks of 2 to 4 columns of `A` and 4 to 8 of `B`
  took within a tenth of the time of 2 × 4 with AVX-512 code, larger blocks
  holding too many accumulators for AVX2
  and NEON. The lower `potri!` takes this product with each diagonal block
  of 64 columns: at order 512, Float32 spent 1.0 ms of 1.7 ms there, against
  0.1 ms for the right product of the upper triangle. TRTRI with the default algorithm and its workspace, which holds
  the packed blocks of `trmm!`, takes 1.2 to 1.6 times OpenBLAS's LAPACK for
  ComplexF64 at orders 512 to 1024, the rate of the default complex tile,
  and 0.7 to 0.9 times with `Tuned()` for its panel, update and solve, where
  MKL takes 0.85 times that at order 1024.
- **Unpacked products.** Without a workspace `gemm!` takes 2.7 to 5.6
  times OpenBLAS at orders 512 to 1024 with `op(A) = A` or `op(B)`
  transposed (Float64, Float32, ComplexF64), against 1.3 to 2.2 times
  packed; blocks of rows, which gain a third with `op(A)` transposed and
  take the products whose columns of `A` span 1 MiB or more with
  `op(A) = A`, gain nothing at these square orders, nor does a leading
  dimension off a power of two, and tiles
  of 2 to 4 vectors gain at most a fifth: each tile reads 64 bytes of each
  of the 256 columns of a block of `A`, which only packing removes. `symm!`
  and `hemm!` without a workspace take 1.5 to 2.5 times their packed time
  on either side, as `gemm!` does.
- **SYMV and HEMV.** The column form takes 1.2 to 1.85 times OpenBLAS for
  Float64 and up to 2.1 times for Float32 at orders 16 to 512, 2 to 3.8
  times MKL at orders 32 to 512, and the blocks of rows without a workspace
  up to 3 times OpenBLAS, which read each stored element twice. With
  AVX-512 code the passes of two groups of 8 columns spend 48 shuffles of
  the transposes in registers per 128 elements on one port; the sums of
  each element in the order of the reference rule out the lane sums of the
  libraries. Groups of 16 columns, whose elements inside a group ran one at
  a time, and vectors of 16 lanes for Float32 took 1.1 to 1.6 times as
  long. The complex types do not take the pairs of groups.
- **Small outputs with long inner dimensions.** `Vectorized{W,U}` runs each
  element of `C` in lanes; the default keeps the blocks of the reference,
  which `getrf!` and the other compositions state for their updates, so
  a default for small outputs would be a rule of direct `gemm!` calls
  alone, outside `BySize`. With `op(A) = A`, Float64 takes up to 2.0 times
  OpenBLAS and Float32 up to 2.6 times at `k` up to 4096, and 4.4 and 8.6
  times at 64 × 64 × 8192, where `A` streams from L3 for each block of
  columns: blocks of the inner dimension would keep the `W` lane sums of
  each element in a workspace. The lane sums of each element dominate at
  `k = 128` (Float32 4.1 times). The complex
  types gather the rows, 0.5 to 4.0 times, since their transposed blocks
  exceed the registers of AVX2.
- **Packing selection.** The `both` entries of `GEMM_THRESHOLDS` take one
  lower bound of rows and of columns of `C`. Float64 products of 16 to 24
  rows pack from about 1024 columns, where the bound of 32 rows leaves them
  unpacked at up to 1.61 times the packed time, and ComplexF32 products of
  the AVX-512 profile pack for rows in multiples of 32; a rule of two
  alternatives would cover them. With the blocks of rows of `op(A) = A`,
  the unpacked driver is faster than the packed one for some thin products
  that the `a_columns` entries pack: Float64 4096 × 16 × 16 with the AVX-512
  profile took 43 to 48 us unpacked against 51 to 71 us packed. The NEON
  entries were not swept again.
- **Per-operand access.** Measure transposed GEMV with contiguous `x` and
  strided `y`, and GER with contiguous `A` and generic `y`, before extending
  layout selection. Reuse the existing per-operand access helpers and preserve
  the selected driver's arithmetic; a layout label alone is not evidence of
  a speedup.
- **Smaller candidates, measured first.** Lane-width masks in
  `rget_partial`; single loads in complex gathers; the short `nrm2` (8 to
  32 elements take up to 6 ns more than OpenBLAS, 16 Float64 elements 16.0
  ns against 9.8 ns; from 64 elements 0.2 to 0.7 times); shared B
  broadcasts for row-block tiles of several vectors.
- **Compile cost and image size.** The inferred code of the inline helpers,
  with `trsm_solve_left!` the largest group, dominates the image; candidates
  are fewer inline forwarders in the tile code, one generated substitution
  direction, fewer narrow column tiles, and type parameters only for the
  costly forms. Profile first-call latency is open, and `bench/budget.jl` has
  no case per flag pair of a profile, no committed baseline and no failure on
  growth. Preferences that select the image contents are an option. The image
  takes 278 MB with one partition (`bench/budget.jl`, 426 s of
  precompilation on the Xeon); the tiled `trmm!` and the factorization
  panels added 9.7 MB of it, the column groups of `symv!` 3 MB, the
  strided `x` of `trsv!` 2.4 MB, the transposed blocks of the
  multi-column `trsm!` tiles 6.9 MB, the complex transposed `trmm!`
  tiles 2.0 MB, the strided `B` of `trsm!` 1.9 MB, the blocks of the
  `potrf!` panels 3.7 MB and the blocks of rows of `symv!` without a
  workspace 5.7 MB, and the stores and blocks of rows of `Vectorized`
  `gemm!` 2.9 MB and the tails of the `trmm!` inner products in lanes
  0.7 MB.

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
- Projection checks of large products in the tests and the harness.
- A static check that default and table tiles fit the register budget or are
  listed exceptions.
- One table of precompiled calls that the workload and its reuse test share;
  an automated check of local documentation links outside the Documenter site.
- A shorter push suite: a pinned profile in the per-push `Tuned` items and
  reduced tile grids on push, the full grids weekly.

## Harness and CI

- Suites for `trsm!`, `trsv!` and `trmv!`: both sides, all flags, narrow and
  wide `B`, power-of-two and odd leading dimensions.
- The weekly smoke run of the `symm`, `triangular` and `factorization`
  suites, uploaded records and reports, and a budget gate.
- One declared output per benchmark kernel instead of per-method overloads
  of `output_bytes`; a record schema version with a validator and an
  end-to-end test of `bench/run.jl`; the stream kernels of
  `bench/calibration.jl` take pointers inside `GC.@preserve`; the library
  backend scales a complex vector by a real scalar with `zdscal`/`csscal`.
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

Distinct arithmetic contracts (dot-form GEMM, compensated and binned sums,
an optional relaxed algorithm), each with its association, depth bound and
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
