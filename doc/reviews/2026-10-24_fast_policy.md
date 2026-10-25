# Explicit QR and TRMM performance policy

`Fast()` selects existing QR and TRMM algorithms using explicit thresholds,
dimensions, element types, layout and workspace availability. Ordinary
defaults are unchanged. The policy introduces no new arithmetic kernel,
machine detection, workspace allocation or compiler fast-math transformation.

With workspace, QR uses `blocked_geqrf(T)` with the policy's trailing-panel
crossover, initially 64. Without workspace it uses the ordinary default.
For real transposed left TRMM with unit-stride operands of the same BLAS type,
packing is selected from order 128 and 128 output columns. For complex
transposed left TRMM, packing is skipped when both dimensions are at most 512.
Other cases retain the default selection. Generic element types retain their
default implementations.

These thresholds follow the exploratory M1 measurements in
[`2026-10-24_m1_performance.md`](2026-10-24_m1_performance.md). They are fields
of the algorithm and can be changed by the caller. They are not claimed to
be optimal on other machines or for every shape. `Fast()` currently applies
only to direct QR and TRMM calls, not to other compositions or derivatives.

The policy can change the default accumulation order. Its accuracy queries
cover every selected path, including calls without workspace. Workspace size
queries take the policy; the TRMM query conservatively covers all transpose
flags and layouts for the given dimensions. Supplied workspace is checked
before a path elects not to use it.

## Validation

All five focused test items passed on Julia 1.13.0 on the M1: 5,701 checks
with bounds checks forced on, including all 16 static allocation checks.
The run used one Julia thread: the task-isolation check passed, but it did
not exercise simultaneous execution on several cores.
The runner took 14.3 minutes and peaked at 1,242 MiB resident memory under
heavy host memory pressure. Most test time was compilation; this is not a
measurement of incremental `Fast()` compile cost. Tests used the resolved
`Pkg.test` environment, normal optimization and `--compiled-modules=existing`
to avoid rebuilding the whole package image.
The Documenter build also passed, including guide examples, public-name
coverage and cross-references.

The focused tests cover all four BLAS element types, zero and remainder
sizes, tall and wide QR, both TRMM sides, all transpose and triangle flags,
unit diagonals, strided and generic layouts, mixed and fallback types,
zero-scalar handling, errors before mutation, accuracy bounds, static
allocation checks and concurrent-call isolation.

Run them with:

```julia
using Pkg
Pkg.test(; test_args=["^Fast:"], julia_args=["--check-bounds=yes"])
```

`bench/fast_policy.jl` compares the policy with defaults and the manually
selected algorithms. It includes square and rectangular shapes, three
shuffled passes, numerical and allocation checks, and calibration before and
after timing. Run it separately from tests:

```sh
julia --startup-file=no --check-bounds=auto --project=bench bench/fast_policy.jl
```

## M1 confirmation measurements

Both confirmation runs used Julia 1.13.0, normal optimization, automatic
bounds checks, one Julia caller and one BLAS thread on the same Apple M1.
The records report **low-power mode** before and after both runs, unlike the
earlier normal-power measurements. Do not compare their absolute timings
with the earlier report.

The first run exceeded the 5% calibration-drift limit by a large margin:
61.13%. The second compiled and warmed every timed variant before the first
calibration. Its drift was 10.77%, still above the limit. Both records are
therefore **exploratory**, not evidence for changing portable defaults or
fine-tuning thresholds. Source fingerprints stayed unchanged during each run.

Each run contains 270 timing rows: 30 cases, three variants and three shuffled
passes. All numerical checks passed, and every row's runtime allocation check
reported zero. Numerical validation uses the first pass and is reused for
later passes with identical seeded inputs. The second run's median timings
are summarized in [`2026-10-24_fast_policy.csv`](2026-10-24_fast_policy.csv).

The table takes the median of the three per-pass medians, in milliseconds.
The default column uses the ordinary QR algorithm and TRMM without workspace;
`Fast()` receives workspace queried with the policy. The manual column selects
the same inner algorithm and workspace behavior as `Fast()`.

| Kernel | Type | Shape | Default | Fast | Manual | Default / Fast |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| QR | Float64 | 512 × 512 | 23.371 | 10.252 | 10.239 | 2.28 |
| QR | ComplexF64 | 512 × 512 | 68.127 | 34.894 | 34.699 | 1.95 |
| Left transposed TRMM | Float64 | 512 × 512 | 12.925 | 6.950 | 6.969 | 1.86 |
| QR | Float64 | 192 × 256 | 1.883 | 1.118 | 1.123 | 1.68 |
| QR | ComplexF64 | 192 × 256 | 5.522 | 3.377 | 3.379 | 1.64 |
| Left transposed TRMM | Float64 | 192 × 256 | 1.112 | 0.643 | 0.642 | 1.73 |

Across all 30 cases, the observed median for `Fast()` was within 1% of its
manual selection. The apparent large regressions of the first run did not
repeat. Complex transposed TRMM matched the unpacked ordinary call, as the
policy intends; the benefit of avoiding its workspace packing comes from the
earlier variant comparison. The smaller differences are below what these
disturbed runs can establish. No threshold was changed after the confirmation
measurements.

The sample does not establish performance for Float32 or ComplexF32, tiny
calls, concurrent callers, other CPUs, or shapes beyond the measured range.
Those types have correctness and allocation coverage. Incremental compilation
cost and package-image size also remain unmeasured.

Local raw records and logs are retained under the ignored `doc/measurements/`
directory:

- `fast-policy_apple-m1_20261024_innerblas_c1_ba415330.toml`: first run.
- `fast-policy_apple-m1_20261024_innerblas_c1_04018e95.toml`: prewarmed run.
- `fast-policy_20261024.log`, `fast-policy-warm_20261024.log`,
  `fast-policy-tests_20261024.log` and `fast-policy-docs_20261024.log`.

The prewarmed record names base commit
`e12062fb8f7f1991dc91fe4924cb376f9684ee70` plus the local policy changes,
with source-diff hash
`35ce106075e9ed7dc27c93291e920be9ccd5abff99efee6e93c6113abbb5ab28`.
