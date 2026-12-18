# Code review of November 26, 2026

This historical review describes [the reviewed revision](https://github.com/KaiKLange/InnerBLAS.jl/tree/56f1ce21e429191fa5ea734a2cecb49a93c0835b).
See the [open work](../implementation_plan.md) for current priorities.

This review covers the 30 upstream commits from `635a57d` (exclusive) through `ddaec5c` (inclusive), including the kernel changes, benchmark tools, threshold tables and test reductions. The local November 16 review rebased to `56076f0`. The findings below distinguish changes in this pull from issues that remain from the previous review. The highest priorities are an output that GEMM silently corrupts, a wrong Hermitian cotangent and an operation that erases saved measurements.

## Correctness and data loss

### 1. P1 · Check the storage selected by a writable view

`repeated_dimensions` defaults to all false on an unrecognized wrapper. A transpose, adjoint or `PermutedDimsArray` can therefore hide repeated storage. The reverse error occurs after a reshape. Once any parent dimension repeats, the check marks every non-singleton dimension as repeated, including selections that use each storage location only once. The nested singleton cases fixed in `71cfe03` now pass. [Output validation](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/checks.jl#L352)

This example on the M1 returned `[2 2; 4 4; 6 6]`. The two columns share storage. The public contract requires an `ArgumentError` before the first write. An integer-index view such as `view(M, [1, 1], :)` also escaped the check.

```julia
import InnerBLAS as IB
M = reshape(collect(1.0:6.0), 2, 3)
rows = view(M, StepRangeLen(1, 0, 2), :)
C = transpose(rows)
IB.gemm!('N', 'N', 1.0, reshape([1., 2., 3.], 3, 1), [1. 2.],
         0.0, C, IB.Reference())
```

Conversely, `y = view(vec(rows), 1:2:5)` selects one element from each of three distinct columns. `IB.axpy!(1., ones(3), y, IB.Reference())` rejected it. Preserve the dimension mapping through transpose and permutation. For a reshape or indexed view, determine whether the final selection repeats a storage location. Retain the allocation-free fast check for ordinary strided arrays. Test both examples through the public kernels, including the contents of `M` after rejection.

### 2. P1 · Use the primal scalar conversion in Hermitian AD rules

`zero_update` checks a constant scalar in its input type. The primal converts it to the compute type first. With `ComplexF32` storage and a constant `Float64` value of `1e-50`, the effective scalar is zero. A one-element `her!` left `A[1,1] = 2 + 5im` untouched, so its derivative with respect to `A` is the identity. The reverse rule changed the incoming cotangent `1 + 3im` to `1 + 0im`. This persists from the previous revision. The forward and reverse rules for `her!` and `her2!` share the predicate. [Predicate and rules](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/ext/enzyme/symv.jl#L6)

Resolve the compute type, including `Widened`, and apply the primal scalar conversion before deciding whether to project the diagonal. Keep the separate derivative contribution of an active scalar. Exercise both directions with a constant that underflows, an exactly zero constant and a scalar that stays nonzero under widening. Seed the imaginary diagonal so losing it fails the test.

### 3. P1 · Preserve measurement files during a refit

`fit_thresholds_main` opens `--out` in write mode before reading `--from`. Using the same path for both on a disposable three-row TSV exited successfully, printed `Candidate entry for Float64: ()`, and left zero measurement rows. A distinct existing output is also truncated if reading a later input fails. [Output opening and input loading](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/fit_thresholds.jl#L316)

Read and validate all inputs first. Reject an output that refers to an input file, including through a symlink or hard link. Write to a temporary file beside the destination and replace the destination only after a successful fit. Test a valid refit, an aliased input and a malformed later input. On both error paths, compare the original files byte for byte.

## Dispatch, workspace and verification

### 4. P1 · Resolve the scope of process-wide tile selection

The repository guide supplied for this review grants the x86 process-timed tile exception to plain `gemm!`. Commit `e2157bf` extends it to other Level 3 products, factorizations and inverses, and broadens the checked-in guide to match. On an eligible shape an implicit call can read the process decision and, without a workspace, can start calibration itself. This changes the behavior of an application's first call even if it never calls GEMM directly. [Selection and calibration](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/plain.jl#L218) · [Checked-in guide](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/CLAUDE.md#L108)

Under the supplied contract, keep implicit calibration confined to GEMM and expose the other measured choices through an explicit profile. If the wider policy is adopted, reconcile the two contracts and make equivalent public spellings use the same selector. Today the flag forms of `trmm!` and `trsm!` consult it while the triangular wrappers default straight to `Fast()`. A controlled M1 dispatch probe with a deterministic selector left the decision open for `trmm!('L', 1., UpperTriangular(A), B)` and resolved it for the equivalent flag call on 32-by-32 `Float64` arrays. This probe checks routing only. Test wrapper and flag forms, with and without a workspace, against the agreed policy. [TRSM wrapper](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/level3/triangular_wrappers.jl#L109) · [TRMM wrapper](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/level3/triangular_wrappers.jl#L135)

### 5. P2 · Size POTRI scratch from a trailing block that can use it

For `ComplexF64`, set `panel = IB.default_algorithm(IB.potri!, ComplexF64).panel` and `alg = IB.Blocked(1024, IB.Reference(), IB.Reference(), panel)`. The query `IB.potri_workspace_size(ComplexF64, 1025, alg)` returned 16,793,726 bytes. The first block has no preceding columns to update. The only trailing block has order one and takes the direct complex path. The quadratic term pays for a conjugated 1,024-by-1,024 block that neither triangle copies in this case. Callers sizing scratch per task can multiply that cost by the number of workers. [Size calculation](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/level3/potri.jl#L226) · [Copy decision](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/level3/potri.jl#L264)

Bound the size of a trailing block by `min(nb, n - nb)` and account for the actual copy paths at that size. Keep scratch for triangular inversion and diagonal-block transposition in the overall maximum. Test `n = nb + 1`, tails on both sides of the copy cutoff and a full trailing block. Run both triangles with the returned size to check the lower bound as well as the excess.

### 6. P2 · Give Float16 Fast tests a comparison that rejects a missing product

The new comparisons with `Reference()` improve on comparing two calls that select the same implementation. Their helper accepts an absolute error of `4 * (terms + 2) * eps(R) * scale` and infers `terms` from the largest axis of any operand. For `Float16` and an axis of 257 the multiplier is 1.01171875. Every finite expected entry can therefore be replaced by zero and still pass. This actual helper call returned `true` on the M1. [Tolerance](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/test/testutils_testsetup.jl#L711)

```julia
rounding_close(Float16[0 NaN; 0 0], Float16[1 NaN; 2 3],
               (zeros(Float16, 257, 7),))
```

The order-257 congruence test reduces over an inner dimension of seven. Its output size should not set the reduction length. The GEMM grid also includes a genuine `k = 257`, where passing the true reduction length alone still admits a zero result. Use the contraction dimensions and the package's error bounds with a higher-precision reference where appropriate. Add a noncancelling fixture with exactly representable sums for the long reduction, and verify the comparison rejects zeroing the computed triangle while preserving its NaN mask. [Congruence grid](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/test/fast_congruence_tests.jl#L17) · [GEMM grid](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/test/fast_gemm_tests.jl#L17)

### 7. P2 · Check the selected tuned algorithm by its parameters

The existing `harness: InnerBLAS backend modes` item still fails on Julia 1.13.0 on the M1. `H.case_algorithm(gemm, tuned) == IB.Fast(p)` returned false for the pinned `:avx2` profile. A separate recursive comparison found the same types and equal values at every leaf of both policies. This failure alone gives no evidence of a wrong tile or numerical result. [Failing assertion](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/test/harness_rented_tests.jl#L57) · [Backend selection](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/kernels.jl#L313)

Test the behavior the harness depends on. Verify the selected policy is `Fast`, exercise a profile parameter that differs from the default, and check the corresponding kernel parameters or reported configuration. If whole-policy equality is an intended public operation, specify it and test it separately, including unequal profiles. Keep the original optimized Julia invocation in the regression check.

## Measurement quality

### 8. P2 · Validate saved measurement identity before pooling timings

The refit reader skips every header line and takes the minimum packed and unpacked times independently for each shape. A three-row `Float32` file supplied to a `Float64` refit was accepted and produced a `Float64` candidate. Inputs from different machines or tiles can likewise supply the two halves of a comparison. Replay prints the current host and Julia version, and `--profile=measured` runs local tile selection before the reader opens the archive. [Reader](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/fit_thresholds.jl#L284) · [Replay setup](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/fit_thresholds.jl#L306)

Store and validate the element type, host, Julia version, source revision, profile and concrete tiles. Validate the timing columns as finite and positive. Pool repeats only for compatible measurement identities. Record the machine that refitted the data separately from the machine that measured it. A replay from saved measurements should work without tuning the replay host. Test a valid pair of repeats, a type mismatch and a tile mismatch.

### 9. P2 · Sample reduction depths explicitly

`shape_grid(false, false, 169)` returns 169 shapes, all with `k = 8`. The grid has 13 reduction depths and the sampler advances by 13 entries. Both training and held-out rows therefore omit every larger depth while appearing to cover a three-dimensional grid. The published `--shapes=600` run uses another stride. [Shape sampling](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/fit_thresholds.jl#L117)

Stratify the sample across `k` and aspect ratio, or choose a stride coprime to the dimension cycle and check the resulting coverage. Reject nonpositive counts. Add a cheap test of the distinct depths for 169 shapes and include per-axis coverage in fit output so a degenerate grid is immediately visible.

### 10. P2 · Warm each concurrent caller and let peers exit on failure

`caller_round` creates fresh tasks in every round. The preliminary round and `N` calibration warm different tasks from those that enter the timer. At workspace-eligible orders such as 128 and 512, each timed task includes its first task-workspace acquisition in the reported per-call time. That can matter most when `N` is small. The new barrier does synchronize the callers. It also waits for every task to increment `finished`, so an exception before that increment can leave its peers spinning and the parent blocked in `fetch`. [Timer](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/plain_calls.jl#L59) · [Caller barrier](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/plain_calls.jl#L134)

Keep caller tasks alive across rounds, or warm each task with its own operands before releasing the start barrier. Report first-call latency separately and verify a warmed call on each task allocates zero bytes. Give the barrier a failure signal so a throwing caller releases its peers and the parent propagates the error. Inject one failure in a small two-caller harness test. Remeasure the synchronized warm workload before interpreting its ratios as steady-state scaling.

## Improvements to prioritize after the fixes

- **Measure shapes used by the dispatch rule.** The factorization benchmark stops at `k == n`, so LU and QR have square inputs only. It measures upper POTRI and TRTRI only. The dispatch rule also covers rectangular LU and QR and the lower inverses. Measure tall, wide, upper and lower cases on either side of each cutoff. Alternate the tile order and report the cost of resetting mutable inputs, which currently runs inside the timer. Until then, tie reported worst cases to the measured shapes and host. [Benchmark cases](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/plain_kernels.jl#L71) · [Dispatch shapes](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/src/plain.jl#L197)
- **Reserve fresh shapes for a final threshold check.** The Xeon study used its held-out shapes to choose between candidate loss limits, then repeated the same grid. The repeat measures run-to-run behavior on known shapes. Freeze the candidate first, then check an untouched set of rectangular and near-threshold shapes. Measure the shared default on an M1 and another x86 target before extending the Xeon conclusion. Separately, the archived plain GEMM grid agrees with its report across 35,152 cases, with a geometric-mean loss of 1.01023 and 587 cases over 1.15. Those are ratios to the faster measured tile on that grid. [Threshold fit method](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/results/2026-11-22_gemm_thresholds.md) · [Plain GEMM measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/bench/results/2026-11-22_plain_shapes.md)
- **Move the full TRSM row-form grid to `:sweep`.** Its default `Float32` loop visits 1,092 shape and flag combinations and runs four solves per combination. Keep cutoff neighbors, one- and two-chunk remainders, both triangles and unit/non-unit diagonals in the default suite. One explicit real `T`/`C` equivalence case can cover that duplication. Keep the full grid available in the sweep and compare default-item time before and after the move. The published suite totals of 802 and 737 minutes sum worker item times, so wall-time savings need their own measurement. [TRSM grid](https://github.com/KaiKLange/InnerBLAS.jl/blob/56f1ce21e429191fa5ea734a2cecb49a93c0835b/test/trsm_row_form_tests.jl#L34) · [Suite timing method](2026-11-26_test_review.md)

## Verification and earlier findings

Four targeted test items ran on Apple M1, macOS arm64, Julia 1.13.0, two Julia threads, with bounds checks forced on. They covered written nested views, rounding comparisons, the threshold refit and backend modes. The result was **225 assertions passed and one failed**, at the tuned-backend assertion in finding 7. The other three items passed. All 14 Python queue tests passed. The full Julia suite and native x86 timing were outside this review run.

The following commands select the same tests from an instantiated checkout.

```sh
julia --project=. -t2 -e 'using Pkg; Pkg.test(test_args=["^contracts: a written view of a view", raw"^agreement up to rounding$", "^harness: threshold refit", raw"^harness: InnerBLAS backend modes$"], julia_args=["--check-bounds=yes"])'
python3 -m unittest discover -s dev -p 'test_run_queue.py'
```

| Earlier finding | Current evidence |
| --- | --- |
| Constant-array Enzyme shadows | `5a593d8` zeroed the entire returned shadow parent in the view probe. A two-element view of a million-element parent took 400 bytes when no shadow was requested, eliminating the parent-sized allocation in that case. |
| Signed imaginary zeros in lower POTRI | `b723276` preserved the signed zeros for order-128 complex identity matrices with and without workspace, for both `ComplexF32` and `ComplexF64`. |
| Written-view overlap | The 26 assertions in the nested-view item passed. Finding 1 gives both a false negative and a false positive outside that item. |
| Plain harness compositions | The GEMM3 probe with its required workspace produced the expected 2-by-2 matrix of fours. `63e260e` forwards the workspace. |
| Queue environment identity | `c10f844` includes ArmPL and AOCL settings. The 14 queue tests passed. |
| Concurrent caller timing | `aa4635a` synchronizes each round. Finding 10 describes the remaining task-lifetime and error-handling issues. |
| Tuned backend and Hermitian AD | Findings 7 and 2 reproduce on the pulled tree. |

Additional bounds-checked M1 probes passed 12 GETRF cases, 16 TRSV cases, four SYMV cases and 12 left-side TRSM cases. These checks exercise the changed paths and their boundaries. They do not establish a performance crossover on other CPUs.
