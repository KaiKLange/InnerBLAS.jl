# M1 TRSM callers and layouts, 2026-10-30

The explicit NEON choice for Float64 right-side solves retains its benefit
with one and two dense callers, and with strided output. The portable
unpacked ComplexF64 choice has smaller, layout-dependent benefits. Most
four-caller configurations still lack calibrated evidence after smaller
repeats. These results support bounded explicit choices, not portable default
changes or a blanket NEON preference.

## Method

Clean source `df9de2b`, Apple M1 on AC power with low-power mode disabled,
Julia 1.13.0, native `apple-m1` image, automatic bounds checks and one BLAS
thread. The benchmark manifest hash is
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Source stayed fixed during all runs. Each configuration gets its own process,
prewarms every variant and calibrates before and after measurement. Three
shuffled passes use 30 synchronized rounds each. Every worker owns A, B and
its algorithm-sized workspace; restoration is outside timing. Every worker's
residual and allocation status is checked on every pass.

Right solves use lower non-unit triangles, orders 255/513, B row counts
7/16/48 and alpha 0.75. N and unconjugated T are separate batches. Float64
compares the portable profile with `gemm_profile(Float64, :neon).trsm`;
ComplexF64 compares it with `gemm_profile(ComplexF64, :default).trsm.right.unpacked`.
Dense layouts run with one, two and four callers. Padded and row-strided views
run with two callers. Both operands are padded and offset in every view case;
`strided-a`, `strided-b` and `strided-ab` add row stride two to the named operands.
Actual strides are recorded. This exercises real views rather than a case
label applied to dense inputs.

Seven original configurations exceeded the 5% calibration gate. Each was
repeated in two smaller batches, one triangle order per process. Failed runs
remain exploratory; they are not pooled with the calibrated data. These are
finite-grid, warmed measurements, not claims about all shapes, precisions,
flags, machines, compilers or first-call latency.

## Calibrated results

Ratios are candidate/default slowest-worker median times, paired within each
pass, then reduced to the median of three pass ratios for each case. The table
gives geometric mean / worst across cases; lower is better. Means are not
application-weighted speedups. Each complete configuration contains six cases.
A three-case entry covers only the specified triangle order.

| Callers | Layout | Type | op(A) | Cases | Mean / worst |
|--:|:--|:--|:--|--:|--:|
| 1 | dense | ComplexF64 | N | 6 | 0.919 / 1.000 |
| 1 | dense | ComplexF64 | T | 6 | 0.969 / 1.000 |
| 1 | dense | Float64 | N | 6 | 0.585 / 0.704 |
| 1 | dense | Float64 | T | 6 | 0.598 / 0.744 |
| 2 | dense | ComplexF64 | N | 6 | 0.914 / 1.000 |
| 2 | dense | ComplexF64 | T | 6 | 0.962 / 1.008 |
| 2 | dense | Float64 | N | 6 | 0.588 / 0.704 |
| 2 | dense | Float64 | T | 6 | 0.597 / 0.720 |
| 2 | padded | ComplexF64 | N | 6 | 0.916 / 0.987 |
| 2 | padded | ComplexF64 | T | 6 | 0.989 / 1.013 |
| 2 | padded | Float64 | N | 3 | 0.584 / 0.690 |
| 2 | padded | Float64 | T | 6 | 0.608 / 0.744 |
| 2 | strided-a | ComplexF64 | N | 6 | 0.899 / 0.983 |
| 2 | strided-a | ComplexF64 | T | 6 | 0.996 / 1.006 |
| 2 | strided-a | Float64 | N | 6 | 0.601 / 0.739 |
| 2 | strided-a | Float64 | T | 6 | 0.706 / 1.015 |
| 2 | strided-ab | ComplexF64 | N | 6 | 0.997 / 1.010 |
| 2 | strided-ab | ComplexF64 | T | 6 | 1.016 / 1.082 |
| 2 | strided-ab | Float64 | N | 6 | 1.008 / 1.033 |
| 2 | strided-ab | Float64 | T | 6 | 1.000 / 1.008 |
| 2 | strided-b | ComplexF64 | N | 6 | 0.999 / 1.004 |
| 2 | strided-b | ComplexF64 | T | 6 | 0.997 / 1.013 |
| 2 | strided-b | Float64 | N | 6 | 0.750 / 0.783 |
| 2 | strided-b | Float64 | T | 6 | 0.604 / 0.641 |
| 4 | dense | Float64 | T | 6 | 0.605 / 0.747 |

The padded Float64 N entry covers order 513 only. Order 255 remains unresolved.
Four-caller Float64 N and ComplexF64 N/T have no calibrated results after their
smaller repeats; the last Float64 N repeat reached 45.429% drift. The sole
calibrated four-caller group is Float64 T, with 4.651% drift, so it should not
be generalized to the other configurations.

Layout changes can alter algorithm selection. Both row-strided operands use
the generic fallback for these algorithms and show no systematic gain. A
single strided operand can retain a tiled path. In particular, strided B
retains the Float64 advantage in the calibrated repeats. The ComplexF64 choice
is close to unchanged for strided B and for transposed cases with strided A.
Small differences in those groups should not be treated as robust speedups.

All 1,260 rows across 42 runs pass numerical and allocation checks. The
[all-runs CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_callers_all.csv) retains failed calibration
with `disturbed=true`. The [selected CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_callers_selected.csv)
uses the latest non-disturbed record for each caller/layout/type/flag/shape;
it contains 147 of 168 planned cases. Both CSVs include pooled median and
aggregate throughput ratios as well as slowest-worker ratios. No averaging
combines disturbed and calibrated runs or silently fills missing cases.

## Records and reproduction

Raw TOML files are ignored under `doc/measurements/`. The table identifies
all runs, including excluded ones. Original batches have 36 rows; smaller
order-specific repeats have 18 rows. Every record is complete and source-stable.

| Callers | Layout | Type | Batch | ID | Drift | Use |
|--:|:--|:--|:--|:--|--:|:--|
| 1 | dense | Float64 | trsm-callers-N | 0f01d634 | 4.277% | Calibrated |
| 1 | dense | Float64 | trsm-callers-T | 1b474fd8 | 1.862% | Calibrated |
| 1 | dense | ComplexF64 | trsm-callers-N | 7e52a788 | 1.898% | Calibrated |
| 1 | dense | ComplexF64 | trsm-callers-T | 2fda58e2 | 0.454% | Calibrated |
| 2 | dense | Float64 | trsm-callers-N | 1ab88e4e | 2.365% | Calibrated |
| 2 | dense | Float64 | trsm-callers-T | 5c671c80 | 0.745% | Calibrated |
| 2 | dense | ComplexF64 | trsm-callers-N | 5c54b0ca | 3.872% | Calibrated |
| 2 | dense | ComplexF64 | trsm-callers-T | 1806e0b7 | 1.456% | Calibrated |
| 4 | dense | Float64 | trsm-callers-N | 77a54dfe | 12.417% | Exploratory |
| 4 | dense | Float64 | trsm-callers-T | 148c52b9 | 4.651% | Calibrated |
| 4 | dense | ComplexF64 | trsm-callers-N | f14cf410 | 11.810% | Exploratory |
| 4 | dense | ComplexF64 | trsm-callers-T | 9f14e652 | 15.460% | Exploratory |
| 2 | padded | Float64 | trsm-callers-N | 3114eb21 | 10.466% | Exploratory |
| 2 | padded | Float64 | trsm-callers-T | 4527af66 | 3.158% | Calibrated |
| 2 | padded | ComplexF64 | trsm-callers-N | a5287070 | 2.745% | Calibrated |
| 2 | padded | ComplexF64 | trsm-callers-T | 520bcc97 | 2.994% | Calibrated |
| 2 | strided-a | Float64 | trsm-callers-N | bd27dada | 3.036% | Calibrated |
| 2 | strided-a | Float64 | trsm-callers-T | 04f559ff | 4.643% | Calibrated |
| 2 | strided-a | ComplexF64 | trsm-callers-N | f130c81d | 2.847% | Calibrated |
| 2 | strided-a | ComplexF64 | trsm-callers-T | 9a6fbdb5 | 0.836% | Calibrated |
| 2 | strided-b | Float64 | trsm-callers-N | 4d7f3e4e | 18.075% | Exploratory |
| 2 | strided-b | Float64 | trsm-callers-T | 39d4ddf6 | 5.033% | Exploratory |
| 2 | strided-b | ComplexF64 | trsm-callers-N | 15106fce | 4.829% | Calibrated |
| 2 | strided-b | ComplexF64 | trsm-callers-T | 5d2e387e | 4.682% | Calibrated |
| 2 | strided-ab | Float64 | trsm-callers-N | 595670ab | 3.465% | Calibrated |
| 2 | strided-ab | Float64 | trsm-callers-T | 69cd3a54 | 3.818% | Calibrated |
| 2 | strided-ab | ComplexF64 | trsm-callers-N | d44eaa9d | 0.216% | Calibrated |
| 2 | strided-ab | ComplexF64 | trsm-callers-T | 277294b2 | 10.508% | Exploratory |
| 2 | padded | Float64 | trsm-callers-small-N-255 | 18662b17 | 8.346% | Exploratory |
| 2 | padded | Float64 | trsm-callers-small-N-513 | f2664ca0 | 1.270% | Calibrated |
| 2 | strided-ab | ComplexF64 | trsm-callers-small-T-255 | 1b271c7c | 3.938% | Calibrated |
| 2 | strided-ab | ComplexF64 | trsm-callers-small-T-513 | 62d806bb | 0.853% | Calibrated |
| 2 | strided-b | Float64 | trsm-callers-small-N-255 | 1105680b | 1.805% | Calibrated |
| 2 | strided-b | Float64 | trsm-callers-small-N-513 | e821d836 | 0.429% | Calibrated |
| 2 | strided-b | Float64 | trsm-callers-small-T-255 | f4215bce | 0.297% | Calibrated |
| 2 | strided-b | Float64 | trsm-callers-small-T-513 | 1d784d3a | 0.248% | Calibrated |
| 4 | dense | ComplexF64 | trsm-callers-small-N-255 | 5178db5c | 7.605% | Exploratory |
| 4 | dense | ComplexF64 | trsm-callers-small-N-513 | a2ae5b99 | 8.009% | Exploratory |
| 4 | dense | ComplexF64 | trsm-callers-small-T-255 | adbfa580 | 7.042% | Exploratory |
| 4 | dense | ComplexF64 | trsm-callers-small-T-513 | dcb78d61 | 6.912% | Exploratory |
| 4 | dense | Float64 | trsm-callers-small-N-255 | d803cab0 | 6.183% | Exploratory |
| 4 | dense | Float64 | trsm-callers-small-N-513 | 9c74dc88 | 45.429% | Exploratory |

Instantiate the benchmark environment and run configurations serially. Example:

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 caffeinate -i \
  julia +1.13 --threads=2 --startup-file=no --check-bounds=auto \
  --project=bench bench/trsm_callers.jl 2 strided-b Float64 N
```

Use callers 1/2/4 for dense, two for each other layout, both Float64 and
ComplexF64, and flags N/T. For a smaller repeat, start Julia with the same
settings and enough threads, then execute from the repository root:

```julia
include("bench/trsm_callers.jl")
order, trans = 255, 'N' # also 513 and 'T'
make_cases = T -> filter(c -> c.n == order, trsm_caller_cases(T, trans))
matrix_callers_main(["4", "dense", "Float64"]; make_cases,
    make_variants=trsm_caller_variants, suite="trsm-callers-small-$(trans)-$(order)")
```

The shared matrix runner passed 527 focused assertions for TRMM/TRSM caller
views, private storage, residuals and per-worker allocations before measurement.
Portable defaults and kernel arithmetic remain unchanged.
