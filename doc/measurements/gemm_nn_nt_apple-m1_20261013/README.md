# Unpacked NN and NT products on Apple M1

GEMM-7 concerns the cost of the broadcast operand's layout. These measurements
compare identical logical products with B stored by columns (NN) or physically
transposed before timing (NT). They measure the current unpacked paths; they
do not attribute a speed difference to address arithmetic alone.

## Protocol

Julia 1.13.0 on Apple M1, one Julia thread, automatic bounds checks. StableRNG
seed 917 supplies Float32 and Float64 inputs at square orders 8, 17, 24, 31,
32, 48, 65, 96 and 128. Alpha is one and beta is zero. Each form overwrites
its own output. Materialization, compilation and reference checks are outside
timing. Both B layouts are unit-stride views, with either zero or one padding
element per physical column.

The portable default's unpacked algorithm has a 64-byte vector, one row vector,
six columns and KU=1. The second configuration has the same vector width, two
row vectors, three columns and KU=2. It changes both tile shape and unroll;
this comparison cannot isolate either parameter by itself. Exact algorithm
types and source hashes are stored in each record.

Each case has six pairs of 25-ms Chairmarks trials, alternating NN-first and
NT-first order. Each trial contributes its median sample time. The reported
case statistic is the median of the six NN/NT ratios. No transpose cost is
included: this is a comparison of already available operand layouts, not a
claim that copying B pays for itself.

All 72 cases pass bitwise comparisons of both forms against Reference and
zero warm-allocation checks for each form. No production kernel is changed.
This is a focused benchmark check, not a full test-suite run.

## Results

Ratios greater than one mean NN is slower. Ranges are across the nine matrix
orders; the median column summarizes their case ratios, not pooled samples.

| Tile | Type | B padding | Minimum ratio | Median ratio | Maximum ratio |
|---|---|---:|---:|---:|---:|
| default | Float32 | 0 | 1.018 | 1.127 | 1.149 |
| default | Float32 | 1 | 1.017 | 1.127 | 1.149 |
| default | Float64 | 0 | 1.078 | 1.134 | 1.153 |
| default | Float64 | 1 | 1.077 | 1.140 | 1.152 |
| two-row | Float32 | 0 | 0.931 | 1.229 | 1.449 |
| two-row | Float32 | 1 | 0.932 | 1.239 | 1.447 |
| two-row | Float64 | 0 | 0.985 | 1.344 | 1.563 |
| two-row | Float64 | 1 | 0.982 | 1.396 | 1.565 |

The default Float64 gap is about 8–15% across these orders. The two-row
configuration has larger gaps for full tiles, reaching about 56%, while some
small Float32 cases favor NN. One-element B padding does not remove the gap.
This argues against a simple power-of-two leading-dimension explanation for
these cases; it does not distinguish address-generation instructions from
load scheduling or cache behavior.

The host is shared and not affinity- or thermally controlled. The recorded
one-minute system load falls from about 4.25 to 3.67 across the sweeps; these
readings include compilation and other work and cannot identify interference
during a particular trial. Alternating trials reduces order bias but is not
an isolation guarantee. No x86 timing or universal speedup is inferred.

## Reproduction and related experiments

From the repository root, with the benchmark environment instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --project=bench --check-bounds=auto \
  doc/measurements/gemm_nn_nt_apple-m1_20261013/probe.jl default two-row
```

The command writes `default.toml` and `two-row.toml` beside the script.
Records contain every paired trial, load snapshots, source hashes, CPU name,
Julia version and thread count. They contain no hostname. CPU name identifies
the host, not a proven active multi-target package-image variant.

GEMM-7 remains open. The [column-pointer experiment](POINTERS.md) preserves
NN storage and compares indexed and advancing pointers. It finds no consistent
default-tile gain and a promising two-row gain, with generated-code and timing
limitations documented separately. The [factorial comparison](FACTORIAL.md) separates tile shape from unroll
width: the gain requires the joint two-row/KU=2 configuration in its grid.
A general pointer rewrite regresses other configurations.

The [broadcast scheduling comparison](BROADCASTS.md) keeps indexed pointers.
Preloading B does not help; updating one A row vector across all tile columns
reduces stack traffic and improves the sampled two-row products. Full-product
NN ratios are 0.618–0.655 at KU=1 and 0.853–0.927 at KU=2, with unchanged NT
controls within 0.3%. The one-row default stays near parity in the tile probe.
The [direct comparison](CANDIDATES.md) favors row-first at KU=1 and advancing
pointers at KU=2, with 146,520 bounds-checked edge/scalar cases and modest
additional compilation allocations. Some timing controls drift; intended-profile
and x86 evidence remain necessary before adoption.
