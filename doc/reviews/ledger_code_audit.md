# Ledger checks against the working tree

The remediation ledger has 236 unique finding identifiers. Every relative
report and measurement link resolves. Its descriptions identify review
concerns; statuses distinguish implementation, accepted contracts, partial
work and proposed optimizations. A documentation disposition does not imply
that an arithmetic limitation has been removed.

## Code and evidence boundaries

- TEST2-2 includes stable real-component normal inputs throughout
  `syrk_tests.jl`, including candidate tiles and reduction-block crossings.
  Seven rank-k ReTestItems items pass 918,377 assertions with forced bounds
  and four threads. The main GEMV file also uses stable component draws;
  its 14-item selection passes 620,869 assertions. GER passes 77,501 assertions
  across seven items after the same migration. [File fingerprints and runner
  scope](stable_input_validation.md) identify these checks. The two GEMV view items also use stable inputs
  and pass 427,072 assertions. Main TRSM/TRSV/TRMV and their shared fixture
  use stable component streams; 17 triangular items pass 574,635 assertions,
  and the dependent Tuned item passes 344. Packed GEMM uses stable inputs
  and passes 111,473 assertions across five items. GEMM tiles pass 37,812
  assertions across five items with stable panel inputs. Matrix stride, workspace
  and concurrency inputs are pinned, with 17,968 assertions across three items.
  Other matrix/auxiliary streams remain open.

- DOC-12 has a committed-tree inventory and evidence-retention policy.
  `dev/archive_budget.py` streams Git data without extracting or modifying it.
  Independent blob and gzip counts agree at the recorded commit. Raw archives
  remain tracked; no distribution-size reduction or completed migration is claimed.

- TRSM packed updates use exact-width remainder groups with the original
  broadcast-panel stride. Large order alone does not force left packing for
  at most NR RHS columns; explicit thresholds remain independent alternatives.
  Right unpacked groups retain single-column tails for Float32 NR=3 and complex
  NR>3. The M1 diagonal-copy experiment is absent from production.
- TRSM generated row solves remain inline. Both tested non-inline boundaries
  increase native image size despite lower first-call allocation. Budget records
  expose object sections with unknown-value handling. The separate retained
  CodeInstance inventory attributes compressed inferred payloads by method name,
  with identity-deduplicated totals and explicit exclusions. M1 lane-loop
  candidates retain warm regressions and are absent from production. TRSM-12
  retains an open compiler-data reduction opportunity. GEMM-5 also records
  separate accumulator/store noinline candidates: scoped payload reductions
  come with paired warm regressions, so neither patch is in production.
- `measure_gemm_profile(...; row_shapes)` ranks eligible KB settings with
  weighted complete transposed-A products. It preserves packed-tile scoring,
  threshold selection and defaults. ComplexF64 equivalent candidates are still
  canonicalized; shared TRSM drivers omit KB, while checked public wrappers
  intentionally retain algorithm-type specialization. Caller-weighted choices
  still need held-out performance validation for their actual workload.

- `test/runtests.jl` excludes the four `:codegen` items unless `--codegen` is
  supplied. The CI name filters partition the other 252 literal test items
  into 38 product items and 214 other items. These are source-inventory
  counts, not a full-suite execution result.
- `src/arithmetic.jl` supplies `tuple_replace`; norm lanes use explicit
  integer types. No `Base.inttype` or tuple `Base.setindex` call remains in
  `src/`. The L1-16 status describes this implementation and its recorded
  focused checks.
- `bench/calibration.jl` brackets calibration with load snapshots;
  `bench/machine.jl` supplies the stated metadata with unknown values.
  BENCH-27 is implemented. Live Linux behavior still needs external validation.
- `dev/check_helpers.jl`, TestUtils and the shared triangular fixtures supply
  the common references described by BENCH-31.
- `bench/rounds.jl` owns persistent composed workers. `bench/run.jl` records
  `composed-rounds` and checks the returned result. BENCH-35 is implemented;
  its allocation statistic covers one caller without worker orchestration.
- The generated GEMM row stores are present. The elementwise complex store
  still indexes vectors, so GEMM-5 is partial and GEMM-6 remains an experiment.
  The repeated tuple-store comparison passes 4,864 product and 1,192 direct-store
  validation cases; disturbed controls and no median gain support retaining
  the current implementation, not declaring a general performance resolution.
- GEMM-7 records pointer and broadcast-scheduling experiments separately.
  The row-first candidate is process-local to its measurement script; it is
  absent from the production kernel. The direct comparison covers 146,520
  bounds-checked edge/scalar cases and records candidate compilation cost.
  Its KU-dependent two-row M1 gains do not close the default-layout gap or
  establish cross-target suitability; disturbed timing controls are explicit.
- The unpacked GEMM driver uses reference loops for generic layouts. BySize
  reaches the packed driver only with a workspace and satisfied thresholds.
  GEMM-12 remains a performance opportunity, not a missing correctness path.
- GEMV separates matrix loads from vector addressing (L2-1), retaining
  two-component ComplexF64 loads for non-unit vector loops and the automatic
  streaming eligibility. Arithmetic parameters and defaults are unchanged.
  All 193,797 GEMV assertions and 69,728 protected-memory checks pass with
  forced bounds; fresh-process package-image reuse also passes. GEMV bodies
  run outside ReTestItems, so this does not
  certify its orchestration. The updated inspector passes 62 targeted native
  loop assertions with automatic bounds checks.
  L2-9 retains single-column remainders after two grouping experiments; L2-16
  retains the masked row pass after measuring faster but larger binary-tail
  dispatch. L2-6 accepts TRSV's documented register-budget exception. These
  three dispositions accept performance tradeoffs; they do not claim the
  unadopted candidates are validated or that all tuning opportunities are gone.
- Packed GEMM validates its declared workspace before quick returns.
  GEMM-13 is an accepted contract.
- Empty AXPY, AXPBY and SCAL bounds return zero after validating dimensions
  and scalars. L1-19 is fixed; 104 focused assertions and the complete local
  7,888-assertion Level 1 batch pass with bounds checks and four threads.
  AXPBY uses stable real-component inputs. The batch runs unchanged test bodies
  outside ReTestItems and does not certify its orchestration.
- Complex AXPY and SCAL comments distinguish nominal width, interleaved data
  size and logical broadcast counts. The plan and repository guidance state
  the same heuristic limits. L1-11 changes comments only in these kernels;
  parsed expressions match after normalizing source-location nodes.
- Main and BySize GEMM tests use StableRNG seeds and the shared real-component
  generator. All 111,898 assertions in their 12 test bodies pass with bounds
  checks and four Julia threads. The local runner evaluates unchanged bodies
  in separate modules; it does not validate ReTestItems orchestration.
  TEST2-2 remains open for other matrix and auxiliary input streams.
- Smith division in `src/arithmetic.jl` has no general extreme-range
  rescaling. CORE-17 is an accepted numerical limitation, not a fixed
  overflow algorithm.

The ledger's CI statement refers only to its linked baseline revision. Local
changes have the focused results recorded in individual rows. This audit
checks source/evidence consistency and does not rerun or certify all 236
findings. Target-specific performance results apply only to their captured
source and environment; old measurements do not establish current timings.

## Inventory reproduction

From the repository root, this reads literal test names and their tags:

```sh
python3 - <<'PY'
from pathlib import Path
import collections, re
counts = collections.Counter()
for path in Path('test').rglob('*_tests.jl'):
    for name, tail in re.findall(r'@testitem\s+"([^"\n]+)"([^\n]*)', path.read_text()):
        group = 'codegen' if ':codegen' in tail else (
            'products' if re.match(r'^(gemm|syrk|herk|profile algorithms:)', name) else 'other')
        counts[group] += 1
print(dict(counts))
ledger = Path('doc/reviews/remediation.md')
text = ledger.read_text()
ids = re.findall(r'^\| \[([A-Z0-9]+-\d+)\]', text, re.M)
assert len(ids) == len(set(ids)) == 236
for target in re.findall(r'\]\(([^)]+)\)', text):
    if not target.startswith(('https://', 'http://')):
        assert (ledger.parent / target.split('#')[0]).exists(), target
PY
```

This inventory assumes literal names with tags on the declaration line, as
used by the current test sources. It must be adapted if tests are generated
or declarations change format.

## Focused TRSM and weighted-tuning validation

All nine TRSM test bodies pass 303,483 assertions, including allocation analysis,
workspace guards, both substitution orders and remainder widths. The profile
test bodies pass 401 assertions with forced bounds checks, including
36 weighted-row assertions. The protected-memory child passes 69,728 assertions
for vector, matrix and workspace boundaries. These local checks do not establish
cross-target performance or certify ReTestItems orchestration; item bodies run
unchanged in isolated modules because the runner's inference stall is separate.

Final package-image reuse passes in a fresh process. The weighted M1 probe
passes 12 bitwise/zero-allocation product checks; its example selects the same
KB as full-tile timing and records substantial first-use setup cost.

## Rank-update completion

SYRK-2, SYRK-6 and SYRK-7 are implemented locally. Packed crossings skip empty
pieces and group two-vector complex tiles with two occupied row vectors.
Complete or padded input rows use plain loads; partial inputs and output
triangles retain their access restrictions. ProductBlocks supplies the same
reduction extents and beta schedule to GEMM and rank-k, including generic paths.
HERK shares real-diagonal handling between scaling and product paths.

All six rank-update item bodies pass 888,809 assertions, twelve focused GEMM
items pass 114,751, and the affected protected-memory sections pass 1,392.
These include independent block oracles, allocation analysis and concurrency.
Fresh-process image reuse passes. The isolated-body runner does not certify
ReTestItems orchestration or full CI.

NEON Float32 transposed rank-k uses PackThreshold(64, 0, 0, 96^3). Training,
validation, held-out and fresh confirmation cases total 365, with 730 bitwise
and warm-allocation checks. The fresh confirmation geometric-mean ratio is
0.952 and its worst ratio is 1.072. This does not bound every workload; portable
and other profile thresholds are unchanged. M1 paired packed medians improve,
but tiny wide-profile cases can regress and x86 performance is unmeasured.

## Tuning and calibration

NEON complex GEMM uses 32-byte 1x6. Named NEON profiles retain 2x4 for the
unpacked complex right solve, while packed updates use the GEMM tile.
TUNE-10 has M1 evidence for real 1x6; its AVX2 comparison remains open.
TUNE-19 has selection and fresh-shape confirmation records, including the
right-solve tradeoff. BENCH-29 uses unsigned load sums with measured chain
counts and records achieved-rate scope; peak load throughput remains unverified.

The tuning/calibration batch passes 2,981 harness/profile assertions, 144
NEON triangular-profile assertions, fresh package-image reuse and the theory
build. The production calibration comparison selects 16/8/4 chains at
16/32/64 bytes; paired times relative to the floating reference are about
0.86–0.88, 0.99 and 0.61–0.62 respectively. The metadata labels these as
achieved rates, not verified hardware peaks.

The final actual ReTestItems run passes all 36 harness/profile items and
3,125 assertions on the final tree with forced bounds and four Julia threads.
