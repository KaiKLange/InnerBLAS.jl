# GEMV matrix and vector layouts on Apple M1

L2-1 is addressed by carrying the matrix load layout separately from the
vector layout. A strided vector no longer forces real matrix columns through
elementwise loads. The N loop may use its contiguous row-tail path when A and
y are contiguous even if x is strided; x is read scalarly in that loop.
Automatic column streaming retains its all-unit-stride eligibility. Explicit
`Streaming` can use strided x when A and y are contiguous.

ComplexF64 retains two-component matrix loads when the vector loop is not
unit stride: wide contiguous loads regress these sampled cases. ComplexF32
uses the independent matrix layout. This type-based load strategy does not
detect the host or change arithmetic association. Vector addressing retains
a common layout to avoid allocations from combinations of address wrappers.

## Method

StableRNG seed 928 supplies 96 cases: four BLAS types, square orders 64 and
256, N/T/C, and dense/x-stride/y-stride/both-reversed layouts. Stepped views
have stride 2 or -2. Calls use the default algorithm, alpha=1 and beta=0.
Each case checks dense/strided bitwise equality and zero warm allocation,
then collects six 25-ms Chairmarks trial medians. Bounds checks are automatic.

`baseline.toml` records the combined-layout implementation; `candidate.toml`
records unrestricted matrix-layout separation; `selected.toml` records the
production strategy above. The unrestricted record was collected by including
the probe with expanded assertion diagnostics; the timing body was unchanged.
`selected.patch` and `unrestricted.patch` describe both variants relative to
the baseline. Source and script hashes identify the measured files.

## Selected strategy versus baseline

Each ratio divides the selected process median by the baseline process median.
The table summarizes six shapes/flags per type/layout. Values below one favor
the selected strategy. Separate processes are not paired simultaneous trials.

| Type | Layout | Min | Median | Max |
|---|---|---:|---:|---:|
| Float32 | dense | 0.916 | 0.998 | 1.007 |
| Float32 | x-stride | 0.351 | 0.566 | 0.657 |
| Float32 | y-stride | 0.381 | 0.551 | 0.603 |
| Float32 | both-reversed | 0.385 | 0.570 | 0.650 |
| Float64 | dense | 0.985 | 0.999 | 1.005 |
| Float64 | x-stride | 0.669 | 0.847 | 1.004 |
| Float64 | y-stride | 0.677 | 0.822 | 1.009 |
| Float64 | both-reversed | 0.690 | 0.850 | 1.009 |
| ComplexF32 | dense | 0.991 | 0.997 | 1.001 |
| ComplexF32 | x-stride | 0.707 | 0.875 | 1.081 |
| ComplexF32 | y-stride | 0.815 | 0.883 | 1.015 |
| ComplexF32 | both-reversed | 0.856 | 0.872 | 0.937 |
| ComplexF64 | dense | 0.992 | 1.000 | 1.001 |
| ComplexF64 | x-stride | 0.912 | 1.000 | 1.003 |
| ComplexF64 | y-stride | 0.956 | 1.000 | 1.011 |
| ComplexF64 | both-reversed | 1.000 | 1.001 | 1.010 |

The unrestricted variant has ComplexF64 strided-layout medians of
1.22–1.30 and a maximum ratio of 1.52. The selected strategy avoids those
regressions. Gains are strongest for Float32. ComplexF32 still has a sampled
8% regression, so this is not a claim of a universal speedup.

Julia 1.13.0, Apple M1, one Julia thread. One-minute load snapshots are
5.44→4.64 for baseline, 2.15→2.08 for unrestricted, and 2.44→2.32 for selected.
Loads include compilation; no affinity, thermal control or hardware counters
are collected. Dense controls help assess stability but cannot remove
layout-specific noise. No x86 timing or package-image cost is inferred.

## Reproduction

From the repository root with the benchmark environment instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/gemv_split_layouts_apple-m1_20261013/probe.jl selected-repeat
```

The label selects the output filename, not the implementation. To reproduce
the baseline in a separate checkout of this tree, reverse `selected.patch`;
apply `unrestricted.patch` there for the unrestricted variant. Verify the
recorded source hashes before comparing. Preserve records before rerunning.
No hostname is collected; CPU name describes the host, not the active image.

The production tests cover every stored row count through three default row
blocks plus one, all flags and BLAS types, positive/reversed vector strides,
beta-zero NaN outputs, general scalars, workspace and explicit Streaming,
untouched parent sentinels, generic x and allocation analysis. The protected
matrix-boundary child also exercises stepped/reversed vectors.

## Local validation

The final implementation passes all 193,797 assertions in the 12 GEMV test
items with forced bounds and four Julia threads, including AllocCheck and
concurrent calls. A separate forced-bounds process passes 69,728 protected
memory checks, including 576 added matrix-boundary/strided-vector cases.
The fresh-process package-image reuse item also passes after rebuilding.
The developer inspector and opt-in codegen test target the layout-specialized
helper that contains the loops; 62 targeted native-code assertions pass with
automatic bounds checks across all four BLAS types and N/T/C forms.
The GEMV run evaluates unchanged test bodies in isolated modules outside
ReTestItems because of the local runner inference stall; it does not validate
test orchestration. The repository-supported reproduction for those items is:

```sh
julia --project -e 'using Pkg; Pkg.test(test_args=["^gemv!"], julia_args=["--check-bounds=yes", "--threads=4"])'
```

The protected-memory child is `test/support/guard_page_checks.jl`; run it with
`--check-bounds=yes` in an environment containing InnerBLAS and Test.
