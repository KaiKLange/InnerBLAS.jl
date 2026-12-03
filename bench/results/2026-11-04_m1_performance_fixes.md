# M1 performance controls and kernel changes, 2026-11-04

The clean throughput source is `bcec3f1c194f7c519cfec218271e64bd3381919f`. The changes add
explicit Fast shape controls, vector stores and remainders for the reproducible
SYMV/HEMV row driver, caller-owned triangular preparation, a cache-block sweep,
and bounded real triangular image coverage. Portable Fast thresholds and the
profile tables retain their existing values.

## Calibration qualification

All ten throughput records lack cache metadata. Their reported "memory"
bandwidth is a median over the entire working-set sweep, including cache-sized
points, due to the empty-hierarchy fallback in the measured harness. The
reported drift values below do not establish DRAM stability. Reclassifying the
retained spectra using this host's currently reported 128 KiB L1 and 12 MiB L2
changes the two Fast runs to 17.03% and 6.13% drift, the one-caller GEMM run to
7.81%, Float64 SYMV to 17.04%, and ComplexF64 SYMV to 12.51%. Float32 and
ComplexF32 SYMV repeats remain below 5%. This is retrospective sensitivity,
not a controlled repeat or evidence of past core placement. The paired ratios
remain observations conditional on those sessions; profile adoption requires
new measurements with complete calibration.

## Fast shape controls

`Fast(gemv_batch_rows=65)` retains the shared-A batch-through-GEMM route only
from 65 output rows. For the measured Float64 GEMM cases,
`Fast(gemm_dots_max=31)` skips the dot route at 32-by-32 outputs. For ComplexF32,
`Fast(gemm_dots_max=16)` also skips it at 17-by-23 outputs. These are explicit
M1 workload choices, not machine detection or new defaults.

Two runs use 30 balanced, shuffled AB/BA blocks per pair, seeds 721 and 722,
and restore output before each sample. Ratios below divide explicit time by
portable Fast time; smaller is better. Values are geometric means of paired
median-time ratios in the two runs.

| Type and operation | Shape / columns | Ratios |
|:--|:--|--:|
| Float32 transposed GEMV batch, no workspace | 63x65 / 4 | 0.539 / 0.546 |
| Float32 transposed GEMV batch, workspace | 63x65 / 4 | 0.533 / 0.495 |
| Float32 transposed GEMV batch, no workspace | 63x65 / 8 | 0.810 / 0.825 |
| Float32 transposed GEMV batch, no workspace | 64x64 / 4 | 0.751 / 0.765 |
| Float64 T/N GEMM | 32x32x1024 | 0.774 / 0.775 |
| ComplexF32 T/N GEMM | 32x32x1024 | 0.671 / 0.671 |
| ComplexF32 C/N GEMM | 32x32x1024 | 0.727 / 0.726 |
| ComplexF32 T/N GEMM | 17x23x513 | 0.857 / 0.857 |
| ComplexF32 C/N GEMM | 17x23x513 | 0.962 / 0.963 |

Every changed-route case has a 95% interval below one for both minimum and
median statistics in both runs. AB/BA and first/second-half comparisons keep
the improvement direction. The five controls whose routes stay the same
(Float32 batch 65x63 / 4, Float64 17x23x513 and the three 7x5x256 GEMM cases)
have median intervals containing one. All statistics exceed 12.5 times the
50 ns timer floor. Calibration drift is 0.55% and 2.20%.

## Reproducible SYMV and HEMV

The production row driver keeps its original vector width, accumulator count
and per-output arithmetic order. It finishes output vectors together and
handles the remaining rows with successively halved vector widths. The
benchmark retains the old scalar-store/scalar-tail driver and checks every
alternative against production with byte equality, numerical validation and
zero-allocation checks.

The following are ranges across both triangles and orders
31, 64, 127, 128, 255, 256 and 513; complex cases include SYMV and HEMV.
They compare the row-driver bodies, excluding the public entry's validation.
These shuffled three-pass screens are exploratory, not adjacent AB/BA studies.

| Type | Median-time ratios, all cases | Ratios at 31/127/255 | Calibration drift |
|:--|--:|--:|--:|
| Float32 | 0.701–0.976 | 0.701–0.764 | 2.16% |
| Float64 | 0.858–1.001 | 0.858–0.910 | 0.78% |
| ComplexF32 | 0.742–0.990 | 0.742–0.842 | 1.72% |
| ComplexF64 | 0.812–1.003 | 0.812–0.949 | 1.58% |

ComplexF64 upper HEMV at order 513 has a 0.31% median slowdown, with an
exploratory interval of [1.0025, 1.0037]; its minimum-time interval crosses one.
Other ratios above one are inconclusive. Float32/64 order 31 is within ten
floor units; small differences there need caution. The original ComplexF32
run failed calibration at 6.44% and is retained separately; the accepted repeat
supplies the table. Cross-machine throughput validation remains open.

## Cache-block and packing sweep

`bench/tune_gemm.jl` accepts a named register profile, MC/KC/NC candidates,
packing thresholds, flags, layouts and caller counts. It checks numerical
results and allocations before timing, reports exclusive workspace per caller
and in aggregate, and records first-call/worker-preparation compilation and
loaded cache/native-image size. Changing KC is an explicit association change.

The Float64 NEON screen tests MC=96/192, KC=128/256, NC=128/256, each with
profile/forced-packed/forced-unpacked thresholds, plus the unchanged profile:
25 variants at shapes 127x129x257, 17x23x513 and 512x512x512, N/N and T/N,
30 rounds and three shuffled passes, with one and two callers.

The one-caller run passes its 5% gate with 3.61% drift. Its best screened
512-cubed N/N candidate is forced unpacked, ratio 0.921 with exploratory
95% interval [0.823, 1.032]; it does not establish a gain. The other shapes
show no repeatable basis for changing blocks. The best 512-cubed T/N
candidate has ratio 1.013, interval [1.001, 1.025], slower than the baseline.
Selecting each shape's best of 24 candidates also biases screening estimates.

Both two-caller runs fail calibration (62.91% and 23.09% drift), so neither
supports a performance claim. They remain in the exported data alongside the
accepted one-caller screen. A calibrated two-caller repeat remains open.

The sweep records FMA peaks, per-caller FMA peaks and memory bandwidth. As in
the other throughput runs, its cache-level list is empty.
No profile blocks or thresholds change from these screening measurements.
Held-out shapes, further types, layouts, CPUs and longer paired sampling remain
requirements for profile adoption.

## Triangular setup and first use

`bench/profile_preparation.jl` provides per-caller setup for a caller-selected
TRSM register profile and TRMM Fast policy. Setup allocates exclusive scratch,
warms the exact arrays/scalars/flags and restores B even when warming raises.
The returned algorithm and scratch are passed directly to public kernels.
The examples retain explicit `:neon` right solves and real transposed
`Fast(trmm_pack_columns=32)` products.

Image coverage adds only native-real Float32/Float64 right NEON TRSM N/T and
workspace transposed left TRMM with the portable and cap32 policies. Three
fresh-process observations per case give these public first-call medians:

| Explicit choice | Baseline | Current |
|:--|--:|--:|
| Right NEON TRSM, Float32 | 738.48 ms | 0.630 ms |
| Right NEON TRSM, Float64 | 706.99 ms | 0.874 ms |
| Transposed left cap32 TRMM, Float32 | 632.13 ms | 0.604 ms |
| Transposed left cap32 TRMM, Float64 | 552.86 ms | 0.765 ms |

All 12 current first calls and every second call report zero additional Julia
compilation. These are latency probes, not calibrated throughput samples.
TRSM uses order 513 and 48 RHS rows; TRMM uses order 384 and 48 columns,
lower non-unit triangles and native alpha=0.75. Setup and allocation precede
the timer. The preparation CLI also reports zero first/second compilation;
its single setup observations cost 0.030–0.764 s and scratch 460,989–1,269,949
bytes per caller.

Against baseline `44d56828b6556856b142131a4d9e60024565e0f3`, native image plus
cache grows 306,584,128 to 311,124,665 bytes (+1.481%, debug bundles excluded).
One package-image build per source takes 455.04 / 459.94 s, with dependencies
prepared outside the timer. Single fresh loads are 2.707 / 2.699 s. These
single build/load observations establish no timing regression or improvement.
The image delta covers all package-source changes together. Source bytes were
verified against both commits; the measured current source hash is
`d5137218f37013d66366830c157f59b4691617c789bbc8fc63732ed4d9410e68`.

## Conditions, validation and records

All runs use the same 8 GB Apple M1 with Julia 1.13.0, native target,
optimization level 2, automatic bounds checks, startup disabled and one BLAS
thread. Throughput runs use one Julia thread, or two for the cache caller
study, run serially under `caffeinate`, and retain failed calibrations. CPU
pinning and power/thermal state were not recorded. All ten throughput runs
watch FMA peaks, recorded per-caller FMA peaks and memory bandwidth with a
5% drift gate. Their cache-level lists are empty; none establishes
last-cache-level stability.
No observations from another project or older power settings are reused.

Images use separate writable scratch depots, one requested image partition,
one precompile task, one Julia thread and a 1400M heap hint. The observed
partition count was not recorded; the image/latency probes have no throughput
calibration gate. Package-source SHA verification and clock/specialization
checks accompany the image records. Image and preparation probes ran before
the source commits. The package sources used for image construction match
`bcec3f1` by SHA; the preparation CLI TOMLs separately retain their original
`44d5682`, dirty-tree identity and diff hash. Their helper-source identity is
not independently certified by the package-source hash.

Relevant kernel correctness, arithmetic-order, mixed-type, allocation,
workspace and concurrency checks pass. Focused harness checks pass 842/842,
timer-boundary checks 17/17, and cached-image reuse/canonical-specialization
checks 19/19. The focused SYMV/HEMV sweep passes 6,976/6,976 assertions at
widths 1/2/4/8/16, every remainder after a four-vector block, repeated block
boundaries, both triangles, all four BLAS types, nonzero real/complex beta
and dense/strided output. The row driver does not use U, so one U per width
covers it. The Python statistics/export suite passes 10 tests, including
memory-only calibration records. The Julia 1.13.0 Documenter build passes its
examples, public-name coverage and cross-reference checks. It warns about
HTML sizes for the guide, derivative reference and Level 3 reference pages.
The complete package suite, full parameter sweeps and x86 validation were
not run for this change.

The compressed study rows retain every block/pass summary, rather than the
underlying Chairmarks samples; ratios retain both timing
statistics, intervals, timer flags and calibration flags. The JSON summaries
retain provenance and all calibration metrics watched by each run. The image
CSV/JSON and final preparation TOMLs retain unaggregated latency observations.

Reproduce throughput from this checkout after instantiating `bench`:

```sh
julia +1.13 --startup-file=no --compiled-modules=existing -t1 --project=bench bench/fast_selections.jl 0.01 30 721
julia +1.13 --startup-file=no --compiled-modules=existing -t1 --project=bench bench/fast_selections.jl 0.01 30 722
julia +1.13 --startup-file=no --compiled-modules=existing -t1 --project=bench bench/symv_focus.jl rows Float32 0.01
# Repeat the preceding command for Float64, ComplexF32 and ComplexF64.
julia +1.13 --startup-file=no --compiled-modules=existing -t2 --project=bench bench/tune_gemm.jl Float64 --profile=neon --mc=96,192 --kc=128,256 --nc=128,256 --thresholds=profile,packed,unpacked --flags=N/N,T/N --shapes=127x129x257,17x23x513,512x512x512 --callers=1,2 --rounds=30 --study-passes=3
python3 bench/export_studies.py "$(git rev-parse HEAD)" bench/results rerun_m1_performance_fixes
```

Use `JULIA_IMAGE_THREADS=1`, `JULIA_NUM_PRECOMPILE_TASKS=1` and
`OPENBLAS_NUM_THREADS=1`. The portable image recipe
[reproduce_triangular_latency.jl](reproduce_triangular_latency.jl) accepts
baseline source, current source and empty output directories. A baseline
archive comes from this repository's baseline commit and its tracked benchmark
Manifest. The recipe was reviewed but not executed; the retained data comes
from the serial scratch orchestration using the same existing budget helpers.

- [Study rows](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_performance_fixes_studies.csv.gz)
- [Ratios and intervals](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_performance_fixes_ratios.csv.gz)
- [Run provenance and calibration](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_performance_fixes_runs.json)
- [Image build and size](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_performance_fixes_images.json)
- [First-call observations](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_performance_fixes_latency.csv)
- [Committed-source verification](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_performance_fixes_source.json)
- [Prepared Float32](2026-11-04_m1_performance_fixes_prepared_Float32.toml)
- [Prepared Float64](2026-11-04_m1_performance_fixes_prepared_Float64.toml)
