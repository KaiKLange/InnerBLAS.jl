# Fast policy coverage

`Fast()` now covers the existing supported precision policies and composition
roles. Coverage means that the policy selects an existing implementation with
consistent execution, workspace sizing and accuracy queries; it does not mean
that every selection is faster than the ordinary default.

## Selection and precision

- Remaining widened level-1/2 operations and batches use their widened
  reference implementation.
- Widened rank-k, rank-2k and GEMMT select the existing matrix algorithms in the
  compute type, with reference fallbacks for mixed or generic operands. Their
  bounds account for the existing stores between inner-dimension blocks.
- Widened weighted products, triple products, congruences, generalized
  reductions and supported direct pullbacks use reference compositions.
  Workspace queries include compute-type intermediates. Split congruences
  preserve the same precision policy.
- Fast inner roles in `Blocked`, QR `Unblocked` and supported `Sided`
  compositions resolve before checks, sizing and execution. The caller's block
  size and crossover remain unchanged. Each inner role uses its existing
  type-specific default; inner Fast threshold fields do not replace the outer
  composition's choices.
- Derivative compositions retain the primal compute precision in products,
  tangent updates and scalar cotangent reductions. Batched norm derivatives
  retain the compute-type norm even when storing it in a narrower output
  overflows.

Existing restrictions remain: widening is unsupported for `rotg`, primal
factorizations and inverses, factor solves and their direct pullbacks, and QR
pullbacks. Native factorization inner roles cannot widen. Packing retains its
existing restrictions. This change does not add arithmetic schedules, tuning
thresholds, automatic machine detection or a relaxation of portable bit
identity.

## Validation

Checks ran serially on the Apple M1 with Julia 1.13 and bounds checks enabled.
The completed focused items contain 32,235 passing checks:

| Coverage | Passing checks |
| --- | ---: |
| Vectors, triangle products, compositions, wrappers and accuracy/workspace queries | 28,454 |
| Widened derivative precision, batches and narrow matrix cotangents | 1,766 |
| Composition derivatives, nested QR and chain precision | 1,799 |
| Widened triangular pullbacks, including allocation checks | 24 |
| Existing widened Fast dot derivative regression | 192 |

Thirteen existing native Fast derivative items also passed: level 1, level 2,
batches, GEMM, SYMM/HEMM, SYRK/HERK, SYR2K/HER2K, GEMMT, TRSM, TRMM, QR,
weighted products and triple products. These are focused results, not a full
package-suite result. No benchmarks, parameter sweeps or native-code quality
checks were run; no tile, arithmetic driver or profile was changed.

The final query rerun resolves the GER method ambiguity. Test fixtures copy
arrays rather than character flags, and the QR finite-difference fixture uses
a tall matrix away from the complex zero-tau branch boundary. Interrupted
combined runs and failed fixture runs are excluded from the counts above.
Composition derivative items are separate by family so a small-memory machine
can release compiler memory between processes.

The tests are in `test/fast_widened_coverage_tests.jl`,
`test/fast_coverage_composition_tests.jl`, `test/fast_coverage_ad_tests.jl` and
`test/fast_widened_tests.jl`. Run individual items in fresh processes on an M1,
for example:

```sh
julia +1.13 --project -e 'using Pkg; Pkg.test(test_args=["^Fast coverage: widened gemmw derivatives$"], julia_args=["--check-bounds=yes"])'
```

The documentation build passed with `julia --project=doc doc/make.jl`, including
guide examples, public-docstring coverage and cross-reference checks. The two
large reference pages retain non-fatal HTML size warnings.

## Remaining work

Coverage is separate from performance tuning. The open work is measurement of
existing selections, prototypes for new schedules, and the explicit Fast-only
reproducibility contract before using schedules that need it. These items
remain in `doc/implementation_plan.md`.
