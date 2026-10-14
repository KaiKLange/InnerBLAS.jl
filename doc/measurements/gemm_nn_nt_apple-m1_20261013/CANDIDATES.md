# Two-row NN candidates on Apple M1

This GEMM-7 comparison measures the production accumulation loop, row-first
scheduling with indexed pointers, and advancing B-column pointers. Each
candidate overrides only real NN complete-row accumulation in its own process.
Partial row tiles retain the production masked path. No production source or
profile default is changed.

## Bounds-checked validation

Each variant passes 48,840 cases with bounds checks forced on, for 146,520
process/case combinations. StableRNG seed 922 supplies Float32 and Float64
inputs for R=2/NR=3, KU=1 and KU=2, with 64-byte vectors. Rows range from
zero through three full row tiles plus one; columns range from zero through
10; reduction depths are 0, 1, 3, 7 and 65.

B has one padding element per column. C is an interior view with sentinel
rows and columns. Every case checks bitwise equality with Reference, unchanged
output sentinels and zero warm allocations. Scalars cover alpha=1/beta=0,
alpha=-0.7/beta=0.3 and alpha=0/beta=-0.4, converted to the element type.
Beta-zero outputs start filled with NaNs. Sentinel checks detect writes outside
C, not reads outside operands; this experiment does not use guard pages.

The overrides accept complete-row real panels only. These results validate
interaction with the existing edge fallback, not a new masked implementation.
Complex, mixed-type, packed and triangular drivers are outside this grid.

## Timing protocol

Six fresh processes run baseline, row-first, advancing, advancing, row-first
and baseline. Each uses both real types, KU=1 and KU=2, square orders 64 and
96, and one-element padding of B's leading dimension. NN and NT use identical
logical operands; NT is an unchanged control. StableRNG seed 923 supplies
inputs. Every process/case checks bitwise Reference equality and zero warm
allocations for both forms before timing.

Each case has six alternating NN/NT pairs of 80-ms Chairmarks trials. Each
trial contributes its median sample time. Reported ratios divide the mean
of the two candidate process medians by the mean of the two baseline process
medians. These are cross-process comparisons on a shared host, without
hardware counters, affinity or thermal control.

## Timing results

All 48 timed process/case combinations pass their NN/NT bitwise and warm
allocation checks. Ratios below one favor the candidate.

| Type | KU | Order | Row-first NN | Advancing NN | Row-first NT control | Advancing NT control |
|---|---:|---:|---:|---:|---:|---:|
| Float32 | 1 | 64 | 0.658 | 1.085 | 1.007 | 0.996 |
| Float32 | 1 | 96 | 0.672 | 1.128 | 1.030 | 1.062 |
| Float32 | 2 | 64 | 0.899 | 0.696 | 1.005 | 1.002 |
| Float32 | 2 | 96 | 0.932 | 0.700 | 1.001 | 1.066 |
| Float64 | 1 | 64 | 0.652 | 1.029 | 0.994 | 0.992 |
| Float64 | 1 | 96 | 0.619 | 1.021 | 0.997 | 0.996 |
| Float64 | 2 | 64 | 0.853 | 0.661 | 0.999 | 1.001 |
| Float64 | 2 | 96 | 0.886 | 0.661 | 1.000 | 1.001 |

Row-first is faster at KU=1; advancing pointers are faster at KU=2 in both
real types. This rejects a single preferred source schedule for all two-row
tiles. The two baseline NN medians agree within 0.5%. However, Float32 order-96
NT controls drift by 3.0% for row-first KU=1 and 6.2–6.6% for advancing. Treat
those rows as disturbed: they support no precise speedup magnitude. Other NT
controls stay within 0.8%. One-minute load snapshots span 3.0–4.2 and cannot
locate interference within a trial. The clean order-64 cases and the
[separate row-first confirmation](BROADCASTS.md) support the same conditional
ranking; no ratio here establishes universal performance.

## First-call scope

Each case records elapsed time, compile time, recompile time and allocated
bytes from `@timed` around its first NN call. Within a process, the order-64
case precedes order 96 for each type/KU combination. Order 96 therefore serves
as a warm specialization check. Costs can share compiled helpers across types
and algorithms; they are not independent cold-profile measurements.

Imports and compilation of the measurement driver are outside these intervals.
`--compiled-modules=existing` avoids rebuilding package images. The bytes
include compilation and do not describe steady-state kernel allocation.
These observations cannot predict package-image size or user-visible startup
cost after a normal package precompile workload.

### Observed first calls

These ranges cover the two process observations at order 64. MB denotes
1,000,000 allocated bytes, averaged across the two processes.

| Type | KU | Baseline seconds | Baseline MB | Row-first seconds | Row-first MB | Advancing seconds | Advancing MB |
|---|---:|---:|---:|---:|---:|---:|---:|
| Float32 | 1 | 1.31–1.34 | 14.18 | 1.36–1.46 | 14.30 | 1.33–1.84 | 14.46 |
| Float32 | 2 | 2.15–2.60 | 252.76 | 2.13–2.28 | 257.15 | 2.23–2.29 | 260.13 |
| Float64 | 1 | 2.75–3.28 | 463.10 | 3.26–3.46 | 475.96 | 3.32–4.01 | 472.71 |
| Float64 | 2 | 1.51–1.66 | 186.18 | 1.69–1.96 | 190.58 | 1.65–2.46 | 193.61 |

Compiler allocation totals for each specialization vary by less than 0.03%
between processes. Row-first uses about 0.9–2.8% more bytes than baseline;
advancing uses about 2.0–4.0% more. First-call elapsed time is almost entirely
reported compilation time, but its variation is too large to resolve small
candidate differences. All order-96 calls report zero compilation time and
zero allocated bytes. No package-image size claim follows from these counts.

## Decision and remaining work

Keep production methods and defaults unchanged. The real two-row candidate
has local correctness evidence for the tested row/column edges and scalars,
and its additional compilation allocations are modest. Selection still needs
measurements for intended profiles and relevant x86 targets; do not infer a
profile-wide or packed-driver gain from these NN unpacked products. The
portable one-row default's NN/NT gap remains a separate unresolved question.
GEMM-5 also remains open for normal precompiled profile startup and image cost.

## Reproduction

From the repository root with the benchmark environment instantiated, using
Julia 1.13.0:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
script=doc/measurements/gemm_nn_nt_apple-m1_20261013/candidates.jl
for variant in baseline rowfirst advancing; do
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=yes "$script" "$variant" validate "$variant-check"
done
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" baseline time b1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" rowfirst time r1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" advancing time a1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" advancing time a2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" rowfirst time r2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" baseline time b2
```

The nine `candidate-*.toml` records retain checks or trials, source hashes,
Julia version, CPU name, thread count, bounds mode and before/after load
snapshots. CPU name describes the host, not a proven active package-image
variant. Records contain no hostname.
