# Stable regression input validation

The migrated files use explicit `StableRNG` seeds and component-based normal
samples through `TestUtils.test_randn` or the shared triangular fixture.
Complex normal samples use explicit real-component draws rather than Julia's
complex sampler; the largest-parameter vector tests retain their stable planar
component order. Shapes, algorithm parameters and numerical tolerances are
unchanged. Each selected item runs through ReTestItems with Julia 1.13.0 on
Apple M1, four Julia threads, one BLAS thread, normal compilation and forced
bounds checks.

| Migrated file | Selected item regex | Items | Passing assertions |
| --- | --- | ---: | ---: |
| `syrk_tests.jl` | `^syrk!, herk!:` | 7 | 918,377 |
| `gemv_tests.jl` | `^gemv!:` | 14 | 620,869 |
| `gemv_view_tests.jl` | `^gemv!: (unit-stride views\|all layouts through)` | 2 | 427,072 |
| `trsm_tests.jl`, `trsv_tests.jl`, triangular fixture | `^trsm!:` and `^trsv!, trmv!:` | 17 | 574,635 |
| Shared fixture consumer | `^Tuned: all BLAS types and level 3 flags` | 1 | 344 |
| Matrix stride, workspace and concurrency files | `^matrix kernels:` and `^workspace: axes, alignment, exact size and guards` | 3 | 17,968 |
| `profile_edges_tests.jl`, changed `Tuned` items | Profile selection below | 5 | 398,985 |
| `gemm_tile_tests.jl` | `^gemm tile:` | 5 | 37,812 |
| `gemm_packed_tests.jl` | `^gemm!: Packed` | 5 | 111,473 |
| Scalar conversion, scalar errors, single-rounding FMA and Float16 ROTG | `^entry points compute with converted scalars$`, `^unsupported scalar and output types$`, `^the fma of the kernels rounds once$`, `^rotg: Float16 scaled rotations$` | 4 | 1,461 |
| `simd_tests.jl` and matching SIMD checks | `^SIMD:` | 12 | 4,159 |
| `tuning_tests.jl` | `^gemm profiles: (every profile gives the same bits\|NEON complex triangular solves)$` | 2 | 240 |
| `vectorized_tests.jl`, realigned-dot subprocess | `^Vectorized:`, `^Streaming:`, `realigned.*guard` | 14 | 113,124 |
| Review regression, layout, entry and wrapper inputs | Auxiliary selection below | 5 | 56 |
| Harness operand fixtures and timing policy | Harness selection below | 10 | 2,093 |
| `ger_tests.jl` | `^ger!:` | 7 | 77,501 |

The rank-k selection also includes exceptional-product tests. The main GEMV
selection includes the separate view tests; their migration has its own two-item
validation row. These assertion totals overlap and must not be added as unique
coverage. TRSM/GEMM profile edges and the randomized Tuned consumers have their own
stable-input validation row. The source audit covers the remaining auxiliary streams.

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
- `gemv_view_tests.jl`: `97dc090e7993a3a067c217f3f37d764e82bdbfc6b8c4da80f64b8f4b8fdd90b1`
- `trsm_tests.jl`: `31dc8c02f011518440c2558ef64d69e180702fd903f7f1e8da7633f7168940c2`
- `trsv_tests.jl`: `bc6c52e27979623b534dd8b1e84aefd7cb11afbdd85072096126832c21aa8030`
- `support/triangular_fixtures.jl`: `a5ac5b24a513630b601c6559ceb5406aa2df31e14a5e76681acc3d20ad269837`
- `gemm_packed_tests.jl`: `d6b0262390ed5960424fffcd4580cf87b91daf45a3a6c0ff3b210bcdc1494ae8`
- `gemm_tile_tests.jl`: `d41c3939a1c31ab2896812f58f45f06180f38722542b5d9ae4e124556b7a080a`
- `matrix_stride_tests.jl`: `a6a5f9c8446b0fc97d032655abfc7828fb511b5594a1a97d28779b7e78f04463`
- `workspace_tests.jl`: `97f785589ef424159bbe449c91d65d957bca65b30adcf83ff629e1c1d3856772`
- `concurrency_tests.jl`: `7d551531f0abe7c2e1d31948ecb47a8d3936563588e08990bf18e1ca0b970025`

## Additional recorded validation

These records retain the validation scope reported for the other completed
stream and tolerance work. They are not additional unique coverage and should
not be summed with the table above.

| Scope | Recorded checks | Execution limits |
| --- | ---: | --- |
| Core vector and rotation streams | 518,762 across 64 selected items | Bounds-checked local checks, including a guard-page subprocess; this record does not identify every item's runner mode |
| Main and BySize GEMM streams | 111,898 across 12 items | Unchanged test bodies in isolated modules with forced bounds and four threads; not a ReTestItems runner validation |
| AXPBY streams | 7,755 across four items | Bounds-checked local checks; runner mode is not specified in this record |
| First-profile checks | 10 child assertions | Fresh subprocess |

Largest-parameter reduction and finite ROTG tolerances use derived bounds.
Library ROTG comparisons check each implementation against higher precision
under the stated evaluation assumptions. The theory build is separately
validated; it does not certify unexecuted numerical tests.

Profile selection (three regular expressions passed as separate test arguments):

```text
^trsm!: (default and shipped profile tile edges|every tuning candidate tile and row block)
^gemm!: every tuning candidate tile and row block
^Tuned: (the bits of the default call|all BLAS types and level 3 flags)
```

- `profile_edges_tests.jl`: `c251e4f6d7eb0754015a3985aefbd62382e1011d0e04e4574b5c360a11fd6665`
- `tuned_tests.jl`: `71011c9d5a194c08daaca493944e2a3497e83b4636691152f6f474d97e1b4b53`

Scalar and Float16 validation fingerprints:

- `scalars_tests.jl`: `668e9b142d86b0c41dff5a725c9396171dfc2a760aad33ccf18ebc15c64a2b25`
- `arithmetic_tests.jl`: `fa8d73b3a1d7cef56122c9f22e8ad1c02c82fde46a185eda9a560662ae9dc59c`

- `simd_tests.jl`: `aed97a4a2401158330f05aa6949321a7c61ace886f39903ae01c81e1ac1df5ce`

- `tuning_tests.jl`: `98ba38d16cc7cd21cc7851b4d462bf385c9b6ae7efa5bf603eb83ecc204f1576`

Vectorized validation fingerprints (the parent assertion total counts subprocess success, not child assertions):

- `vectorized_tests.jl`: `e9ec8269fd2072e0bfb827884579639fa16e57f8f46eb01b47886aa759afb8f7`
- `support/realigned_dot_checks.jl`: `5fe997f6898bd740adddc6112858c11d8200683a4717d414957815fe7f953bc0`

Auxiliary selection (separate test arguments):

```text
^review regressions: long register tuples and indexed slices$
^layout of one array$
^common layout$
^argument checks$
^LinearAlgebra wrappers$
```

Layout, wrapper and argument-error fixtures use deterministic arrays; their
checks depend on shape and type rather than sampled values. The review
regression uses stable component draws.

- `review_regression_tests.jl`: `a126a7d4826016ce4130077e89b7e0507b729c24c1cd69ecddcc96862051bf2b`
- `layout_tests.jl`: `094832900ac8040e266f3864127d016dd5f1055cc0725e7a26746ab07e517453`
- `entry_tests.jl`: `82e02b6afc25b9788f816e6b26e0f3825755fded7fd80459488e8adfa4f0a7a2`
- `flags_tests.jl`: `48de4e1ad5f11348eea45dcb8fdb028f02c9feffbcc2a8efadad686d8daa7913`

Harness selection (one regular expression):

```text
^harness: (cases and counts|concurrent timing checks every worker|backends and accuracy checks|GER batches own their outputs|exact rank-k invariants and failed calibration|case-derived timing protocol|empty library GEMV and stable complex draws|probability terms count checked outputs|suite conjugation and product scalars|timing policies and summaries)$
```

- `harness_tests.jl`: `2d89797498cd9bdfa974f5a01fc8795b3022e487a3f8cb7d218a71042e63e2bf`
- `harness_timing_tests.jl`: `62aa0962bfa4cb902c3f331c640473143611e1e079707c2b8342757429d26126`

The test-source audit finds no Xoshiro, MersenneTwister, global seeding, default
RNG or RandomDevice uses. Random calls receive an explicit RNG, and test RNG
assignments use StableRNG. Complex normal fixtures use explicit real components;
the harness retains its planar component order. These checks pin fixture
generation, not the results of external libraries across versions or targets.
