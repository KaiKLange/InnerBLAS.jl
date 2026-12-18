# Repository review, November 27, 2026

This review describes [the code at `8f22002`](https://github.com/KaiKLange/InnerBLAS.jl/tree/ebbf3d06be1aeebe635e96f596ea614f4541c711).
See [Open work](../implementation_plan.md) for current priorities.

The review covered the
include graph of all 156 Julia files under `src/` and 20 under `ext/`, the
public API pages, theory, implementation plan, tests, CI and measurement
tools. The findings below come from selected execution paths and small local
reproductions. The largest risks are incorrect derivatives for finite inputs
and a successful reproducibility check that can compare zero cases.

## Numerical results

### 1. P1 · A finite QR directional derivative overflows

Use a single Float64 column `A = reshape(1e160 .* [3., 4.], 2, 1)`, a tangent
`dA = copy(A)`, and `Reference()`. For a positive radial perturbation, the
diagonal scales with the input. The stored reflector tail and its coefficient
are constant. The primal returned a diagonal near `-5e160`, tail `0.5` and
coefficient near `1.6`. The Enzyme forward rule returned `[-Inf, -Inf]` for
the factor tangent and `NaN` for the coefficient tangent. The expected
values are `[-5e160, 0]` and `0`. The same probe at unit scale succeeds.

The rule multiplies two unscaled inputs and squares the diagonal before
division. Compute ratios with a common scale before forming these products.
Test the radial identity for large and tiny magnitudes, then use independent
high-precision directions for real and complex columns.
[QR forward rule](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/ext/enzyme/qr.jl#L22)

### 2. P1 · Batched norm derivatives use an already rounded output

For a positive one-element Float64 column, the derivative of the norm in a
unit direction is one. With a Float32 result vector, the ordinary forward
and reverse Enzyme rules both returned about `0.713624` at `1e-45`, zero at
`1e-60` and zero at `1e60`. Both returned one at `3.0`. The first case
shows loss even with a finite, nonzero stored result.

Only the explicit widened path obtains the norm before the final store. Retain
a compute-precision norm whenever the output can narrow it, using the primal
call's algorithm. Use it for both the tangent and the reverse tape. Keep a
true zero column in the regression grid to check the separate zero-norm rule.
[Forward and reverse rules](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/ext/enzyme/batches.jl#L206)

### 3. P2 · Same-width reinterpretation can reject a valid output view

This call selects three distinct eight-byte locations. The write succeeds
through `v` and raises the repeated-storage error through its reinterpretation.

```julia
M = reshape(collect(1.0:6.0), 2, 3)
rows = view(M, StepRangeLen(1, 0, 2), :)
v = view(vec(rows), 1:2:5)
InnerBLAS.fill!(reinterpret(Int64, v), 1)
```

The generic wrapper propagates a possible repetition from an ancestor.
Preserve the selected element mapping for equal-width reinterpretation. Test
this case alongside a selection that really does repeat a location. Treat a
change in element width separately because a write can cover part of another
element. [Writable storage check](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/checks.jl#L347)

### 4. P2 · Dimension-only queries can silently wrap

On 64-bit Julia, `rounding_depth(f, Reference(), ComplexF64, MAX_DEPTH_DIM)`
returned `-9223372036854775804` for both factor solves. A square complex QR
of order `2^30` also gave a negative depth. Separately, with `k = Int(1)<<44`,
`gemm3_order(2k, k, k, k)` selected left association. The same dimensions as
`BigInt` select right, which uses fewer multiplications. These are planning
queries and require no matrix allocation.

Check intermediate depth arithmetic and raise a dimension error when the
answer exceeds the return type. Compare multiplication costs exactly or use
an overflow-safe comparison with an exact fallback. Small integer-only tests
can check both sides of each boundary.
[QR](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/reference/geqrf.jl#L95) · [LU solve](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/level3/getrs.jl#L194) · [Cholesky solve](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/level3/potrs.jl#L150) · [Product order](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/level3/gemm3.jl#L122)

### 5. A separate range limit in the primal QR reflector

In Float16, the column `[24576, 32768]` has exactly representable norm
`40960`. Reference QR stores the correct diagonal, a zero tail and an infinite
coefficient. The expected tail is `0.5` and coefficient is about `1.6`.
The intermediate subtraction has magnitude `65536`. The stable norm alone
cannot protect it. An existing overflow test compares schedules, so it can
pass when both produce an unusable reflector.

Document the input range and evaluate a scaled construction under an explicit
algorithm or Fast schedule. Use a higher-precision reflector or reconstruction
as an independent oracle. Changing the reference arithmetic requires a
reproducibility decision. [Reflector](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/reference/geqrf.jl#L85) · [Existing test](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/test/geqrf_tests.jl#L365)

## Measurement and reproducibility

### 6. P1 · The digest phase can pass without checking a case

Give the comparator a generated TSV with one case and a reference with one
different case under the same commit prefix. It reports `common=0, differ=0`.
A missing baseline produces an empty comparison. Both pass the queue's
mismatch check. The parser also discards the aggregate row and overwrites a
duplicate name. Committing baseline files advances HEAD, so automatic
lookup by current commit prefix can miss the baseline for the measured source.

For full verification, require an identified baseline, equal case sets,
unique names and a validated count and aggregate. Report missing references
and partial comparisons explicitly. Support baselines stored independently
of the measured checkout. This is the first harness change to make before
spending time on rented machines.
[Comparator](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/dev/run_queue.py#L262) · [Queue decision](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/dev/run_queue.py#L481) · [Baseline instructions](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/dev/digests/README.md)

### 7. P2 · The queue and the report disagree about valid evidence

A complete, undisturbed timing record with one row marked
`check_passed=true, allocated=true` and header `failures=1` is marked
qualified by the queue manifest. The benchmark runner counts that row as a
failure and the report excludes it. Empty rows also pass the queue's row
predicate. Standalone calibration has a different schema and can be recorded
as unqualified performance. Process exit status is recorded separately.

Use qualification rules per record kind and exercise the same fixtures in
the runner, manifest and report. On resume, verify that required retained
artifacts still exist and match their saved hashes before skipping a passed
job. A matching command and source identity alone cannot establish that the
evidence survived. [Queue qualification](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/dev/run_queue.py#L73) · [Runner](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/run.jl#L244) · [Report](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/report.jl#L310) · [Resume](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/dev/run_queue.py#L345)

### 8. P2 · A benchmark can record the wrong workspace mode

The CLI applies `--no-workspace` to every selected case. Case metadata then
reports `workspace="none"`. GEMM3 still passes `ops.ws` into its InnerBLAS
call because its implementation needs intermediate storage. Two differently
labelled rows can therefore time the same entry point.

Record the effective mode from the call being timed. Reject an unsupported
mode or record both the request and the effective mode. Test GEMM and GEMM3
together so optional and mandatory workspace both have coverage.
[CLI](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/run.jl#L190) · [Case metadata](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/kernels.jl#L439) · [GEMM3 call](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/compositions.jl#L155)

### 9. P2 · Re-exporting an empty selection leaves stale timing files

Reusing an export prefix with an input that selects zero runs writes an
empty runs JSON and leaves the earlier compressed studies CSV in place.
Selecting zero comparison pairs also leaves an earlier ratios CSV. A reader
can then read old timing rows alongside metadata from a different invocation.

Publish a complete bundle for the selected prefix, with explicit empty tables
where appropriate, or fail before replacing any part. Test both transitions
in a temporary output directory. [Exporter](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/export_studies.py#L125)

## Documentation and next steps

The guide, docstrings, design and theory now distinguish ordinary primal
defaults from direct pullback defaults, identify the x86 GEMM tile exception,
and give the conditions for first-use and growth allocations. Historical
workload costs are in the measurement archive. The harness guide uses the
refitted Xeon GEMM shape results. Across the 35,152 archived cases the
geometric mean time relative to the faster tile was 1.010, and 587 cases
exceeded 1.15. These are observations from the Xeon study.
[Shape results](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/results/2026-11-22_plain_shapes.md) · [User guide](../src/guide.md) · [Compilation measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/results/prose_manual_notes.md#xeon-precompile-workload-costs-in-november-2026)

Fix the two derivative rules and add their small analytic regressions first.
Make digest coverage and record qualification reliable before collecting new
cross-machine results. For the next tile study, seed the input generator and
save the seed, especially for pivot-dependent rectangular LU. Compare both
tile orders on held-out shapes. Preserve the distinct direct pullback defaults
unless a user-facing API change also specifies the primal workspace required
by QR. The implementation plan lists the remaining validation by host and
separates shipped selection rules from open measurements.
[Study inputs](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/bench/plain_kernels.jl#L33) · [QR pullback](https://github.com/KaiKLange/InnerBLAS.jl/blob/ebbf3d06be1aeebe635e96f596ea614f4541c711/src/level3/pullbacks/qr.jl#L95) · [Open work](../implementation_plan.md)

## Local verification

On an Apple M1 with Julia 1.13.0 and forced bounds checks, four existing test
items passed 4,910 assertions. They covered the QR overflow cases, test
metadata, the shared task-workspace rule and the digest writer. The two AD
findings were reproduced separately by calling the Enzyme rules with width
one and active input and output shadows. The writable-view and dimension
probes used the public kernel or query entry point. Python discovery under
`dev/` and `bench/` passed 14 and 13 tests respectively. Documenter built
the site and ran the guide examples. The README Julia examples also ran in a
fresh process. All relative Markdown file links checked resolved, and the
theory PDF built to 99 pages.
The Julia suite as a whole, CI, new throughput timings and cross-machine
digest comparisons were outside this verification.
