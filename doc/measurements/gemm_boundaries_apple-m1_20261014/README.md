# GEMM call boundaries on M1

This experiment measures the cost of an explicit call boundary around the tile
accumulator. `accumulator.patch` changes only the two `gemm_tile_accumulate`
methods from inline to noinline. The step helpers remain inline. The store-only alternative, `store.patch`, puts a noinline boundary on all
`gemm_tile_store!` overloads and leaves accumulators unchanged. The production
source is untouched: `probe.jl` loads a temporary source copy for each variant.

The workload covers Float32, Float64, ComplexF32 and ComplexF64; `:neon` and
`:avx512` unpacked profiles; NN, NT, TN and TT products; and square orders 17
and 65. The named profiles are parameters executed on M1, not x86 measurements.
Scalars are real 0.75 and 0.25. StableRNG seed 20261014 fixes the inputs.
Each of 64 cases checks agreement with Reference at tolerance
`50n*eps(real(T))` and zero warm allocation. Output hashes permit bitwise
comparison across source variants. Conjugation, complex scalars, packed products
and rank updates are outside this screening workload.

The first call for each type/profile/form uses `invokelatest` to isolate caller
inference. Its allocation and elapsed time still include compilation, execution
and dispatch overhead. Earlier calls can compile shared dependencies. Both
variants load source into equally named modules in separate fresh processes;
these are source-loaded diagnostics, not package-image first-call measurements.

Five 5 ms Chairmarks trials per case include resetting the output. Reports use
the median trial minimum. Cross-process ratios on an unpinned desktop are
screening evidence, not paired comparisons or calibrated peak measurements.
Load snapshots bracket the workload. The final compiler inventory includes all
probe work, including Reference calls; its compressed payload total excludes
object headers, referenced objects, native code and other compiler caches.
It does not measure peak memory or package-image size.

## Reproduction

From the repository root with Julia 1.13.0 and the bench environment installed:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto doc/measurements/gemm_boundaries_apple-m1_20261014/probe.jl baseline
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto doc/measurements/gemm_boundaries_apple-m1_20261014/probe.jl accumulator
python3 doc/measurements/gemm_boundaries_apple-m1_20261014/compare.py accumulator
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto doc/measurements/gemm_boundaries_apple-m1_20261014/store_probe.jl store
python3 doc/measurements/gemm_boundaries_apple-m1_20261014/compare.py store
```

Preserve raw outputs before rerunning. Run variants sequentially without a
competing test, image build or benchmark. The script records source and patch
fingerprints, Julia version and CPU name without collecting a hostname.

## Screening results

All three processes pass 64 numerical and zero-warm-allocation cases. Each
candidate matches all 64 baseline output hashes. Summed first-call allocations
and final retained payloads are:

| Variant | First-call allocated bytes | Unique compressed payload bytes |
| --- | ---: | ---: |
| Baseline | 8,566,478,080 | 45,005,724 |
| Accumulator boundary | 8,198,380,560 | 40,051,007 |
| Store boundary | 7,967,346,096 | 37,284,097 |

The accumulator boundary reduces these quantities by 4.3% and 11.0%; the store
boundary reduces them by 7.0% and 17.2%. Neither quantity is a peak-memory
measurement. The retained totals describe the same source-loaded workload;
they are not comparable with the image-loaded census in the adjacent compiler
inventory report.

Median warm candidate/baseline ratios across the 16 cases per type are:

| Variant | Float32 | Float64 | ComplexF32 | ComplexF64 |
| --- | ---: | ---: | ---: | ---: |
| Accumulator boundary | 1.040 | 1.057 | 1.019 | 1.016 |
| Store boundary | 1.042 | 1.036 | 1.068 | 1.042 |

The largest screening ratio is 3.329 for the accumulator boundary with
ComplexF32, `:avx512`, NN, order 17. The store boundary reaches 1.231 for
ComplexF32, `:neon`, TN, order 17. These are cross-process observations;
`paired.jl` checks representative regressions under an alternating schedule.
It covers eight selected cases with fresh seed 915, three variants and seven
10 ms rounds, alternating forward/reverse variant order. Each case checks
bitwise equality with baseline and zero warm allocation for every variant.
Selection is diagnostic, not an unbiased aggregate performance sample.

Run that confirmation with the same environment and flags as above, replacing
`probe.jl baseline` with `paired.jl`. Its output is `paired.toml`.

## Paired confirmation and decision

All 24 variant/case checks pass bitwise and zero-allocation validation. The
median of seven same-round candidate/baseline ratios is:

| Type | Profile | Form | Order | Accumulator | Store |
| --- | --- | --- | ---: | ---: | ---: |
| ComplexF32 | `avx512` | NN | 17 | 1.024 | 1.050 |
| Float64 | `neon` | TN | 17 | 1.167 | 1.293 |
| ComplexF32 | `neon` | TN | 17 | 1.058 | 1.228 |
| Float32 | `neon` | TN | 17 | 1.178 | 1.181 |
| Float32 | `neon` | TN | 65 | 1.035 | 1.154 |
| ComplexF64 | `neon` | NN | 17 | 1.032 | 1.162 |
| ComplexF64 | `avx512` | TT | 65 | 1.036 | 1.036 |
| Float64 | `neon` | NN | 65 | 1.034 | 1.032 |

The threefold screening outlier does not reproduce: its paired ratio is 1.024.
It is not evidence for a stable threefold regression. Other slowdowns persist,
reaching 18% for the accumulator boundary and 29% for the store boundary in
this selected set. Both candidates remain experimental; production keeps its
inline accumulator and store boundaries. No package image is built for these
rejected candidates, and no cross-target claim is made.

GEMM-5 remains open. A narrower experiment should reduce specialization or
retained helper representation while keeping the hot accumulator/store path
inline. These results do not establish whether such a reduction is possible.
