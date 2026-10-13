# ComplexF32 row blocks and edge tiles on Apple M1

ComplexF32 row-block choices affect edge tiles even when the full tile uses
scalar loads. This sweep compares KB=2 and KB=8 for all six supplied complex
tiles. It measures the current tile timer, two smaller edge tiles, and real
`transpose(A)*B` calls. A second fresh process reverses candidate construction
and timing order.

The evidence does not support replacing full-tile timing with a single smaller
tile: that proxy can select the slower setting for an actual product. The tuner,
profile tables and kernels remain unchanged. TUNE-9's ComplexF32 selection
problem remains open with measured constraints on a replacement.

## Environment and reproduction

Apple M1, Julia 1.13.0, one Julia thread, one image-compilation thread and one
OpenBLAS thread. Runs are serial, with desktop applications active. Ratios are
local paired measurements; no result is inferred for x86 or another AArch64 CPU.

The runtime source is `5b1c0ab206dcbf53f44910656c43c6e2d5605e8e` plus the changes
captured by these existing records, applied in order:

- `../gemm_flags_apple-m1_20261013/source.patch`
- `../gemm_row_candidates_apple-m1_20261013/candidates.patch`
- `../trsm_row_parameter_apple-m1_20261013/driver.patch`

Additional local Tuned docstring edits affect prose only. `source.sha256` records
the measured tuning and GEMM source files. Run from the repository root with the
bench dependencies instantiated:

```sh
JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  doc/measurements/complexf32_edges_apple-m1_20261013/sweep.jl > sweep.tsv
JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  doc/measurements/complexf32_edges_apple-m1_20261013/sweep.jl reverse > reverse.tsv
```

The tracked raw files are in this directory. `summarize.py` reads those files
and writes `summary.tsv` using only Python's standard library. Each summary
entry is the median ratio from three passes in the corresponding process.

## Measurement boundary

Tile tuples are `(real-component vector bytes, R, NR, KU)`. For ComplexF32,
W is the byte count divided by four. Each full tile is compared with
`(min(bytes,32),1,NR,KU)` (eight-row edge) and `(16,1,NR,KU)` (four-row edge).
The existing `TileCase` supplies deterministic panel data and calibrates each
case to about 0.2 ms. Each pass takes the best of nine interleaved rounds.
Times are seconds per multiply-add, as in `measure_gemm_profile`.

The public-product cases use random ComplexF32 matrices from Xoshiro(932),
real alpha 0.75 and beta zero, with a NaN-filled initial output. Each candidate
receives the same values. Shapes cover full tiles, one-vector and smaller row
edges, a full tile followed by an edge, partial column groups and one-column
products. Inner dimensions are 17 and 256. Each pass takes the minimum of nine
interleaved batches; batch size is calibrated to about 0.2 ms, between 5 and
1,000 calls. Setup, compilation and validation are outside the timer. The
wrapper entry is used so unrelated operation pairs need not compile.

There are 18 microbenchmark cases and 64 product shapes per process. Each product
shape checks both KB settings for bitwise equality with Reference and zero warm
allocation before timing. Both fresh-process sweeps complete successfully:
128 product cases per process, each passing both checks. These are benchmark
checks, not a full test-suite run.

## Results

Ratios below are KB=8 time divided by KB=2 time. Values below one favor KB=8.
Ranges span the two process medians, with candidate order reversed in the second.

| Full tile | Full-tile ratio | Eight-row edge ratio | Four-row edge ratio |
|---|---:|---:|---:|
| (64,2,6,1) | 0.999–1.000 | 0.901–0.903 | 0.988 |
| (64,1,12,1) | 1.000 | 0.890–0.891 | 1.399 |
| (64,1,8,1) | 1.000 | 0.905–0.906 | 0.977 |
| (32,2,4,1) | 1.000 | 1.155 | 0.988–0.991 |

These four full tiles use scalar row loads. Their smaller tiles expose
substantial differences, including opposite preferences at different edge
widths for the 12-column tile. The two AVX2 tiles already support block loads
in their full tile: (32,1,6,1) favors KB=8 at about 0.901–0.903, while
(32,1,4,1) favors KB=2 at about 1.155–1.156.

Selected actual products:

| Tile | (m,n,k) | KB=8 / KB=2 |
|---|---|---:|
| (64,2,6,1) | (15,6,256) | 0.944–0.945 |
| (64,2,6,1) | (15,1,17) | 1.137–1.141 |
| (64,1,12,1) | (15,12,256) | 1.027–1.028 |
| (64,1,8,1) | (15,8,256) | 1.017–1.018 |
| (32,2,4,1) | (8,4,256) | 1.131 |

The eight-row microbenchmark predicts the wrong preference for the 12-column
and eight-column product examples. For the six-column tile, depth and shape
also matter: KB=8 reduces the longer product's time about 5.5%, but takes about
14% longer for the short one-column product.

The proxy and real product differ in several ways: `TileCase` supplies B as a
row panel and alpha=1, whereas the transposed-A public product reads B as a
column panel and this sweep uses alpha=0.75. Actual row edges can execute several
smaller tiles. These are possible contributors, not isolated explanations;
this sweep does not attribute each timing difference to one cause.

## Decision and next experiment

Do not canonicalize ComplexF32 KB based on its full tile, and do not substitute
only an eight-row TileCase in the chooser. Both approaches discard relevant
behavior. Full-tile timing still cannot rank KB for the four fallback tiles,
so their selected KB can depend on timing noise.

A replacement should measure actual transposed-A products with full and partial
rows, narrow and full column groups, and short and cache-block depths. The
score needs an explicit workload weighting, ideally supplied by the caller;
there is no uniform winner in this sweep. Compare proposed scores on held-out
shapes and measure added setup compilation before changing the default chooser.
Conjugated products, rank-k calls, other scalar kinds, alignment and non-unit
strides remain outside this record.
