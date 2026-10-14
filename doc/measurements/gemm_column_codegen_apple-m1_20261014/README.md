# Generated column-store screening on M1

This experiment replaces the two inline real-scalar column-store tuple closures
with generated straight-line stores. Real and complex accumulator layouts keep
their existing arithmetic and store order. The measurement scripts apply `columns.patch` only to temporary source copies
of the stated baseline. The generated stores are adopted in production.

Run `probe.jl baseline` and then `probe.jl columns` from the repository root,
using Julia 1.13, `--startup-file=no --compiled-modules=existing --project=bench
--check-bounds=auto`, one Julia thread and one BLAS thread. Do not run competing
benchmarks, tests or image builds. Preserve raw outputs before rerunning.

The screening covers 64 real/complex, NEON/AVX512-parameter, NN/NT/TN/TT products
at orders 17 and 65 on M1. StableRNG seed 20261014 and explicit real-component
normal draws fix inputs. Every case checks Reference agreement and zero warm
allocations; output hashes compare variants. Complex scalars, conjugation,
packed products and rank updates are covered by the separate validation below.

First-call allocated bytes include compilation, execution and dispatch. Retained
compressed payload bytes exclude referenced objects, native code and other
compiler caches. Neither is peak memory or package-image size. Cross-process
warm timings are screening evidence requiring paired confirmation. Named x86
profiles execute on M1 and provide no x86 timing evidence. Paired timing and broader validation are recorded below.

## Screening results

Both processes pass all 64 numerical and zero-warm-allocation cases; all 64
candidate output hashes match the baseline. Summed first-call allocated bytes
fall from 8,566,326,640 to 7,609,445,840 (11.2%). Scoped unique compressed payload
bytes fall from 45,005,742 to 41,342,777 (8.1%). Neither measure is peak memory or
package-image size.

Median cross-process candidate/baseline warm ratios are 0.999 for Float32,
1.008 for Float64, 0.999 for ComplexF32 and 1.001 for ComplexF64. Individual
ratios range from 0.938 to 1.040. These small differences require paired
confirmation; they do not establish a speedup or regression.

`compare.py columns` checks output hashes and reports these quantities using
Python 3.11 or later. `paired.jl` loads both variants into separate modules in
one process, uses seed 915 and the same 64-case grid, and alternates variant
order across seven 10 ms rounds. Each variant/case checks bitwise equality and
zero warm allocation. Run it with the same Julia settings as `probe.jl`.
The broader bounds-checked validation below covers the production change.

## Paired confirmation

All 128 variant/case checks pass bitwise equality and zero warm allocation.
The median of seven same-round candidate/baseline ratios, summarized across
16 cases per type, is:

| Type | Median | Minimum | Maximum |
| --- | ---: | ---: | ---: |
| Float32 | 1.0001 | 0.9844 | 1.0164 |
| Float64 | 1.0018 | 0.9895 | 1.0213 |
| ComplexF32 | 1.0000 | 0.9896 | 1.0046 |
| ComplexF64 | 1.0000 | 0.9791 | 1.0148 |

The largest ratio is Float64, AVX512 parameters, NN, order 17. These small
case-level differences are not evidence of exact performance equivalence.
One-minute system load rises from 2.99 to 5.14 during the run; it does not
identify competing work or per-core utilization. No large slowdown comparable
to the rejected call-boundary candidates appears in this workload.

The baseline source is revision `e15b443`. To reproduce after a production
change, use a checkout of that revision and copy this measurement directory
into the same relative path there. Both scripts fingerprint the baseline tile,
patch and script; they must run against that baseline, not an already patched
source tree. Raw result files retain the exact fingerprints used here.

## Bounds-checked validation

On the candidate tree, Julia 1.13.0 with four Julia threads, one BLAS thread,
normal compilation and forced bounds checks passes:

| Selection | Items | Assertions |
| --- | ---: | ---: |
| Tile, Packed GEMM and rank-k tests | 17 | 1,067,662 |
| Main GEMM and BySize tests | 12 | 111,906 |

The selections cover conjugation, complex scalars, mixed types, layouts,
partial rows and columns, triangular outputs, workspace checks and allocations.
Reproduce with `test/runtests.jl` in the test environment and these arguments:

```text
^gemm tile:
^gemm!: Packed
^syrk!, herk!:
```

The second run uses:

```text
^gemm!: (accuracy|tiles and edges|the store of transpose|evaluation, layouts|quick paths|mixed element|allocation and concurrent|depth and underflow|BySize)
^gemm!, syrk!: blocks
```

Candidate `src/level3/gemm/tile.jl` SHA-256: `a7583fe802f7ee94684430d61bd4258b8ec4befa64448732b96cf5342ecf672d`.

## Package images

`images.jl` runs after applying the candidate patch. It copies each source
variant into a temporary project, prepends a fresh cache depot, and requests
one image-compilation thread. The baseline copy reverses the patch and checks
its source fingerprint. `image_manifest.toml` preserves the root manifest used
for these runs; copy it to the checkout's `Manifest.toml` to reproduce them.
Run the script with Julia 1.13, normal compiled modules, `--project=bench` and
`--check-bounds=auto`, one Julia thread and one BLAS thread.

| Measure | Baseline | Generated columns |
| --- | ---: | ---: |
| Native file bytes | 117,677,888 | 115,086,832 |
| Serialized `.ji` bytes | 614,905 | 615,192 |
| Single build seconds | 120.42 | 111.37 |

Native file size falls 2.2%; the serialized file grows 287 bytes. These are
whole-file measurements, not code-section or retained-payload attribution.
The observed partition count is unknown; one partition is requested. The
single elapsed observation per variant is not a stable build-time comparison.
The process uses automatic bounds checks, while correctness validation forces
bounds checks on. TRSM consumer validation passes 262,879 assertions across two items: reference
bit patterns for every algorithm, and allocation/depth checks.

The final source differs from the measured candidate only in its explanatory
comment; removing full-line comments gives identical text. Final tile SHA-256: `f56922be5e6d5462fd62d8bb90455c791dfc0592d0af3f69c510cae25f5a9eb5`.

The fresh-process precompile-reuse test passes on the final source with forced
bounds checks (one parent assertion). Together with the three consumer batches,
local validation passes 1,442,448 assertions across 32 items. The generated
column stores are adopted; further GEMM profile compilation costs remain open.
