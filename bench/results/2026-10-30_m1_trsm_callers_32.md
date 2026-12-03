# M1 32-bit TRSM callers and layouts, 2026-10-30

The explicit NEON profile retains the sampled Float32 right-solve benefit with
one and two callers and with one strided operand. ComplexF32 also benefits in
most configurations, but transposed solves with strided A include a 5.6%
worst-case slowdown. Both operands row-strided take generic fallbacks and show
no systematic benefit. Portable defaults remain unchanged.

## Method

Clean source `95adaed`, Apple M1 on AC power with low-power mode disabled,
Julia 1.13.0, native `apple-m1` image, automatic bounds checks and one BLAS
thread. Benchmark manifest hash:
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Source stayed unchanged throughout. All 864 rows in 24 configurations pass
residual and allocation checks; all configurations pass the 5% calibration
limit. Every worker is checked on every pass. No repeats were needed.

The grid uses right-side lower non-unit triangles, orders 255/513, B row counts
7/16/48, alpha 0.75 and N/T flags. Complex T is unconjugated. Each process
compares the portable profile with `gemm_profile(T, :neon).trsm`, with private
operands and algorithm-sized workspace for every worker. Variants are prewarmed
before calibration. Three shuffled passes use 30 synchronized rounds each;
restoration is outside timing. Dense cases use one and two callers. Padded and
row-strided views use two callers. Both operands are padded and offset in view
cases, with row stride two added to the named operands. Actual strides are
recorded. Four callers are not covered by this experiment.

## Calibrated comparisons

Ratios are candidate/default slowest-worker median times, paired by pass and
reduced to the median of three ratios per case. Each group contains six cases;
the table gives geometric mean / worst, with lower being better. Means are
not application-weighted speedups. Per-case pooled median and aggregate
throughput ratios are also in the [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_callers_32.csv).

| Callers | Layout | Type | op(A) | Mean / worst |
|--:|:--|:--|:--|--:|
| 1 | dense | ComplexF32 | N | 0.937 / 0.995 |
| 1 | dense | ComplexF32 | T | 0.710 / 0.997 |
| 1 | dense | Float32 | N | 0.296 / 0.373 |
| 1 | dense | Float32 | T | 0.296 / 0.372 |
| 2 | dense | ComplexF32 | N | 0.937 / 0.996 |
| 2 | dense | ComplexF32 | T | 0.710 / 0.998 |
| 2 | dense | Float32 | N | 0.296 / 0.373 |
| 2 | dense | Float32 | T | 0.296 / 0.373 |
| 2 | padded | ComplexF32 | N | 0.954 / 0.998 |
| 2 | padded | ComplexF32 | T | 0.701 / 0.959 |
| 2 | padded | Float32 | N | 0.297 / 0.375 |
| 2 | padded | Float32 | T | 0.319 / 0.517 |
| 2 | strided-a | ComplexF32 | N | 0.958 / 0.999 |
| 2 | strided-a | ComplexF32 | T | 0.739 / 1.056 |
| 2 | strided-a | Float32 | N | 0.299 / 0.377 |
| 2 | strided-a | Float32 | T | 0.336 / 0.580 |
| 2 | strided-ab | ComplexF32 | N | 1.001 / 1.003 |
| 2 | strided-ab | ComplexF32 | T | 0.999 / 1.002 |
| 2 | strided-ab | Float32 | N | 1.000 / 1.000 |
| 2 | strided-ab | Float32 | T | 1.001 / 1.002 |
| 2 | strided-b | ComplexF32 | N | 0.850 / 0.926 |
| 2 | strided-b | ComplexF32 | T | 0.859 / 0.941 |
| 2 | strided-b | Float32 | N | 0.585 / 0.671 |
| 2 | strided-b | Float32 | T | 0.591 / 0.678 |

These results support precision- and layout-specific explicit choices, not a
uniform NEON preference. The large Float32 ratios are particular to the tested
small output widths and triangular orders; the earlier profile grid showed
smaller gains. Upper triangles, unit diagonals, conjugation, four callers,
other machines, compilers and first-call latency remain outside this grid.
Separate reports cover [four callers](2026-10-30_m1_trsm_four32.md),
[selected flag/view combinations](2026-10-30_m1_trsm_flagviews.md) and
[first use](2026-10-30_m1_choice_latency.md), with their own limits.

## Records and reproduction

All records are complete and source-stable. IDs identify raw TOML filename
suffixes under ignored `doc/measurements/`. Each record has 36 rows.

| Callers | Layout | Type | op(A) | ID | Drift |
|--:|:--|:--|:--|:--|--:|
| 1 | dense | Float32 | N | da0b65d3 | 0.932% |
| 1 | dense | Float32 | T | 9497eae4 | 1.848% |
| 1 | dense | ComplexF32 | N | 2db435a0 | 1.873% |
| 1 | dense | ComplexF32 | T | b4668474 | 4.775% |
| 2 | dense | Float32 | N | d5cd8c37 | 0.257% |
| 2 | dense | Float32 | T | 4b9677de | 1.238% |
| 2 | dense | ComplexF32 | N | 7bee28f2 | 0.546% |
| 2 | dense | ComplexF32 | T | 0911239e | 0.720% |
| 2 | padded | Float32 | N | 7000c24f | 0.417% |
| 2 | padded | Float32 | T | 445a0e34 | 0.501% |
| 2 | padded | ComplexF32 | N | 341aac72 | 0.233% |
| 2 | padded | ComplexF32 | T | a9d1d077 | 0.601% |
| 2 | strided-a | Float32 | N | 486cc103 | 2.446% |
| 2 | strided-a | Float32 | T | 89f154e8 | 1.062% |
| 2 | strided-a | ComplexF32 | N | 80ed088c | 3.760% |
| 2 | strided-a | ComplexF32 | T | 97538043 | 1.238% |
| 2 | strided-b | Float32 | N | a42cca80 | 2.725% |
| 2 | strided-b | Float32 | T | 13153d05 | 0.192% |
| 2 | strided-b | ComplexF32 | N | a9138225 | 1.067% |
| 2 | strided-b | ComplexF32 | T | 575196c7 | 0.193% |
| 2 | strided-ab | Float32 | N | 4e35440e | 2.047% |
| 2 | strided-ab | Float32 | T | 946aa2ae | 1.731% |
| 2 | strided-ab | ComplexF32 | N | 759e7c63 | 1.343% |
| 2 | strided-ab | ComplexF32 | T | 00aea258 | 0.611% |

Instantiate the benchmark environment, then run each configuration serially:

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 caffeinate -i \
  julia +1.13 --threads=2 --startup-file=no --check-bounds=auto \
  --project=bench bench/trsm_callers.jl 2 strided-b Float32 N
```

Use Float32/ComplexF32, N/T, dense callers 1/2, and two callers for padded,
strided-a, strided-b and strided-ab. The expanded shared caller tests passed
807 assertions covering all four native types, views, private storage,
residuals and worker allocations before these measurements.
