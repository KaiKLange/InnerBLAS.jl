# InnerBLAS.jl deep review: improvements and future directions

Commit fbda9b7. This part merges the suggestions of 30 reviewers (core, SIMD,
level 1/2/3, tuning, tests, harness, docs, theory, repository, and the
contracts, performance, API, strategy, fuzzing, determinism, generic-array and
allocation lenses). Duplicates are merged into one item that names its
sources. Each item states what to do, the evidence, the effort (S: hours to a
day, M: days, L: weeks), the impact, and whether
`doc/implementation_plan.md` section 4 or 5 already covers it.

Tags:

- **[known+new]**: the item touches a known limit or open decision listed in
  the review brief. It appears here only because the reviewers found new
  information.
- **[plan 4.N]** and **[plan 5]**: the plan proposes the item, or asks the
  question it answers. **[plan 3.1]**: plan section 3.1 already requires the
  item, but the code does not meet it yet.
- **[new]**: neither the plan nor the known items cover it.

Spot checks made for this compilation at fbda9b7:

- `nrm2_sequential_medium` declares `lo::V`, while `nrm2_medium` declares
  `lo::Vec` (src/level1/nrm2_vectorized.jl:363, 391).
- `Workspace` accepts any `AbstractRange` view, and the kernels address it with
  `pointer(ws, 1)` (src/workspace.jl:13, src/level3/gemm/packed.jl:78,
  src/level2/gemv/columns.jl:34).
- Only `ger!` has a `default_algorithm` method (src/level2/ger_vectorized.jl:34),
  although `GerKernel` exists (src/reference/ger.jl:30).
- The `rotg` docstring is followed by a comment (src/level1/rot.jl:105).
- The `tuned_profile` cache is four `OncePerProcess` objects (src/tuned.jl:59-62).
- `measure_gemm_profile` takes the thresholds of the first register file that
  lists the winning tile (src/tuning.jl:403-406).
- The weekly smoke run covers only `level1 level2 composed`
  (.github/workflows/CI.yml:104).
- doc/measurements holds 143 MB.

---

## 1. Correctness hardening

**A1. Fix the `Nrm2Sequential` MethodError and share one medium-group generator.** High impact, S. [new]
- *Do:* In src/level1/nrm2_vectorized.jl:363, change `lo::V` to `lo::Vec`.
  Then write the sequential and tree schedules as one function with a
  `Val(sequential)` switch, so that their signatures cannot diverge again.
- *Why:* This is a crash in a public algorithm. A second group in zeros mode
  holds an integer-key `lo`, and no method accepts it. After the one-line fix,
  640 random inputs give the same bits as `Vectorized`. The defect was found
  by JET and by the level 1 fuzzer within seconds. Sources: nrm2, fuzz-l1,
  determinism, alloc-state.

**A2. Reject offset-axes workspaces and address workspaces from `firstindex`.** High impact, S. [new]
- *Do:* In `check_workspace`, check `Base.has_offset_axes(ws)` and raise
  through a `@noinline` thrower. Replace `pointer(ws, 1)` with
  `pointer(ws, firstindex(ws))` in `packed_buffers`, `workspace_address` and
  gemv/columns.jl. Test with an `IdentityUnitRange` view surrounded by guard
  bytes, for every workspace kernel.
- *Why:* This is the only confirmed path by which a kernel writes caller memory
  outside the buffer it was given. Every operand already follows the one-based
  rule. Source: contracts.

**A3. Give one `default_algorithm` method to all three rank-one kernels, and test what each entry point runs.** Medium impact, S. [new]
- *Do:* Define `default_algorithm` on `GerKernel` (move the const before its
  first use). Add one test: for every public kernel, the four BLAS types, one
  mixed type and one generic type, the call without `alg` gives the same bits as
  the call with `default_algorithm(f, args...)`, and the returned type matches a
  table. The table covers BySize for gemm!, syrk! and herk!, and Sided for
  trsm!.
- *Why:* `default_algorithm(geru!/gerc!, …)` returns the wrong algorithm today,
  so the labels of harness records and the dev/asm.jl listings are wrong.
  Sources: core, ger-trsv, repo, contracts.

**A4. Use one predicate for the four BLAS types.** Medium impact, S. [new]
- *Do:* Define `is_blas_type(T) = isconcretetype(T) && T <: BlasFloat`. Use it in
  `layout`, `default_gemm`, `default_trsm`, `tuned_algorithm` and every
  `default_algorithm` method.
- *Why:* A dispatch on `T <: BlasFloat` also matches isbits unions. This
  removes a MethodError path and makes `default_algorithm` follow its
  docstring. Source: core.

**A5. Check outputs against the type of the arithmetic, not against `T`.** Medium impact, S. [new]
- *Do:* In `check_result_type`, compare the output type with
  `accumulator_type` (the type of `zero(T)*zero(T)+zero(T)`), or reject `Bool`
  and `Complex{Bool}` explicitly. Add `Bool` tests for ger!, trmv! and axpy!.
  Decide whether `Bool` is a supported compute type, and document the decision.
- *Why:* Today a `Bool` call writes part of the output and then raises an
  `InexactError`. The check exists to prevent exactly this. Sources: core,
  ger-trsv, fuzz-l2, contracts, generic-arrays.

**A6. Promote mixed arguments in `InnerBLAS.fma` before choosing the Float16 method.** Medium impact, S. [new]
- *Do:* Define `fma(a::Number, b::Number, c::Number) = _fma(promote(a, b, c)...)`,
  with the Float16 correction on `_fma`. Alternatively, widen `x[i]` in the
  reference axpy!/axpby! loops. Test mixed integer/Float16 and
  `Complex{Int8}`/ComplexF16 calls bitwise against the call on converted inputs.
- *Why:* The fix makes mixed-type calls compute in `T`, as CLAUDE.md requires,
  with one rounding per fma. Source: contracts.

**A7. Make the Tuned convenience layer fail safely.** Medium impact, S. [new]
- *Do:*
  - Replace the four `OncePerProcess{GemmProfile}` objects with per-process
    slots that hold a lock and a `Union{Nothing,GemmProfile}`. A slot is set
    only after a measurement succeeds.
  - Run the cheap entry checks (flags, sizes, axes, scalars) before
    `tuned_profile(T)`.
  - Add fault-injection tests: an exception during measurement, and concurrent
    first calls for different types.
- *Why:* Today an interrupted first measurement of 20-90 s disables `Tuned()`
  until the process restarts, and an invalid call pays for a measurement before
  it fails. Sources: tuning, alloc-state, contracts, generic-arrays.

**A8. Complete the depth and validation API.** Low impact, S. [new]
- *Do:*
  - Add `rounding_depth` and `underflow_weight` methods for `Tuned()` that
    forward to the default algorithm without measuring. Every profile shares
    the default's `kc` and bits.
  - Give `Sided` an inner constructor that accepts only algorithms that trsm!
    can run.
  - Make the `*_workspace_size` companions raise the kernel's ArgumentError for
    algorithms the kernel rejects. Today they return 0.
  - Convert α in the rank-k depth functions, so that a complex α raises for
    herk!.
- *Why:* `rounding_depth(trsm!, Tuned(), Float64, 5)` is a MethodError. A wrong
  `Sided` or a mismatched algorithm should fail at setup, not at the kernel
  call. Sources: core, trsm-drivers, theory-a, tuning, contracts, syrk.

**A9. rotg: overflow handling and constants for narrow-range types.** Medium impact, S. [new]
- *Do:*
  - For real data, return the scaled `c` and `s` whenever `scl` is clamped:
    `(scl == safmin) | (scl == safmax)`. Today an overflowing `r` gives
    `c = s = 0`.
  - Either use the `safmax` of drotg/zrotg, or document that the constants
    follow LAPACK's la_constants.
  - Derive the scaling constants from `p` and `emin`, as `nrm2_constants`
    already does.
  - Test Float16, ComplexF16 and BigFloat inputs.
- *Why:* ComplexF16 has an accuracy defect, because the LAPACK constants assume
  `2p << |emin|`. For finite `r` the bits do not change. Sources:
  asum-iamax-rot, fuzz-l1.

**A10. Document or reject in-place solves into a narrower output type.** Low impact, S. [new; future part in J-section]
- *Do:* State in the trsv!/trsm! docstrings that each solved unknown is rounded
  to `eltype(x)` or `eltype(B)` before later unknowns use it, or raise an
  ArgumentError for such outputs. Add an accuracy test that matches the chosen
  contract.
- *Why:* The phrase "computes in T" suggests a single final rounding, which is
  not what happens. Sources: ger-trsv, fuzz-l2.

**A11. Avoid views in generic paths.** Medium impact, S. [new]
- *Do:* Add small isbits wrappers for a matrix column and for a block of the
  inner dimension. Use them instead of `view` in the generic paths and in the
  quick paths `scale_columns!` and `scale_triangle!`.
- *Why:* A view whose indexing allocates, such as a vector-indexed SubArray,
  makes a kernel allocate today. Sources: generic-arrays, perf-latency.

**A12. Small correctness items.** Low impact, S. [new]
- Raise explicit ArgumentErrors at entry when the result type of nrm2 or the
  float type of rotg is not an `AbstractFloat`. Today these calls fail with
  internal MethodErrors. Source: generic-arrays.
- Count the conversion rounding of non-float inputs in the reference nrm2
  depth (+2), or restrict the stated bound to floating-point types. Source:
  nrm2.
- Compare `rows*cols*k` with `t.work` in `packs` without integer overflow.
  Source: gemm-drivers.
- Use the unchecked conversion `(j - lo) % I` in `iamax_step`, as
  `search_step` already does. This removes two unreachable
  `throw_inexacterror` branches. Source: asum-iamax-rot.
- Assert `h < W` in `foreach_vector` and `foreach_streamed`, and make the
  power-of-two requirement of `foreach_tail` a compile-time error. Violations
  skip elements silently today. Source: simd.

**A13. Make the scalar fma reproducible on targets without hardware FMA, or document the exception.** Medium impact, S. [new; verify first]
- *Do:* Check whether scalar and vector code reach the same `llvm.fma` lowering
  on `-C x86-64`. If they do not, use `Core.Intrinsics.fma_float` for scalar
  Float32/Float64. Otherwise, correct the no-FMA paragraph of the theory:
  emulated fma can misround subnormal results by up to about η, so such targets
  need an allowance of μη instead of μη/2.
- *Why:* This is the only known exception to the cross-machine bit contract.
  Sources: determinism, theory-a. The two reviewers disagree on whether the
  exception can be removed, so measure before changing anything.

---

## 2. Tests

**B1. Guard-page operand allocator in TestUtils.** High impact, M. [new]
- *Do:* Add `guarded(T, dims; at_end)`. It maps memory with mmap, protects the
  page before or after the data with `mprotect(PROT_NONE)` (Linux and macOS;
  skipped elsewhere), and wraps the data with `unsafe_wrap`. Run each kernel's
  size grid, for sizes 0 to 3UW and the large sizes, with operands and
  workspaces placed against a guard page at either end. Cover:
  - level 1: lane offsets, `REALIGN_BYTES` lengths, strides ±1, ±2 and ±3,
    `Streaming(0)` heads and tails, and the iamax search lengths;
  - level 2: the tails;
  - level 3: tile edges, packed panels, and trsm!/syrk! with every tail size up
    to 3 tiles.
- *Why:* `--check-bounds=yes` cannot see raw-pointer loads (`vload`, realigned
  loads, stride-2 pair loads, masked tails). NaN sentinels detect only values
  that are used. Twelve reviewers proposed this independently. Their ad hoc
  versions ran more than 600k placements (212k for trsm!, 108k for rank-k,
  34k for syrk tiles, 14-28k per level 1 type) with no fault, so the test
  costs little and locks the current behavior in. Sources: simd, level1a,
  asum-iamax-rot, gemm-drivers, gemm-tile, syrk, trsm-tile, tests, fuzz-l1,
  fuzz-l2, theory-a, generic-arrays.

**B2. One workspace-contract helper.** High impact, S. [plan 3.1 Workspace]
- *Do:* Write `check_workspace_contract(call, make_output, bytes)`. It runs the
  call:
  - with `GuardedBuffer(bytes; offset)` for offsets 0:63 at the exact length,
    checking that the guards are intact and that the bits equal those at
    offset 0;
  - with `bytes - 1`, which must raise before any write and leave the output
    unchanged;
  - with a strided view and with an offset-axes view, which must be rejected
    (A2);
  - with garbage-filled contents.

  Apply it to gemv!, to gemm! with Packed and BySize, to syrk! and herk!, and
  to trsm! on both sides.
- *Why:* Today only gemm! with Packed, Float64 and 4 offsets is covered. The
  trsm! workspace has a third buffer with its own alignment slack. Sources:
  core, gemv, gemm-drivers, syrk, trsm-tile, trsm-drivers, tests, theory-a.

**B3. Concurrency items for the level 3 and triangular kernels.** Medium impact, S. [plan 3.1 Concurrent callers]
- *Do:* Add `concurrent_results_match` items for syrk!, herk!, trsm! (both
  sides, packed and unpacked, with a workspace per task), trsv!, trmv!, BySize
  gemm! with a workspace, and one profile algorithm.
- *Why:* Plan 3.1 requires one such item per public kernel. These kernels have
  the most pointer and workspace code. An 8-thread run passes today. Sources:
  core, ger-trsv, syrk, trsm-tile, trsm-drivers, tests, theory-a, alloc-state,
  contracts.

**B4. nrm2 test coverage for both schedules.** High impact, S. [new]
- *Do:*
  - Run every nrm2 test item (zeros and medium groups, Inf and NaN, extreme
    magnitudes, long vectors, norms near floatmax, layouts) for both
    `Vectorized{W,U}` and `Nrm2Sequential{W,U}`.
  - Use lengths of at least 17·U·W, with a first group that holds a zero or a
    component in (0, t_sml), followed by medium, small, large, Inf and NaN
    groups.
  - Add the classify-every-vector model as a bit oracle over generated
    sequences of group kinds.
- *Why:* A1 went unnoticed because no test reaches a second group in zeros
  mode. Sources: nrm2, fuzz-l1, determinism, alloc-state.

**B5. Sweep every profile and candidate tile deterministically.** High impact, M. [new; plan 4.1 needs it]
- *Do:* Add one item that iterates over every `(register file, tile)` of
  `GEMM_TILES` and `TRSM_LEFT_TILES` and over every distinct row-block setting.
  It runs gemm! (all flag pairs), syrk!/herk! and trsm! (both sides, all flags,
  zero, subnormal and huge diagonals) at every size up to 3 tiles against
  Reference. It also runs the default right trsm! tile at every row count up to
  3·R·W. Loop the Tuned bit test over the 4 types and the 9 flag pairs with a
  pinned profile.
- *Why:* `Tuned()` and `gemm_profile` run these tiles on user machines. Today
  most of them are covered at one shape, or only when the CI runner's timing
  happens to select them. Scratch sweeps of about 300k and 372k calls found no
  mismatch, at a cost of 20-30 minutes, so the item belongs in the weekly job.
  Sources: trsm-tile, tuning, tests.

**B6. Exceptional-value and size-grid gaps.** Medium impact, S. [plan 3.1, CLAUDE.md test rules]
- *Exceptional values:* Add `exceptional_copies`/`classes_match` items for
  gemm! (default, Packed, BySize with a workspace), syrk!/herk!, ger!/gerc! and
  trsv!/trmv!.
- *trsm!:* Test right-side row counts 0..3·R·W and left column counts
  0..3·max(NR, R·W)+1. Test the default algorithm with a workspace at orders
  257..300 for all flags. Test α = 0 for every algorithm.
- *gemv!:* Run the full 0:(3UW+1) sweeps on the strided, reversed, offset,
  negative-column-stride and generic variants, with all flags and a U that is
  not a power of two.
- *iamax:* Use the shipped U in the search-loop test. The Float64 default
  `U = 3` is not covered at every remainder.
- *rotg:* Add scales floatmax/2 and floatmax/√2.
- *trsv!/trmv!:* Cover all four types, all flags and n > 2W on strided operands.
- *Why:* Plan 3.1 and CLAUDE.md require these checks. Sources: gemv, ger-trsv,
  asum-iamax-rot, trsm-tile, trsm-drivers, tests, theory-a, fuzz-l2.

**B7. Broaden the layout catalogue.** Medium impact, S. [new]
- *Do:* Add these variants to `matrix_variants` and `vector_variants`:
  reversed columns (negative leading dimension), reversed rows, zero column
  stride (read-only), complex `reinterpret` of a real matrix, vector-index
  SubArray, `Memory`, and ReadOnlyArray or ranges. Add `@allocated == 0` over
  the variants for every public kernel. Run the full 8×8 layout product at
  small sizes for one (W, U).
- *Why:* Negative leading dimensions take the pointer paths without any test.
  A vector-index SubArray allocates (A11). Sources: core, level1a,
  generic-arrays, contracts.

**B8. Realigned and stride-2 paths at non-default parameters, and at `REALIGN_BYTES` sizes.** Medium impact, S. [new]
- *Do:* Test (W, U) = (2,1), (4,3), (8,1), (8,5) and (16,2) at every lane
  offset, at lengths base-1 to base+2UW+1, and around `REALIGN_BYTES/sizeof(T)`.
- *Why:* The realigned path starts at 64 KiB, which is above every random size
  in the general tests, and only the default parameters exercise it. Sources:
  simd, level1a, fuzz-l1.

**B9. Static checks in the suite.** High impact, S-M. [new]
- *Do:*
  - Run `JET.report_call` over kernels × algorithms × types × layouts, and
    require that it reports no MethodError.
  - Run `JET.report_opt` on the default entry points. It reports zero runtime
    dispatch at 44 entry points today.
  - Lint src/ for `muladd`, `@fastmath`, `@simd`, reassociating `sum` on
    `Vec`, and LoopVectorization in Project.toml.
  - Add an IR contract test: no `llvm.vector.reduce.f*`, no fast-math flags,
    `llvm.loop.unroll.disable` wherever `@nounroll` is used, and one fence in
    the streamed kernels.
- *Why:* JET found A1 at once. Each forbidden construct silently makes the bits
  depend on the target. Sources: nrm2, perf-latency, simd, strategy, core.

**B10. Seeded differential fuzzing as a gated test item.** High impact, M. [new]
- *Do:* Convert the review fuzzers in work/fuzz-l1, work/fuzz-l2 and
  work/fuzz-l3 into one ReTestItems item with StableRNG seeds, gated by a test
  argument `fuzz` and run weekly. Use Supposition.jl, already a test
  dependency, for shrinking. The item draws random shapes, a layout per
  operand, odd tiles (W=1, R=3, NR=5, KU=3), kc=1 and mc=1 blocks, scalars, and
  NaN-filled outputs. It compares against Reference and blocked-Reference bits,
  syrk! against gemm! bits, and trsv! against a one-column trsm!.
- *Why:* The fuzzer found A1 within seconds. Fixed lists miss combinations of
  layout × flag × parameter × size. Sources: tests, fuzz-l1/l2/l3,
  trsm-drivers, contracts, generic-arrays, gemm-tile.

**B11. Golden bit digests of default calls.** High impact, M. [new]
- *Do:* Generate inputs from integer formulas, as TileCase does with
  `(7i)%97`, so that no RNG stream is involved. Include subnormals, zeros and
  large values. Hash the outputs with SHA-256 for every public kernel's default
  algorithm and for the profile algorithms, with NaNs canonicalized. Commit the
  digests. CI checks them on x86. AArch64 checks them through H1, or by a
  manual M1 run until H1 exists.
- *Why:* The central promise is the same bits on every machine, and no test
  checks it across machines. Every current bit test compares two paths in one
  process. The digests also catch upgrades of SIMD.jl or LLVM that change lane
  arithmetic. Sources: strategy, determinism.

**B12. Extend the GC-frame and AllocCheck tests.** Medium impact, S. [new]
- *GC frames:* Inspect `gemm_checked!`, `rank_k!`, `trsm_checked!`,
  `gemv_checked!` with a workspace, `triangular_checked!`, `ger_checked!` and
  `rot_checked!`, and also syrk!/herk!, geru! and explicit Reference.
  Reference syrk!/trsm! roots its output through bounds-checked indexing.
- *Allocations:* Loop AllocCheck over the 4 types and over every
  `gemm_profile` algorithm. Add one check at the largest accepted R, NR and W:
  the long-tuple allocation found by fuzz-l3 sits there.
- *Why:* The GC-frame test passes today while every level 3 call sets up a
  frame in its checked callee (see C10). Sources: core, perf-latency,
  alloc-state, fuzz-l3, contracts, tests.

**B13. Block-partition property of syrk!/herk!.** Medium impact, S. [new]
- *Do:* Document that syrk! on the diagonal blocks plus gemm! on the
  off-diagonal blocks give the bits of one syrk! call, and test it with and
  without a workspace per block.
- *Why:* Threaded callers use the kernel this way. The property holds today
  (compose.jl) but is neither guaranteed nor tested. Source: syrk.

**B14. Shorten the suite.** Medium impact, M. [new]
- *Do:*
  - Group parameterizations by element type.
  - Pin a profile in the per-push Tuned item, which takes 247 s and is 100%
    compilation. Move the host-measured run to the weekly job.
  - Run reduced grids of "tiles and edges" (238 s) and "transpose(C) store"
    (206 s) on push, and the full grids weekly.
  - Measure ReTestItems workers. The single process peaks at 58% of 16 GB.
- *Why:* The suite takes about 38 minutes, and a push costs 22-35 minutes of
  CI. Most of that is compiling distinct tile types. Sources: tests, repo.

**B15. Smaller test hygiene.** Low impact, S. [new]
- Call `assert_fp_environment()` in runtests.jl and in
  `concurrent_results_match`.
- Use signaling NaNs to check that quick paths leave outputs unwritten.
- Move the duplicated helpers (op_matrix, residual_ratio, the blocked
  reference, which is defined twice) into TestUtils. Share one bounds file and
  one `complex_factor` with bench/check.jl; the two copies already disagree.
- Keep one table of precompiled calls that both the workload and the reuse test
  read, and add syrk!, herk!, geru!, the misaligned dot and the scal!/axpby!
  branches to it.
- Use StableRNGs for test data.
- Decouple the trsv test sizes from `GEMV_COLUMNS_BYTES`.

Sources: tests, level1a, tuning, perf-latency, ger-trsv, gemm-drivers.

**B16. Freivalds-style projection checks for large products.** Medium impact, M. [plan 4.4]
- *Do:* Implement the check of testing.tex in TestUtils, and use it in the
  harness as well (G9).
- *Why:* Accuracy items stop at k ≤ 600 with small m and n. Sources: tests,
  bench-b, theory-a.

**B17. A kernel contract table that generates the cross-cutting tests.** High impact, L. [new; future]
- *Do:* Keep one table of public kernels. Each entry holds the argument
  builders, accepted algorithms, scalars, depth dimensions, workspace query,
  quick paths, error name and default. Generate the cross-cutting items from
  it: abstract and union eltypes, offset axes, scalar rules,
  default-algorithm equality, AllocCheck, GC frames, concurrency, the workspace
  contract, exceptional values and docstrings. Add a meta-test that fails when
  a kernel lacks a required check.
- *Why:* Almost every test gap above is a rule applied to the original kernels
  but not to the later level 3 additions. The roadmap adds about 15 kernels.
  Sources: core, tests, contracts, strategy, docs.

*Dropped:* mutation testing and coverage-guided gap finding. Both are generic
and costly, and B10 together with B17 addresses the same risk more directly.

---

## 3. Performance (every item keeps the bits unless stated)

**C1. Choose gemv! matrix loads by the layout of A alone.** High impact, M. [plan 5, layout-specific fast paths]
- *Do:* Compute `layout(A)` for the A loads, and separate layouts for x and y,
  instead of `layout(A, x, y)`. In 'N', x enters as one scalar per column. In
  'T', one gathered vector of x serves U columns. Then apply the same split to
  ger!, trsv! and trmv!.
- *Why:* With a contiguous A and a stride-2 x at 256×256 Float64, the time
  drops from 25.0 to 4.6 µs for 'N' and from 28.8 to 10.3 µs for 'T', with the
  same bits (proto2.jl). Blocked factorizations produce exactly these layouts,
  and OpenBLAS barely slows down on them. Sources: gemv, fuzz-l2.

**C2. One group for the gemv! remainders.** Medium impact, S. [new]
- *Do:* After the groups of U columns in 'T' and in the column form, run one
  group of `n mod U` columns, dispatched at compile time. In 'N', run the whole
  vectors that remain after the U-blocks as a single block.
- *Why:* At 128 rows, n = 3 drops from 77.7 to 34.8 ns and n = 7 from 110.4 to
  69.0 ns. At m = 24 and 48 columns, the time drops from 128 to 64 ns. This
  removes performance inversions at n mod U and at m = 3W mod 4W. Source: gemv.

**C3. syrk!/herk! packed diagonal tiles as one lane tile, then re-measure the rank-k thresholds.** High impact, S. [new]
- *Do:* Replace the per-vector loop with the `gemm_tile_lanes!` instance that
  packed gemm! already compiles, called with `triangle_lanes`. Then re-measure
  the avx512 and neon `rank_k` thresholds, which were fitted to the slower
  driver.
- *Why:* The replacement was verified bitwise against gemm! in 34,000
  guard-page cases. It removes discarded tiles (25% at n = 64 for R = 4) and
  R-fold re-reads of the B micro-panel. The committed record shows the R = 4
  tile slower than R = 1 for n ≤ 160. Source: syrk.

**C4. Pack non-unit-stride operands whenever a workspace is given.** High impact, S-M. [related to plan 4.2]
- *Do:* In `BySize`, for gemm! and for the rank-k kernels, take the packed
  driver when C is unit-stride, A or B is not, and the workspace is large
  enough, regardless of the thresholds.
- *Why:* Today strided, read-only and wrapped operands run the reference loops
  at any size: 7.6× slower at n = 200, k = 150 (one run). The packed driver
  packs any layout and gives the same bits. Sources: gemm-drivers, syrk.

**C5. Overlap the kc blocks of small outputs.** High impact, M. [known+new]
- *Do:* When the output is smaller than a tile and k > kc, compute the partial
  sums of G = 4-8 consecutive kc blocks at once, in separate accumulator sets.
  Then apply the stores in block order. Each block still starts from zero, so
  the bits do not change.
- *Why:* The known limit "tiny m, n with long k" is a bit-contract limit only
  for k ≤ kc. For k > kc, the default association already gives independent
  chains, but the driver runs them one after another: a 1×1 output with
  k = 4096 is 16 chains of 256 FMAs in sequence. No decision on dot-form GEMM
  is needed for this part. Source: strategy.

**C6. Exact-width last column groups in trsm!.** Medium impact, M. [new]
- *Do:* Replace the one-column passes in `trsm_right!` (unpacked.jl:121-125)
  and in `trsm_update_macro!` (packed.jl:273-277) with one tile of the leftover
  width, as `last_group` and `column_groups` already do on the left side.
- *Why:* Each extra pass re-reads the solved panel for one column of FMAs. The
  left side cost 1.9-2.3× before the same fix. Weigh the gain against image
  size. Sources: trsm-tile, trsm-drivers.

**C7. Make the Tuned threshold table follow the architecture, and clean up the chooser.** High impact, S. [plan 4.1, 4.3]
- *Do:*
  - Add a `thresholds` keyword to `measure_gemm_profile`, defaulting by
    `Sys.ARCH`, and restrict candidate tiles by architecture. `Sys.ARCH`
    describes the running code variant, not the host.
  - Map KB to W where the tile ignores it, and deduplicate candidates.
  - Prefer the earlier table entry unless a later one is faster by a stated
    margin.
  - Round nc to a multiple of NR.
  - Time the row blocks on a stride that is not a power of two.
- *Why:* Today the M1-measured `:neon` thresholds can never be selected for
  real types (src/tuning.jl:403-406). AVX-512 tiles are compiled on M1 for
  nothing, which adds to the 20-90 s first calls. Different processes picked
  (64,4,6,2) and (64,3,8,1), each a separate compile set. Sources: tuning,
  theory-b, docs, alloc-state, gemm-drivers, api.

**C8. Remove the GC frames of the level 3 entry points.** Medium impact, S. [new]
- *Do:* Mark `scale_columns!` and `scale_triangle!` `@noinline`, or pass the
  parent and a column instead of a view. Move the two messages of
  `check_workspace` into `@noinline` throwers. Enforce the result with B12.
- *Why:* Verified in a scratch process: the frames disappear from
  `gemm_checked!`, `trsm_checked!` and `rank_k!`. The same pattern cost 3-7 ns
  per call in level 1, which matters for small calls in threaded loops.
  Sources: core, gemm-drivers, perf-latency, contracts.

**C9. Pre-boxed tuned algorithms.** Medium impact, S. [new]
- *Do:* Cache `bysize` and `trsm` as already-boxed values. Offer
  `with_tuned(f, T)`, which resolves the profile once and calls `f` behind a
  function barrier.
- *Why:* Measured: per-call allocation drops from 432 to about 32 bytes for
  gemm! and from 832 to about 40 bytes for trsm!. Sources: tuning,
  alloc-state.

**C10. Unmasked whole-vector A loads where W rows are known to exist.** Medium impact, S. [known+new]
- *Do:* Pass `nothing` instead of a runtime row count for the full tiles of the
  last column group in gemm!. In syrk!, do the same for diagonal blocks with
  t ≤ n-W+1 and for zero-padded micro-panels. Measure on M1 first, and record
  the image size.
- *Why:* NEON scalarizes a masked load with a run-time mask into one branch per
  lane. Commit 6f9c067 measured 1.47× for the same change in a gemm edge tile.
  This extends the known open NEON masked-store items to masked loads.
  Sources: gemm-drivers, syrk, trsm-tile.

**C11. trsm! transposed and register-pressure work.** Medium impact, M-L. [known+new]
- *Do:*
  - Load W×W blocks of op(A) and transpose them in registers for multi-column
    transposed left tiles. Today one step costs 8 scalar loads and 3 inserts per
    6 FMAs; the step is load-bound at about 2× the 'N' tile (hypothesis).
  - Bound the live registers in the AVX-512 left row solve. The `:avx512`
    profile tiles show 373-1414 vector stack moves; the default tiles show none.
  - Make the leading dimension of the diagonal copies never a power of two,
    with one formula: `ld = 8(2·cld(rows,16)+1)`.
  - Measure the right-side diagonal copy for transposed op(A). An old record
    shows R/T 13-35% slower than R/N.
  - Return a workspace size of 0 for an empty B. Today it is 0.9 MB.
- *Why:* These items are candidate causes of the known gap of about 1.9× MKL.
  Sources: trsm-tile, trsm-drivers.

**C12. Smaller and hypothesis-level items. Measure each with the harness before changing anything.** Low impact, S-M. [new]
- gemv!: an unmasked mixed-width tail pass instead of masked partial vectors,
  which matter on NEON; a column form over row panels for tall matrices.
  Source: gemv.
- Unpacked NN: re-measure the 1.2-1.5× overhead against NT at n = 8..128, and
  try a pointer-advancing step. Source: perf-latency.
- Level 1:
  - realign only relative to the 64-byte line, and only for vectors of at most
    64 bytes (saves the 4.5 s compile of `Vectorized{64,4}` Float32);
  - build the masks of `rget_partial` from lane-width integers;
  - load each element once in the generic complex gathers;
  - bound the `nrm2_has_small` scan by the group that was read;
  - check the possible triple read of groups with small components;
  - use in-lane shuffles in the complex short iamax loop.

  Sources: simd, nrm2, asum-iamax-rot.
- Tiles:
  - `@inbounds` on proven lane extractions removes 2-18 throw paths per tile;
  - share B broadcasts across the vectors of row-block tiles with R > 1;
  - vectorize the trsv!/trmv! column-form tails.

  Sources: gemm-tile, perf-latency.
- trsv! transposed block: measure Float32 and complex with AVX2 code and on
  M1. If it spills, add a block parameter; the bits do not depend on it.
  Source: ger-trsv.

---

## 4. Compile latency and image size (known: about 150 MB, 2-3 min, 20-90 s)

**D1. Compile only the flag pairs that a profile caller uses.** High impact, S. [known+new]
- *Do:* In the Tuned and profile methods, convert the character flags to
  OpFlag, uplo, side and diag values before the dynamic call. Document that the
  character form compiles every pair on the first call with a non-default
  algorithm, and that callers should warm up each pair.
- *Why:* Measured for an NN-only caller of the `:avx512` profile: 23→5.2 s
  (Float64), 37→6.3 s (Float32) and 48→6.3 s (ComplexF64). The call is already
  dynamic, so nothing is lost at run time. Source: perf-latency.

**D2. Restructure the both-transposed (TT) store.** High impact, M. [known+new]
- *Do:* Replace the nested `ntuple` closures (R × W/P × cld(NR,P) × P) with a
  generated straight-line store per shape, or with one `@noinline` store per
  tile shape. Time the first call of each flag pair before and after.
- *Why:* TT costs 60.9 s to compile for the Float32 `:avx512` profile, against
  9.0 s for NN. `Base.ntuple` accounts for 20 s of it. Sources: perf-latency,
  gemm-tile.

**D3. Reduce the IR that is kept for inlining.** Medium impact, S-M. [known+new]
- *Do:*
  - Remove the pure `@inline` forwarders in tile.jl (lines 304, 573, 688, 692,
    713, 721, 883). They hold 4.2 MB.
  - Drop `:inline` from `trsm_solve_left!` and measure the per-tile cost. Its
    9.48 MB of IR is the largest single item in the image.
  - Generate one substitution direction and obtain the other by reversing
    lanes and vectors, or roll the row solve for vectors wider than 64 bytes.
  - Apply `driver_scalar` in `rank_k!`, which cuts the complex driver
    specializations from 10 to 4.
- *Why:* About 70 MB of the 124 MiB of serialized data is inlining IR. Raising
  the issue with the Julia compiler team, as a research item, could remove
  that cost for all packages. Sources: perf-latency, trsm-tile.

**D4. Make image growth a reviewed decision.** Medium impact, M. [plan 4.3, plan 5]
- *Do:*
  - Extend bench/budget.jl: `.so` section sizes, kept IR, inference time,
    maxrss after loading, and the first call of each flag pair of one profile
    for gemm!, syrk! and trsm!. Count closures and external specializations.
    Add first calls of syrk!, herk!, trsv!, trmv!, geru!, workspace forms and
    `Tuned()`.
  - Compare the result with a committed baseline in the weekly job, and fail
    beyond a tolerance.
- *Why:* The image grew from about 50 MB on 2026-10-04 to about 150 MB, and
  each growth was measured only after the fact. Exact narrow widths raised
  `gemm_tile_store!` specializations from 282 to 618. Sources: perf-latency,
  strategy, bench-b.

**D5. Preferences for image contents.** Medium impact, M. [plan 5]
- *Do:* Add opt-in keys, for example `precompile_profiles = [:avx512]`, which
  precompile profile algorithms for chosen flag pairs and types, and
  `precompile_types` and `precompile_level3` for callers who prefer a smaller
  image. Kernels still take the profile as an explicit argument, so no default
  depends on the machine.
- *Why:* This answers the plan 5 question "which workloads justify more
  specializations", one installation at a time. Sources: tuning, perf-latency,
  strategy.

**D6. Bound the narrow and heavy variants.** Medium impact, L. [new; future]
- *Do:* Use halving column counts (NR/2, NR/4, ...) with masked stores instead
  of a tile for every w = 1..NR-1. Put the costly optional forms behind
  algorithm type parameters so that the default image can omit them: the TT
  in-register store, exact-width narrow tiles, KB row blocks and the unrolled
  left solve.
- *Why:* `Unpacked{2,1,64,8}` took 138 s to compile 4 flag pairs. The narrow
  tiles grow linearly with NR. Sources: gemm-drivers, perf-latency, gemm-tile.

**D7. Close the precompile gaps.** Low impact, S. [new]
- *Do:* Add the workspace form of gemv! (0.6 s on its first call),
  `syrk_workspace_size` and `trsm_workspace_size` with default algorithms, and
  geru! to the workload, and add them to the reuse test (B15).
- *Sources:* gemv, perf-latency.

**D8. Make level 3 growth a design rule.** Medium impact, ongoing. [plan 5]
- *Do:* State the specialization cost of every roadmap kernel. Prefer
  structure in packing, run-time flags, and one type for equal code. If level 3
  grows as planned, consider a separate package.
- *Source:* strategy.

---

## 5. API and usability

**E1. Workspace ergonomics.** Medium impact, S. [new]
- *Do:*
  - Accept `Memory{UInt8}`, its views, and any `DenseVector{UInt8}` with stride
    one.
  - Add a dimension-independent bound `gemm_workspace_size(T, alg)`, with
    syrk and trsm equivalents. It is capped by mc, kc and nc: 2.4-9.4 MiB for
    the defaults.
  - Give `gemv_workspace_size` a default algorithm.
  - Add allocation helpers such as `gemm_workspace(T, m, n, k[, alg])`.
- *Why:* A `Memory` workspace raises a MethodError today. Threaded callers
  allocate one workspace per task at setup, and today they must pass huge
  dimensions to get an upper bound, which is undocumented. Sources: core,
  strategy, api, gemv, docs. A typed `AlignedWorkspace` handle is a later step:
  it would centralize the alignment slack that gemm, syrk and trsm each repeat,
  and A2's error class.

**E2. Default and profile queries from element types.** Medium impact, S. [new]
- *Do:* Add `default_algorithm(kernel, T::Type...)`, or make
  `gemm_profile(T, :default)` return the defaults as a GemmProfile.
- *Why:* Passing types today silently returns `Reference()`, and the harness
  builds `zeros(T, 0, 0)` to work around it. Source: api.

**E3. BySize with keyword thresholds, before adding level 3 operations.** Medium impact, M. [new]
- *Do:* Store the thresholds in a NamedTuple keyed by operation form, or add
  keyword constructors for BySize, PackThreshold and TrsmThreshold. Add a
  public helper that changes one field; `with_trsm` is one case.
- *Why:* BySize has 9 positional fields, 3 of which are PackThresholds in a row.
  A swap changes only speed, so no test catches it. gemmt!, symm!, trmm! and
  syr2k! would each add more fields. Sources: api, strategy.

**E4. Readable and serializable algorithms and profiles.** Medium impact, S-M. [new]
- *Do:* Add `text/plain` show methods with labeled fields, for example
  `PackThreshold(rows=24, cols=16, k=0, work=64^3)`. Make `repr` parseable, or
  add `profile_parameters`/`from_parameters` for TOML and Preferences, and use
  that form in harness records. Let error messages print `nameof(typeof(alg))`.
  Tagging GemmProfile with its element type is optional.
- *Why:* The default gemm! algorithm prints as 769 characters and a profile as
  2915. CLAUDE.md requires records to store the parameters of every call.
  Cluster nodes could measure once and share the result. Sources: api, tuning.

**E5. Wrapper adapters for triangular and transposed factors.** Medium impact, M. [new]
- *Do:* Map `UpperTriangular`, `LowerTriangular`, the unit variants,
  `Transpose` and `Adjoint` to the uplo, trans and diag flags in trsm! and
  trsv!, as `unwrap_op` already does for gemm!. Later, add
  `InnerBLAS.mul!` and `InnerBLAS.ldiv!` entry points without type piracy.
- *Why:* A wrapper passed as the stored matrix runs the Reference loops on the
  generic layout without notice. Sources: api, strategy.

**E6. Error messages that name the user's call.** Low impact, S. [new]
- *Do:*
  - `dot` reports `dotc` today; pass the kernel symbol instead.
  - `trsm_workspace_size` names `gemm_workspace_size` and a `k` the caller
    never passed; give it its own thrower.
  - Give herk! its own scalar message.
  - Remove "Vectorized" from the Unpacked, Packed and BySize errors.
  - Show parameter types in constructor errors, for example
    `W = 8 (Int32)`.
- *Sources:* level1a, gemm-drivers, trsm-drivers, contracts, core, docs.

**E7. Consistent public surface.** Low impact, S. [new]
- *Do:*
  - Make public `GEMM_ROW_BLOCK_BYTES`, `DEFAULT_VECTOR_BYTES`,
    `default_width`, `narrow_width`, `TRSM_PACK_THRESHOLD` and
    `TRSM_NO_PACKING`. Public docstrings already `@ref` them.
  - Add accessor functions for the public NamedTuple tables, so that adding a
    field does not change a public type.
  - Accept DenseArray operands of any dimension in level 1, as
    `BLAS.scal!(2.0, A::Matrix)` does.
  - Add byte-based constructors such as `Vectorized(T; bytes=64, unroll=4)`.
- *Sources:* docs, contracts, api.

**E8. Public `check_environment(; all_threads=true)`.** Medium impact, S. [new]
- *Do:* Check round-to-nearest and the absence of FTZ/DAZ on the calling thread
  or on every thread, and optionally test for a hardware fma with a known
  subnormal case. Two private copies exist today, in
  test/testutils_testsetup.jl:73 and bench/records.jl:33.
- *Why:* Callers must establish this environment on every thread. A
  setup-time check is not machine detection by a kernel, so CLAUDE.md allows
  it. Sources: strategy, determinism.

**E9. Registration readiness.** Low impact, S. [known+new for the records]
- *Do:* Set `LinearAlgebra = "1"` and `SHA = "1"`. Add NEWS.md and
  CITATION.cff. Register as 0.1.0 rather than 0.0.1. Make the repository public
  first; this also enables free ARM runners (H1).
- *Sources:* api, repo.

*Future:* a StaticArrays extension that gives MArray and SizedArray the
UnitStride layout (measure first). Dropped: Enzyme and ChainRules rules, and a
layer with LinearAlgebra.BLAS semantics. No caller needs them yet, and E5
covers the migration need.

---

## 6. Documentation and theory

**F1. Attach every public docstring and test it.** Medium impact, S. [new]
- *Do:* Move the comment at src/level1/rot.jl:105 above the docstring. Bind
  docstrings to geru! and gerc!. Add
  `@test isempty(Docs.undocumented_names(InnerBLAS))`, or `Aqua.test_all(...;
  undocumented_names=true)`.
- *Why:* On 1.13 the parser silently detached the rotg docstring, and nothing
  noticed. Seven reviewers report this. Sources: core, asum-iamax-rot,
  ger-trsv, tests, docs, contracts, api.

**F2. Correct the public docstrings that disagree with the code.** Medium impact, S. [new]
- *Do:*
  - `default_algorithm`: add the level 3 defaults (BySize, Sided).
  - `rounding_depth` and `underflow_weight`: add a table of dimension and
    scalar arguments per kernel. The claim "none for the others" is wrong for
    five kernels.
  - `trsm_workspace_size`: correct the side-'R' bound.
  - gemv!: the dotu/dotc wording.
  - ger!: the rounding count. Also note that `LinearAlgebra.BLAS.ger!`
    conjugates complex data.
  - Correct the user lists of `narrow_width` and `default_width`.
  - nrm2: the floatmax saturation window, which depends on the depth and
    differs from LAPACK's Inf.
  - StrideTwo: the threading caveat; it reads the elements between operands.
  - scal!: `±0` writes `+0.0`.
  - axpy! and scal!: the conversion `InexactError`.
  - Refresh the tile docstrings for row blocks, transposed stores and
    SplitPanel.
  - Correct the trsm transposed-path sentences.
- *Sources:* docs, theory-a, contracts, level1a, nrm2, gemm-tile, trsm-tile,
  trsm-drivers, ger-trsv.

**F3. Repair the plan after the consolidation.** Medium impact, S. [plan 5, documentation checks]
- *Do:*
  - Fix five stale section references: `narrow_width` points to 3.4,
    sweep_defaults.jl to section 5, tune_gemm.jl to 3.10, and two "rule N"
    references.
  - Restore the quiet-machine procedure (governor, turbo, uncore, THP, EPP) in
    plan 1.2.
  - Restore a register-budget table and a status table that links each value
    to its record.
  - Restore the provenance of the tables, ideally as a machine-readable file
    (table, type, value, record, commit) checked against
    selected_refined.tsv.
  - Add a link-and-reference lint as a test.
- *Why:* fbda9b7 removed the only statements of the register budget's numbers
  and of package status. Code still points to text that no longer exists.
  Sources: docs, bench-a, tuning, simd, theory-b.

**F4. Write the register budget down, and check it in code.** High impact, M. [plan 5, the register-budget question]
- *Do:*
  - Derive in the theory the 64-byte and 32-byte widths and the 384-byte
    budget, define which live values count, and map them to AVX-512, AVX2 and
    NEON registers.
  - Implement `budget_bytes(kernel, T, W, U)`.
  - Add a static test that every default and every entry of `GEMM_TILES`,
    `TRSM_*_TILES` and `BUDGET_TILES` fits its register file, or is a listed
    exception with a record. The known exceptions are dot ComplexF64 U=2,
    gemv complex U=2 and the complex axpy broadcasts.
  - Correct the iamax ComplexF64 comment, which states the wrong byte count;
    the real count is 448 bytes.
- *Why:* This rule sets every default, but today it exists only in prose. The
  test would have flagged the `:neon` complex tile, which needs about 41 of 32
  registers, without AArch64 hardware. Sources: core, tuning, theory-b,
  asum-iamax-rot.

**F5. Theory corrections.** Medium impact, S-M. [new]
- *Do:*
  - Correct the peeling statement (level1.tex:182) and the no-FMA paragraph
    (A13).
  - Restate the gemm block-size rule with the way-based L1/L2 model of
    Low et al.: kc = 256 uses 3+4 of 8 ways, and the AVX-512 32×6 A panel does
    not fit.
  - Add a lemma for Smith division with fma, which today relies on
    undocumented slack.
  - Bring testing.tex and reproducibility.tex in line with what CI actually
    checks.
  - Round `gamma_bound` upward.
  - Clean up the notation.
  - Use the repository's M1 calibration as the worked example.
  - Fix the alignment-head, loop-structure and citation details.
- *Sources:* theory-a, theory-b, simd, level1a.

**F6. Add theory for the triangular and rank-k kernels.** Medium impact, L. [new]
- *Do:* Give intensity rows for trsv, trmv, syrk, herk and trsm. Describe the
  syrk diagonal tiles, Sided, and the packed trsm. Derive the TrsmThreshold
  span heuristic from the associativity model.
- *Source:* theory-b.

**F7. A Documenter site and documentation CI.** Medium impact, M. [new]
- *Do:* Build API pages with `checkdocs = :public`, a strict `@ref` check,
  doctests for the README and docstring examples, and a page on the
  reproducibility contract. Run it in a docs workflow that also triggers on
  doc-only pushes, because the main CI's `paths-ignore` skips them.
- *Why:* The package has 54 public names and no site. Sources: docs, api, repo.

**F8. One place for each user-facing contract.** Medium impact, S. [new]
- *Do:* Write in the README, or in one docstring section:
  - supported platforms: x86-64 with FMA and AArch64; CI tests Linux x86-64
    only; non-FMA and 32-bit targets give correct but not bit-reproducible
    results;
  - the floating-point environment contract;
  - the supported array types: which take the strided paths, and that others
    take the generic path with the same bits;
  - a contributor map of src/ and test/ and the precompile preference.
- *Sources:* strategy, determinism, generic-arrays, docs.

**F9. Generated parameter tables and a status page from records.** Medium impact, M. [plan 5, no duplicated thresholds]
- *Do:* Add a dev script that prints the defaults, the workspace formulas and
  the profile tables, with a test that compares its output with the plan. Let
  bench/report.jl emit a dated status summary.
- *Sources:* docs, theory-b.

---

## 7. Harness and measurement

**G1. One output protocol table per benchmark kernel.** High impact, S. [new]
- *Do:* Declare the output arrays of each kernel: y; A for ger!; x and y for
  swap! and rot!. Derive `with_output_copy`, `restore!` (always through
  `restore_output!`), `output_bytes`, `timed_footprint` and the snapshot from
  that table. Test one case of every kernel type.
- *Why:* The ger! copy and restore defect came from a generic default that
  assumed the output is y. With the table, adding trsm! or trsv! to the
  harness fails loudly instead of silently. Sources: bench-a, bench-b.

**G2. One timing protocol per case, independent of the backend.** High impact, M. [plan 2.3]
- *Do:*
  - Fix the policy and batch size from the case alone, or from a pilot run in
    compare.jl that every backend process uses.
  - Bound the copies per caller by a cache budget, and use rings beyond it.
  - Record a protocol id, and let report.jl reject pairs whose protocol,
    level or class differ.
  - Later, a comparison manifest negotiated by compare.jl.
- *Why:* 647 of 28871 committed pairs ran under different policies, and up to
  40% of pairs differ in batch size, against plan 2.3. Concurrent results for
  small kernels currently describe out-of-cache behavior. Sources: bench-a,
  bench-b.

**G3. Use the slowest caller for the headline of concurrent rows.** Medium impact, S. [plan 1.9]
- *Do:* Store, for example, `seconds_round_slowest_min`, and use it for GF/s,
  the roofline fraction and the ratios. Keep `seconds_min` as a latency
  column. Report the per-caller distribution.
- *Why:* The minimum flips the winner in up to 20% of 8-caller cases; ger! 512
  at 8 callers gives 0.82 against 1.24. Sources: bench-a, bench-b.

**G4. Calibration fixes.** Medium impact, S. [plan 1.2]
- *Do:*
  - Compute drift for every caller count, and count a non-finite drift as a
    disturbance.
  - In the `level_values` fallback, use only points above the share of the
    previous level. Today the recorded multi-caller L3 bandwidth is an L2
    value on common server CPUs.
  - Make `load_sum` measure loads. On M1 it reports addition latency.
  - Take pointers inside `GC.@preserve` in the stream kernels.
- *Sources:* bench-a, theory-b.

**G5. Record identity and environment.** Medium impact, S. [plan 1.2, 1.5]
- *Do:*
  - Record the git state at the start and recheck it at the end, the manifest
    hash, the image targets and partitions, `JULIA_CPU_TARGET`, the
    OpenBLAS/MKL configuration, the SIMD.jl version, the load average, the
    governor, EPP and SMT settings, and the CPU model.
  - Reject runs with coverage, allocation tracking or `--inline=no`.
  - Start child processes with `--startup-file=no` and `JULIA_IMAGE_THREADS=1`.
  - Record input hashes.
- *Why:* Records are the evidence for performance claims, so they must
  describe the code that ran. The bench manifest pins SIMD 3.7.2 while CI
  resolves 3.8.0. Sources: bench-a, bench-b, repo.

**G6. Harness robustness and tests.** Medium impact, S-M. [plan 1.8]
- *Do:*
  - Unit tests for the drift computation, `level_values`, the stream kernels,
    error rows, and `time_case` with an injected timing function.
  - Root-cause error reporting: a `BarrierAborted` exception, and unwrapping of
    `CompositeException`.
  - Validate options before calibrating.
  - Report robustness: a `record_format` check, labels, disturbed records, and
    an end-to-end test of `main()`.
  - Write records incrementally, with a `schema_version` and a validator.
- *Sources:* bench-a, bench-b.

**G7. Exact structural checks and correct counts.** Medium impact, S. [plan 3.1, kernel-specific checks]
- *Do:*
  - Checks: the untouched triangle of syrk!/herk!, the real diagonal of herk!,
    finite outputs for finite inputs, and gemv! with n = 0.
  - Counts: 2mn terms for ger!; GF/s of axpby! with β = 0, which is tripled
    today.
  - For complex data with a real scalar, call zdscal/csscal in the reference
    library.
  - Generate complex inputs from the stable real stream.
- *Sources:* bench-b.

**G8. Triangular and composed level 3 suites.** High impact, M. [plan 4.4]
- *Do:* Add BenchKernels for trsm!, trsv! and trmv! with residual checks:
  both sides, all flags, narrow and wide B, and power-of-two and odd leading
  dimensions. Add a composed blocked-factorization workload.
- *Why:* The known trsm gap of 1.9× MKL, the kc rule, the right transposed path
  and the AVX2 and NEON TRSM thresholds have no harness evidence. Sources:
  bench-b, trsm-drivers, syrk.

**G9. Full-coverage accuracy checks for products.** Medium impact, M. [plan 4.4]
- *Do:* Run the projection checks of B16 on every product case.
- *Source:* bench-b.

*Future, low priority:*
- calibration probes during a run;
- thread pinning, with `sched_getcpu` to detect migration and SMT sharing;
- bandwidth over a common aggregate window;
- bootstrap confidence intervals for ratios;
- hardware-counter checks of the cache model with LinuxPerf;
- a level 3 traffic model in `counts()`;
- an executable machine model that evaluates the theory's constraints from a
  calibration record.

Sources: bench-a, bench-b, theory-b.

---

## 8. CI and repository

**H1. An AArch64 CI tier.** High impact, M. [known+new]
- *Do:* Run Pkg.test with bounds checks, the B11 digests and the F4 register
  test on GitHub's ubuntu-24.04-arm and macos-14 runners. These are free only
  for public repositories, so E9 unlocks them. Until then, use a self-hosted
  M1 weekly or on demand, or qemu-aarch64 for correctness. Fuzz the NEON masked
  paths with B10.
- *Why:* This is the known limit "NEON untested". The new information is a
  concrete, cheap route to remove it. Sources: strategy, repo, tests,
  determinism, fuzz-l3, gemm-drivers, theory-b, gemv.

**H2. Codegen assertions in their own job, with named targets.** Medium impact, M. [new]
- *Do:*
  - Log the runner CPU (`Sys.CPU_NAME`).
  - Pin the push job to Julia 1.13, and test `'1'` weekly.
  - Run the asm items in subprocesses with `-C haswell`, `-C skylake-avx512`,
    `-C znver3` and an AArch64 target, without forced bounds checks.
  - Fix dev/asm.jl: use `RowPanel{T,1}` and all five Unpacked parameters, and
    derive signatures from `code_typed`. Make the tooling test assert that a
    vector inner loop is found.
- *Why:* Today the outcome depends on the runner's CPU and Julia release.
  dev/asm.jl prints wrong listings for complex syrk!, herk!, gemm_tile, gerc!
  and geru!. Sources: repo, tests, simd.

**H3. Weekly slots that add coverage.** Medium impact, S. [new]
- *Do:* Replace the duplicate `'1'` and `'1.13'` entries with:
  - a run with `check_bounds: auto`, the default user configuration;
  - julia-downgrade-compat, to test the lower bounds SIMD 3.4,
    PrecompileTools 1.0, ReTestItems 1.0 and AllocCheck 0.2;
  - `JULIA_CPU_TARGET=x86-64` (no FMA) with the digests;
  - the B10 fuzz item.
- *Sources:* repo, simd, determinism.

**H4. Run all five harness suites in the weekly smoke job.** Medium impact, S. [plan 4.4, GEMM smoke case]
- *Do:* Change the loop at CI.yml:104 to
  `level1 level2 gemm syrk composed` (about 20-30 s each). Upload the records,
  the report and a weekly build of the theory PDF as artifacts. Fail on growth
  of the budget (D4).
- *Sources:* repo, strategy, bench-a, bench-b.

**H5. CI cost and hygiene.** Medium impact, S. [new]
- *Do:*
  - Bound the Actions cache with `JULIA_MAX_NUM_PRECOMPILE_FILES=1`. The cache
    holds 10.8 GB today, about 90% of it dead images.
  - Set `timeout-minutes` on jobs.
  - Merge the Dependabot bumps.
  - Create the `DOCUMENTER_KEY` secret, so that CompatHelper and TagBot
    trigger CI.
  - Skip the git-fingerprint item when git is missing.
- *Sources:* repo, tests.

**H6. Scrub personal metadata from records.** Low impact, S. [new]
- *Do:* Rewrite `/home/…` and `/Users/…` paths, host names and battery state in
  doc/measurements, and add a grep test that rejects them in new files.
- *Source:* repo.

**H7. Where the records live.** [known+new]
- This remains an open user decision. The reviewers add three things: content
  addressing through Artifacts.toml with release assets, keeping the READMEs,
  REPORTs, scripts and SHA256SUMS in the tree; the measurement that 99% of the
  tarball and 85% of the git history are records; and registration from a
  subdirectory as an alternative.
- *Sources:* repo, strategy.

---

## 9. New kernels and features (in dependency order)

**I1. gemmt! from the rank-k drivers.** High impact, M. [new]
- *Do:* The triangle drivers already take the vector panel `a` and the
  broadcast panel `b` separately (`rank_k_tiles!` and the others, and
  `pack_b!` in `rank_k_packed_loops!`). Pass a second matrix B with its own
  flag. The contract is "the bits of gemm! on the triangle", as for syrk!
  today.
- *Why:* MKL and BLIS provide gemmt. It is the building block for
  syr2k!/her2k! and for LDLᵀ updates, and it adds almost no new tiles. Source:
  strategy.

**I2. syr!, her!, syr2! and her2! from the ger! column groups.** Medium impact, M. [plan 4.6]
- *Do:* Restrict the ger! column groups to `triangle_rows`. her! writes a real
  diagonal. syr2!/her2! apply x·yᴴ and then y·xᴴ per element. The contract is
  "ger! bits on the triangle", so the ger! tests carry over.
- *Sources:* strategy, ger-trsv.

**I3. symv! and hemv! in one pass with the bits of gemv!('N').** Medium impact, M. [plan 4.6]
- *Do:* Each W×W block of the stored triangle serves twice: as an axpy into
  the rows above, and, transposed in registers, as the dot of its columns. y_i
  then receives its terms in increasing j from zero, which is the gemv!('N')
  order.
- *Why:* The kernel reads half the data of gemv!, and it can be tested bitwise
  against gemv! on `Matrix(Symmetric(A))`. Do C1 and C2 first, so that their
  inefficiencies are not copied. Sources: strategy, gemv, ger-trsv.

**I4. trmm! with a reference over the stored triangle.** High impact, M. [new; prerequisite of plan 4.6 QR]
- *Do:* Define the reference as the inner product over the stored triangle
  only, not as gemm! on a zero-filled matrix. The diagonal micro-panels need
  masked FMA updates.
- *Why:* A zero-filled gemm! gives `0·Inf = NaN`: 195 NaNs in one test column.
  It can also change the sign of a zero sum after underflow. Blocked QR
  (larfb) and trtri need trmm!. Source: strategy.

**I5. Cholesky (`potrf!`).** High impact, M. [plan 4.6]
- *Do:* Use a right-looking blocked algorithm with an explicit block size nb in
  the algorithm: an unblocked diagonal kernel, trsm! on the panel, and
  syrk!/herk! with k = nb ≤ kc on the trailing matrix. Return an `info` value
  for a non-positive or NaN pivot, and test the pivot before taking `sqrt`,
  because a thrown exception allocates. Use the residual and backward-error
  tests of plan 3.1.
- *Why:* This is the most requested factorization for threaded callers (small
  SPD systems, Gaussian processes, Kalman filters), and it uses only existing
  kernels. Sources: strategy, syrk.

**I6. symm! and hemm! by structured packing.** Medium impact, M. [new]
- *Do:* Define the contract as "gemm! bits on the dense matrix". gemm! with a
  Symmetric wrapper already meets it, but through scalar getindex packing or
  the reference loops. Add packing that mirrors the stored triangle by blocks.
- *Why:* No new tiles are needed, so the image does not grow. Source: strategy.

**I7. Reusable packed operands and a serial batch interface.** High impact, L. [plan 4.5]
- *Do:*
  - A `PackedB` object that holds a caller-owned buffer and records the flag,
    the dimensions, kc, nc and NR. It is filled by `pack_b!`, and a gemm!
    variant then skips packing B, with the bits of Packed. Several tasks can
    read it concurrently.
  - A reusable packed triangle for repeated trsm! solves.
  - Batched small ger! and trsv! calls.
  - gemv! with several right-hand sides that reuses A.
- *Why:* Packing dominates near the thresholds and for the k = nb updates of
  factorizations. Small ger! is still 1.1-1.4× a scalar loop (known), mostly
  per-call setup. Sources: gemm-drivers, syrk, trsm-tile, ger-trsv, gemv,
  strategy.

**I8. Combined and chunked reductions.** Medium impact, M. [plan 4.7, combined reductions]
- *Do:*
  - A multi-dot (one x against k vectors), axpy followed by dot, and update
    followed by norm, with the association stated per output.
  - A lassq-style `(scale, sumsq)` output with an exact combine step, so that
    threaded callers merge chunks before one final square root.
  - Column norms of a strided matrix.
- *Sources:* level1a, nrm2.

**I9. LU with partial pivoting, then QR, trtri and potri.** High impact, L. [plan 4.6]
- *Do:* For LU, use iamax's first-maximum and first-NaN rules for deterministic
  pivots, with swap!, trsm! and gemm!. Unblocked QR is possible today with
  nrm2, gemv!, ger! and trmv!. Blocked QR needs I4. Block sizes are explicit
  algorithm parameters.
- *Why:* Deterministic pivots together with a fixed association give
  factorizations that are reproducible across machines. LAPACK on MKL or
  OpenBLAS does not offer this. Source: strategy.

**I10. Level 3 tails.** Medium impact, M. [new]
- *Do:*
  - Tile stores into a C whose row stride is not 1, which removes the
    reference-loop cliff.
  - A few-right-hand-sides regime for trsm!, and short-wide right solves
    through the transposed formulation.
  - Copy or pack op(A) panels when lda is a large power of two.
  - Partial packing for medium shapes [plan 4.2].
- *Sources:* gemm-drivers, trsm-drivers.

**I11. syr2k! and her2k!** Medium impact, M. [new]
- *Do:* Build them from two gemmt! stores in a stated order. her2k! applies
  `conj(α)` on the second store.
- *Sources:* syrk, strategy.

*Lower priority:*
- rotm! and rotmg, and the `z` output of rotg;
- iamin, iamax returning the value, and a BLAS NaN policy as an explicit input;
- xLASR-style blocked rotation sequences;
- a balanced triangle partition helper;
- packed and banded level 2 kernels. Plan 4.6 requires a concrete caller
  before adding them.

Sources: asum-iamax-rot, syrk, ger-trsv.

---

## 10. Research directions

**J1. Distinct arithmetic contracts.** [plan 4.7; known+new]
- Dot-form GEMM and split accumulators for small triangles: these remain an
  open decision.
- Two new families: compensated Dot2 (Ogita-Rump-Oishi), and binned or exact
  accumulation in the style of ReproBLAS or ExBLAS. With binned accumulation,
  the bits no longer depend on W, U, kc or the thread partition, which would
  settle the dot-form question without coupling bits to parameters.
- Also: a gemv 'T' with several accumulators per column, and an explicit
  opt-in kc per register file.
- Sources: level1a, strategy, gemv, syrk, theory-b.

**J2. Version the arithmetic contract.** [new]
- Introduce `ARITHMETIC_VERSION`. Change it when the association of a default
  changes: W or U of a reduction, kc, trees, complex product order or store
  order. Do not change it for tiles, KB, mc, nc or thresholds.
- Write it into records, and tie it to the B11 digests.
- Source: strategy.

**J3. A deterministic threading layer as a separate package.** [plan 4.5 leaves threading to callers]
- Partition over m or n into multiples of the tile and of the cache blocks.
  This gives bits identical to the serial call for every partition and thread
  count, which MKL CNR does not offer across code paths.
- Builds on B13 and I7.
- Source: strategy.

**J4. A per-caller cache-blocking planner.** [plan 4.3]
- Derive mc and nc, but not kc, from a calibration record and the caller
  count, using the way-based model.
- Measure the packing thresholds per host together with the profile. They
  change only speed.
- Sources: theory-b, tuning.

**J5. Mixed precision by exact conversion.** [plan 5, element types]
- Store Float16 or BFloat16 and convert to Float32 during packing and loads.
- The bits then equal the Float32 algorithm on the converted operands.
- For gemv, a memory-bound kernel, halving the bytes could nearly double
  throughput (hypothesis).
- Source: strategy.

**J6. Machine-checked accuracy.** [new]
- Count the rounding factors of the Reference kernels with a tracking number
  type, and compare the counts with `rounding_depth`.
- Generate adversarial data to show how tight each bound is.
- Report the probabilistic γ̃ ratios in the test logs.
- Source: theory-a.

**J7. Robust complex division as an option.** [new]
- Scaled Smith or Baudin-Smith division for trsm! and trsv!, with its own depth
  bound.
- Keep the current association for inputs in range.
- Sources: core, trsm-tile.

**J8. Matrix hardware: Arm SME FMOPA.** [new]
- Non-widening FMOPA may apply one fused multiply-add per element and step,
  which is the per-element operation of the outer-product tile.
- Check this against the architecture pseudocode, including streaming-mode
  NaN and denormal behavior.
- Source: strategy.

**J9. Small fixed-size products with a portable contract.** [new]
- StaticArrays uses `muladd`, so its bits are not portable.
- Offer explicit fma chains for sizes up to 8, within the specialization
  budget.
- Source: strategy.

**J10. Upstream Julia: drop inlining-only IR from package images.** [known+new]
- About 70 MB of the image is such IR (D3).
- Source: perf-latency.

---

## Roadmap

**Immediate (days, S items, mostly correctness and one-line fixes):**
- **A1:** fix the Nrm2Sequential crash, together with B4.
- **A2:** fix the offset-axes workspace write.
- **A3:** add default_algorithm for geru!/gerc! and the entry-point
  cross-check test.
- **F1:** restore the rotg, geru! and gerc! docstrings and add an
  undocumented-names test.
- **C7:** take the Tuned threshold table from `Sys.ARCH` and normalize KB.
- **A7:** make the profile cache retryable, and validate calls before tuning.
- **B2:** add the workspace-contract helper.
- **B3:** add the concurrency items.
- **C8:** remove the GC frames of the level 3 entry points.
- **C9:** cache pre-boxed tuned algorithms.
- **D1:** convert character flags before the dynamic call in profile methods.
- **G1:** add the harness output table.
- **H4:** run the gemm and syrk suites in the weekly smoke job.
- **H5:** bound the Actions cache.
- **F3:** fix the stale plan references.

**Next (weeks, the M items that protect the contracts and remove measured gaps):**
- **Tests and checks:**
  - B1: guard-page allocator;
  - B9: JET and the reassociation lint;
  - B11: golden digests;
  - B5: profile and tile sweep;
  - B10: seeded fuzz item;
  - B14: shorten the suite.
- **CI:** H1, AArch64 tier with digests (make the repository public, or use a
  self-hosted M1); H2, codegen job with named targets; H3, weekly slots.
- **Performance:**
  - C1/C2: gemv layout split and remainders;
  - C3: syrk lane tile, then re-measure the rank-k thresholds;
  - C4: pack strided operands when a workspace exists;
  - C5: kc-block overlap;
  - C6: trsm exact-width groups.
- **Compile cost:** D2, TT store; D3, inlining IR; D4, budget guard.
- **Theory and docs:** F4, register-budget model and test; F2, docstrings.
- **API and harness:** E1–E3 workspace and API ergonomics; G2/G3, harness
  protocol and concurrent metric; G8, trsm suite.

**Longer term (plan sections 4.5–4.7, with bit contracts that tests can check
against existing kernels):**
- **Kernels:**
  - I1: gemmt!, then I11: syr2k!/her2k!;
  - I2: syr!/her!/syr2!/her2!;
  - I3: symv!/hemv!;
  - I4: trmm!;
  - I5: Cholesky, then I9: LU and QR;
  - I6: symm!/hemm!.
- **Reuse:** I7, reusable packed operands and batches.
- **Process:** B17, a kernel contract table, before the kernel count grows.
- **Image:** D5/D6, image preferences and switchable variants, as level 3
  grows.
- **Arithmetic and research:**
  - J1/J2: distinct arithmetic contracts and a contract version;
  - J3: a threading package;
  - J4: a cache-blocking planner;
  - J5: mixed-precision storage;
  - J8: SME.
- **Open user decision:** H7, where the records live.
