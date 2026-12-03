# M1 QR and TRMM policy measurements, 2026-10-24

This record measures the initial QR/TRMM policy at its October 24 revision.
The current policy also covers other kernel families and derivatives; its
contract is documented in the [guide](../../doc/src/guide.md) and
[docstring](../../src/fast.jl). These historical timings do not establish
performance of later revisions.

Reproduce the workload from the repository root with the benchmark environment
instantiated:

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
are summarized in [`2026-10-24_fast_policy.csv`](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-24_fast_policy.csv).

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

Open measurement and optimization work is tracked in the
[implementation plan](../../doc/implementation_plan.md).
