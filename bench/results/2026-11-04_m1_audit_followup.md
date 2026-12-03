# M1 performance audit follow-up

The six audit actions have local implementations and measurements. Portable
algorithm defaults and profile tables are unchanged. The production change
removes a 224-byte allocation from SYMV/HEMV on stepped views. Exact right-solve
preparation can remove unused workspace without changing the selected arithmetic.

The strongest remaining opportunities are caller-owned AD intermediates, AD
first-use compilation, and the real SYMV public entry. Broader Float64 GEMM
cutoff and Float32 batch-threshold choices still lack qualified measurements.

## Scope and provenance

Apple M1, Julia 1.13.0, one BLAS thread. Timings use automatic bounds checks and
existing package images. The paired studies use 30 balanced adjacent AB/BA
blocks with restored outputs; their intervals are per-comparison, within-session
95% intervals, not simultaneous or cross-machine guarantees. Ratios below one
mean the candidate takes less time. Unless specified, ratios compare per-block
median times.

- `8d01304`: production SYMV/HEMV allocation fix.
- `18fe2a7`: exact source snapshot of the image, AD and CPU-profile probes.
  Those probes ran with an uncommitted fingerprint on parent `8d01304`;
  all 511 recorded file hashes match this committed snapshot.
- `3b3f911`: initial calibrated studies and library comparisons.
- `026ed8b`: explicit-cutoff confirmations and bounded repeats. Only benchmark
  controls, tests and documentation differ from the initial study tree.

The [evidence archive](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_audit_followup_evidence.json.gz) contains all
21 raw TOML measurement records with SHA-256 hashes, eight full AD logs and
parsed records, image sections, fresh-load observations, inclusive CPU profiles,
workspace checks, commands and source fingerprints. It retains rejected runs.
There are 22,454 timing rows; 12 of the 21 records pass the calibration gate.

Parsed paired observations and ratios are available for the
[initial runs](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_audit_followup_initial_runs.json),
[initial ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_audit_followup_initial_ratios.csv.gz),
[confirmations](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_audit_followup_confirm_runs.json) and
[confirmation ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_audit_followup_confirm_ratios.csv.gz).

## 1. Cache calibration

Cache discovery records its values and errors. An unavailable hierarchy cannot
qualify a run, and unmeasured or nonfinite watched rates reject it. Exported
records retain the complete bandwidth, latency and FMA spectra; nonfinite JSON
values become `null`, while the raw TOML preserves their original values.

These runs observed 128 KiB L1 and 12 MiB L2 shared by four cores. Memory rates
use working sets at least four times the complete last-level cache, rather than
a median mixing cache and memory points.

The first back-to-back one/two-caller calibration failed at 12.26% drift:
one-caller Float64 FMA changed from 44.13 to 50.29 GF/s, and memory fill changed
from 29.84 to 27.02 GB/s. The bounded final repeat passed at 3.65%. This establishes
that qualified windows are possible, not that every run on this desktop is stable.

| Study | Drift (%) | Qualification |
| --- | --- | --- |
| ComplexF32 dot-route isolation, two input seeds | 0.67, 4.78 | Both pass |
| ComplexF32 cutoff 16, two input seeds | 0.95, 12.84 | One passes |
| Float64 dot-route isolation, two input seeds | 17.14, 10.75 | Both reject |
| Float64 cutoff 31 confirmation | 11.51 | Reject |
| Float32 batch threshold, initial and repeat | 11.87, 5.58 | Both reject |
| Float32 SYMV, initial and repeat | 9.26, 2.92 | Repeat passes |
| ComplexF32 HEMV | 1.26 | Pass |
| Float64 / ComplexF64 TRSM profiles | 3.88 / 1.07 | Both pass |
| Two-caller GEMM | 3.44 | Pass |
| Library pass 1, InnerBLAS / OpenBLAS | 2.83 / 5.03 | Comparison rejects |
| Library pass 2, OpenBLAS / InnerBLAS | 3.33 / 1.54 | Comparison passes |

The 5% gate is unchanged. A 5.03% or 5.58% result is rejected, not rounded into
acceptance. The initial results determined one bounded confirmation round; all initial
failures remain in the archive.

## 2. Synchronized callers

Exports now retain both individual-call statistics and synchronized round
statistics based on the slowest caller. An asymmetric-worker regression test
checks that the two are not substituted for each other.

The qualified two-caller Float64 `127×129×257`, N/N experiment compares explicit
NEON against `mc=96, kc=128, nc=128` with the same profile thresholds, over three
passes of 30 synchronized rounds:

| Metric | Candidate / baseline | 95% interval |
| --- | ---: | ---: |
| Individual-call median | 1.0284 | 1.0129–1.0441 |
| Slowest-caller median | 1.0265 | 1.0182–1.0348 |
| Slowest-caller minimum | 1.0325 | 0.9986–1.0675 |

The candidate does not improve this workload. The minimum-based result is
inconclusive, while the median shows a small regression. Keep the baseline;
this is not evidence for a new concurrent tile or for four-caller behavior.

## 3. Fast routing

The grid covers outputs `7×5`, `16×17`, `31×32`, inner dimensions 256, 513,
1024, T/C flags, dense operands, independently stepped A or B, and padded
operands with both row strides four.

Disabling the ComplexF32 dot route everywhere is unsuitable: the qualified
isolation runs make the small `7×5` cases 5.20–10.28 times slower, including
stepped operands. The larger cases favor leaving the dot route.

The existing explicit `Fast(gemm_dots_max=16)` preserves the small route.
Its qualified confirmation gives small-case ratios 0.9988–1.0028. Fifteen of
sixteen larger cases have intervals below one; the remaining case is
inconclusive. The largest measured reduction is a ratio of 0.5763 for
`31×32×1024`, T/N, with both operand row strides four. This supports the explicit
choice for the measured M1 workload; the second direct confirmation failed
calibration, and portable defaults remain unchanged.

The Float64 cutoff-31 and Float32 batch-row-65 experiments do not pass
calibration, including their bounded confirmations. Their numerical and
allocation checks pass, but their timings cannot justify broader selection.
The batch grid includes rows 63/64/65, inner dimensions 63/129, batches 4/8,
and calls with and without workspace.

## 4. Public SYMV and HEMV

Three independently inferred operand layouts exceeded union splitting at the
column-driver call. Resolving the matrix layout first removes the measured
224-byte allocation. Independent A/x/y strides, both kernels, all four BLAS
types, beta and workspace alternatives now have regression coverage. The
arithmetic schedule is unchanged.

The paired public-entry studies cover orders 31/128/513, both triangles,
beta zero/nonzero, workspace/no workspace, unit-row-stride padded A and
vector strides one/two. Qualified
Float32 and ComplexF32 runs show substantial Fast gains in eligible unit-stride
calls: for example, Float32 upper order 128 with nonzero beta and workspace has
a ratio of 0.5936, and ComplexF32 upper order 513 with beta zero and workspace
has a ratio of 0.6350. Some small fallback calls regress: the largest measured
Float32 median regression is 6.63% at lower order 31, nonzero beta, no workspace.
Do not infer a universal Fast gain or change vector widths from these results.

The separate-process library suite compares the public default with workspace
against OpenBLAS. Only the second backend-order pass qualifies. Across its
triangles and beta values, median-time ratios are:

| Order | Float32 SYMV: InnerBLAS / OpenBLAS | ComplexF32 HEMV: InnerBLAS / OpenBLAS |
| ---: | ---: | ---: |
| 31 | 1.57–1.71 | 0.47–0.55 |
| 127 | 1.91–2.00 | 0.62–0.72 |
| 128 | 1.61–2.06 | 0.60–0.64 |
| 513 | 1.47–1.66 | 0.59–0.64 |

These are descriptive results from one qualified pass, not two independent
confirmations. See the [library ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-04_m1_audit_followup_library_ratios.csv).
Do not multiply these ratios by the paired Fast/default ratios: the timing
protocols differ. Current-source x86/MKL and direct Fast/vendor measurements
remain useful follow-ups.

## 5. Triangular profiles and workspace

The qualified right-solve grid uses orders 255/513, 7/16/48 right-hand sides,
normal and transposed/conjugate flags, and matrix row strides one/two. Explicit
NEON takes 0.420–0.848 times the portable profile's time in all 24 Float64 cases.
ComplexF64 is mixed: eight cases improve, eleven regress and five are
inconclusive. The worst median regression is 17.50% at order 255, 16 RHS,
normal A with row stride two. Keep complex choices specific to the workload.

Inclusive CPU samples distinguish diagonal solves, trailing updates and packing
at their packed-driver call sites. For complex normal order 513, both the
solve and update stages have substantial samples; packing is not the whole
cost. At seven conjugate-transposed RHS, the driver is unpacked. The raw profiles
include restoration overhead, and overlapping function counts are not additive
phase durations. They do not justify blanket packing or unpacking.

`prepare_trsm!(...; register_file=:neon, resolve_unpacked=true)` now resolves
an exactly unpacked right solve before reserving scratch. Larger deterministic
checks use the same arrays for the original profile and prepared algorithm:

| Type, RHS, flag at order 513 | Profile workspace (bytes) | Prepared workspace (bytes) |
| --- | ---: | ---: |
| Float64, 7, N or C | 1,106,109 | 0 |
| Float64, 48, N or C | 1,269,949 | 0 |
| ComplexF64, 7, C | 2,212,029 | 0 |
| ComplexF64, 7, N | 2,212,029 | 2,212,029 |
| ComplexF64, 48, N or C | 2,539,709 | 2,539,709 |

All eight comparisons are bitwise identical, and preparation restores B.
Reprepare when dimensions, flags, element types, layout or address alignment
change. The helper is caller-owned setup, not a change to public workspace
queries or portable profiles. The workspace checks are deterministic, not
throughput measurements; their dirty fingerprint contains generated results.

## 6. Full AD and compilation

Eight fresh-process probes use Enzyme 0.13.216, order 32 and eight columns,
all array arguments active, constant scalars and a Fast primal. Forward calls
check an independent primal and directional derivative; reverse calls check
a real adjoint identity. Every warm call restores its inputs and shadows.
These are first-use and allocation diagnostics, not calibrated speed comparisons.

| Workload | Type | Mode | First AD call (s) | Warm median (µs) | Bytes per warm call |
| --- | --- | --- | ---: | ---: | ---: |
| TRSM | Float64 | forward | 54.83 | 4.10 | 12,720 |
| TRSM | ComplexF64 | forward | 67.05 | 10.04 | 25,008 |
| TRSM | Float64 | reverse | 71.45 | 4.46 | 752 |
| TRSM | ComplexF64 | reverse | 90.04 | 10.27 | 10,016 |
| SYCONG | Float64 | forward | 147.10 | 26.65 | 39,872 |
| SYCONG | ComplexF64 | forward | 245.27 | 22.54 | 77,408 |
| SYCONG | Float64 | reverse | 87.14 | 14.77 | 48,752 |
| SYCONG | ComplexF64 | reverse | 165.48 | 21.94 | 95,440 |

A forward-congruence prototype reuses caller-owned intermediates and shares
products within each call. It expands A and dA every call, checks the same primal
and tangent, and allocates zero bytes per warm call for both types. Retained
storage is 21,504 bytes for Float64 and 65,662 bytes for ComplexF64, including
workspace. Its tangent is reassociated under Fast. This supports investigating
an explicit derivative-scratch interface; it is not a replacement Enzyme rule.

A separate dense scalar-cotangent inner-product probe reduces allocations from
16,608/32,992 bytes to 64 bytes by avoiding two copies. That opportunity concerns
active scalar paths; the full AD probes above have constant scalars.

The fresh InnerBLAS image takes 396.32 seconds to build and totals 311,125,236
bytes. The native object reports 15,969,688 bytes of executable text and
289,246,996 bytes in its data section. These sections do not identify every
serialized Julia object. Fresh loads take 0.638, 0.349 and 0.349 seconds.
Congruence primal preparation still takes about 21 seconds real and 71 seconds
complex before the first AD call. Dependency cache state affects these startup
observations; this is not a controlled speedup comparison with older reports.

The archive also records retained inferred-code groups after each AD probe.
They exclude native code and other compiler state and are not an image-size
decomposition. Measure reductions in specialization and temporary storage
before adding blanket precompile coverage. No precompile grid was expanded.

## Validation and reproduction

Passed locally: 62,747 selected correctness/allocation checks; 6,976 SYMV/HEMV
width/remainder sweep checks; 592 harness checks; 16 explicit-cutoff checks;
13 Python exporter/statistics tests; eight full AD probes; eight bitwise
workspace comparisons; and every numerical/allocation check in the completed
throughput studies. These counts include overlapping coverage. No CI or push
was requested.

From the repository root, instantiate `bench`, build its package image, and
run the studies with OS cache metadata available. For example:

```sh
JULIA_IMAGE_THREADS=1 julia +1.13 --project=bench -e 'using Pkg; Pkg.instantiate(); using InnerBLAS'
julia +1.13 --startup-file=no --compiled-modules=existing --check-bounds=auto -t2 --project=bench bench/calibration_stability.jl
julia +1.13 --startup-file=no --compiled-modules=existing --check-bounds=auto -t1 --project=bench bench/audit_followup.jl routes ComplexF32 811 841 0.003 16
julia +1.13 --startup-file=no --compiled-modules=existing --check-bounds=auto -t1 --project=bench bench/audit_followup.jl symv Float32 819 849 0.003
julia +1.13 --startup-file=no --compiled-modules=existing --check-bounds=auto -t1 --project=bench bench/audit_followup.jl trsm ComplexF64 813 823 0.003
julia +1.13 --startup-file=no --compiled-modules=existing --check-bounds=auto --project=bench bench/compare.jl symv_focus --eltypes=Float32,ComplexF32 --callers=1 --seconds=0.01 --passes=2
```

For AD, use an environment containing the local package and Enzyme 0.13.216;
the archive includes the measured environment's Project and Manifest. A fresh
setup and one probe can be run as follows; repeat the workload, mode and type
arguments for the eight combinations:

```sh
audit_env=$(mktemp -d)
JULIA_PKG_PRECOMPILE_AUTO=0 julia +1.13 --project="$audit_env" -e 'using Pkg; Pkg.develop(path=pwd()); Pkg.add(PackageSpec(name="Enzyme", version="0.13.216"))'
julia +1.13 --startup-file=no --compiled-modules=existing --check-bounds=auto -t1 --project="$audit_env" bench/ad_matrix_budget.jl sycong forward ComplexF64 32 8
```

Use `bench/budget.jl` for fresh image/build/load reproduction and
`bench/trsm_phase_profile.jl TYPE output.txt` for the inclusive CPU profiles.
The command manifests in the archive retain every input/order seed and option
used in this campaign. Repeats should retain their failed calibration records.
