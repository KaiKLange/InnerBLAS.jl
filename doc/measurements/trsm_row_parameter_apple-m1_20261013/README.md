# TRSM compilation across row-block parameters on Apple M1

TRSM ignores GEMM's row-load parameter KB. Its unpacked entry passes a
`RegisterTile{W,R,NR,KU}` to a shared driver, omitting KB from that driver's
specialization. Public algorithm values, defaults, workspace requirements and
arithmetic remain unchanged. Small public checked entries and inline forwarding
methods still specialize on concrete Unpacked types.

## Method and reproduction

Apple M1, Julia 1.13.0, one Julia thread, one image-compilation thread and one
OpenBLAS thread. Desktop applications remain active. The source baseline is
`5b1c0ab206dcbf53f44910656c43c6e2d5605e8e` plus the runtime changes captured by
`../gemm_flags_apple-m1_20261013/source.patch` and
`../gemm_row_candidates_apple-m1_20261013/candidates.patch`. Additional local
Tuned docstring edits affect prose only. `driver.patch` applies the shared driver;
the baseline unpacked TRSM file itself matches the commit.

Run each type in a fresh process, from the repository root with bench dependencies
instantiated, on each source version:

```sh
for dtype in Float64 ComplexF64; do
  JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
    julia --startup-file=no --compiled-modules=existing --project=bench \
    doc/measurements/trsm_row_parameter_apple-m1_20261013/probe.jl "$dtype"
done
```

The probe uses a diagonally dominant 17-by-17 A and 17-by-9 B from
MersenneTwister(913), alpha 0.75, and a left, upper, nontransposed, nonunit solve.
The tile is `(32 bytes, 1, 6, 1)`. It first calls KB=1, then KB=2 and KB=4 in
the same process. `Base.invokelatest` separates the algorithm-selecting caller
from the measured entry. Package loading and matrix construction are outside
the timer. Allocated bytes include compilation; these are not warm kernel
allocations. Available package caches are reused without building new ones.

The retained-instance diagnostic counts cached `Core.CodeInstance` entries for
the named functions. It establishes sharing within this probe, not total native
code or package-image size. Runtime character flags infer two real or three
complex operation variants. The expensive left/right routines retain the same
counts across KB even in the baseline; the review's suggestion of whole-kernel
recompilation overstates the TRSM cost.

After observing first calls, the probe compares each result bitwise with
Reference. Warm calls use a function barrier, run-time scalar and flag references,
and reset B before each solve. Reported warm time includes that reset and is the
minimum of seven batches of 200 calls. These single-process samples support a
compilation-scope comparison, not a stable throughput ranking.

## Results

The first KB=1 call still pays for tile compilation: approximately 3.6–3.7 s
and 364 MB for Float64, and 8.4–8.8 s and 799 MB for ComplexF64. No improvement
to this initial cost is claimed.

| Additional call | Before milliseconds | After milliseconds | Before allocated bytes | After allocated bytes |
|---|---:|---:|---:|---:|
| Float64, KB=2 | 39.39 | 29.86 | 2,205,008 | 1,588,384 |
| Float64, KB=4 | 39.56 | 30.00 | 2,205,104 | 1,588,272 |
| ComplexF64, KB=2 | 52.19 | 35.20 | 2,944,992 | 2,097,472 |
| ComplexF64, KB=4 | 48.45 | 38.15 | 2,944,688 | 2,097,568 |

Each additional KB allocates about 28% fewer compilation/setup bytes. The shared
unpacked driver retains two instances for Float64 or three for ComplexF64 across
all three KB settings. Checked entries and inline forwarding methods still grow
with KB; tile routines remain shared in both versions.

All six bitwise probe comparisons pass in each version and every warm case
allocates zero bytes. Float64 warm samples span 0.475–0.490 microseconds before
and 0.464–0.498 after; ComplexF64 spans 1.847–1.857 before and 1.856–1.890 after.
This small variation does not establish a throughput improvement or rule out a
small regression. The change targets repeated compilation of the driver, not
solve throughput.

`warm_compare.jl` isolates the changed driver in one process: it loads the saved
baseline body from `baseline_driver.jl` under a measurement-only name, checks
bitwise equality and zero allocation, then alternates baseline/shared-driver
order for 30 pairs of 500 calls. It omits public argument checks and includes
the same B reset in both paths. Run it with the same Julia options as the probe.
The lower median of the paired after/before ratios is 0.963 for Float64 and
1.002 for ComplexF64 (`warm-paired.tsv`). This comparison finds no material
warm regression for these inputs; it does not establish performance for other
shapes, types or targets.

Local validation passes 3,487 assertions with forced bounds checks: 3,456
bitwise comparisons across all four BLAS types, every side/triangle/operation/
diagonal flag, empty and partial-tile shapes, KB=1/2/4, dense and strided outputs,
and calls with and without workspace; plus 31 allocation and depth checks.
The unchanged-test-body runner is used because the normal local ReTestItems
runner stalls during inference. This is focused validation, not a full suite
or CI result. The raw test summary is in `validation.txt`.

## Disposition

TUNE-9's TRSM driver duplication is mitigated without normalizing public profile
objects or altering their use by GEMM. Eliminating every checked-entry
specialization would require a broader interface change; its measured marginal
cost is small. ComplexF32 edge-aware GEMM row-block selection remains separate
and open.
