# Narrow TRSM packing on Apple M1

The large-order BySize rule requires more than one packed column panel on
the left. One panel means n <= NR of the supplied packed algorithm. Explicit
size, stride and alignment thresholds remain independent alternatives and
can still select packing. The right-side rule is retained: its measured
gaps are smaller and this sweep does not cover conflicting A/B strides.
No host detection or arithmetic parameter changes are involved.

## Evidence

The probe uses the exact-width packed remainder update. StableRNG seed 933
supplies four types, orders 300/600, 1/4/8/16 right-hand sides, both sides and
N/T/C on lower nonunit triangles with diagonal 2k+2 and alpha=0.75. All 384
algorithm/input combinations pass bitwise Reference and zero warm-allocation
checks. Four alternating packed/unpacked pairs of 25-ms Chairmarks trials
measure calls including a right-hand-side reset. Bounds checks are automatic.

Ratios below are packed/unpacked medians, summarized over orders 300/600 and
one/four right-hand sides. Values above one favor unpacked execution.

| Side | Form | Type | Minimum | Maximum |
|---|---|---|---:|---:|
| L | N | Float32 | 3.225 | 4.074 |
| L | N | Float64 | 2.440 | 3.068 |
| L | N | ComplexF32 | 1.955 | 3.026 |
| L | N | ComplexF64 | 1.584 | 2.098 |
| L | T | Float32 | 2.787 | 3.344 |
| L | T | Float64 | 2.385 | 3.143 |
| L | T | ComplexF32 | 2.026 | 2.846 |
| L | T | ComplexF64 | 1.814 | 2.925 |
| L | C | Float32 | 2.718 | 3.324 |
| L | C | Float64 | 2.489 | 3.208 |
| L | C | ComplexF32 | 2.217 | 3.173 |
| L | C | ComplexF64 | 1.913 | 2.285 |
| R | N | Float32 | 1.153 | 1.296 |
| R | N | Float64 | 1.166 | 1.298 |
| R | N | ComplexF32 | 1.010 | 1.093 |
| R | N | ComplexF64 | 1.103 | 1.243 |
| R | T | Float32 | 1.099 | 1.121 |
| R | T | Float64 | 1.131 | 1.188 |
| R | T | ComplexF32 | 1.019 | 1.048 |
| R | T | ComplexF64 | 1.086 | 1.170 |
| R | C | Float32 | 1.102 | 1.122 |
| R | C | Float64 | 1.131 | 1.198 |
| R | C | ComplexF32 | 1.007 | 1.038 |
| R | C | ComplexF64 | 1.059 | 1.117 |

The conservative rule stops forcing packing for one left panel. Wider left
cases also favor unpacked execution in this grid, but do not establish a
portable crossover. Right-side cases include near-parity ComplexF32 results;
no right threshold change is inferred. The original Xeon narrow-left report
also found packing slower at order 1000, but its timings were indicative.
No new x86 or large-order cache-boundary validation is claimed.

The record contains all trials, CPU/Julia identity, load snapshots and hashes.
CPU name describes the host, not an active package-image variant. No hostname,
affinity or thermal control is collected. No other local test or compilation
process ran concurrently with the sweep.

## Reproduction

From the repository root, preserve existing records and run:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/trsm_narrow_packing_apple-m1_20261014/probe.jl repeat
```

The label selects the output filename. Explicit packed/unpacked calls make
this probe independent of the BySize selection being evaluated.

Validation passes 324 forced-bounds assertions: selector boundaries, explicit
threshold overrides, workspace queries and actual default solves with an
empty workspace for every BLAS type and N/T/C. Test bodies run outside
ReTestItems. One-minute load during timing was 4.38→3.55.

The combined production TRSM choices pass all nine TRSM item bodies (303,483
assertions) with bounds checks forced on, including allocation analysis. The
protected-memory child passes 69,728 assertions. These are local checks on the
combined tree, separate from each candidate's timing-process validation.
