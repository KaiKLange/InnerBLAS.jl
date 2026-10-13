# GEMM compilation cost on Apple M1

GEMM-5 concerns first-call compilation of explicit profiles, especially the
both-transposed (TT) output store. This record compares explicit generated
store blocks with nested tuple closures, and also measures a non-inlined
store. The generated candidate preserves the store's arithmetic, masks and
scalar edge fallback.

## Environment and measurement boundary

Apple M1, AC power, low-power mode off; Julia 1.13.0, SIMD 3.7.2, one Julia
thread, one image-compilation thread and one OpenBLAS thread. Measurements
are serial. The host was not isolated: desktop applications were active and
some runs have large timing outliers. Timings are screening measurements;
compiler allocation counts and retained-instance counts are more stable.

The source baseline is `5b1c0ab` plus the local compilation/allocation changes
recorded in `../compile_alloc_apple-m1_20261012/`. The transposed store itself
matches `5b1c0ab`. The baseline `src/level3/gemm/tile.jl` SHA-256 is
`d730c103c1f4077c3cce9dbec4a1d2714571997a20775b5fd3c42fa165751d02`.
`generated.patch` and `noinline.patch` each apply to that baseline.

Each type/profile/form has a fresh process. `--compiled-modules=existing`
uses installed dependency caches without writing a new InnerBLAS package
image for the edited source. These are source-loaded first-call costs, not
first-call costs after building the package's default precompile workload.
Package loading and profile construction are outside the timer.

`probe.jl` uses deterministic 65-by-65 inputs, real alpha 0.75 and beta 0.25,
and the explicit profile's unpacked algorithm. `Base.invokelatest` puts a
compilation boundary between the profile-selecting caller and the actual
GEMM entry. The timer includes this dispatch and compilation of the actual
call. Allocated bytes include compiler allocations, not just kernel work.

Warm timings cover sizes 16, 31, 64, 65 and 128, with the minimum of 15 batches
of 100 calls after warmup. C converges under repeated updates because beta
is 0.25. Warm allocation measurements use a specialized caller.

## Files and reproduction

From the repository root, with the benchmark environment instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  doc/measurements/gemm_compile_apple-m1_20261013/probe.jl Float64 avx512 TT
```

`run.jl 3` runs three fresh-process sweeps, including all four real flag pairs
NN, NT, TN and TT, for both types and both profiles. The saved comparison
sweeps cover NN and TT. Local runs used a temporary project with this checkout
developed; its relevant dependency versions match the benchmark manifest.

`baseline-1.tsv` and `baseline-2.tsv` contain the baseline; `generated-1.tsv`
and `generated-2.tsv` contain the generated candidate. Each repeat runs the
baseline followed by the candidate. Their row kinds are:

- `first`: type, profile, form, algorithm type, elapsed seconds, compilation
  seconds, allocated bytes.
- `warm`: type, square size, minimum seconds per call, allocated bytes. The
  profile and form are those of the preceding `first` row.

`caller_probe.jl` and `caller-*.tsv` measure caller-plus-kernel compilation.
The timed closure inside a profile-selecting function adds substantial caller
compilation and is unsuitable for attributing first-call cost to a single
GEMM entry. In particular, its apparent generated-store NN regression is not
present in the direct-call attribution. Do not combine its first-call rows
with `probe.jl` results. Its warm rows still measure specialized calls.
`caller-noinline.tsv` measures the one-line `@noinline` experiment.

The current store contains `generated.patch`. Reverse it to measure the
baseline, then apply it again to restore the generated store. Apply
`noinline.patch` only to the baseline, and reverse it after measuring.
The generated patch includes comment placement changes that do not affect
its measured code.

## Compiler attribution

`attribution.jl Float32 TT` measures one direct top-level `:avx512` call with
alpha 0.75 and beta zero. It snapshots retained `Core.CodeInstance` objects
before and after for globally bound function instances in InnerBLAS and Base,
keeping methods owned by those modules. Rows after `first` are method name,
new retained instance count, summed inference self seconds and summed LLVM
compilation seconds. Counts omit constructors, callable types without a global
function instance (including many closures and callable structs), methods
owned by other modules, and discarded instances. Timing fields are
Julia 1.13 internals, stored at limited precision; sums are diagnostic, not
an exhaustive decomposition of elapsed time. The snapshot/reporting helpers
are warmed before the call. These times are separate from `probe.jl`.

| Type | Form | Source | First seconds | Allocated GB | New retained instances |
|---|---|---|---:|---:|---:|
| Float32 | NN | baseline | 4.69 | 0.473 | 1037 |
| Float32 | NN | generated | 4.81 | 0.470 | 1037 |
| Float32 | TT | baseline | 17.88 | 2.776 | 1620 |
| Float32 | TT | generated | 12.20 | 1.473 | 1706 |
| Float64 | NN | baseline | 4.33 | 0.463 | 969 |
| Float64 | NN | generated | 3.57 | 0.463 | 969 |
| Float64 | TT | baseline | 13.54 | 2.672 | 1673 |
| Float64 | TT | generated | 11.73 | 1.354 | 1731 |

## Isolated first-call sweeps

Each cell lists the two fresh-process elapsed times in seconds. Allocated
GB is the mean cumulative allocation during compilation and the first call;
it is not peak memory. Both named profiles execute AArch64 code on the M1.

| Type | Profile | Form | Baseline seconds | Generated seconds | Baseline GB | Generated GB |
|---|---|---|---:|---:|---:|---:|
| Float32 | neon | NN | 2.59, 2.66 | 1.99, 1.40 | 0.124 | 0.124 |
| Float32 | neon | TT | 4.59, 4.42 | 3.93, 4.17 | 0.492 | 0.310 |
| Float32 | avx512 | NN | 6.78, 5.68 | 6.96, 8.45 | 0.460 | 0.460 |
| Float32 | avx512 | TT | 33.37, 20.52 | 17.45, 17.51 | 2.767 | 1.463 |
| Float64 | neon | NN | 2.23, 0.85 | 1.51, 1.44 | 0.119 | 0.119 |
| Float64 | neon | TT | 8.11, 2.65 | 2.48, 2.35 | 0.493 | 0.299 |
| Float64 | avx512 | NN | 6.76, 4.30 | 5.32, 5.23 | 0.455 | 0.455 |
| Float64 | avx512 | TT | 27.25, 16.34 | 10.50, 11.76 | 2.666 | 1.349 |

## Interpretation and remaining work

The generated store reduces cumulative first-call allocations in TT by about
37–39% for `:neon` and 47–49% for `:avx512`. NN allocation counts are unchanged.
The direct-call attribution agrees: `ntuple` inference self time in TT falls
from 4.45 to 0.93 seconds for Float32 and from 3.01 to 0.72 seconds for Float64.
Timing variability on this host prevents a precise universal speedup claim.

All sampled warm calls allocate zero bytes. In the first paired warm sweep,
the generated/baseline TT time ratios across both types, both profiles and
all five sizes are 0.995–1.023. Later warm timings vary more with host activity;
the sampled cases show no clear generated-store throughput regression. The
non-inlined store's small `:neon` TT cases take 1.10–1.19 times the baseline
time in its single sweep. That candidate is not retained.

The generated store is retained for its lower inference work and compilation
allocations. The new retained-instance counts in the sampled function set are
slightly higher; these measurements do not establish a package-image size
reduction. Complex kernels
are covered by correctness and allocation validation; their latency and
throughput have not been measured in this record.

Further investigations should:

- Measure package-image size and LLVM compilation of full, edge and triangular
  tiles; the remaining cost is no longer concentrated in nested `ntuple` calls.
- Compare character and wrapper entries for every flag pair, including the
  extra flag specializations tracked by TUNE-18.
- Measure canonicalization of effective row-block parameters on paths that
  ignore them (TUNE-9), while retaining the caller's explicit algorithm record.
- Extend `bench/budget.jl` with isolated profile calls and document the scope of
  specialization counts (BENCH-20). Use the all-four-form `run.jl` sweep as a
  focused starting point and repeat timing comparisons on an idle host.

## Local validation

The focused validation uses bounds checks and four Julia threads. It runs the
repository's unchanged test bodies in isolated modules because the local Julia
1.13.0 ReTestItems runner stalls during normal inference. It is not a full
`Pkg.test()` run. The selected items can be run with the standard harness as:

```julia
using Pkg
Pkg.test(; test_args=[
    "gemm!: the store of transpose",
    "gemm!: allocation and concurrent calls",
    "syrk!, herk!: the bits of gemm! on the triangle",
    "syrk!, herk!: allocation and depth",
    "precompiled kernels run without compiling",
], julia_args=["--check-bounds=yes", "--threads=4"])
```

The tested `src/level3/gemm/tile.jl` SHA-256 is
`f3ef66def7ed895af00051c29ad98b66277e3c751e89c49e402a25e60edb02e4`.
All five items passed: 75,421 assertions, including allocation checks and
precompile reuse. Results are recorded in `validation.tsv`.
`git diff --check` and reverse application checks for `generated.patch` also
pass. No full-suite or remote CI run is claimed for this change.
