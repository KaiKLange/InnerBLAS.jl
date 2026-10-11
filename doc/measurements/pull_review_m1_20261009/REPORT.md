# Pull review and M1 measurements, 9 October 2026

## Revision and review

`main` was fast-forwarded from `fbe67a831054a2cb14a86bf1474f8f239dea8cd1`
to `203d1c70f087187792b2ab4799bb6a57da83e387` (10 commits).
The review covers the changed GEMM tile loads, transposed stores, row and
column remainders, shared SYRK/HERK and TRSM paths, packing thresholds,
measurement scripts, tests, and documentation.

No new actionable correctness defects were found in this range. The four
comments from the earlier review are resolved: nested `Sided`/`Tuned`
dispatch, the benchmark's blocked unpacked fallback, obsolete `trsm_packs`
calls, and host-dependent profile selection when scoring archived data.

The M1 measurements identify two performance findings and one narrower
threshold tradeoff. The comments below use broad-sweep results; the completed
focused repeat is recorded in the results section.

### P2: Keep a faster row-load path for default ComplexF64 transposed products

At `src/level3/gemm/tile.jl:329–335`, default ComplexF64 tiles (`W=4`,
`R=1`, `NR=6`) select the new register-transposed block loads. On this M1,
`gemm!('C','N',...)` at `(m,n,k)=(96,96,96)` rises from 283.833 to
388.083 microseconds, a 36.7% increase, and `(32,24,96)` rises from
23.5625 to 32.125 microseconds. These shapes contain full tiles, so row and
column remainders do not explain the regression. OpenBLAS, the workspace
path, and the NEON profile remain essentially unchanged for the square
case; NEON's `R=2` takes the old step path through the guard. The same shared
load path slows default HERK with conjugate-transposed A, `n=5,k=96`,
from 1.3645 to 2.000 microseconds. Keep the step path available for the
affected algorithm configuration, or adjust the block implementation after
measuring it on M1. Register pressure is a possible cause, but was not
verified in assembly.

### P2: Preserve full-vector work in the NEON complex row remainder

At `src/level3/gemm/unpacked.jl:312–314`, the combined remainder handles
NEON ComplexF32's `W=8,R=2` rows with one masked tile. For
`gemm!('N','N',...)` at `(9,24,96)`, time rises from 7.125 to 10.500
microseconds, a 47.4% increase, while OpenBLAS and the default profile
change by less than 1%. `(12,8,96)` rises from 2.541 to 3.667
microseconds. The full 16-row tile is unchanged. The previous path used an
unmasked full vector followed by a smaller masked remainder; the combined
path masks the first full vector as well. Retain unmasked loads and stores
for complete vectors within a partial tile, or retain the previous split
for the affected profile.

### P3: Retain early packing for short Float64 products with both operands transposed

At `src/tuning.jl:252`, increasing the minimum number of rows of C to 16 sends
15-row products to the unpacked path despite a supplied workspace. For
`(15,262,3)`, the workspace call rises from 2.875 to 3.9165 microseconds
(36.2%); `(15,505,3)` is 35.1% slower. OpenBLAS remains within 1%, and
the broad sweep's unpacked path improves for the first shape, isolating the
selection change from a slower kernel. Preserve early packing for rows 8
through 15 when the inner dimension is very short, or state this as a
deliberate policy tradeoff. This is a local loss rather than proof that the
threshold is worse overall: the committed Xeon measurements document an
aggregate gain. A dedicated M1 threshold sweep would be needed to judge the
overall policy.

The bounds-checked probe in `correctness.jl` passed 96 cases on the current
revision. It compares with `Reference()` exactly, exercises unusual real and
complex tiles, transposition and conjugation, offset views with reversed
column strides, zero and nonzero beta, and guard regions around the output.

## Measurement method

`run.sh` creates source snapshots of both revisions and builds their package
images with `JULIA_IMAGE_THREADS=1`. Each timing process checks that the loaded
image has one partition. Process order is before, after, after, before. Each
process makes two timing rounds, reversing the order of algorithms between
rounds. The second pass reverses the seeded case order.

The sweep has 268 cases across Float32, Float64, ComplexF32, and ComplexF64:
GEMM, SYRK/HERK, and left and right TRSM. It includes row remainders, small
triangles, transposed operands, inner dimensions above the 256-step block
edge, and cases affected by changed packing thresholds. Each case measures:

- The default algorithm without a workspace.
- The default algorithm with a workspace, allowing `BySize` to select packing.
- The named `:neon` profile without a workspace.
- Single-threaded OpenBLAS as a reference and timing control.
- The default packed algorithm, forced with a workspace.

Random inputs are reproducible. Every process compares all variants with
OpenBLAS before timing and checks that the four InnerBLAS variants give
identical bits. GEMM uses a NaN-filled output and beta zero. Output restoration
is outside the measured expression. Short calls are batched, and each timing
round uses Chairmarks for 0.012 seconds. The summary uses the median of four
per-round minima for each revision and reports after/before ratios, where
less than one is faster. Allocation observations come from the timed calls;
they do not replace the package's AllocCheck tests.

Bitwise comparisons are between algorithms within a revision, not between
revisions. Timings use real alpha and beta zero for GEMM and SYRK/HERK, and
the lower triangle for SYRK/HERK. Complex scalar stores and upper-triangle
performance are outside this sweep. The default and NEON real GEMM tiles have
one vector of rows, so GEMM's multi-vector row remainder is timed only through
the NEON complex profile; the correctness probe also covers real multi-vector
tiles.

The run uses Julia 1.13.0, one Julia thread, and one OpenBLAS thread on an
Apple M1 with 8 GB of memory and macOS 14.4.1. The laptop is on battery with
Low Power Mode enabled. It is an active desktop with substantial swap use
and no CPU affinity. These measurements describe this operating state;
they are not peak-performance claims or a full calibration of M1 thresholds.
`environment.json` and the per-process TOML files record the environment,
settings, hashes, and algorithm parameters.

## Results

The broad sweep completed 10,720 timing rows, with no failed numerical
comparisons. Geometric means over the selected cases are:

| Kernel | Cases | Default, no workspace | Default, workspace | NEON, no workspace | OpenBLAS control |
|---|---:|---:|---:|---:|---:|
| GEMM | 187 | 1.040 | 0.989 | 1.023 | 1.005 |
| SYRK/HERK | 49 | 1.066 | 0.987 | 1.059 | 1.026 |
| TRSM | 32 | 1.049 | 1.044 | 1.033 | 1.018 |

These are after/before time ratios, not speedup factors. The selected cases
include deliberate threshold stress cases, so these aggregates are not a
representative application workload. OpenBLAS's overall control ratio is
1.010. The small aggregate changes should be interpreted alongside that
drift; the larger repeated changes are more informative.

The broad sweep's forced-packed closures report allocations in all 2,144
timing rows across the two revisions; all other modes report none. They also
add overhead compared with the workspace path when it selects the same
packed algorithm. Those rows are preserved for audit but excluded from the
headline comparisons. `focused.jl` uses argument-bound packed closures and
longer 0.08-second measurements on 12 selected cases to check this issue and
the largest regressions. All 480 focused timing rows pass their numerical
checks and report zero allocations, including forced packing. A direct
Float64 packed GEMM probe also reports zero bytes (`allocations.txt`). The
allocation flags in the broad forced-packed column come from its wrapper,
not evidence of a kernel allocation regression.

The longer focused repeat gives:

| Case and mode | Before (microseconds) | After (microseconds) | Time ratio | Matching OpenBLAS ratio |
|---|---:|---:|---:|---:|
| ComplexF64 GEMM CN, 96×96×96, default | 283.792 | 387.938 | 1.367 | 1.000 |
| ComplexF64 GEMM CN, 32×24×96, default | 23.541 | 32.042 | 1.361 | 1.001 |
| ComplexF64 HERK C, n=5 k=96, default | 1.354 | 2.000 | 1.477 | 1.000 |
| ComplexF32 GEMM NN, 12×8×96, NEON | 2.500 | 3.625 | 1.450 | 1.019 |
| Float64 GEMM TT, 15×262×3, workspace | 2.833 | 3.875 | 1.368 | 1.000 |
| Float64 GEMM TT, 15×505×3, workspace | 5.458 | 7.333 | 1.344 | 0.996 |

The focused ComplexF32 NEON case at 9×24×96 has a shared timing disturbance:
its raw ratio is 1.871, while OpenBLAS is 1.260. Dividing these gives 1.484;
the corresponding per-pass quotients are 1.476 and 1.482. This supports the
broad sweep's 1.474 result but is not a clean absolute measurement. The
neighboring 12×8×96 case repeats the regression with a stable control.
No samples have been removed. Other tiny cases with inconsistent pass
ratios are not raised as review findings.

There are substantial improvements too. In the broad sweep, Float32 TN
GEMM with workspace takes 0.825 of its previous time across 16 cases, and
Float32 transposed SYRK with workspace takes 0.653 across seven cases.
The focused threshold examples improve from 6.125 to 1.1145 microseconds
for GEMM TN at 46×1×128 (0.182), and from 21.375 to 7.333 microseconds
for SYRK T at n=9,k=570 (0.343). These are particular cases, not general
speedup claims.

`ratios.tsv` and `tables.md` contain the complete broad results;
`focused_ratios.tsv` and `focused_tables.md` contain the repeat. Raw timings,
per-process metadata, scripts, logs, and start/end environment records are
preserved alongside them. The battery stayed in use (52% to 49%), and swap
use grew from 16,647 to 17,086 MB as reported by `sysctl`.

## Validation status

The 96 additional bounds-checked cases pass. All broad and focused BLAS
comparisons and within-revision bitwise checks pass. The full local package
suite was not rerun for this pull. An earlier Julia 1.13 full-suite run had
one failure in the unchanged tuned-profile equality test; the equality
behavior was reproduced with an independent immutable-struct example, so
it was not classified as a new kernel defect here.

The reviewed commit's [Linux CI run](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/37996789815)
was still running when last checked at approximately 22:27 UTC on 9 October
2026. Its full-suite result is not yet verified by this report.

## Reproduction

From the repository root, with the benchmark dependencies instantiated:

```sh
JULIA=/absolute/path/to/julia sh doc/measurements/pull_review_m1_20261009/run.sh /tmp/innerblas-m1-review
python3 doc/measurements/pull_review_m1_20261009/summarize.py
JULIA=/absolute/path/to/julia sh doc/measurements/pull_review_m1_20261009/focused.sh /tmp/innerblas-m1-review
python3 doc/measurements/pull_review_m1_20261009/summarize.py focused_
julia --startup-file=no --check-bounds=yes --project=bench doc/measurements/pull_review_m1_20261009/correctness.jl
```

The timing command writes the four TSV and TOML files into this directory.
Use a fresh temporary directory to reproduce the package-image setup.
`benchmark.jl`, `focused.jl`, `summarize.py`, and `correctness.jl` contain the
complete measurement, summary, and additional correctness procedures.
