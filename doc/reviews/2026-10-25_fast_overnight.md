# Fast policy overnight implementation review

The added Fast paths reuse existing kernels, defaults and generic fallbacks.
They do not introduce arithmetic schedules, machine detection, implicit
widening or relaxed compiler arithmetic. Portable arithmetic contracts remain
unchanged. These changes extend policy coverage; they do not establish a
performance speedup.

## Local commits

| Coverage or fix | Commit |
| --- | --- |
| Level 1 | `6634e1e` |
| Unbatched level 2 | `41e83aa` |
| Serial batches | `59c18ad` |
| GEMM and its Enzyme rules | `24a5961` |
| SYMM/HEMM | `f9b265c` |
| SYRK/HERK | `d0f570a` |
| SYR2K/HER2K | `a3144f8` |
| GEMMT | `1785ec5` |
| TRSM | `c6bef8f` |
| TRMM reverse composition selection | `79e2f0c` |
| Obsolete GEMM rejection assertion | `2db91ed` |
| QR reverse schedule preservation | `ec81c72` |
| Weighted products | `5b410bb` |
| GEMM3 and reverse-rule tuple inference | `57a7961` |
| Structured congruences and wrapper calls | `350a7de` |
| Cholesky/LU factor solves | `14fdcba` |
| Cholesky/LU factorizations | `62ea788` |
| Generalized symmetric/Hermitian reductions | `5a38aa3` |

All commits are local on `main`. No push or CI run was requested or triggered.
Unrelated review artifacts were preserved.

## Validation

Validation used Julia 1.13 on Apple M1 with bounds checks enabled. Each slice
has focused correctness and static allocation checks, derivative checks for
its supported family, and a documentation build. This is not a full package
suite, parameter sweep or new performance benchmark.

The later composition slices passed:

| Slice | Core checks | Derivative checks |
| --- | ---: | ---: |
| Weighted products | 11,779 | 266 |
| GEMM3 | 3,626 | 188, plus 547 shared-rule regressions |
| Congruences | 22,998 | 486 |
| Factor solves | 2,576 | 298 |
| Factorizations | 2,112 | 104 |
| Generalized reductions | 7,715 | 372 |

The counts include comparisons and contract assertions, not distinct shapes
or independent mathematical proofs. Core checks cover default selection,
reference fallbacks, workspace validation, structural storage and allocation.
Derivative tests compare numerical derivatives and the existing custom rules.
The shared-rule regression run also covers active scalars and existing
weighted and structured compositions.

Two derivative integration fixes were necessary: reverse TRMM resolves a
product algorithm before invoking its explicit pullback, and reverse QR
retains the selected primal schedule. The shared triple reverse rule also
needs `Val(length(args))` when constructing its result tuple, so Enzyme can
infer its arity for eleven-argument calls.

Scratch bytes are unspecified and may differ with alignment. Derivative test
wrappers own their scratch buffers so comparisons cover public results and
cotangents instead. Congruence wrapper tests query the flag after interpreting
the basis wrapper: a matching transpose or adjoint wrapper selects `'N'`,
whose workspace can differ from the ordinary-basis `'T'`/`'C'` query.

Heavy validation ran serially after memory pressure made concurrent Enzyme
compilation expensive. The shared real/complex triple regression run took
52.7 minutes; its result was green. Compilation and memory pressure, rather
than arithmetic throughput, dominated these test timings.

Representative reproduction commands, using Julia 1.13:

```sh
julia +1.13 --project -e 'using Pkg; Pkg.test(test_args=["^Fast", "^Enzyme rules: Fast"], julia_args=["--check-bounds=yes"])'
julia +1.13 --project -e 'using Pkg; Pkg.test(test_args=["^Enzyme rules: the (real|complex) triple products"], julia_args=["--check-bounds=yes"])'
julia +1.13 --project=doc doc/make.jl
```

## Remaining work

The authoritative open list is [the implementation plan](../implementation_plan.md).
It includes inverse kernels, remaining wrappers,
prepacked operands and precision policies, direct derivative APIs, and
measured schedule choices. New Fast schedules still need an explicit
numerical contract, accuracy bounds and performance evidence. The policy
coverage added here does not resolve those design decisions.

All listed slices passed their focused validation and were committed locally.
No validation remains in progress. There is no blocking failure; the remaining
items above need further implementation, design decisions or measurement.
