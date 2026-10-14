# Broadcast scheduling on Apple M1

This GEMM-7 experiment keeps NN storage, scalar arithmetic and vector width
unchanged. It compares the repository step loop with two source schedules:
preload every B broadcast before the FMAs, or update one A row vector across
all tile columns before loading the next row vector. The row-first schedule
is statically generated for R; it does not add a run-time row-selection loop.

## Tile checks and timing

The two real BLAS types use 64-byte vectors with R=1/NR=6 or R=2/NR=3,
each at KU=1 and KU=2. StableRNG seed 921 supplies inputs at depths 0, 1, 3,
64 and 127. All 120 implementation cases pass bitwise Reference and zero
warm-allocation checks. Baseline and candidates use the same array/panel
setup and store helper within matched non-inlined wrappers.

The 16 longer-depth cases use eight sets of 40-ms Chairmarks trials,
alternating baseline/preload/row-first and the reverse order. Each trial
contributes its median sample time; each case reports the median paired
candidate/baseline ratio. Ratios below one favor the candidate.

| Type | R × NR | KU | Depth | Preload ratio | Row-first ratio |
|---|---|---:|---:|---:|---:|
| Float32 | 1 × 6 | 1 | 64 | 1.379 | 0.998 |
| Float32 | 1 × 6 | 1 | 127 | 1.437 | 1.001 |
| Float32 | 1 × 6 | 2 | 64 | 1.369 | 0.997 |
| Float32 | 1 × 6 | 2 | 127 | 1.423 | 1.002 |
| Float32 | 2 × 3 | 1 | 64 | 1.007 | 0.657 |
| Float32 | 2 × 3 | 1 | 127 | 1.005 | 0.614 |
| Float32 | 2 × 3 | 2 | 64 | 1.059 | 0.819 |
| Float32 | 2 × 3 | 2 | 127 | 1.059 | 0.870 |
| Float64 | 1 × 6 | 1 | 64 | 1.355 | 0.997 |
| Float64 | 1 × 6 | 1 | 127 | 1.428 | 1.003 |
| Float64 | 1 × 6 | 2 | 64 | 1.356 | 0.997 |
| Float64 | 1 × 6 | 2 | 127 | 1.417 | 1.000 |
| Float64 | 2 × 3 | 1 | 64 | 1.007 | 0.660 |
| Float64 | 2 × 3 | 1 | 127 | 1.005 | 0.614 |
| Float64 | 2 × 3 | 2 | 64 | 1.014 | 0.648 |
| Float64 | 2 × 3 | 2 | 127 | 1.016 | 0.673 |

Preloading does not improve these cases and materially regresses the default.
The row-first schedule is near parity for one row vector and improves the
two-row cases. Neither schedule resolves the default NN/NT gap.

## Native-code evidence

The `broadcast-*.s` files inspect the exact wrapper argument types used for
timing. The following counts cover the first inner reduction loop through
its backedge for Float64, excluding setup and stores:

| R | KU | Schedule | FMAs | Instructions | Stack-referencing instructions |
|---:|---:|---|---:|---:|---:|
| 1 | 1 | baseline | 24 | 37 | 0 |
| 1 | 1 | preload | 24 | 59 | 2 |
| 1 | 1 | row-first | 24 | 37 | 0 |
| 2 | 1 | baseline | 24 | 38 | 2 |
| 2 | 1 | preload | 24 | 38 | 2 |
| 2 | 1 | row-first | 24 | 36 | 0 |
| 2 | 2 | baseline | 48 | 103 | 15 |
| 2 | 2 | preload | 48 | 109 | 20 |
| 2 | 2 | row-first | 48 | 74 | 3 |

Reducing the number of simultaneously live A vectors is consistent with the
row-first spill reduction. Preloading B extends broadcast lifetimes and adds
stack traffic in the default tile. These observations are compiler/target
specific; instruction counts alone do not establish a hardware bottleneck.
They do not force a particular load or FMA instruction, so the probe tests
portable source scheduling rather than an isolated ISA instruction's latency.

## Complete-product confirmation

Four fresh processes run baseline, row-first, row-first and baseline in that
order. Each uses R=2/NR=3, KU=1 or 2, Float32 or Float64, orders 64 and 96,
and one-element padding of B's leading dimension. NN and NT compute the
same logical product. Only the real, complete-row NN accumulation method is
overridden in candidate processes; NT is an unchanged timing control.
All 32 process/case combinations pass bitwise Reference and zero warm-allocation
checks, with alpha=1 and beta=0.

Each process records six alternating NN/NT pairs of 100-ms trials. For each
case, the ratio is the mean of the two candidate process medians divided by
the mean of the two baseline process medians.

| Type | KU | Order | NN row-first/baseline | NT control ratio |
|---|---:|---:|---:|---:|
| Float32 | 1 | 64 | 0.655 | 1.000 |
| Float32 | 1 | 96 | 0.627 | 1.001 |
| Float32 | 2 | 64 | 0.892 | 1.001 |
| Float32 | 2 | 96 | 0.927 | 1.001 |
| Float64 | 1 | 64 | 0.650 | 0.998 |
| Float64 | 1 | 96 | 0.618 | 1.000 |
| Float64 | 2 | 64 | 0.853 | 1.002 |
| Float64 | 2 | 96 | 0.886 | 1.000 |

Row-first scheduling improves all sampled two-row products, most strongly at
KU=1. KU=2 gains are smaller in full products than in the tile probe. NT
controls stay within 0.3% and the two NN baseline process medians within
0.8%. One-minute load averages span about 2.7–5.9 across process snapshots;
these controls bound observed timing drift, not interference during every
trial. No hardware counters or affinity control establish a causal mechanism.

This is a candidate for explicit two-row profiles. The default one-row tile
has no measured scheduling gain. The [candidate comparison](CANDIDATES.md) directly compares row-first and
advancing-pointer schedules, checks partial rows and nontrivial scalars, and
records first-call costs. Adoption still requires intended-profile coverage
and relevant x86 evidence.
The default NN/NT gap remains open.

## Reproduction and scope

From the repository root:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/gemm_nn_nt_apple-m1_20261013/broadcasts.jl
```

The script writes `broadcasts.toml` and 24 native listings. The record includes
source hashes, every trial, Julia version, CPU name, thread count and load
snapshots. Julia 1.13.0, Apple M1, one thread. The shared host has no affinity
or thermal control. No complex, masked-row or x86 benefit is claimed, and no
production kernel is changed by this probe.

Reproduce the complete products in separate processes after the tile probe:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm_schedule.jl baseline b1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm_schedule.jl rowfirst a1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm_schedule.jl rowfirst a2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm_schedule.jl baseline b2
```

The four `schedule-*.toml` records retain every trial, environment snapshots
and source hashes. The override exists only in each candidate process.
