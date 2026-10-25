# Fast across the kernel families

Keep one public `Fast()` policy, with choices for each kernel family. Most of
the package already has suitable optimized implementations. Broad support
mostly needs selection among them, consistent workspace queries and composition
support. Separate arithmetic drivers are justified where a different schedule
removes work or memory traffic, not simply because the call uses `Fast()`.

This is a proposal based on the source at `3f7231f`, with the workspace fix
described below committed as `13ffb9d`. Currently only direct QR and TRMM accept
`Fast()`. The tables describe proposed coverage, not implemented support.
No new performance measurements were run for this audit. The M1 evidence is
in [the measurements](2026-10-24_m1_performance.md) and
[the initial policy report](2026-10-24_fast_policy.md); their calibration drift
exceeded the acceptance limit. The latter runs also used low-power mode.

## 1. Numerical contract

The current [Fast docstring](../../src/fast.jl) promises the same arithmetic on
every machine for fixed inputs, policy fields and workspace availability. That
is stronger than the proposed purpose of `Fast()` and limits future choices.
Before adding schedules that violate it, amend the contract explicitly:

- `Fast()` may choose widths, accumulator counts, reduction trees, block sizes,
  packing and equivalent compositions for performance. Its trailing bits need
  not match another algorithm, memory layout, target or package version.
- Preserve the operation, compute precision, scalar conversions, supported
  element types, documented aliasing, zero-scalar rules, triangular access,
  real Hermitian diagonals and argument/workspace validation before mutation.
  Preserve documented partial-write behavior on arithmetic errors. Numerical
  accuracy and robustness remain requirements. A schedule can change whether a nearly
  singular or nearly indefinite input crosses a numerical branch boundary;
  branch rules themselves remain stated and tested.
- Keep the existing guarantees for ordinary defaults and explicit algorithms.
  A caller requiring their arithmetic continues to select them. A fixed
  resolved Fast path should be repeatable under the same execution conditions;
  portable bit identity should not be an acceptance test for the policy.
- Machine profiles remain caller inputs, obtained outside kernels. Kernels
  still run on the calling thread, allocate no extra memory for non-allocating
  arithmetic, and keep no mutable global state. Relaxing bits does not require
  automatic host detection inside a call.

This does not authorize blanket `@fastmath`, lower precision, approximate
division, ignored NaNs, flushed subnormals or unscaled norms. Those change
more than association and would need separate explicit contracts and evidence.
There is no need to introduce such options for the first broad policy.

Precision stays separate from speed. `Widened` should eventually compose with
`Fast` where that kernel already supports widening, with widths measured in
compute-type lanes and an explicit output-rounding rule. The exact wrapper
interface is open; neither wrapper order works universally today. Integer
overflow, checked arithmetic and saturation are not floating-point trailing
bits. Preserve their arithmetic order unless an alternative is proved to
preserve their contract. Dual numbers retain derivative-aware zero tests and
their stated value-based comparisons; speed policy must not infer that a zero
value has zero tangents. Unsupported dual factorizations stay unsupported.

## 2. Three kinds of implementation

| Kind | What changes | Examples |
| --- | --- | --- |
| Selection | Choose an existing body and its parameters | Packed versus unpacked GEMM, blocked QR, TRMM packing, vector widths |
| Arithmetic schedule | Add a distinct driver while sharing access and arithmetic primitives | Block-product TRSM updates, fused rank-2k, lane-reduced SYMV |
| Composition | Choose inner calls separately and sometimes an equivalent outer algorithm | Blocked HEGST, congruence variants, shared-A batched GEMV, pullbacks |

Start with coverage by selection. A correct fallback is a useful first
implementation even when it has no speedup. It makes `Fast()` usable throughout
a caller's code without forcing every kernel to acquire another loop.

### Level 1

| Kernels | First implementation | Later experiment and constraint |
| --- | --- | --- |
| `copy!`, `fill!` | Existing `Streaming` and `Vectorized` paths | Streaming stores may hurt immediate reuse; keep that choice explicit or measured. No new arithmetic loop. |
| `swap!`, `scal!`, `axpy!`, `axpby!`, `rot!` | Existing vector widths/unrolls with generic fallbacks | Alignment heads and tails already cover much of the opportunity. Do not add identity shortcuts that change exceptional values. |
| `dot`, `dotc`, `dotu`, `asum` | Existing widths and accumulator counts; distinguish short and long inputs if measured | Alignment peeling or different short reductions can alter association. Balanced reductions and some stride specializations already exist. |
| `axpy_dot!` | Existing fusion with compatible reduction choices | The dot reads the rounded, stored AXPY result; preserve this and the documented `z === y` case. |
| `nrm2`, `sumsq` | Existing vectorized and sequential norm algorithms | Keep scaled sums of squares and exceptional-value classification. A naive `sqrt(dot(x,x))` is not acceptable. Keep the two APIs consistent. |
| `iamax` | Existing vector search and short paths | Preserve the complex metric, first-index tie rule and NaN rule. These are observable results, not rounding freedom. |
| `rotg` | Existing robust reference implementation | No measured reason for another implementation. |

Relevant code: [vector loops](../../src/simd/loops.jl),
[dot](../../src/level1/dot_vectorized.jl),
[norm](../../src/level1/nrm2_vectorized.jl),
[IAMAX](../../src/level1/iamax_vectorized.jl),
[fused AXPY/dot contract](../../src/level1/axpy_dot.jl).
There is no current M1 Level 1 sweep supporting new thresholds.

### Level 2 and serial batches

| Kernels | First implementation | Later experiment and constraint |
| --- | --- | --- |
| `gemv!`, N | Existing row/register blocks and column streaming/workspace paths | Cache blocking or more independent accumulators after profiling. Sampled M1 GEMV already compares well with OpenBLAS. |
| `gemv!`, T/C | Existing grouped dot products | Several reduction accumulators per output for long inner dimensions and few outputs. Current output grouping alone does not provide these. |
| `symv!`, `hemv!` | Existing column accumulation when output/workspace permits, otherwise existing row/reference path | Lane-grouped column dots with triangular updates can remove the requirement to match dense N-GEMV's bits. Measure a distinct schedule. |
| `ger!`, `geru!`, `gerc!` | Existing grouped-column and per-operand layout paths | Ordinary access improvements can benefit all policies; no duplicate Fast driver. |
| `syr!`, `her!`, `syr2!`, `her2!` | Existing triangular vector updates | Group columns or fuse both rank-2 contributions around one matrix load/store. Respect unused triangles and Hermitian zero-scalar/diagonal rules. |
| `trsv!` | Existing column substitution and tiled transpose solve | Blocked off-diagonal dot products are a separate schedule; dependencies and robust division remain. |
| `trmv!` | Existing column updates or transpose dot path | The transpose path already uses lane reductions. Start with selection. |
| `gemv_batch!` | Resolve once for repeated vectors | With a shared A and enough vectors, use GEMM. This changes per-column GEMV bits and needs its own workspace query path. |
| `nrm2_batch!`, `ger_batch!`, `gerc_batch!`, `trsv_batch!` | Resolve once outside the serial batch loop | Cross-batch SIMD is later work. The triangular batch has a separate factor per member. |

Relevant code: [GEMV](../../src/level2/gemv_vectorized.jl),
[SYMV/HEMV](../../src/level2/symv_vectorized.jl),
[GER](../../src/level2/ger_vectorized.jl),
[rank-1/2](../../src/level2/syr_vectorized.jl),
[TRSV](../../src/level2/trsv_vectorized.jl), [batches](../../src/level2/batch.jl).
Some batch entries call inner drivers directly, so adding a Fast overload to
the scalar public entry alone will not cover them.

### Direct matrix products and solves

| Kernels | First implementation | Later experiment and constraint |
| --- | --- | --- |
| `gemm!` | Existing packed, whole-inner-dimension unpacked and vectorized dot paths, selected by flags and shape | Permit independently chosen `kc` in Fast. Favorable transposed-A dot cases need measurement; vectorized NN was slower in the M1 sample. |
| `gemmt!` | Existing packed/unpacked triangle paths | A long-inner-dimension dot driver must handle only the selected triangle; full GEMM would violate the access contract. |
| `syrk!`, `herk!` | Existing flag-specific packed/unpacked paths | A small-output, long-inner-dimension Gram dot path is a candidate. |
| `syr2k!`, `her2k!` | Existing two-product implementation | Fuse both products in a tile, reducing C traffic and possibly sharing packing. Compare one versus two accumulator sets; complex register pressure matters. |
| `symm!`, `hemm!` | Existing structured packing and panels | Current `BySize` can force packing with workspace. Do not lose that behavior by resolving it as ordinary GEMM. |
| `trmm!` | Extend current selection over measured types, flags and shapes | Preserve in-place dependencies and the option to ignore supplied workspace. |
| `trsm!` | Existing sided packed/unpacked policy | GEMM trailing updates with the existing diagonal solve are a substantive new algorithm candidate. |

Relevant code: [GEMM selection](../../src/level3/gemm/bysize.jl),
[dot GEMM](../../src/level3/gemm/dots.jl),
[rank-2k](../../src/level3/syr2k.jl),
[structured products](../../src/level3/symm.jl),
[TRSM tile](../../src/level3/trsm/tile.jl) and
[packed TRSM](../../src/level3/trsm/packed.jl).

For TRSM, a completed diagonal block X permits a trailing update
`B_tail -= A_block*X` on the left, or `B_tail -= X*A_block` on the right.
Apply alpha at the correct stage, preserve substitution order between blocks,
and reuse packing and matrix tiles. The current implementation already has
substantial tiling: a GEMM update is a hypothesis to measure, not an established
speedup. It needs a bound for its new association; the current reference-order
TRSM bound cannot simply be attached to it.

### Factorizations and their solves

| Kernels | Fast choices using existing components | Main constraint |
| --- | --- | --- |
| `geqrf!` | Current blocked/unblocked selection; later panel width, crossover and update choice | Preserve reflector conventions; reverse QR must know the selected primal algorithm. |
| `potrf!`, `getrf!` | Existing blocked drivers, panel size, update and solve algorithms | Preserve positivity/pivot rules, first-failure reporting and documented partial output; use residuals, not identical pivots across schedules, for general numerical validation. |
| `potrs!`, `getrs!` | Resolve each constituent TRSM for its side, flags and shape | Preserve permutations and solve order. A new TRSM schedule needs a composed bound. |
| `trtri!`, `potri!` | Existing blocked inverse, panel, TRMM/TRSM and GEMM/HERK choices | Include selected TRMM packing in workspace; preserve zero-diagonal preflight before writes. |

Factorization coverage is mainly composition work. Do not add separate Fast
copies of the blocked loops. The current
[inverse workspace implementation](../../src/level3/trtri.jl) and
[QR implementation](../../src/level3/geqrf_blocked.jl) need attention when
propagating policy to inner calls. Widened and dual support remain
kernel-specific; `Fast` is not permission to bypass their checks.

### Triples, structured transformations and derivatives

| Kernels | Fast choice | Main constraint |
| --- | --- | --- |
| `gemm3!` | Resolve the two GEMMs independently for their actual dimensions; reuse `gemm3_order` when choosing order | Honor an explicit left/right association. Automatic association should be an explicit API choice, not an override. |
| `sycong!`, `hecong!`, wrapper `congruence!` | Panel SYMM/HEMM + GEMMT versus existing `Split` TRMM + rank-2k | Use measured time and workspace cost. Lower operation count does not make Split uniformly faster. |
| `sy2cong!`, `he2cong!` | Resolve structured product and rank-2k separately | Preserve conjugated alpha in the Hermitian cross term; fused rank-2k may help. |
| `sygst!`, `hegst!` | Existing blocked reduction versus whole-matrix composition | Source records blocked times of 0.2–0.5 times the default on one Xeon. Measure M1 thresholds. |
| `pocong!` | Existing solve followed by HERK, tuned separately | Keep solve-based inverse congruence; do not form an inverse just to reuse GEMM. |
| `gemmw!`, `syrkw!`, `herkw!` | Existing weighted packing and matrix/triangle product choices | Weighting is already fused into packed panels. Keep weight conversion and intermediate rounding explicit. |
| GEMM, SYMM/HEMM, SYRK/HERK and TRMM pullbacks | Resolve existing compositions using derivative dimensions | The backward algorithm need not be the primal algorithm. Preserve cotangent accumulation and structured projections. |
| TRSM, POTRF/POTRS, GETRF/GETRS, TRTRI/POTRI pullbacks | Resolve existing solve/product compositions | Preserve branch/permutation semantics and the supported domain; propagate workspace and accuracy. |
| `geqrf_pullback!` | Retain primal QR schedule, resolve eligible inner products separately | The reverse procedure distinguishes blocked and unblocked QR. Do not silently substitute the default. |
| Enzyme rules, including triples and batches | Resolve compatible derivative policy, retaining primal choices when required | Public Fast overloads do not automatically update custom rules. Standalone triple/Level 1/2 pullbacks remain separate feature work. |

Relevant code: [congruence](../../src/level3/congruence.jl),
[generalized reduction](../../src/level3/sygst.jl),
[weighted products](../../src/level3/weighted.jl),
[pullbacks](../../src/level3/pullback.jl) and
[Enzyme rules](../../ext/InnerBLASEnzymeCoreExt.jl).
The congruence source records Split being slower on the tested square Xeon
cases. That does not settle tall, skinny or M1 cases.

### Prepacked operands and wrappers

`PackedB` stores its concrete `Packed` algorithm, and `PackedTriangle` also
fixes side, operation and diagonal conventions. Their execution APIs use the
stored parameters and have no trailing algorithm argument. Resolve once before
`packed_b_size`/`pack_b` or `packed_triangle_size`/`pack_triangle`; never reselect
incompatible panel parameters during execution. A new relaxed triangular solve
mode would also have to be represented in the plan or a compatible execution
interface. Sizing, packing and execution must agree.

Packing B knows k and n but not the future m; packing a triangle knows its order
but not the future number of right-hand sides. Prefer an explicit resolved
packing profile, with a workload hint only if needed. Shared packed operands
remain immutable snapshots, and each concurrent execution needs exclusive
scratch. Existing guide exclusions for differentiation of packing still apply.
See [PackedB](../../src/level3/gemm/packed_b.jl) and
[PackedTriangle](../../src/level3/trsm/packed_triangle.jl).

Triangular wrapper calls, transpose/adjoint GEMM overloads and `congruence!`
can forward to the same checked family entries. Test wrapper return identity,
flags and selected triangles rather than duplicate selectors. Do not strip
Symmetric/Hermitian wrappers generically: APIs without a wrapper-specific
overload read them through their ordinary indexing semantics. Define deliberate
rules for `Fast` inside `Sided`, `Blocked`, `Unblocked`, `Split` and `Widened`;
reject combinations until execution, workspace and accuracy all support them.

## 3. Small shared selection layer

An internal resolver can take the operation, policy, types, dimensions, flags,
layouts and whether workspace is supplied, returning an existing concrete
algorithm or a small composition. This is a sketch, not an implemented API:

```julia
resolve_fast(kernel, policy, types, dims, flags, layouts, has_workspace)
```

Resolve once at a checked entry or outside a batch loop. Preserve inference
with concrete result types and function barriers; do not dispatch through a
dictionary of symbols or `Any` in inner loops. Reuse checked entry patterns in
[tuned.jl](../../src/tuned.jl) without changing `Tuned`'s guarantees. Freely
choosing `kc` belongs to Fast, not a silent change to an existing `BySize`.

The result also needs a workspace-use decision. Current complex Fast TRMM
skips workspace because the same vectorized algorithm with workspace can
trigger packing. Returning that algorithm alone cannot express the chosen path.
A composition may need different algorithms for its constituent calls.

Group future parameters by family: vector/reduction, matrix product/solve,
factorization and composition. Reuse existing parameter objects. Do not grow
the current four-field `Fast` into dozens of unrelated thresholds or expose
`FastDot`, `FastGemm`, etc. An explicit profile input is useful when measurements
justify different policies; a large profile abstraction is not a prerequisite
for the next few selections.

Keep layout/representation and arithmetic primitives shared. New schedule
types sit above those layers: traversal, reduction and composition choose
which existing loads, stores, conjugations, scaling and FMA primitives run.
No new storage format is required merely for broad Fast coverage.

Workspace and accuracy queries must share execution's selection rules.
Dimension-only queries can conservatively bound flags/layouts they cannot see.
Reject insufficient workspace before mutation; do not silently select arithmetic
by how many bytes happened to be allocated. Add a precise resolved-call query
only if over-reservation is a measured problem. Record selected algorithms in
benchmarks so changes can be explained without promising portable bit replay.

## 4. Integration issues found

1. **Lowercase Fast TRMM query, fixed in `13ffb9d`.** At custom packing thresholds
   below the ordinary cutoff, `'l'` bypassed the packed-size branch while the
   call normalized it to left. An 8-by-5 Float64 test with thresholds 4 returned
   zero bytes instead of 37,949, then rejected the queried buffer. The query now
   uses `side_flag`. The regression failed before the fix; both focused test
   items passed afterward, 31 checks with bounds forced on, on Julia 1.13/M1.
2. **Algorithm allowlists.** Compositions and pullbacks check specific types
   before invoking inner calls. Resolve at their checked boundary and share the
   decision with queries. Adding Fast only at GEMM/TRMM does not cover them.
3. **Enzyme TRMM.** For active A, the reverse rule forwards primal Fast to
   `trmm_pullback_workspace_size`, which rejects it. Current Fast documentation
   excludes derivatives; broad support must close this gap.
4. **Enzyme QR.** `qr_pullback_algorithm` recognizes Reference, Unblocked and
   Blocked, otherwise choosing the default. A workspace-backed Fast primal can
   lose its selected blocked schedule. Retain or reconstruct the actual choice,
   including workspace availability and crossover. Until supported, explicitly
   reject the combination rather than silently claim derivative support.
5. **Composed accuracy.** Existing factorization/solve bounds use constituent
   bounds, including reference-order TRSM. Existing-body selection can reuse or
   conservatively combine valid bounds. New schedules need valid bounds of their
   own; residual measurements do not prove one. A tight new bound is unnecessary
   where an existing conservative one applies.

## 5. Implementation order and evidence

1. State the Fast-only numerical contract and selection/query invariants. Keep
   the QR/TRMM paths and close derivative gaps before advertising that support.
2. Add family coverage with existing implementations and generic fallbacks.
   Include workspace, accuracy, wrappers and derivative handling with each
   family. Coverage does not imply a speedup for every call.
3. Measure and add high-value existing choices: broader QR/TRMM, GEMM selection,
   blocked HEGST/SYGST, structured products and inverse workspace use. Resolve
   triple-product stages separately. Test shared-A batched GEMV through GEMM.
4. Prototype new schedules separately: GEMM trailing updates for TRSM, fused
   rank-2k and lane-grouped SYMV/HEMV. They feed solves, factorizations,
   congruences and derivatives. Choose their order by measured bottlenecks.
5. Consider short reductions, long-dot GEMV/Gram and cross-batch SIMD after
   measurements identify useful cases. Extend precision/dual combinations
   explicitly, not as an incidental consequence of Fast dispatch.

| Candidate | Available evidence | Measurement needed |
| --- | --- | --- |
| QR and real transposed TRMM | Exploratory M1 gains near 2x on some larger cases; policy implemented | Quiet repeats, Float32/ComplexF32, other flags and held-out rectangles |
| SYMV/HEMV workspace use | At order 512, 1.94x/1.49x versus no workspace with beta 0.5 in the exploratory sample | Other beta, layouts, widths; then a new reduction schedule |
| GEMM selection | Specific small-output and transpose threshold misses; vectorized NN also regresses | Flags, rectangular/long-inner shapes, every existing candidate |
| Blocked HEGST/SYGST | Source documents substantial Xeon gains | M1 types, all itypes/triangles, crossover and workspace cost |
| TRSM block updates, fused rank-2k | Structural opportunities, no prototype measurements in this audit | Include packing, numerical checks, allocations and register/code-size cost |
| Batch GEMV, Split congruence, vector refinements | Reusable components, no general M1 selection evidence | Workload-specific crossover and worst-case slowdown |

Use the harness with fixed seeds, recorded algorithms, one BLAS thread,
calibration, numerical and allocation checks. Separate setup/packing from
repeated reuse where the API permits it. Include held-out shapes and independent
callers. Report regressions as well as gains; disturbed runs cannot settle
fine thresholds.

Correctness coverage includes sizes through at least three unroll widths,
remainders, all flags including lowercase, both sides, mixed/generic types,
strides/views, zero scalars with poisoned unused inputs, triangle/unit-diagonal
guards, short workspace before writes and allocation checks. Use reference/BLAS
comparisons with size-scaled bounds, factorization/solve residuals and derivative
checks. Include exact branch/tie tests and near-boundary cases without demanding
identical pivots across schedules. Retain bit tests for algorithms promising it.

Before expanding tile specializations, record first-call time, code/image size
and peak compilation memory against the parent tree. Set a budget for that change
before its sweep; no measured incremental Fast budget exists yet. Grow tests by
semantic differences and boundaries, not the Cartesian product of policy fields.
Existing arithmetic bodies can reuse their current tests, with focused tests for
selection and composition.
