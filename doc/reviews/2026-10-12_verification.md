# Verification of the review and improvement proposals

Reviewed source: `7bc89ed`, whose kernel and harness code is unchanged from
`fbda9b7`. Scope: the [summary](2026-10-12_summary.md) and
[proposals](2026-10-12_improvements.md), with source inspection, selected M1
reproductions, and reconstruction of selected committed benchmark rows.
This is a targeted audit, not independent confirmation of all 275 retained
findings. The per-area reports and original fuzzers are absent from this checkout.

The review identifies real defects and useful test gaps. Its opening assurance,
several proposed implementations, and some measurement interpretations need
correction before the document serves as an implementation checklist.

## Assessment

| Dimension | Assessment |
| --- | --- |
| Correctness | Action required: the NRM2 failure and default mixed-precision failures reproduce |
| Memory safety | Action required: an accepted workspace view permits writes outside that view |
| Performance evidence | Harness defects confirmed; distinguish saved estimators, proposals, and unmeasured hypotheses |
| Maintainability | Useful grouping and priorities; missing evidence and overbroad claims weaken reproducibility |

## Reproduced findings

Run from the repository root at the reviewed source with Julia 1.13:

```sh
JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --project=. doc/reviews/verify_2026-10-12.jl
```

The [probe](verify_2026-10-12.jl) asserts the observed defects, so it is evidence
for this source, not a permanent correctness test. The run uses Apple M1,
Julia 1.13.0, and one Julia and BLAS thread. It does not measure performance.

- **L1-1:** `Nrm2Sequential` throws `MethodError` in
  `nrm2_sequential_medium` for all four BLAS types on contiguous and stride-two
  inputs containing a zero in the first otherwise ordinary group and at least
  one complete subsequent iteration. `lo::V` rejects the integer vector used
  by zero mode. A length of `17W*U` reproduces it. A length of `16W*U+1` does
  not; adding a tiny nonzero component to the first group also avoids this
  failure in the probe. Replace the summary's universal zero-containing-input
  claim with the actual mode-transition condition.
- **CORE-1:** a 64-by-64 Packed GEMM accepts an `IdentityUnitRange` workspace
  view starting at parent index 129. `pointer(ws, 1)` points to parent index 1.
  All 128 sentinel bytes before the view change, while the matrix result is
  correct. The probe allocates enough parent storage for all writes; it does
  not write beyond the parent allocation. This is a confirmed caller-buffer
  boundary violation, not merely an error-message defect.
- **L1-3:** default AXPY with `a=Float16(244)`, `x=Int8[126]`, and
  `y=[reinterpret(Float16, 0x9138)]` returns 30752. Converting the input to the
  compute type before the corrected FMA gives 30736, also the correctly rounded
  result of the exact product and sum. No explicit algorithm is passed.
- **L1-2:** default ROTG with `eta=nextfloat(Float16(0))`,
  `a=complex(0,eta)`, and `b=complex(127eta,255eta)` gives a normalization
  error `abs(c^2+abs2(s)-1)` of 0.2383270263671875 when evaluated in Float64.
- **CORE-2:** default AXPY on `Bool[true,true]` and output `Bool[false,true]`
  writes the first output element before throwing `InexactError` on the second.
- **F1/L1-4:** `Docs.undocumented_names(InnerBLAS)` returns
  `[:gerc!, :geru!, :rotg]`; the public doc bindings are missing.

## Corrections required in the review

### P2: qualify the assurance about default paths

Summary line 7 says no confirmed finding produces wrong bits on a default
path. The default AXPY and ROTG reproductions above contradict that statement.
The same paragraph also assures the central contracts despite the confirmed
workspace boundary violation. State the precise tested types, layouts, and
algorithms, and describe the exceptions. Do not equate a non-BLAS element type
with a non-default algorithm.

### P2: separate threshold selection from tile pruning

C7, proposals lines 459–469, correctly identifies a threshold-source ambiguity
in the default chooser order. It overstates the consequence: explicit
`gemm_profile(T, :neon)` and a measurement restricted to `register_files=(:neon,)`
can select NEON thresholds. An explicit threshold source would resolve this
without changing which tiles are measured.

Restricting M1 candidates to the NEON-labelled table would remove recorded
winners. The [M1 record](../measurements/gemm_row_blocks_m1_20261010/REPORT.md)
reports real-type winners from the AVX2 table, using `(32,3,4,1)` rather than
the sole real NEON tile `(64,1,6,1)`. These are finite measurements, not proof of
a universal optimum, but they directly contradict treating wider-table
candidates as useless. `Sys.ARCH` distinguishes architectures; it does not
identify the loaded x86 SIMD feature variant. Keep any candidate pruning as a
separate measured proposal.

### P2: correct the symmetric and Hermitian formulas

I2, proposals lines 1018–1020, gives the same adjoint updates for SYR2 and HER2.
Complex SYR2 needs `alpha*x*transpose(y) + alpha*y*transpose(x)`.
HER2 needs `alpha*x*adjoint(y) + conj(alpha)*y*adjoint(x)`, with a real diagonal.
For scalar `x=1+im`, `y=1-im`, and `alpha=1`, the symmetric update is 4 and
the proposed common adjoint update is 0. Define both contracts separately.
Likewise, I3 needs `Hermitian(A)` as the HEMV oracle, not `Symmetric(A)`.

### P2: make the proposed no-FMA job constrain JIT compilation

H3, proposals line 968, specifies only `JULIA_CPU_TARGET=x86-64`. This controls
code written to image caches, not session JIT code. Add the corresponding
`julia -C` target, propagate it to test subprocesses, and verify the executed
code variant. Otherwise the job can still use the host's FMA instructions.
See the [Julia documentation](https://docs.julialang.org/en/v1/manual/environment-variables/#JULIA_CPU_TARGET).
No no-FMA target was executed in this M1 audit; CORE-4 remains unverified here.

### P2: remove publication as a prerequisite for ARM CI

H1, proposals lines 942–944, and the roadmap make publication a prerequisite
for standard hosted ARM runners. Private repositories can use standard Linux
ARM runners against their plan's included minutes. macOS ARM also supports
private repositories. Check the account's allowance and an available image;
do not change repository visibility for this reason. See
[GitHub's announcement](https://github.blog/changelog/2026-01-29-arm64-standard-runners-are-now-available-in-private-repositories/).

### P2: retain the evidence needed to implement and verify the proposals

The summary explicitly refers to per-area reports outside the repository.
B10, proposals lines 309–312, additionally depends on absent `work/fuzz-*`
scripts and says Supposition is already a test dependency, although it is
absent from `Project.toml`. Preserve minimal reproducers, exact source and
environment, outputs, and the finding-ID mapping before presenting all totals
as independently reproducible. Add or replace the shrinking dependency as an
explicit choice. Confirmation status and severity should remain separate fields.

### P2: distinguish the calibration defect from an unmeasured replacement

Summary line 52 describes an L2-resident point used for the L3 summary and
suggests about 17 GB/s instead of 195.5. The wrong-level selection is real.
In the cited record, 195.52086 GB/s comes from a 370,728-byte sample, below
the private 1 MiB L2. The next sample above L2 is 1,482,910 bytes at
17.01106 GB/s, already beyond the 1,441,792-byte L3 share per caller. It does
not establish the missing L3 plateau. Report insufficient sampling separately
from the invalid fallback. `bench/model.jl` uses sweep interpolation when a
full corresponding sweep exists, so the bad level summary does not imply
that every roofline result uses that value.

## Confirmed harness findings and numerical qualifications

BENCH-1 through BENCH-4 are supported by source inspection: headline latency
takes the fastest sample across workers; backend comparison does not require
matching batch protocols; GER copies `y` rather than its output `A`; and the
calibration fallback searches outside the requested level's interval.
GER's aliasing is within one caller's batch, not a demonstrated shared-output
race between concurrent callers.

For Float64 GER at 512-by-512, eight callers, pass 2, the committed
[InnerBLAS record](../measurements/level2_skylake-avx512_20261004_innerblas_c8_23d39b35.toml)
and [MKL record](../measurements/level2_skylake-avx512_20261004_mkl_c8_a76156a5.toml)
both use batch 3:

| Statistic | InnerBLAS, microseconds | MKL, microseconds | InnerBLAS/MKL |
| --- | ---: | ---: | ---: |
| Minimum across samples and callers | 214.428 | 261.507667 | 0.819968 |
| Median of round slowest callers | 341.2705 | 275.1605 | 1.240260 |

The saved statistics reverse the ordering. These GER rows also use the defective
output-copy protocol, so they do not establish which backend wins for the
intended workload. G3 proposes the **minimum** of round slowest callers; that
statistic is not present in these saved rows. Label the
1.24 example as a median-based ratio, not the measured result of the proposed
replacement. Existing `aggregate_calls_per_second` and `per_caller_relative`
already use slowest-worker statistics; not every concurrent metric is affected.

The weekly smoke job does omit GEMM and SYRK: five suite files exist, including
`bench/suites/syrk.jl`, while CI runs three. The implementation guide's four-suite
inventory is also incomplete. This part of the incoming review correctly
identifies documentation and coverage that need repair.

## Smaller corrections and limits

- F3's claim that the consolidation removed the only register-budget numbers
  is false: `src/algorithms.jl` and `CLAUDE.md` retain 64, 32, and 384 bytes.
  Restoring the plan's explanation and provenance table is still useful.
- B6 should extend existing TRSV/TRMV exceptional-input coverage rather than
  describe it as absent; `test/trsv_tests.jl` already covers several type,
  triangle, operation, and diagonal combinations.
- Tuple allocation and failed `OncePerProcess` initialization have supporting
  Julia-source evidence. They were not subjected to a complete parameter or
  interruption sweep in this audit.
- ROTG returning zero `c` and `s` for overflowing real `r` is a robustness
  opportunity; the existing accuracy promise explicitly assumes representable
  `r`. Keep it distinct from the reproduced ComplexF16 accuracy failure.
- Performance hypotheses, original review counts, all claimed historical
  speedups, and the complete proposed roadmap were not independently validated.

## Priority

Address the workspace boundary violation and the NRM2 mode-transition failure
with narrow regression tests first. Then fix mixed-precision/default numerical
contracts and the harness's output and comparison protocols. Correct the
review's evidence and formula errors before using it to expand the API. Keep
new kernels, architecture-based pruning, and compile-cost optimizations as
separate measured work.
