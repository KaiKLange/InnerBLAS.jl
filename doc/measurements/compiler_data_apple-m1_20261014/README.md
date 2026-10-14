# Retained compiler data and TRSM lane loops on M1

`budget_inferred_code` attributes retained compressed inferred-code payloads
to method-name groups. It follows each retained CodeInstance cache chain once,
classifies absent/uncompressed/unknown payloads separately, and deduplicates
compressed strings or byte vectors by Julia object identity for the total.
Per-group bytes count payload references and can share objects; they are not
additive unique bytes. Neither measure includes object headers, referenced
constants and types, method source, other compiler caches, unreachable objects
or native code. In particular, this is not a decomposition of package-image
bytes or a measure of peak compiler memory.

The image-loaded baseline has 56,768,182 unique compressed bytes within the
package-method/package-signature scope. The largest groups are:

| Method-name group | Compressed reference bytes |
| --- | ---: |
| `trsm_solve_left!` | 7,443,344 |
| `Base.ntuple` | 4,598,916 |
| `gemm_tile_accumulate` | 4,567,643 |
| `trsm_tile_sum` | 3,580,116 |
| `step_accumulate` | 2,905,975 |
| `gemm_tile_store!` | 2,801,247 |

The census includes constructors and closures and external specializations
whose signatures contain package-owned types. External code using only
ordinary scalar/array types cannot be attributed to InnerBLAS this way.
These are Julia 1.13 internal representations; records state the Julia version.
No kernel calls precede the image inventory, so it describes retained image
code rather than the incremental cost of a particular workload.

## Broad lane-loop candidate

`lane_loop.patch` uses the existing lane loop for every left TRSM row solve.
It preserves substitution order and passes all 144 bitwise Reference and
zero-warm-allocation cases in `probe.jl`. Relative to baseline, summed
first-call allocated bytes fall from 3,655,308,640 to 1,807,114,272. These
include compilation and setup, not just kernel allocations or peak memory.
Unique retained compressed bytes fall to 51,316,301. The native cache file
is 107,972,288 bytes versus 117,714,432 for baseline; cache sidecar sizes are
recorded separately. These file measurements do not identify image partition
counts, and compressed payload totals are not additive to native file bytes.

Warm results reject this broad replacement: Float64 multi-column solves take
median ratios 1.852 packed and 1.887 unpacked, with individual cases above 3.
ComplexF64 also slows. ComplexF32 improves in the same screening sweep, which
motivates the separate `complexf32_lane_loop.patch` candidate.

## ComplexF32 candidates

Neither narrower candidate is adopted. The production row solves retain their
current generated/loop selection and inline boundaries.

Using lane loops for all ComplexF32 forms reduces summed first-call allocated
bytes to 2,957,010,416 (19% below baseline), unique compressed payload bytes to
55,505,672 (2.2% below baseline), and the loaded native cache to 115,451,056
bytes (1.9% below baseline). `image_complexf32.toml` identifies the actual
loaded cache. These savings do not establish a peak-memory reduction.

For each case, the paired statistic is the median of seven candidate/baseline
ratios. The table summarizes multi-column cases only; one-column solves use
the same lane implementation in both variants.

| Candidate | ComplexF32 packed median (range) | ComplexF32 unpacked median (range) |
| --- | --- | --- |
| All forms | 0.937 (0.687–1.046) | 0.952 (0.641–1.156) |
| Nonconjugating panels | 0.942 (0.671–1.049) | 0.996 (0.641–1.077) |

Each paired run passes 480 algorithm/case checks against Reference bitwise,
with zero warm allocations. Unchanged Float64 controls have medians within
0.2% of one in both runs. Individual control cases vary more, so small
per-case differences should not be treated as established improvements.

The all-form candidate slows some unpacked conjugated unit-diagonal cases by
15%. `complexf32_nonconj.patch` retains the generated solve for conjugating
panels and limits the observed maximum slowdown to 8%. Packed panels already
contain conjugated values, so this restriction concerns the unpacked C path.
Both candidates still slow several unit-diagonal cases; the modest compiler
data savings do not justify adopting them without a better bounded tradeoff.
The nonconjugating candidate has no separate image-size measurement.

The next compiler-cost experiment should target the GEMM accumulator and store
groups identified above, preserving arithmetic order and checking complete
products as well as retained payloads. TRSM loop selection needs a candidate
that also protects the unit-diagonal cases. Both investigations can start on M1.

## Reproduction

From the repository root, use Julia 1.13.0 and the benchmark environment:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto doc/measurements/compiler_data_apple-m1_20261014/probe.jl LABEL
python3 doc/measurements/compiler_data_apple-m1_20261014/compare.py lane_loop
```

`probe.jl` covers four types, lower/nonunit N/T left solves, orders 8/32/96,
and RHS counts 1/6/12. Six alternating 15 ms trials compare packed/unpacked
paths; ratios between source variants use independent processes. Output reset
is included in timing. `paired.jl` compares source variants in one process,
using a temporary source copy and reversing the narrow candidate patch.
It adds upper triangles, conjugation, unit diagonals, fresh shapes and an
unchanged Float64 control. It checks both variants bitwise and for zero warm
allocation, then uses seven alternating rounds with a 3 ms Chairmarks budget and
16 evaluations per sample.

`inventory.jl LABEL` with normal compiled modules and `--check-bounds=yes`
builds/reuses an image and records the actual loaded cache basename and size.
`inventory_initial.jl` is the exact script for the baseline and broad-candidate
IR records; their separate native-file records identify the cache file and
state that partition configuration is unverified. Apply the matching patch to the production source before each candidate
probe (`git apply doc/measurements/compiler_data_apple-m1_20261014/NAME.patch`).
Run `paired.jl` with `complexf32_lane_loop.patch` applied, or
`paired_nonconj.jl` with `complexf32_nonconj.patch` applied; each script reverses
its patch only in a temporary baseline copy. Restore the production source by
reversing that same patch after each experiment. Preserve existing edits and
raw outputs before rerunning. Do not time
kernels concurrently with tests or image builds.

The unpinned desktop and frequency variation limit cross-process ratios.
Records include source hashes and load snapshots where timing is involved,
without hostnames. These measurements execute AArch64 code on Apple M1 and
make no x86 performance claim.

## Local validation

The production kernel source matches the baseline. The budget harness passes
four ReTestItems items and 91 assertions on Julia 1.13.0 with four threads and
`--check-bounds=yes`. A fresh benchmark-environment process also serializes and
parses the nested specialization/inferred-code report with exact equality,
reporting 56,768,182 unique compressed bytes. Measurement script fingerprints
and edited document links are checked locally.

Reproduce the focused tests with the repository test environment installed:

```julia
using Pkg
Pkg.test(; test_args=["^harness: (budget|package image)"],
         julia_args=["--check-bounds=yes"])
```

These focused checks validate the reporting change. The candidate timing
scripts supply the stated bitwise and warm-allocation evidence; no candidate
kernel is part of the production change.
