# M1 TRSM flags with two callers and views, 2026-10-30

The existing real and ComplexF32 NEON choices retain gains for most sampled
upper-unit solves with padded or singly strided operands. ComplexF64 portable
unpacked is not a general replacement for size selection: strided A gives a
worst measured slowdown of 17.8% on this conjugate-transpose grid.
Portable defaults and kernel arithmetic are unchanged.

## Conditions and checks

Clean source `8e13289`, Apple M1 on AC power with low-power mode disabled,
Julia 1.13.0, native `apple-m1` image and automatic bounds checks. Manifest hash:
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Two independent callers own their operands, output and algorithm-sized workspace.
Each batch prewarms before calibration, then runs three shuffled passes of
30 synchronized rounds. Inputs are restored outside timing. Every worker's
residual and allocation status is checked on every pass. All 468 rows in 14
records pass these checks, with complete records and no source changes.

The cases are right-side upper-unit solves with alpha 0.75, orders 255/513
and B row counts 7/16/48. Real types use transpose T; complex types use
conjugate transpose C. Padded views start at row and column two with extra
leading-dimension storage. Strided-A or strided-B views use every second row
of that operand; the other operand is padded with unit row stride. Actual
strides are retained in the CSV. This is a selected combination of flags and
layouts, not their complete Cartesian product.

The candidate is `gemm_profile(T, :neon).trsm` for Float32, Float64 and
ComplexF32, and `gemm_profile(ComplexF64, :default).trsm.right.unpacked` for
ComplexF64. The baseline is `gemm_profile(T, :default).trsm`.

## Calibrated comparisons

Ratios use the slowest worker's median time, paired candidate/default within
each pass, then the median of three ratios per case. Each row summarizes six
cases by geometric mean and worst ratio. Lower is better; these are not
application-weighted speedups. The original padded ComplexF64 batch failed
the 5% drift gate. Two smaller single-order repeats passed and replace it.

| Type | Layout | Geometric mean | Worst |
|:--|:--|--:|--:|
| ComplexF32 | padded | 0.695 | 0.969 |
| ComplexF32 | strided-a | 0.711 | 0.983 |
| ComplexF32 | strided-b | 0.906 | 1.004 |
| ComplexF64 | padded | 0.993 | 1.004 |
| ComplexF64 | strided-a | 1.039 | 1.178 |
| ComplexF64 | strided-b | 0.998 | 1.004 |
| Float32 | padded | 0.309 | 0.471 |
| Float32 | strided-a | 0.327 | 0.554 |
| Float32 | strided-b | 0.627 | 0.706 |
| Float64 | padded | 0.603 | 0.736 |
| Float64 | strided-a | 0.661 | 0.877 |
| Float64 | strided-b | 0.608 | 0.658 |

The ComplexF64 strided-A regression limits the unpacked recommendation to
workloads for which it has been measured. Near-unit ratios do not establish
a useful gain. These runs do not establish other flag/layout combinations,
other caller counts, other shapes or scalars, or other CPUs. The
[CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_flagviews.csv) includes the disturbed original;
exclude it from performance claims rather than pooling it with repeats.

## Records

IDs identify raw TOML filename suffixes under ignored `doc/measurements/`.

| Type | Layout | Batch | ID | Rows | Drift | Use |
|:--|:--|:--|:--|--:|--:|:--|
| ComplexF64 | padded | trsm-flagviews-C | 16b531e4 | 36 | 11.820% | Exploratory |
| ComplexF64 | strided-a | trsm-flagviews-C | 269095fc | 36 | 1.272% | Calibrated |
| ComplexF32 | strided-a | trsm-flagviews-C | 3ec2e1a4 | 36 | 1.685% | Calibrated |
| ComplexF32 | padded | trsm-flagviews-C | 50491069 | 36 | 0.972% | Calibrated |
| ComplexF64 | strided-b | trsm-flagviews-C | 73c29510 | 36 | 0.471% | Calibrated |
| ComplexF32 | strided-b | trsm-flagviews-C | b2b17dbc | 36 | 1.142% | Calibrated |
| Float64 | strided-a | trsm-flagviews-T | 37896afb | 36 | 0.188% | Calibrated |
| Float32 | strided-a | trsm-flagviews-T | 7ab684a9 | 36 | 1.083% | Calibrated |
| Float32 | strided-b | trsm-flagviews-T | 9cf25b3a | 36 | 1.175% | Calibrated |
| Float64 | strided-b | trsm-flagviews-T | adc090ce | 36 | 0.902% | Calibrated |
| Float64 | padded | trsm-flagviews-T | bb9f7ed0 | 36 | 2.472% | Calibrated |
| Float32 | padded | trsm-flagviews-T | f992cde1 | 36 | 0.374% | Calibrated |
| ComplexF64 | padded | trsm-flagviews-small-C-255 | 483e56ec | 18 | 3.340% | Calibrated |
| ComplexF64 | padded | trsm-flagviews-small-C-513 | 4085d72d | 18 | 2.060% | Calibrated |

## Reproduction

Instantiate the benchmark environment. Run each type/layout in a fresh
Julia 1.13 process from the repository root with `--project=bench --threads=2
--startup-file=no --check-bounds=auto`, `JULIA_IMAGE_THREADS=1` and
`OPENBLAS_NUM_THREADS=1`:

```julia
include(joinpath(pwd(), "bench", "trsm_callers.jl"))
T, layout = ComplexF32, "strided-a"
trans = T <: Complex ? 'C' : 'T'
orders = (255, 513)
make_cases = S -> [Case(TrsmKernel('R', 'U', trans, 'U'), S, width, order;
                       alpha=0.75)
                  for order in orders for width in (7, 16, 48)]
matrix_callers_main(["2", layout, string(T)]; make_cases,
    make_variants=trsm_caller_variants, suite="trsm-flagviews-$(trans)")
```

Use Float32, Float64, ComplexF32 and ComplexF64 with each of `padded`,
`strided-a` and `strided-b`. For smaller padded ComplexF64 repeats, use
`orders=(255,)` and `(513,)` in separate processes, with
`suite="trsm-flagviews-small-C-255"` and `"trsm-flagviews-small-C-513"`. Run heavy jobs serially,
prevent idle sleep only while jobs run, and retain the calibration gate.
