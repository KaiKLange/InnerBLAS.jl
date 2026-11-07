# M1 simplification audit, 7 November 2026

The audit removes unused internal work and reduces default test compilation.
It does not change public arithmetic defaults. Keep `PackedTriangle`: repeated
solves provide a measured use case. Keep caller-weighted `row_shapes` as an
explicit setup option, but these M1 cases do not justify recommending it over
the existing profile. No public algorithm was removed on the basis of missing
callers or disturbed timings.

## Implemented simplifications

- Normalize ignored `Blocked` roles before tuning: the TRTRI update, and the
  GETRF and generalized-reduction panel. Preserve applicable native-precision
  validation, block size, crossover and meaningful roles.
- Remove unused packing byte helpers. Move the SYMV diagnostic accessor to its
  benchmark and the optional compilation probe catalogue out of package code.
  Production precompilation remains.
- Avoid ownership copies in the dense AD scalar-product helper. Views and
  wrappers retain the generic path. Share GEMM/SYMM tape, saved-value, return
  and beta-cotangent helpers without changing their formulas.
- Give every test an explicit CI domain, and allocation/AD tags where relevant.
  CI selection no longer depends on name fragments. The allocation job includes
  `@allocated` checks.
- Bound default tile and guard-page grids, retain full weekly sweeps, split
  profile allocation checks by type/profile, reuse SYMV high-precision references,
  and separate alternate GEMM AD algorithms from the default finite-difference test.

## Validation and source identity

Apple M1, Julia 1.13.0, native CPU target, one BLAS thread. Measurements ran
serially; the library harness uses one or two Julia caller threads. The base
commit was `0e8c9800a2487979bc654ceac452f45cad7e4afb`, with the uncommitted
implementation in this change. The harness diff hash is
`bd35f4c2c7f9381d2fb1df7d93a98a721f1cf5cfea07abf313eb9b149e79c929`.
The queue's independent binary-diff/untracked-content hash is
`3ef7daa3995000c7d73bfbbd0f45528ffc610217182ca34ed39e29d89ac77053`.
These hash different encodings. The queues rejected source changes; no source
was edited during their runs. This report and analysis files were added afterward.

Bounds-checked tests passed: 29,472 core assertions, 2,863 AD assertions,
76,448 factorization assertions and 31,702 selected full-sweep assertions:
**140,485 total**. These are targeted checks, not the entire repository suite.
The sweep includes all 12 profile-allocation items, including ComplexF32 AVX-512.
A final rerun of metadata, the probe catalogue, triangle harness, ignored roles
and dense AD helpers passed another 4,562 assertions after report preparation.
The Python analysis regenerated its tables and verified the raw archive hash.
The initial sandboxed attempt could not open a local worker socket and ran no
test items; the successful run used local worker sockets outside that sandbox.

Compilation diagnostics completed: precompile 461.93 s, native image 331.49 MiB,
`.ji` file 1.76 MiB, load 0.405 s. The selected first-use probes were Float64
and ComplexF64 `dotc`, with zero measured compilation during the call. The
requested TRTRI pattern matched no probe; this run provides no TRTRI first-use
result. Budget limits were disabled (zero), so `budget_pass=true` confirms
completion without configured violations, not compliance with a size/time cap.
No comparable old-source image was built; no compilation speedup is claimed.

## Optional setup APIs

Triangle timings include packing once and 1, 2, 4, 8 or 16 solves, with
caller-owned buffer allocation outside timing. Both sides and N/T are tested
at orders 64, 256 and 512, with 7, 16 and 48 right-hand sides respectively.
Numerical and zero-allocation checks passed. Initial full-type batches failed
calibration. Two predetermined repeats split each type into three shapes;
all accepted and excluded runs are retained.

For Float32 left transposed solves at order 256 with 16 right-hand sides,
persistent packing was 1.55–1.56 times faster than repeated ordinary packing
at four reuses, and 1.805 times at 16 reuses in both accepted repeats. Against
Fast, the same gains were 1.19 times and 1.38–1.39 times. This is a practical
reason to retain the API. It is not a universal improvement: over accepted
case/repeat observations, ordinary-packed/persistent ratios range from 0.70
to 1.81, and Fast/persistent from 0.38 to 1.39. Values below one favor the
nonpersistent option. Float64 order 256 and ComplexF64 order 64 still lack
accepted split records; no break-even claim is made for them.

Weighted row-shape tuning uses three training shapes and three different
held-out transposed GEMMs. Accepted records cover all four types. The ratio
of micro-panel-tuned time to weighted-tuned time ranges from 0.944 to 1.062,
with median 1.000 across accepted shape/repeat observations. There is no
consistent improvement in this grid. A setup method may select the same tile
as another method; these are comparisons of selected algorithms, not an
isolated row-block parameter experiment. Setup timings include compilation
in a fixed order and are not a fair cold-start comparison.

## Fast and library comparisons

Only paired Fast seed 713 passed calibration; seeds 711, 712 and 714 are
excluded. Within that accepted run, median default/Fast ratios were 1.22 for
Float64 17×23×513 GEMM, 1.40 for Float64 order-64 LU, 1.29 for Float32 order-256
SYMV and 1.39 for ComplexF64 769×64 TRSM. Float32 64×64 batch-4 GEMV regressed
(default/Fast 0.827), and ComplexF32 17×23×513 GEMM was slightly slower (0.957).
The QR peeled/unpeeled comparison was effectively tied. These single-run
observations prioritize follow-up; they do not justify a new default.

Library summaries require both backends to pass calibration within the same
comparison ID, caller count and pass. Empty cases and measurements below either
backend's calibrated minimum time are excluded. `libraries.csv` contains the
geometric mean of per-case OpenBLAS/InnerBLAS median-time ratios for each kernel
and type; individual-case minimum/maximum ratios are also retained. Values above
one favor InnerBLAS. Unsupported backend operations may be implemented as
compositions: consult the harness backend definitions before comparing algorithms.

There are 13 accepted paired library passes. Level 2 covers all four types at
one and two callers. Level 1 has accepted pairs for Float64/two, Float32/one,
ComplexF64/one and two, and ComplexF32/two. Level 3 has accepted pairs for all
four types at one caller; two-caller Level 3 remains unqualified.

The clearest remaining default-kernel gaps are real SYMV and TRMM. Single-caller
real SYMV has OpenBLAS/InnerBLAS geometric means 0.500 (Float32) and 0.597
(Float64); at two callers they are 0.786 and 0.852. Single-caller TRMM ratios
are 0.475 (Float32), 0.524 (Float64), 0.731 (ComplexF32), and 0.828 (ComplexF64).
These aggregate mixed flags and sizes; inspect per-case records before changing
a dispatch threshold. GEMM is much closer, with per-type geometric means in
0.98–1.17 on the accepted Level 3 passes.

Next performance work should isolate real SYMV's column updates, TRMM's side
and transpose schedules, and the batch-4 Fast GEMV regression. Preserve existing
reproducible association; use explicit Fast choices for reassociated variants.
Repeat the missing calibrated combinations on a quiet host before treating this
as a complete one/two-caller baseline. Further blind retries on this laptop are
not warranted by these results.

## Reproduction and retained evidence

`records.tar.gz` retains all 133 raw TOML records, including exclusions and the
compilation diagnostics. `qualification.csv` records acceptance of all runs:
62 performance records pass the numerical/allocation, source and 5% drift gates.
The compilation record is handled separately, as described above. Run:

```sh
python3 bench/results/2026-11-07_m1_simplification/analyze.py
```

This regenerates `qualification.csv`, `triangle.csv`, `row_shapes.csv`,
`paired_fast.csv` and `libraries.csv`. It verifies matching case fields for
backend comparisons. Raw files retain environment, calibration, numerical,
allocation, algorithm and source metadata.

The initial queue is reproducible with `dev/run_m1_audit.py --julia /path/to/julia`
under `caffeinate -is` on macOS. Use a fresh `--out` directory. The retained
`m1-simplification-repeat-run.py` and `m1-simplification-library-repeat-run.py`
use that same runner from the repository root for the two follow-up queues.
Copy `split_study.jl` into the repeat queue's output directory before invoking
the first script with `--julia` and `--out`. The scripts use fixed repetitions;
they do not retry until a favorable result appears. Keep heavy jobs serial.
