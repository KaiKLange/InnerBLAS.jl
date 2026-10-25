# Fast policy: afternoon handoff, 25 October 2026

The following slices are committed locally on `main`. No commits were pushed,
CI was not triggered, and unrelated review artifacts were preserved.

## Completed slices and validation

Each count is the focused check count for that slice, not a full-suite result.
Checks ran serially with Julia 1.13 on the M1, with bounds checks enabled.
Documentation builds passed after changes to the public documentation.

| Commit | Change | Focused checks |
| --- | --- | ---: |
| `4d80d5c` | Fast inverse pullbacks | 1,594 |
| `11ed4d9` | Fast QR pullbacks with explicit primal workspace choice | 466 |
| `0a7b717` | Resolve Fast prepacking to concrete packed algorithms | 4,261 |
| `b74d6ce` | Fast choices inside Sided TRSM | 2,040 |
| `e12e3f1` | Split congruence products with Fast inner policy | 3,688 |
| `897b60e` | Widened Fast dot products and tangent precision | 90,355 |
| `36902a5` | Widened Fast GEMV and tangent precision | 34,012 |
| `c205c41` | Widened Fast GEMV batches | 2,160 |
| `51602f9` | Widened Fast TRSV/TRMV and derivatives | 19,990 |
| `f79c895` | Widened Fast GEMM and storage-rounding bound | 2,880 |
| `f722741` | Widened GEMV/batch beta cotangent precision | 1,046 |
| `b0e29eb` | Widened Fast triangular solve batches | 4,980 |
| `3d0efe7` | Widened Fast TRMM and reverse precision | 16,524 |
| `6cecf32` | Reject unbounded dimension-free widened TRSM queries | 49 |
| `015645a` | Widened Fast TRSM and reverse precision | 16,944 |

The implementation reuses existing kernels. No new arithmetic schedules,
tuning thresholds or performance claims accompany these commits. Native Fast
QR/TRMM choices remain as before. The current portable arithmetic contract
has not been relaxed.

## Precision and workspace decisions

Widened Fast policies resolve in the compute type and preserve generic and
mixed-storage reference fallbacks. Dot reductions return the compute type.
GEMV stores each output once. GEMM keeps the existing block stores; its
storage-rounding query bounds all possible compute-type defaults because that
query has no element-type argument.

TRSV/TRMV use the widened SIMD path with a workspace and the widened reference
without one. Triangular solve batches have no workspace argument and resolve
to the widened reference once for the whole batch. TRMM uses its existing
widened SIMD copies with a workspace and supported storage; native Fast packing
thresholds do not apply to this widened path.

TRSM resolves the existing compute-type left and right defaults. Its tiled
paths retain the reference substitution order, including rounding each unknown
to storage before later unknowns use it. Its workspace query includes complete
compute-type copies of the triangle and output. Such copies have no finite
bound independent of dimensions: dimension-free queries now reject widened
tiled solves, including through Sided, and direct callers to the dimensioned
query. Widened reference solves still need no workspace.

Derivative integration includes finite-difference checks and analytic
cancellation cases that distinguish widened arithmetic from native storage
arithmetic. The final TRSM run also verifies that runtime side selection does
not introduce allocation in the workspace query. Initial allocation and method
ambiguity failures were fixed before the final successful run and commit.

## Remaining work

- Widened Fast support for the other structured matrix products, remaining
  level-1/2 families and compositions. Include derivative integration and
  shared workspace/accuracy selection with each family.
- Fast inside factorization composition wrappers and additional nested wrapper
  combinations. Acceptance of a top-level policy does not imply every nesting
  is supported.
- Measurements for additional existing-kernel selections: QR/TRMM thresholds,
  GEMM packing, shared-A batches through GEMM and blocked generalized reductions.
- Separate measured prototypes for new schedules, such as block-product TRSM
  updates, fused rank-2k and lane-grouped SYMV/HEMV.
- State the Fast-only exception to portable bit identity before introducing
  schedules that require it; preserve precision, structural access, robust
  arithmetic and pivot rules.

No new benchmarks, parameter sweeps, native-code quality checks or full package
suite were run during these slices. The focused checks cover the affected
selection, workspace, allocation and derivative paths. The M1 was under high
memory pressure during compilation; these timings are not performance evidence.

No known failing validation remains for the committed slices. The open work is
tracked in `doc/implementation_plan.md`. Temporary validation logs and detailed
handoff notes are under `/private/tmp/innerblas-fast-*` and
`/private/tmp/innerblas-fast-afternoon-state.txt`.
