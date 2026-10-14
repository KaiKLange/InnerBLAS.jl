# Stable regression input validation

The listed suites use explicit `StableRNG` seeds and `TestUtils.test_randn`.
Complex normal samples use alternating real-component draws rather than Julia's
complex sampler. Shapes, algorithm parameters and numerical tolerances are
unchanged. Each selected item runs through ReTestItems with Julia 1.13.0 on
Apple M1, four Julia threads, one BLAS thread, normal compilation and forced
bounds checks.

| Migrated file | Selected item regex | Items | Passing assertions |
| --- | --- | ---: | ---: |
| `syrk_tests.jl` | `^syrk!, herk!:` | 7 | 918,377 |
| `gemv_tests.jl` | `^gemv!:` | 14 | 620,869 |
| `ger_tests.jl` | `^ger!:` | 7 | 77,501 |

The rank-k selection also includes exceptional-product tests. The GEMV selection
includes separate view tests whose streams have not yet been migrated. Passing
a selected item does not imply its inputs have been pinned. The remaining
matrix and auxiliary suites stay open under TEST2-2.

Run each selection separately from the repository root:

```julia
using Pkg
Pkg.test(; test_args=["^ger!:"], julia_args=["--check-bounds=yes"])
```

Replace the regex with the corresponding table entry and start Julia with four
threads. The following SHA-256 values identify the migrated files checked by
these runs:

- `syrk_tests.jl`: `c5aa8ba2c13f0d6f60b7a6d98abc61d195e600f25ac1a3ef36ae3d3ce4899363`
- `gemv_tests.jl`: `c2853b032f28ae1efd8879c297a33b6dd13727f43851c49a33ee56eb9fc0c6df`
- `ger_tests.jl`: `a9c200a1a360615d62204e717e6dd0d40cdfbb72b9cc48e08ca648f2001e2c83`
