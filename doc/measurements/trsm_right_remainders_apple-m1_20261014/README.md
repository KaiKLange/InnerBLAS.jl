# Right-side TRSM remainder groups on Apple M1

Float64, Float32 tiles other than NR=3, and complex tiles of at most three
columns use exact-width final groups. Float32 NR=3 and wider complex tiles
retain single-column tails: grouped candidates have inconsistent gains for
the former and regress some six-column complex cases.
Backward substitutions keep their negative-stride panels. Each output's
arithmetic order and algorithm parameters are unchanged.

## Method

StableRNG seed 934 supplies four BLAS types, 7/64 rows, orders 5/6/11/12/65,
N/T/C, lower nonunit triangles with diagonal 2n+2 and alpha=0.75. Each case
uses both the default three-column right tile and a six-column tile with the
same W/R/KU. Every process checks 240 calls bitwise against Reference and
checks zero warm allocation. Four 20-ms Chairmarks trials per case record
median sample times; each call includes resetting B. Bounds are automatic.

`baseline.toml` uses single-column tails; `grouped.toml` uses exact-width tails
for every type; `selected.toml` retains single-column tails for complex NR>3 using a helper.
`direct.toml` puts the selection directly in the driver; `confirmation.toml`
also retains Float32 NR=3 tails and repeats 48 real cases.
Patch files describe each variant relative to baseline. Times are compared
across fresh processes, not paired simultaneous trials.

The unrestricted candidate's remainder median ratios are 0.83–0.91 for the
real default tiles and 0.97 for complex default tiles. Six-column complex
cases have maxima 1.30 (ComplexF32) and 1.23 (ComplexF64), motivating their
retained tail strategy. Full-group controls shift too, so these comparisons
do not isolate register pressure or establish a universal speedup.

CPU/Julia identity, load snapshots, hashes and every trial are in the records.
There is no affinity, thermal control or x86 timing. No benchmark ran alongside
local tests or separate compilation. CPU name describes the host, not an
identified image variant. No hostname is collected.

## Reproduction

From the repository root with benchmark dependencies instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/trsm_right_remainders_apple-m1_20261014/probe.jl selected-repeat
```

The label selects the output file, not the implementation. Preserve records
before rerunning. Reverse `final.patch` in a separate checkout for baseline;
apply `grouped.patch` there for the unrestricted variant. Verify source hashes.

## Selected ratios

| Type | NR | Tail min | Median | Max | Full-group controls |
|---|---:|---:|---:|---:|---|
| Float32 | 3 | 0.926 | 1.010 | 1.449 | 0.978–1.022 |
| Float32 | 6 | 0.562 | 0.875 | 1.031 | 0.978–1.026 |
| Float64 | 3 | 0.591 | 0.828 | 0.971 | 0.987–1.010 |
| Float64 | 6 | 0.634 | 0.870 | 0.995 | 0.983–1.006 |
| ComplexF32 | 3 | 0.901 | 0.967 | 1.000 | 0.946–1.052 |
| ComplexF32 | 6 | 0.984 | 1.001 | 1.082 | 0.937–1.105 |
| ComplexF64 | 3 | 0.847 | 0.982 | 1.002 | 0.900–1.000 |
| ComplexF64 | 6 | 0.943 | 1.000 | 1.004 | 0.973–1.001 |

The direct variant has a disturbed Float64 NR=6, 7-by-65 T case: its four
trial medians are 3.32/3.42/11.08/11.21 microseconds, versus about 3.83 for
baseline. The aggregate ratio 1.89 is not treated as a stable regression or
hidden from the table. Float32 NR=3 gains change across helper placements;
the production choice retains its original single-column strategy. This is
a conservative measured exception, not an assertion of a hardware cause.

## Focused confirmation

The final strategy's 48-case real confirmation passes bitwise and zero warm
allocation checks. Remainder min/median/max ratios are 0.997/1.002/1.030 for
retained Float32 NR=3, 0.569/0.867/0.978 for Float32 NR=6,
0.859/0.930/1.005 for Float64 NR=3, and 0.651/0.898/0.962 for Float64 NR=6.
The earlier disturbed Float64 case does not recur in this confirmation.
`confirm.jl` reproduces that subset with the same flags as `probe.jl`.

The final strategy passes 32,640 forced-bounds assertions over both sides
and all triangle/transpose/diagonal flags in dedicated packed and right
remainder tests. Tests evaluate unchanged bodies outside ReTestItems. The
unrestricted candidate also passed allocation analysis; final warm allocation
checks are in the timing records.

The combined production TRSM choices pass all nine TRSM item bodies (303,483
assertions) with bounds checks forced on, including allocation analysis. The
protected-memory child passes 69,728 assertions. These are local checks on the
combined tree, separate from each candidate's timing-process validation.
