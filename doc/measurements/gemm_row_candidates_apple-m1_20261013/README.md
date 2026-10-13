# Equivalent GEMM row-block candidates on Apple M1

ComplexF64 uses scalar row loads for both full and edge tiles, regardless of
KB. Profile construction maps these equivalent settings to the portable
default's KB, clamped to W. The measurement chooser applies that mapping before
deduplication and skips row-panel timing when only one candidate remains.
Explicit `Unpacked{W,R,NR,KU,KB}` constructors remain literal. Portable defaults,
arithmetic, packing thresholds and kernel bodies are unchanged.

ComplexF32 is different. A full tile with several vectors or more than 64 bytes
of complex elements uses scalar row loads, but `gemm_row_last!` uses one-vector
tiles and `gemm_row_narrow!` progressively narrows them. These edge tiles can use
block loads. Their KB values therefore cannot be treated as globally equivalent
based on the full tile alone. ComplexF32 candidates remain distinct; measuring
edge costs is still needed when full-tile timings cannot distinguish them.

## Reproduction

The baseline is `5b1c0ab206dcbf53f44910656c43c6e2d5605e8e` plus
`../gemm_flags_apple-m1_20261013/source.patch`. `candidates.patch` adds the profile
normalization; it also includes the character-entry docstring clarification.
The local Tuned docstring has further prose edits that do not affect this probe.

Run each version in a fresh process from the repository root:

```sh
JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  doc/measurements/gemm_row_candidates_apple-m1_20261013/probe.jl
```

The host is Apple M1 with Julia 1.13.0. Available package caches are reused
without rebuilding them. The probe prints all table-selected unpacked types and
whether each BySize equals the portable default. It then measures the chooser
for ComplexF64 with the two AVX2 tile candidates, two timing rounds and the
normal AArch64 threshold selection. The table name selects parameters; code
executes on AArch64. `Base.invokelatest` separates caller compilation from the
measured chooser. Time and allocation include compilation and setup, not only
candidate execution. Desktop applications remain active; single-sample times
are diagnostic, not a stable performance ratio.

`row_candidate_steps` lists retained inferred `run_tile` instances with a
ComplexF64 row-panel TileCase. It is a scoped compilation check, not a package
image or native-code census. Packed-panel tile timing remains necessary.

## Results and validation

| Chooser measurement | Before | After |
|---|---:|---:|
| Elapsed seconds | 1.469 | 1.571 |
| Compilation seconds | 1.446 | 1.570 |
| Total allocated bytes | 275,873,056 | 215,730,000 |
| Retained row-panel KB variants | 1, 4 | none |

The chooser allocates about 22% fewer bytes in this fresh-process sample and
compiles neither redundant row-panel candidate. Wall time does not improve in
this pair of runs; no latency speedup is claimed. The selected tile can still
vary with measured packed-panel performance, but KB no longer varies among
equivalent ComplexF64 settings. All real and ComplexF32 table-profile records
are unchanged. ComplexF64 AVX2 changes from `Unpacked{4,1,6,1,1}` to the portable
`Unpacked{4,1,6,1,4}`, and its complete BySize is identical to the default.

The local unchanged-test-body runner passes 365 assertions across four focused
items with forced bounds checks: profile tables (195), equivalent candidates
(48), every profile's bitwise results (96), and measured selection (26). The
bitwise cases cover all four BLAS types, partial tiles, two operation pairs and
inner dimensions spanning multiple cache blocks. The table assertion is also
rerun after tightening its independent expected value. This is focused validation,
not a full suite or CI result. Kernel bodies are unchanged by this patch.

## Disposition

The ComplexF64 part of TUNE-9 is addressed. Its AVX2 BySize is identical to the
portable default and can reuse that specialization. ComplexF32 edge-aware
selection remains open: the [edge sweep](../complexf32_edges_apple-m1_20261013/README.md)
does not support replacing full-tile timing with one smaller tile.
[TRSM's shared driver](../trsm_row_parameter_apple-m1_20261013/README.md)
omits KB without changing public profile objects; small checked entries still
specialize on their types. No claim is made that all remaining profile
compilation costs are resolved.
