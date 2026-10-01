# Interleaved complex update kernels

Implemented on top of `3731b9a`; changes are uncommitted. The new shared `raw_axpy` and `raw_scale` helpers preserve the scalar reference multiplication/FMA order. Complex `axpy!`, `scal!`, scaled copy, `axpby!` and `rot!` use interleaved component vectors. Real coefficients retain their own arithmetic, and rotation loads both old operands before writing either result.

Public scalar conversion, quick paths, scalar tails, nonunit-stride behavior, default widths and unroll counts are unchanged. Reduction algorithms and streaming thresholds are unchanged. Skylake-specific parameters and blocked iamax remain measurement candidates.

## Measurement

Apple M1, Julia 1.12.7, Low Power Mode enabled, one Julia and BLAS thread, no affinity. Both implementations run in the same process, alternating order across six passes. Table values are the medians of per-pass minimum times, in microseconds, for 4096 complex elements. Scalar coefficients are complex in this table (rotation c remains real). The original loops are isolated in `split_updates_baseline.jl`; the comparison uses identical explicit W/U parameters through the public entry points.

| Type | Kernel | Original µs | Interleaved µs | Speedup |
|---|---|---:|---:|---:|
| ComplexF32 | `axpy!` | 2.666 | 1.645 | 1.62× |
| ComplexF32 | `axpby!` | 3.375 | 2.833 | 1.19× |
| ComplexF32 | `scal!` | 2.292 | 1.583 | 1.45× |
| ComplexF32 | `rot!` | 4.896 | 3.458 | 1.42× |
| ComplexF64 | `axpy!` | 6.000 | 4.396 | 1.36× |
| ComplexF64 | `axpby!` | 8.291 | 6.479 | 1.28× |
| ComplexF64 | `scal!` | 4.229 | 2.979 | 1.42× |
| ComplexF64 | `rot!` | 7.521 | 6.688 | 1.12× |

ComplexF32 axpy with a real coefficient improved from 2.708 to 1.375 µs at 4096 elements (1.97×). At 65536 elements, the complex-coefficient cases improved by about 8–25%, depending on kernel and type. These are local exploratory measurements; no Skylake speedup is claimed. Unchanged control paths still vary by several percent.

## Verification and limits

- Before and after benchmarks each compared 112 cases against the scalar Reference implementation. All matched. Cases include both complex precisions, real and complex coefficients, lengths 7/32/65/4096/65536 and stride-2 views.
- The final paired run covers 60 cases, including mixed real/complex axpby coefficients; all original/new output comparisons matched. Its 720 timing rows report no allocations. This observation is not a substitute for AllocCheck.
- Saved native listings for all four kernels and both precisions contain vector FMAs and adjacent component swaps, with no `ld2`/`st2` split-component loads/stores.
- The standalone before/after runs showed clock or scheduling variation, including gains in unchanged paths; use the paired results for the comparisons above.
- Added an unrun SIMD regression item for the shared helpers against scalar reference arithmetic, covering signed zeros, subnormals, infinities, NaNs and zero imaginary coefficients across vector widths.
- No test suite or test item was executed. `git diff --check` passed. No commit or push was made.

## Files

- [Shared SIMD arithmetic](./src/simd.jl:533)

- [Unrun regression cases](./test/simd_tests.jl:225)

Raw results are in `implementation_before.csv`, `implementation_after.csv` and `implementation_paired.csv`, with output-comparison CSVs alongside them. The before/after metadata includes the source diff; `implementation_paired_metadata.json` records the final source diff. Native code is saved as `implemented_*.s`.

## Reproduce the paired comparison

Run from the repository root on the desired machine:

```sh
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/implementation_paired.jl
```

The script performs benchmarks and output comparisons, and captures native code. It does not invoke the test suite. Re-running overwrites its result files.
