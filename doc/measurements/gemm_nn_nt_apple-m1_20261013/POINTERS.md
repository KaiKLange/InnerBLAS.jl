# NN column-pointer experiment on Apple M1

This experiment keeps the physical NN layouts fixed and changes how B column
addresses are represented. `pointers.jl` compares the current step loop with
precomputed column pointers indexed by the reduction index, and with column
pointers advanced after each unrolled group. A loads and the arithmetic order
are shared with the repository's tile helpers. All stores use the same helper.
The candidate is confined to the measurement script.

## Tile measurements

The two real BLAS types use 64-byte vectors with either R=1, NR=6, KU=1 or
R=2, NR=3, KU=2. Reduction depths are 1, 3, 8, 31, 64 and 127. B has zero or
one padding element per physical column. StableRNG seed 918 supplies inputs.
Each of the 48 cases checks three implementations against Reference bitwise
and checks zero warm allocation behind a specialized function barrier.

Six sets of 15-ms Chairmarks trials alternate baseline/indexed/advancing and
the reverse order. Each trial contributes its median sample time; ratios are
paired by set. The table summarizes the six cases with depths 31, 64 and 127
and both paddings. Ratios below one favor the candidate.

| Type | Tile | Indexed/baseline range | Advancing/baseline range |
|---|---|---:|---:|
| Float32 | default | 1.000–1.032 | 0.996–1.010 |
| Float32 | two_row | 0.930–0.988 | 0.725–0.801 |
| Float64 | default | 1.000–1.003 | 0.998–1.006 |
| Float64 | two_row | 0.937–0.987 | 0.742–0.822 |

Precomputing pointers gives no consistent gain for the default tile. Advancing
pointers improves the two-row configuration at these depths, but that
configuration also changes KU. This comparison does not separate tile-shape
and unroll effects.

## Generated code and attribution

The saved `native-*.s` files inspect `tile!` with the same argument types used
for timing. Their code includes setup and stores; these are not raw inner-loop
measurements. In the Float64 two-row main reduction loop, baseline and
advancing both emit 48 FMAs per two reduction steps. The baseline uses
scalar-lane FMA operands; advancing introduces replicated loads and vector
FMA operands, changes scheduling, and reduces some stack traffic. Counting
the first loop through its backedge gives 87 versus 95 instructions and
14 versus 12 stack-referencing instructions respectively. More instructions
can therefore coincide with a faster measured loop.

The evidence does not support attributing the whole NN/NT gap simply to the
number of address calculations. The source rewrite changes LLVM scheduling,
operand forms and register allocation as well as pointer arithmetic. No
hardware-counter evidence separates their contributions.

## Reproduction and limits

From the repository root:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --project=bench --check-bounds=auto \
  doc/measurements/gemm_nn_nt_apple-m1_20261013/pointers.jl
```

Julia 1.13.0, Apple M1, one thread. System load is recorded in `pointers.toml`;
there is no affinity or thermal control. Generated code and timings apply to
this compiler and target. Results do not establish a benefit on x86, on
complex types, on masked row edges, or on every legal tile.

## Complete products

`products.jl` installs a process-local method only for real, column-panel A
and B with full rows. It calls the advancing-pointer experiment; row masks,
row-panel B (NT), complex types and repository files are unchanged. Each
variant runs the complete-product protocol in `probe.jl`, including reference
and warm-allocation checks. Four fresh processes run baseline, advancing,
advancing, baseline in that order. All 288 product cases pass both-form
bitwise and zero-allocation checks.

For each shape/type/order/padding case, take the median NN or NT trial time
within each process, then divide the mean of the two candidate medians by
the mean of the two baseline medians. The table summarizes those ratios
across 18 cases per type and tile. NT is an unchanged-path control; it is not
used to rescale NN results.

| Tile | Type | NN minimum | NN median | NN maximum | NT control median |
|---|---|---:|---:|---:|---:|
| default | Float32 | 0.935 | 1.005 | 1.077 | 1.000 |
| default | Float64 | 0.979 | 1.006 | 1.013 | 1.001 |
| two-row | Float32 | 0.395 | 0.815 | 1.001 | 0.993 |
| two-row | Float64 | 0.613 | 0.695 | 1.021 | 0.998 |

The two-row configuration shows a promising gain, while the default has no
consistent gain. Individual speedup extremes are not reliable: 11 of the 72
NT control comparisons differ from one by more than 5%, including a ratio of
0.597. The median NT controls stay near one, but that does not remove
per-case interference. Four process sweeps are not a statistically isolated
performance result. No production change is adopted.

Reproduce the full-product comparison from the repository root:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/products.jl baseline b1
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/products.jl advancing a1
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/products.jl advancing a2
julia --startup-file=no --project=bench --check-bounds=auto doc/measurements/gemm_nn_nt_apple-m1_20261013/products.jl baseline b2
```

Each process writes default and two-row records with experiment-source hashes.
The [factorial comparison](FACTORIAL.md) varies KU independently of R/NR
and brackets tile timings with baseline controls. Broader shipped-tile
coverage and stable full-product controls remain requirements for adoption.
The default NN/NT gap remains unexplained by this pointer rewrite. General
adoption also needs masked-edge, complex-path and x86 evidence appropriate to
its dispatch scope.
