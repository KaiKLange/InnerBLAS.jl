# M1 review and confirmation at e367781, 10 October 2026

## Scope

The repository was fast-forwarded from `203d1c7` to
`e3677816478291a6685b913fb70dc5354707df57`. This adds two commits:
`6f9c067` keeps whole vectors unmasked inside a partial GEMM tile, and
`e367781` restores element-at-a-time row loads for ComplexF64 and restores
the corresponding default transposed rank-k packing threshold.

No new actionable correctness finding emerged from the source review.
The callers of the new `vector_rows(rows, Val(R), ...)` specialization
ensure `(R-1)*W < rows <= R*W`. Complete vectors can therefore use a
constant all-lanes mask. Tuple masks for triangles and overlapping column
tails still use the original per-vector range calculation. TRSM retains
the original three-argument helper. The ComplexF64 load change preserves
the order of arithmetic and does not detect the machine or add global state.

The Float64 both-transposed packing policy is deliberately unchanged. Its
documented tradeoff is reviewed separately from the two kernel fixes.

## Method

The three source snapshots use Julia 1.13.0, one Julia thread, one OpenBLAS
thread, and separate package images built with `JULIA_IMAGE_THREADS=1`.
Every process checks that its loaded image has one partition. Revisions are:

- `4382a43`: before register-transposed row-block loads, for the real NN/TN comparison.
- `203d1c7`: the revision with the two reported M1 regressions.
- `e367781`: the requested fixes.

Initial process order is preblocks, before, after, after, before, preblocks. Each
process runs two rounds and reverses the algorithm order between rounds.
The second pass also reverses the seeded case order. Inputs use a fixed seed
per case, independent of revision. Five modes are measured: default without
workspace, default with workspace, NEON without workspace, OpenBLAS, and
forced default packing. The forced-packed closures bind their arguments
outside the timed call, avoiding the wrapper allocation in the previous
review's broad sweep.

Each round uses Chairmarks for 0.05 seconds, after a warm call. Short calls
are batched; output restoration is outside timing. Results use the median
of four round minima in the selected passes. The image-based real NN/TN cases use real alpha 0.7 and beta zero;
the referenced Xeon script uses alpha one, so absolute values are not an
identical-scalar comparison. At k <= 256 the default without workspace
performs one unpacked block, with the same arithmetic as the explicit
unpacked algorithm. Every case is compared with OpenBLAS before timing,
and the four InnerBLAS modes must agree bit for bit within each revision.

The Apple M1 has 8 GB of RAM and is on AC power with Low Power Mode off.
The previous review was on battery in Low Power Mode: its absolute times
must not be directly compared with this run. The machine is an active
desktop, has substantial swap use, and is not CPU-pinned. The battery was
charging from 3% to 8% during the run; the cause of timing drift was not
isolated. Matched OpenBLAS and NN timings provide controls for drift.

OpenBLAS varied substantially in the first pass, so all three revisions were
repeated in forward order as pass 3. `comparisons.tsv` and `real_rows.tsv`
summarize passes 2 and 3; all nine raw process records remain available.
Some individual controls still varied in those passes, despite aggregate
OpenBLAS ratios of 1.031 after/before and 0.995 after/preblocks. Those
aggregates do not establish stability of every case.

The primary conclusions below therefore use a second, interleaved check in
one process (`paired.jl`). All three source revisions are loaded as separate
modules and compiled from source under the same Julia settings; none uses an
InnerBLAS package image in this check. All methods are warmed before the
recorded rounds. Six rounds alternate revision order and case order, with
0.03-second measurements. Numerical outputs must agree bit for bit across
all three revisions and match OpenBLAS within tolerance. Every timed call
must report zero allocations. The real cases use the default explicit
`Unpacked` algorithm, alpha one and beta zero, matching the Xeon script's
scalars. The three regression cases retain alpha 0.7 and beta zero. The
same-process check supports the direction of the image-based results while
reducing their scheduling and clock confounding. It is a warm-JIT
measurement, not a package-image timing claim.

## Results

### Three reported cases

Times below are medians of six per-round minima in microseconds. Ratios are
medians of the six within-round after/before ratios, so they need not equal
the ratio of the two displayed median times.

| Case | 203d1c7 | e367781 | Paired ratio | Conclusion |
|---|---:|---:|---:|---|
| Default ComplexF64 CN, 96×96×96 | 241.687 | 176.854 | 0.732 | Row-load fix confirmed |
| NEON ComplexF32 NN, 9×24×96 | 6.4795 | 4.7500 | 0.736 | Whole-vector mask fix confirmed |
| Float64 TT with workspace, 15×262×3 | 2.458 | 2.500 | 1.014 | Packing policy unchanged |

ComplexF64 is back at the pre-block result: 4382a43 takes 176.792
microseconds, and the paired after/preblocks ratio is 1.0004. Its
after/before ratios range from 0.732 to 0.757 over the six rounds.
The ComplexF32 after/before ratios range from 0.731 to 0.742. The fixes
therefore remove substantial costs in both affected cases on this M1.

The third case still selects unpacked execution despite the workspace.
Forced packing at e367781 takes 1.875 microseconds in the same-process
check, versus 2.500 for BySize. This remains a measured local tradeoff,
not a new regression in these two commits. The upstream Xeon record
explains why the global threshold was retained after considering other
shapes; this single case does not invalidate that broader comparison.

### Real transpose(A)*B

The blocks do not break even on this M1 at either of the two main shapes.

| Type | m×n×k | TN before blocks, 4382a43 (µs) | TN at e367781 (µs) | Paired block/step ratio | NN at e367781 (µs) | Current TN/NN |
|---|---|---:|---:|---:|---:|---:|
| Float64 | 96×96×96 | 51.291 | 67.875 | 1.311 | 44.125 | 1.538 |
| Float64 | 64×64×256 | 63.375 | 80.813 | 1.277 | 55.812 | 1.448 |
| Float32 | 96×96×96 | 32.208 | 41.875 | 1.294 | 22.083 | 1.896 |
| Float32 | 64×64×256 | 43.292 | 51.792 | 1.195 | 29.271 | 1.769 |

Every within-round block/step ratio is greater than one for these four
cases. Their ranges are respectively 1.128–1.340, 1.274–1.279,
1.251–1.308, and 1.159–1.223. The NN controls are essentially unchanged
between revisions. The real TN after/before paired ratios are approximately
one, showing that this cost is already present at 203d1c7 rather than being
introduced by the two fixes at e367781.

**Remaining performance comment:** at `src/level3/gemm/tile.jl:338–347`,
real tiles still select register-transposed row blocks whenever `kc >= W`.
On the tested M1 shapes, Float64 takes roughly 28–32% more time and Float32
roughly 20–30% more time than the earlier element-at-a-time loads. These
results argue for retaining the step schedule as an explicit algorithm or
profile choice, or revisiting the selection with wider cross-machine
measurements. They do not support calling real block loads a portable win.
Any selection should respect the repository's rule that kernels do not
detect the machine. No assembly-based cause was established here.

The image-based sweeps point in the same direction: after/preblocks real
TN ratios over passes 2 and 3 range from 1.228 to 1.312 for Float64 and
1.149 to 1.241 for Float32 at the two main shapes. Their noisier controls
are preserved in `control_passes.tsv`; the interleaved figures above are
the stronger evidence. Absolute times remain specific to this active M1
desktop and should not be treated as calibrated peak throughput.

## Validation

[CI passed at e367781](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/38013537795).
The source review covers the complete two-commit diff, its tile callers,
existing remainder tests, and the supplied Xeon measurement record.
All 1,620 image-based timing rows pass their numerical checks and report no
allocations. All 270 interleaved timing rows report no allocations, and
their setup checks pass both cross-revision bitwise equality and the BLAS
comparison. Source hashes and image partition counts were verified for
all nine image-based processes.

All 234 local targeted bounds-checked cases pass, covering real and complex
multi-vector tiles, every transpose/conjugation pair, offset views with
reversed column strides, zero/nonzero beta, and guards around the output.
They ran after the timings. The full package suite is covered by the linked
CI run and was not rerun locally.

Review assessment: no new security or correctness issue found; both
targeted performance fixes are effective, with the real-row performance
limitation above; the partial-tile invariant and register-file rationale
are documented clearly. The unchanged generic and TRSM paths limit the
scope of the mask optimization.

## Reproduction

From the repository root, with the benchmark dependencies installed:

```sh
JULIA=/absolute/path/to/julia sh doc/measurements/pull_review_m1_20261010/run.sh /tmp/innerblas-m1-e367781
JULIA=/absolute/path/to/julia sh doc/measurements/pull_review_m1_20261010/repeat.sh /tmp/innerblas-m1-e367781
python3 doc/measurements/pull_review_m1_20261010/analyze.py
JULIA=/absolute/path/to/julia sh doc/measurements/pull_review_m1_20261010/paired.sh /tmp/innerblas-m1-e367781
python3 doc/measurements/pull_review_m1_20261010/analyze_paired.py
julia --startup-file=no --check-bounds=yes --project=bench doc/measurements/pull_review_m1_20261010/correctness.jl
```

Use a fresh temporary directory for the package images. Raw TSV files,
per-process TOML metadata, hashes, environment records, and the run log are
saved in this directory. No production source files are modified by this review.
