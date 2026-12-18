# Package images and first use on Apple M1

Measured at `3c4e2bc7`, Julia 1.13.0, macOS 14.4.1, 8 GB, native target,
one image partition and one Julia and BLAS thread. The package, dependencies,
compiler flags and arithmetic were the same in all three builds.
The `precompile_types` preference selects the calls that enter the cache.
All four types remain available at run time.

## What the image contains

| Precompiled types | Build and load (s) | Library (MB) | Julia heap (MB) | Inferred code (MB) | Machine instructions (MB) | Separate debug bundle (MB) |
|---|---:|---:|---:|---:|---:|---:|
| All four | 1,178.97 | 485.09 | 453.99 | 228.04 | 24.71 | 121.92 |
| Float32 and Float64 | 219.73 | 180.30 | 168.87 | 72.92 | 8.81 | 39.15 |
| None | 7.34 | 12.22 | 11.91 | 0.08 | 0.08 | 0.19 |

Sizes use decimal MB. The library includes the serialized Julia heap, which
in turn contains the inferred code. The separate Julia metadata file took
2.02 MB in each build. Machine instructions are the Mach-O `__text` section.
[The census](census.jl) counts the bytes of inferred strings reachable
through the global method table, with both the code instance and its string
inside the image. Each string address counts once. For the four-type build
the census found 94,139 code instances and 64,023 strings.

The four-type library is within 0.2% of the
[December 2 build](../2026-12-02_m1_image_experiments/README.md).
The complex workloads add 304.79 MB to the real build, including 155.13 MB
of inferred code. The table below attributes strings to the methods that
reference them. A shared string can have multiple references. On these
builds the total reference bytes matched the unique bytes.

| Source of inferred code | All four (MB) | Real (MB) | Difference (MB) |
|---|---:|---:|---:|
| TRSM tiles | 51.35 | 12.72 | 38.63 |
| GEMM tiles | 28.15 | 9.00 | 19.15 |
| TRMM phases | 10.63 | 0.74 | 9.89 |
| GEMM dot products | 14.25 | 5.66 | 8.59 |
| Vectorized TRSV | 10.82 | 3.73 | 7.10 |

Within TRSM, three helpers account for 29.66 MB across all four types.
`trsm_solve_left!` contributes 11.79 MB, `trsm_tile_sum` 9.44 MB and
`trsm_tile_accumulate` 8.42 MB. Look for opportunities to share the work
around the inner loops. Splitting remainder widths 3 and 5 previously saved
12.30 MB but slowed the affected Fast calls by 31% on this CPU.

Build times are single observations including a forced rebuild, load and
process startup. All dependencies were already available. The default build
used 583 s of user CPU time and 261 s of system CPU time. The machine was
on AC at the checks, with other applications running. A one-second sample
around minute seven caught 86 of 90 main-thread samples merging LLVM modules.
At minute thirteen, 78 of 89 were in LLVM machine function passes and macOS
reported a peak process footprint of 7.1 GB. Those snapshots identify
expensive phases but cannot estimate their shares of the whole build.
The [November measurement](../2026-11-28_m1_compilation/README.md) took
704 s. The wall times alone do not establish a compiler regression.

## What first use costs

Median load time across 16 processes fell from 0.870 s to 0.431 s when
precompilation covered only the two real types. Median process peak RSS
through package load fell from 638 to 433 MB. RSS includes Julia and the
standard libraries. Each process loaded LinearAlgebra, Random, SHA and TOML
before timing `using InnerBLAS`. The OS file cache was available.

Each cell gives Julia compilation seconds on the first call in two fresh processes.

| Call | All four | Real only |
|---|---:|---:|
| Dense GEMM, Float32 or Float64 | 0, 0 each | 0, 0 each |
| Dense GEMM, ComplexF64 | 0, 0 | 8.96, 9.03 |
| Stepped GEMM, Float64 | 1.79, 1.65 | 1.62, 1.60 |
| Stepped GEMM, ComplexF64 | 4.37, 4.39 | 11.90, 11.70 |
| Split SYCONG, Float64 | 0.057, 0.059 | 0.057, 0.086 |
| Split SYCONG, ComplexF64 | 4.49, 4.37 | 37.50, 32.45 |
| HECONG, ComplexF64 | 4.51, 4.53 | 35.22, 33.09 |

With an empty workload, dense Float64 GEMM alone compiled for 4.96 and
5.10 s. Use the real-only preference for applications that repeatedly start
Julia and stay in real arithmetic. Retain the default for general use.
A single complex GEMM can cost about 20 times the median load saving.
A long-running service can instead warm its own signatures once.

[The probe](cold.jl) uses seed 7729, dense order 37, and an order-19
view taking every second row and column for the stepped GEMM with 37
output columns. The other input is a view of the first 19 rows of a larger
matrix. The congruences use caller-owned workspace and write the lower
triangle. Setup precedes both clocks. First and second calls overwrite
NaNs and agree with independent matrix expressions to relative error
at most 5.58e-16. All 34 processes recorded zero second-call compilation
and zero warmed allocation in a separately compiled caller. The timings
include neither a throughput comparison nor a guarantee for other layouts.

For file transfer, `zstd -T1 -3` (1.5.7) compressed the three native libraries
to 55.12, 24.42 and 2.42 MB respectively. These are archive sizes. The
runtime still loads the original library after extraction. Julia's
`--compress-sysimage=yes` changes how the heap loads and needs a separate
memory and latency comparison.

## Explicit Split and Enzyme

An explicit `Split(Fast())` has a fixed choice of congruence algorithm.
The shared driver accepts the route as a `Symbol`, so inference can reach
the small-matrix and panel drivers too. [The experiment](split.jl) passes
`Val(:split)` only for explicit Split. Automatic selection still uses symbols.
Each fresh process re-evaluates the two methods in memory, using either the
original source or the variant. Only the first-call counters are relevant
here because these processes import InnerBLAS before the probe.

| First SYCONG compilation (s) | Symbol | Explicit split tag |
|---|---:|---:|
| Float64, all four types | 0.057, 0.057 | 0.069, 0.056 |
| ComplexF64, all four types | 4.40, 4.49 | 0.282, 0.289 |
| Float64, empty workload | 9.86, 12.96 | 7.19, 8.19 |
| ComplexF64, empty workload | 32.88, 34.15 | 12.51, 12.24 |

The second pair for each type reverses the process order. The default
image already covers much of Float64. For ComplexF64 the tag saved
over four seconds in both trials. With the empty workload and the tag,
the method cache had no specializations for `panel_congruence!`,
`congruence_panel!` or `small_congruence!` after the call. The unmodified
route populated all three. The result hashes matched within each type.
All 16 calls passed the numerical and warmed allocation checks.
The process-local changes leave the image unchanged on disk. Measure
a rebuilt image and warmed throughput before adopting the tag.

[The Enzyme probe](ad.jl) tests a separate idea on a 2 × 2 Float64
`sycong!` with `Split(Fast())`. It keeps the return type visible and calls
the forward rule's primal and tangent updates through one dynamic dispatch.
That boundary may keep the Enzyme interpreter from inferring a large
graph of ordinary matrix operations. Both runs use the original Symbol
driver and the four-type image. The prototype finished in about 119 s
including startup, with 93.0 s inside the first differentiated call.
The unmodified process entered the differentiated call but exceeded the
180 s process limit. There is no completed baseline time for a ratio.

The prototype passed the explicit primal and product-rule checks twice,
including the untouched triangle and the identities of the returned arrays.
The warm call allocated 35,984 bytes including the wrapper's 32,768-byte
workspace. Before using this approach, measure the added dispatch and
allocation against a completed baseline and test complex data, reverse
mode, batched activity and nested differentiation. Neither experiment
changes the package.

## Measurement harness

At the measured revision, including `bench/budget.jl` alone loads InnerBLAS.
In a fresh process, `haskey(Base.loaded_modules, Base.identify_package("InnerBLAS"))`
changed from false to true across that include. The import in
`bench/common.jl` precedes the budget script's temporary depot. A cold parent
can therefore build a user cache before the child forces another build.
Only the child build enters the recorded budget. Load the standard library
helpers in the parent and check the floating-point environment in the
image-inspection child before collecting timings. Record that child's
`PRECOMPILE_TYPES` alongside the partition count. The harness's
`--eltypes` option selects probes and cannot change the build workload.

## Reproduction

The branch `records` holds no data files of this study. The runs wrote
their output to the temporary directory `$out` on the measuring host.
Repeat the commands below to check a number of this report.

Run from the repository root with the benchmark project instantiated.
The revision containing this report has the same package source as the
measured checkout. Use Julia 1.13.0, Python 3.11 or newer with assertions
enabled, and the macOS command line tools. Keep the machine on AC with Low
Power Mode off. The runner forces each build once in the same new first
depot. It checks the selected element types, the native target, the image
partition count and the SHA-256 of each loaded library. All first-use
processes require existing package caches. The second pass reverses
image order for each case.

```sh
study="$PWD/bench/results/2026-12-17_m1_compilation"
out=$(mktemp -d)
julia_bin=$(julia +1.13.0 --startup-file=no -e 'print(joinpath(Sys.BINDIR, "julia"))')
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export JULIA_DEPOT_PATH="$out/depot:$HOME/.julia:"
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
mkdir -p "$out/depot"
python3 "$study/run.py" "$out" "$julia_bin" build census --images all none real
python3 "$study/run.py" "$out" "$julia_bin" cold report
python3 "$study/compare.py" "$out" "$julia_bin" split
python3 "$study/compare.py" "$out" "$julia_bin" full
for file in "$out"/depot/compiled/v1.13/InnerBLAS/*.dylib; do
    echo "$file"
    zstd -T1 -3 -q -c "$file" | wc -c
done
```

For the Enzyme comparison, also instantiate the root project and the
[AD environment](../2026-11-28_m1_ad_budgets/environment/Project.toml).
The runner puts the AD environment after the root project on the load path.
This loads Enzyme 0.13.216 with EnzymeCore 0.8.23. Running the AD script
under the benchmark project instead selects a different EnzymeCore version.

```sh
python3 "$study/compare.py" "$out" "$julia_bin" ad
```
