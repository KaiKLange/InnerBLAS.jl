# Test-suite review of 26 November 2026

A review of the test suite at `e2157bf` for two things: items that repeat one
another, and things that exist only for testing. It records what was found,
what was changed with it, and what was left. The open candidates are also
listed in the [implementation plan](../implementation_plan.md).

## Method

The times are those of the items in the full default run of 24 November on
the Xeon W-2145 (five workers, bounds checks on): 802 item-minutes, 74% of it
compilation. Items share compilation inside a worker, so the time of an item
is an upper bound on what its removal saves. The same run after the changes
below, at `87b93b3` with the image of one partition, has 791 items and takes
737 item-minutes: 233 for the items tagged `:ad` and 240 for the items with
allocation checks.

Three readers took the Level 1 and Level 2 kernels with the cross-cutting
contracts, the Level 3 kernels with the factorizations and compositions, and
the automatic-differentiation items; about half of the 43,000 lines of
`test/` were read. Every name defined in `src/` was cross-referenced against
its uses in `src/`, `ext/`, `test/`, `bench/` and the documentation.

The suite had 1114 items: 795 in the default run, 311 tagged `:sweep` and 8
tagged `:codegen`. The items tagged `:ad` took 276 of the 802 minutes, the
items with allocation checks 260, and the 70 items of the benchmark harness
20.

## Comparisons that could not fail

Since `3d9ae4e` a call without an algorithm runs `Fast()`
(`plain_algorithm`). The "selection" grids of the `fast_*` files were written
before that and compared `f(..., Fast())` with `f(...)`: one call on both
sides. About 1000 s of items checked nothing but the absence of an exception,
and for `ger_batch!`, `gerc_batch!`, `trsv_batch!` and `nrm2_batch!` no item
compared the Fast route with a reference.

These grids now compare with `Reference()`: with equal values where the
inputs are small integers (`fast_level1_tests.jl`), with equal bits where a
docstring states them (the solves of `trsm!` without blocks, the failed
factorizations), and otherwise within `rounding_close` of
`test/testutils_testsetup.jl`, a bound of the order of the rounding errors of
a sum of the operand's largest dimension. The files are `fast_level1`,
`fast_level2`, `fast_batch`, `fast_symv`, `fast_tests`, `fast_gemm`,
`fast_gemmt`, `fast_syrk`, `fast_syr2k`, `fast_symm`, `fast_trsm`,
`fast_gemm3`, `fast_generalized`, `fast_weighted`, `fast_factor_solve`,
`fast_factorization`, `fast_congruence`, `fast_inverse` and
`support/check_fast_trsm_blocks.jl`. The reference also reads the triangle
that a kernel must not read, so a read of that storage gives a NaN in one
result only.

One comparison stated something false. `check_fast_trsm_blocks.jl` held that
a left solve of `Fast` without a workspace runs without blocks. Such a call
takes the workspace of its task and the same blocks as the call with a
workspace; the check now states that.

## Overlap removed

Automatic differentiation:

- The rules of the factorizations, solves and inverses pass a workspace and
  an algorithm to the primal call only. The three Enzyme items with `Fast()`
  ran the derivative code of the item without an algorithm (789 s). One item
  with one real case per rule keeps the form of the call
  (`fast_factorization_ad_tests.jl`); the item without an algorithm now runs
  both triangles, both diagonals and every transposition, which are values
  of one compiled rule, as one item per element type.
- The rule of the triple products reads the algorithm for its compute type
  only. Of the seven Enzyme items with `Fast()` (1985 s), the cases that the
  items without an algorithm already run are removed; the symmetric products
  of complex arrays (`syrkw!`, `sycong!`, `sy2cong!`), `pocong!` of real
  arrays and one real `gemm3!` remain. The reductions `sygst!` and `hegst!`
  run every problem type and both triangles in the items without an
  algorithm.
- The layer of several directions has no element type: its Float64 item
  (698 s) is removed and the ComplexF64 item remains.
- The direct item of the structured chains runs Float64 and ComplexF64 in
  place of four element types.
- The widened derivative items of the Hermitian kernels run complex arrays
  only.

Allocation checks:

- `check_allocs` analyses a method for its argument types. Checks that stood
  inside loops over values (a triangle, a side, a problem type, an order) run
  once: `potrf_tests.jl`, `fast_inverse_tests.jl`,
  `fast_coverage_composition_tests.jl`,
  `support/check_widened_compositions.jl`.
- Identical signatures are removed: the real scalar of a real element type in
  the items of `trsm!`, `trmm!`, `syrk!` and `gemmt!`; the call of `gemm!`
  with a workspace in `gemm_bysize_tests.jl` and `plain_tile_tests.jl`; the
  item "trsm!: one right-hand side does not allocate" and the lines of the
  row form of `trsm!`, which were signatures of "trsm!: allocation and
  depth"; the explicit `Fast()` checks of `symv!`, `hemv!` and `trsv!`, whose
  plain call is the same method.

One code path twice:

- `hemm!` of a real element type is `symm!` after the first line of its
  entry. The bits item and the allocation item of `symm_tests.jl` run it for
  complex types only.

## Candidates at the time of the review

The review left the following cases for separate measurement.

| Candidate | Time |
|:--|--:|
| "Enzyme rules: strided views agree with contiguous arrays": 44 compilations for a property of the rule bodies, which direct rule calls could check | 980 s |
| The widened derivative items of the compositions on Float64 and ComplexF64 arrays, where nothing is widened | about 900 s |
| The widened compositions and pullbacks for three storage types of one forwarding rule (`fast_coverage_composition_tests.jl`) | 600 to 800 s |
| Four element types in every allocation item of the Level 3 kernels; two could move to `:sweep` | up to 2000 s |
| The allocation check of the default algorithm with a workspace in seven factorization files, which the contract item builds for Float64 | about 100 s |
| The Hermitian kernels on real element types in the grids of `syrk!`, `syr2k!`, the weighted products, the congruences and `sygst!` | not estimated |
| Layout cross products in `matrix_stride_tests.jl`, `gemv_view_tests.jl` and `half_vectorized_tests.jl` | 400 to 500 s |
| `gemm_narrow_tile_tests.jl`: tiles that no profile ships, of the kind tagged `:sweep` | 85 s |
| Three profiles per element type in the block items of Fast `trsm!` | not estimated |
| The explicit `Fast()` Enzyme items of `gemmt!`, the Level 1 and Level 2 kernels and QR whose rules do not read the algorithm | about 200 s |
| "Fast level 1: allocation" and the allocation rows of "Fast level 2", which differ from the per-kernel checks in the Int scalars only | 40 s |
| Small duplicates in `dual_tests.jl`, `entry_tests.jl`, `api_contract_regressions_tests.jl` and `vectorized_tests.jl` | about 100 s |

## Things that exist only for testing or development

- The 70 `harness_*` items (20 minutes, 4,400 lines) test `bench/` (65
  scripts, 12,800 lines). About 11 minutes is the harness itself: cases,
  backends, calibration, records and reports. About 9 minutes tests the
  scripts of finished studies (`level2_study.jl`, `audit_followup.jl`,
  `fast_changes.jl`, `tune_gemm.jl`, `profile_preparation.jl` and smaller
  ones), which the reports under `bench/results/` name as their reproduction.
- `testutils_tests.jl` tests the test helpers; `tooling_tests.jl` the scripts
  under `dev/`; `item_names_tests.jl`, `specialization_tests.jl`,
  `profile_runner_tests.jl` and `symmetric_fixture_tests.jl` test metadata, a
  bound on the image, a runner and a fixture.
- Three items of `vectorized_tests.jl` ("the elementwise steps", "the ger
  steps" and "the reductions compute in the type they are given") test a
  storage type other than the compute type in internal steps that no public
  call reaches.
- In `src/`, no internal function is called only from `test/`. The direct
  pullbacks with `Fast` (`src/fast_pullback.jl`) are public and documented,
  but no rule of the Enzyme extension passes `Fast` to them: their callers
  are their tests (724 s). `gemm_row_block_bytes` and `trsm_left_tile` are
  public queries that only tests and documentation call.
  `GEMM_DOTS_OUTPUT` (`src/fast_level3.jl`) is read by tests only; the route
  reads the field `gemm_dots_max`.

## Not read

The accuracy items and the "layouts, quick paths and errors" items of most
Level 3 files; the Level 1 files other than `dot`, `axpy` and `vectorized`;
`float16`, `integer`, `simd`, `syr`, `layout`, `read_safety`,
`exceptional_products` and `tuning`; two thirds of `pullback_tests.jl`; the
sweep items.

## M1 follow-up, 30 November

The strided Enzyme item checks 11 cases in forward and reverse mode. It
still differentiates every strided call through Enzyme. Ten mutating
cases use a direct rule call for the dense comparison. Both layouts
differentiate the scalar dot product through its caller, which stores the
result. All 162 checks of values, derivatives and padding passed.

On an M1 with Julia 1.13.0, two Julia threads, one BLAS thread and bounds
checks on, the item took 592.8 seconds at `b9bf2808`. It took 485.2 and
806.4 seconds in two fresh processes after the change. Both revised runs
allocated 68.594 GB over the life of the item, down from 81.123 GB. Peak
process memory went from 1,829 MiB to 1,717 and 1,784 MiB. The timings
leave the wall-clock saving unresolved. To repeat the comparison with the
test dependencies active, run the following command from the package root
at each revision.

```sh
julia --startup-file=no --compiled-modules=existing --check-bounds=yes -t2 \
    test/runtests.jl '^Enzyme rules: strided views agree with contiguous arrays$'
```

The widened composition derivative tests use Float32 inputs to distinguish
a Float64 product or sum from a Float32 one. Complex symmetric reduction
has a separate finite-difference check for the matrix and the triangular
factor in all three problem types. The per-kernel finite-difference tests
cover the native product and congruence derivatives.

The default widened composition and pullback grid covers Float32 and
ComplexF32. A Float16 triple product checks cancellation and the final
store in the default suite. The weekly Float16 grid checks workspace sizes,
short buffers, allocation and pullbacks on the full set of shapes.

The rank-k and rank-2k accuracy items compare each real update with BLAS
and higher precision once. They check both public error-bound queries on
those inputs. The bitwise tests exercise both real entry points against
the defining products. Complex symmetric and Hermitian updates each keep
their own numerical comparisons because they use different transposes.

### Level 3 allocation checks

Seven test items cover 160 distinct allocation signatures across ten kernels.
The default suite checks Float32 and ComplexF64. The weekly sweep checks
Float64 and ComplexF32. Comparing the kernel and argument types before and
after the split gave 80 signatures in each tier, with no overlap or omissions.
All 260 other assertions in these items still run in the default suite.

| Selection | Passing assertions | Test run (minutes) | Peak process memory (MiB) |
|:--|--:|--:|--:|
| Default at `4c1be452` | 420 | 19.7 | 2,495 |
| Revised default | 340 | 8.8 | 1,829 |
| Revised weekly sweep | 80 | 6.3 | 1,478 |

Each row is one run of seven items in a fresh process on an Apple M1 with
Julia 1.13.0, two Julia threads, one BLAS thread, zero test workers and bounds
checks on. The default selection saved 10.9 minutes in this comparison.
The times include test discovery and compilation. Full-suite and CI times
depend on which specializations earlier items have compiled and on runner load.

To repeat with the test dependencies active, run the first command at each
revision and the second at the revision containing the split.

```sh
julia --startup-file=no --compiled-modules=existing --check-bounds=yes -t2 \
    test/runtests.jl '^(gemm|gemmt|symm|syrk|syr2k|trmm|trsm)![^:]*: allocation'
julia --startup-file=no --compiled-modules=existing --check-bounds=yes -t2 \
    test/runtests.jl --sweep --tag=allocation ': Float64 and ComplexF32 allocation checks$'
```

### Real symmetric and Hermitian cases

The weighted rank-k grid at `b2751bdc` repeated 96 real higher-precision
products through the Hermitian entry. The Fast size grid also repeated 612
real comparisons. The revised tests check real arithmetic through the
symmetric entry and test all three real Hermitian transpose flags against
an exact rectangular example with a sentinel in the opposite triangle.
Complex cases still check conjugation and the real output diagonal.

The small-order congruence grid runs 1,916 fewer real composition
comparisons. Exact real cases cover single and paired Hermitian congruences.
The Fast generalized reductions use the same real and complex entry points as
the LAPACK grid. The rank-k tile sweep exercises the shared real driver once
per tile. The packed layout test restores each output view in place, so the
packed call writes to that view's original storage.

The default benchmark tests retain calibration, output restoration, corrupt
output detection, concurrency and profile preparation. Five grids of prototype
and study variants run weekly with their original cases. The allocation jobs
also select harness items that inspect allocation counts from actual trials.
