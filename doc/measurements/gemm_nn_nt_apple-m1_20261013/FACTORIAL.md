# Tile-shape and unroll interaction on Apple M1

The advancing-column-pointer experiment is tested independently at R=1, NR=6
and R=2, NR=3, each with KU=1 and KU=2. All configurations use 64-byte vectors
and unchanged NN storage. This separates the two parameters that differ
between the portable default and the two-row configuration.

## Bracketed tile measurements

`factorial.jl` uses StableRNG seed 919 and both real BLAS types. Each shape and
unroll checks depths 0 through 6, 31, 64 and 127 with zero and one padding
element per B column. All 320 implementation cases (160 inputs, two methods)
pass bitwise Reference and zero warm-allocation checks.

The 48 longer-depth cases use eight baseline/candidate/baseline sets of
50-ms Chairmarks trials. Baseline labels alternate order between sets. A
trial contributes its median sample time. Each set's candidate ratio is
candidate divided by the mean of its two baseline times; the case statistic
is the median of eight ratios. The control is the median ratio of the two
baseline labels. Baselines bracket every candidate, so a stable control is
a local timing check, not proof of host isolation.

| Type | R × NR | KU | Candidate minimum | Candidate median | Candidate maximum | Baseline control range |
|---|---|---:|---:|---:|---:|---:|
| Float32 | 1 × 6 | 1 | 0.997 | 1.003 | 1.010 | 0.999–1.001 |
| Float32 | 1 × 6 | 2 | 1.072 | 1.076 | 1.076 | 0.999–1.001 |
| Float32 | 2 × 3 | 1 | 1.038 | 1.105 | 1.240 | 1.000–1.001 |
| Float32 | 2 × 3 | 2 | 0.723 | 0.747 | 0.816 | 0.997–1.000 |
| Float64 | 1 × 6 | 1 | 0.997 | 1.000 | 1.006 | 0.999–1.000 |
| Float64 | 1 × 6 | 2 | 1.072 | 1.076 | 1.076 | 0.999–1.000 |
| Float64 | 2 × 3 | 1 | 1.024 | 1.099 | 1.231 | 0.999–1.001 |
| Float64 | 2 × 3 | 2 | 0.742 | 0.769 | 0.820 | 1.000–1.000 |

Each row summarizes six cases: depths 31, 64 and 127 with both paddings.
Advancing pointers improves only the joint R=2, NR=3, KU=2 configuration in
this grid. R=1/KU=2 regresses by about 7–8%; R=2/KU=1 regresses by up to 24%.
The default R=1/KU=1 remains near parity. All baseline-control case medians
are within 0.3% of one. This supports a compiler/tile/unroll interaction,
rather than a general benefit from advancing B pointers. The native-code
limits in [POINTERS.md](POINTERS.md) still apply; the experiment does not
identify a single causal instruction or hardware bottleneck.

## Reproduction

Run from the repository root:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --project=bench --check-bounds=auto \
  doc/measurements/gemm_nn_nt_apple-m1_20261013/factorial.jl
```

The script writes `factorial.toml` with all trials, controls, source hashes,
Julia version, CPU name, thread count and load snapshots. The record uses
Julia 1.13.0 on Apple M1; one-minute load averages are about 2.68 before and
3.01 after. There is no affinity or thermal control and no x86 extrapolation.

## Longer complete-product confirmation

`confirm.jl` checks square orders 64 and 96, one padding element per B column,
and the same four independent R/NR/KU combinations. Alpha is one and beta is
zero; StableRNG seed 920 supplies identical logical inputs to NN and NT. The
process-local candidate method is the same as in `products.jl`: real full-row
column panels use advancing pointers, and NT remains a control.

Four fresh processes run baseline/candidate/candidate/baseline. Each case
uses six alternating NN/NT pairs of 100-ms Chairmarks trials. Materialization,
warmup, bitwise Reference comparisons and allocation checks are outside the
timers. All 64 process/case combinations pass both-form bitwise and zero
warm-allocation checks. The trial median is the per-process statistic; each
reported ratio divides the mean of the two candidate medians by the mean of
the two baseline medians. NT controls are reported separately, without
rescaling NN ratios.

| Type | R × NR | KU | Order | NN candidate/baseline | NT control |
|---|---|---:|---:|---:|---:|
| Float32 | 1 × 6 | 1 | 64 | 1.005 | 1.000 |
| Float32 | 1 × 6 | 1 | 96 | 1.002 | 1.000 |
| Float32 | 1 × 6 | 2 | 64 | 1.042 | 1.000 |
| Float32 | 1 × 6 | 2 | 96 | 1.042 | 1.001 |
| Float32 | 2 × 3 | 1 | 64 | 1.088 | 1.001 |
| Float32 | 2 × 3 | 1 | 96 | 1.057 | 0.999 |
| Float32 | 2 × 3 | 2 | 64 | 0.695 | 1.000 |
| Float32 | 2 × 3 | 2 | 96 | 0.698 | 0.999 |
| Float64 | 1 × 6 | 1 | 64 | 1.006 | 1.001 |
| Float64 | 1 × 6 | 1 | 96 | 1.000 | 1.002 |
| Float64 | 1 × 6 | 2 | 64 | 1.129 | 1.078 |
| Float64 | 1 × 6 | 2 | 96 | 1.120 | 1.068 |
| Float64 | 2 × 3 | 1 | 64 | 1.032 | 1.000 |
| Float64 | 2 × 3 | 1 | 96 | 1.023 | 1.000 |
| Float64 | 2 × 3 | 2 | 64 | 0.661 | 0.997 |
| Float64 | 2 × 3 | 2 | 96 | 0.663 | 1.006 |

The joint R=2/NR=3/KU=2 case takes 0.695–0.698 of baseline time for Float32
and 0.661–0.663 for Float64. Its NT controls are within 0.7% of one. The
portable default stays near parity, and the other parameter combinations
regress. Float64 R=1/KU=2 has NT drift of about 7–8%, so its NN regression
magnitude is uncertain; the bracketed tile experiment independently shows
that configuration regressing.

These results reject a general advancing-pointer rewrite. They establish a
narrow M1 opportunity for this explicit tile/unroll combination, not a benefit
for shipped default calls or for all legal configurations. No production
method or default is changed. GEMM-7 remains open for the default NN/NT gap;
The [broadcast scheduling comparison](BROADCASTS.md) examines preload and
row-first schedules while retaining indexed pointers. Adoption of the narrow candidate
requires evidence for its intended profiles, row edges, scalar cases,
compilation cost and relevant x86 targets.

Reproduce the complete-product confirmation from the repository root:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm.jl baseline b1
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm.jl advancing a1
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm.jl advancing a2
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/confirm.jl baseline b2
```

The four `confirm-*.toml` records retain every paired trial, load snapshots,
thread count, CPU name, Julia version and source hashes. Measurements are
serial on a shared host, with no affinity or thermal control. No full-suite
or cross-target validation is claimed.
