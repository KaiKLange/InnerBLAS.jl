# Rank-update diagonal tiles, masks and reduction blocks

Packed SYRK/HERK skips one-vector pieces wholly outside the output triangle.
Two-vector complex crossings use one grouped tile when both vectors contain
rows. Other crossings retain one-vector pieces: grouping every R-vector tile
adds padded work on short panels and slows wide real tiles in the M1 experiment.
Packed input rows are padded, so their crossing tiles use plain loads. Unpacked
diagonal blocks also have complete input rows; genuinely partial rows retain
masked loads or the row-panel edge behavior. Triangle stores remain restricted.

GEMM and rank-k packed, unpacked and generic drivers share `ProductBlocks` for
reduction extents and the first/later beta choice. Later blocks use real one.
HERK scaling uses the same real-diagonal helper as its product path. These
changes preserve the operation order and selected-triangle bits.

## Reproduce

From the repository root, use Julia 1.13.0 and the existing bench environment:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto doc/measurements/rank_update_apple-m1_20261014/probe.jl final
```

`probe.jl LABEL` overwrites `LABEL.toml`; preserve records before rerunning.
`gemm_blocks.jl LABEL` writes `gemm_LABEL.toml`. `paired.jl` reconstructs the
baseline in a temporary source copy by reversing `final.patch`, loads it into
a separate module, and alternates the two implementations in one process.
`paired_recorded.jl` is the exact source of `paired.toml`; `paired.jl` uses
`invokelatest` for its setup-only module lookup to avoid a Julia world-age warning.
That setup passes with deprecation warnings treated as errors.
It requires the repository's declared dependencies and `patch`; it neither edits
the working tree nor installs packages. `thresholds.jl` records the current
selection rules against the final rank-update grid. `compare.py BASE CANDIDATE`
reports minimum/median/maximum ratios of per-case trial medians.

All timings use one unpinned caller on an Apple M1. Image partition count one
is requested, not independently verified. Power mode and competing-process
activity are unknown. Records include load averages, source/script hashes and
raw trials without hostnames. They do not establish performance on x86 merely
because a profile is named `avx512`.

## Experiments

- `baseline.toml`: the rank-update driver before these changes.
- `selected.toml`: grouped two-vector complex crossings and skipped empty pieces.
- `plain.toml`: the selected crossing policy plus plain loads where all input
  rows are valid or padded.
- `final.toml`: the plain-load policy and shared reduction schedule.
- `baseline_single.toml` and `grouped_single.toml`: the unrestricted R-vector
  experiment with one call per sample. Some tiny unpacked calls have zero
  recorded duration. Those samples cannot rank candidates. `probe_single.jl`
  preserves that protocol; the other sweeps use 16 calls per sample.

`selected.patch` and `grouped.patch` apply to the baseline; `plain.patch` applies
to selected. `final.patch` is the complete source change from baseline.

The rank grid covers four BLAS types, both triangles, N and T/C, default and
NEON orders 1 through 64, representative AVX-512-profile edges, and orders
96/192/384 at depths 64/256. Small cases use depth 17. Real cases use SYRK and
complex cases HERK; the correctness suite also exercises complex SYRK. Each
process checks 4,928 algorithm cases against Reference with zero warm allocation.
All depths fit one kc block in this grid. Three trials per path alternate packed
and unpacked calls, with output reset included. The recorded minima within each
trial are summarized by their median across trials.

The GEMM probe covers 128 calls across all four types, four flag pairs, small
and moderate products, and depths below and above kc. An independent Reference
block loop checks bits and zero warm allocation. The final/baseline median ratio
is 1.000 for packed and unpacked-block paths; the maximum ratios are 1.051 and
1.060. Lower outliers and shared-host variation preclude treating small changes
as precise speedups.

## Scope of the evidence

The full-process rank sweeps show median packed gains, but some trials have
large disturbances that also affect unchanged control paths. Raw outliers are
retained. The paired comparison uses seven alternating trials on orders
3/29/64/192 to check the combined choice within one process; its conclusions
must still respect per-case variability and the limited shapes.

Packing thresholds remain explicit profile inputs. This grid checks the current
choices; it is not a replacement for the larger threshold-training workload or
held-out cross-target validation. Only the NEON Float32 transposed threshold changes, after the independent
calibration below. Portable and other named-profile thresholds are retained.

## Paired confirmation

The confirmation passes 768 algorithm checks against Reference with zero warm
allocation. For each case, use the median of the seven candidate/baseline trial
ratios, then the median across cases:

| Type | Default packed | NEON packed | AVX-512-profile packed |
| --- | ---: | ---: | ---: |
| Float32 | 0.858 | 0.861 | 0.655 |
| Float64 | 0.946 | 0.947 | 0.799 |
| ComplexF32 | 0.930 | 0.876 | 0.896 |
| ComplexF64 | 0.955 | 0.944 | 0.983 |

Unpacked median ratios range from 0.983 to 1.000. Gains are not universal:
ComplexF32 AVX-512-profile unpacked C updates at n=3, k=17 take about 109 ns
instead of 89–91 ns (20–23% slower), and ComplexF64's explicitly packed
AVX-512-profile N update at n=3 takes about 547 ns instead of 500 ns (9% slower).
These cases retain their correct path; no shape-specific branch is added for
these tens of nanoseconds. Named BySize thresholds do not pack such tiny
problems. Cross-target timings remain unmeasured.

## Compilation footprint

The matched Julia 1.13 package image is 117,730,944 bytes versus 117,076,864
before the rank-update changes: 654,080 bytes (0.559%) more. The baseline is
recorded in the [preceding production image](../trsm_inline_budget_apple-m1_20261014/image-final.toml).
`image-final.toml` records object sections and driver-source hashes. Requested
image partition count is one, with the loaded count unverified. Section bytes
are not a compiler-IR census. Fresh-process package-image reuse passes.

## Correctness checks

All six rank-update item bodies pass 888,809 assertions with bounds checks forced
on. This includes every tuning tile and row block, complex SYRK and HERK,
allocation analysis, and 6,722 independent block-oracle/stepped-layout checks.
Item bodies run unchanged in isolated modules. This is not a full CI or
ReTestItems orchestration certification.

## NEON Float32 transposed cutoff

The profile uses `PackThreshold(64, 0, 0, 96^3)`: at least 64 output rows and
`n²k >= 96³`. The row floor avoids extrapolating a work-only rule to tiny
triangles with very long reductions. Portable defaults are unchanged.

`neon_threshold.jl` times the NEON blocked-unpacked and packed paths on 80
training shapes, 80 validation shapes and 104 held-out shapes; run it with
`confirm` for 101 fresh cases, including depths through 4096 and row-floor
boundaries. The two scripts `fit_threshold.py` and `confirm_threshold.py` record
the search and acceptance calculations. Both triangles are sampled with alpha
one and beta zero, dense independent operands, five alternating trials and
16 calls per sample. All 730 algorithm cases pass bitwise and zero-allocation
checks. `neon_threshold_initial.jl` is the exact source of the first raw record.

The unconstrained search is not adopted: its validation-only fit at work 64³
slows one unseen shape by 18.2%. A fixed conservative work cutoff 96³ with a
64-row floor is then checked on the separate confirmation sample. Its
geometric-mean time ratios to the previous rule are 0.954/0.965/0.959 for
training/validation/holdout and 0.952 for confirmation. Worst observed ratios
are 1.051/1.067/1.068/1.072, all below the 1.10 acceptance limit. This is a
sampled bound, not a guarantee for every shape or machine.

`neon_threshold.patch` records the table and evidence-link change separately
from the kernel patch. `threshold_choices_before.tsv` and
`threshold_choices.tsv` score the old and current rules against the broad
rank grid. Explicit packed/unpacked timings do not depend on those rules and
remain reusable for this comparison. Other crossovers still need their own
held-out calibration before changing a profile.

The affected GEMM items pass 114,751 forced-bounds assertions, including
allocation and concurrent calls. The workspace and rank-triangle protected-memory
sections pass 1,392 assertions. The final image includes the calibrated cutoff
and passes fresh-process reuse. [Validation counts and hashes](validation.txt)
identify the checked source and test files. No CI run or push is part of this
local validation.
