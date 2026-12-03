# M1 TRSM profile measurements, 2026-10-29

The NEON profile improves every tested right-side Float64 solve, with mean
time ratios of 0.526 for normal and 0.534 for transposed A relative to the
portable profile. It regresses on complex right-side solves. For those cases,
the portable unpacked algorithm is the promising candidate instead. These
results motivate held-out measurements; no kernel or portable default changed.

## Method and validation

Clean source `0855502`, Apple M1 on AC power with low-power mode disabled,
Julia 1.13.0, native `apple-m1` image, automatic bounds checks, one Julia caller
and one BLAS thread. The benchmark manifest hash is
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
No source changed during measurement. Each type/side/transpose batch runs in
its own process, prewarms all variants and calibrates before and after three
shuffled passes. Inputs are restored outside timing. Residual checks use
reference precision and the solve's stated rounding depth and underflow weight;
results are checked once per case/variant and reused in later passes.
Allocation checks run for every row. All 1,080 rows in 14 records pass both.

Inputs are well-conditioned dense lower triangles, with non-unit diagonal,
alpha 0.75, orders 191/384/767 and right-hand-side widths 8/32/96. For right
solves, width means rows of B. Complex transpose is unconjugated. The default
is the portable `Sided` algorithm; packed and unpacked variants use its selected
side's parameters, and NEON uses `gemm_profile(T, :neon).trsm`. Every variant
receives its own required workspace size. The residual is a backward-error
check, not a condition-independent solution-error guarantee.

Both original left-normal batches failed the 5% calibration gate. Repeating
one order per process recovered calibrated evidence except Float64 order 384,
whose repeat still failed. Its ratios remain exploratory and are excluded
below. No thresholds were inferred from disturbed runs.

## Calibrated comparisons

Each case ratio is the median of three paired per-pass candidate/default times.
The table gives geometric mean / worst ratio across cases; lower is better.
Aggregates are not application-weighted speedups. Float64 left-normal includes
only six cases at orders 191 and 767; all other groups include nine cases.

| Type | Side / op(A) | NEON | Portable packed | Portable unpacked |
|:--|:--|--:|--:|--:|
| Float64 | L / N | 1.002 / 1.009 | 1.242 / 1.784 | 0.967 / 1.002 |
| Float64 | L / T | 1.001 / 1.003 | 1.073 / 1.464 | 1.079 / 1.293 |
| Float64 | R / N | 0.526 / 0.719 | 1.096 / 1.245 | 1.001 / 1.003 |
| Float64 | R / T | 0.534 / 0.725 | 1.066 / 1.163 | 1.000 / 1.001 |
| ComplexF64 | L / N | 0.999 / 1.003 | 0.983 / 1.294 | 1.027 / 1.266 |
| ComplexF64 | L / T | 0.999 / 1.001 | 1.105 / 1.267 | 1.000 / 1.002 |
| ComplexF64 | R / N | 1.048 / 1.157 | 1.029 / 1.267 | 0.891 / 0.999 |
| ComplexF64 | R / T | 1.084 / 1.168 | 1.023 / 1.206 | 0.933 / 0.999 |

These results do not justify a broad NEON preference across element types or
operations. Forcing packing can be substantially slower even within one
family. Held-out dimensions, multiple callers and layouts have separate
[measurement reports](2026-10-30_m1_summary.md). Upper triangles, conjugation, unit
diagonals, other precisions, other machines and compilation costs are outside
this timing grid, although the harness tests cover the solve flags and
zero-scalar behavior.

The [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-29_m1_trsm_profiles.csv) retains all runs, including failed
calibration, with the `disturbed` flag. Filter those rows before making
performance claims. Original left-normal runs and their replacements must not
be pooled. All other groups use their original calibrated runs.

## Records

Record IDs identify the filename suffix of ignored TOML records in
`doc/measurements/`. All records are complete and source-stable. Dates are
October 30 UTC and October 29 locally.

| Batch | ID | Rows | Drift | Use |
|:--|:--|--:|--:|:--|
| trsm-profiles-ComplexF64-L-N | 459ba07b | 108 | 5.355% | Exploratory |
| trsm-profiles-ComplexF64-L-T | 048ccb6e | 108 | 0.479% | Calibrated |
| trsm-profiles-ComplexF64-R-N | 786220e1 | 108 | 1.983% | Calibrated |
| trsm-profiles-ComplexF64-R-T | 2bb20706 | 108 | 0.565% | Calibrated |
| trsm-profiles-Float64-L-N | e0eff8a5 | 108 | 10.186% | Exploratory |
| trsm-profiles-Float64-L-T | 501d8b33 | 108 | 1.849% | Calibrated |
| trsm-profiles-Float64-R-N | c3a56dfd | 108 | 1.849% | Calibrated |
| trsm-profiles-Float64-R-T | 2fcae660 | 108 | 1.873% | Calibrated |
| trsm-small-ComplexF64-L-N-191 | 7bf47e02 | 36 | 1.922% | Calibrated |
| trsm-small-ComplexF64-L-N-384 | 3f9d5085 | 36 | 0.781% | Calibrated |
| trsm-small-ComplexF64-L-N-767 | 48f056a6 | 36 | 0.562% | Calibrated |
| trsm-small-Float64-L-N-191 | b36fbbb0 | 36 | 1.873% | Calibrated |
| trsm-small-Float64-L-N-384 | 3b0134f1 | 36 | 6.011% | Exploratory |
| trsm-small-Float64-L-N-767 | 8d0d3776 | 36 | 2.683% | Calibrated |

## Reproduction

Instantiate the benchmark environment. Run each type/side/transpose batch
serially, using Float64 or ComplexF64, L or R, and N or T:

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 caffeinate -i \
  julia +1.13 --threads=1 --startup-file=no --check-bounds=auto \
  --project=bench bench/trsm_profiles.jl Float64 R N
```

For a smaller left-normal repeat, use the same process settings and execute:

```julia
include("bench/trsm_profiles.jl")
T, order = Float64, 191 # also ComplexF64 and orders 384/767
variants_main(trsm_profile_cases(T, 'L', 'N'; orders=(order,));
              suite="trsm-small-$(T)-L-N-$(order)", prewarm=true)
```

The harness was validated before these runs: 2,167 focused assertions for
TRSM flags, residual rejection, restoration, ownership and concurrent
allocations, plus 5,232 shared-harness regression assertions passed.
