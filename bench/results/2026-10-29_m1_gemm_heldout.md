# M1 long-inner GEMM held-out measurements, 2026-10-29

Nearby held-out shapes rule out a blanket unpacked preference for small-output,
long-inner GEMM. Calibrated transposed Float64 cases show up to a 1.34-times
slowdown from forcing the portable unpacked algorithm and a 1.46-times slowdown
from selecting the NEON profile. Normal Float64 batches repeatedly exceeded
the calibration limit, so their apparent gains remain exploratory. No kernel,
profile or portable default changed.

## Method

These runs use clean source `5a63367`, Apple M1, Julia 1.13.0, a native
`apple-m1` image, automatic bounds checks, one caller and one BLAS thread.
AC power and low-power mode disabled were checked before the queue. The
benchmark manifest hash is
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Source stayed unchanged throughout. Each batch prewarms its variants, calibrates
before and after, and runs three shuffled passes with restored inputs. The
existing numerical check is reused after the first pass; allocations are
checked in every row. All 432 rows in eight records pass both checks.

Square outputs have orders 24/31/33/48 and inner dimensions 1536/3072, with
alpha 0.75 and beta 0.5. These dimensions differ from the preceding
[profile sample](2026-10-29_m1_gemm_profiles.md). Each type and flag pair runs
separately. After the Float64 eight-case batches failed calibration, four-case
batches separated the inner dimensions. The normal Float64 repeats still
failed; the transposed repeats passed. TT means transpose of both operands,
without conjugation for complex data.

## Calibrated results

Numbers below are candidate/default time ratios: the median of the three
paired per-pass ratios for each case. Lower is better. The default is the
portable size-selected algorithm. Ranges cover inner dimensions 1536 and 3072.

| Type | Flags | Output order | Portable unpacked/default | NEON/default |
|:--|:--|--:|--:|--:|
| Float64 | TT | 24 | 1.016 | 1.000–1.001 |
| Float64 | TT | 31 | 1.335–1.341 | 1.001–1.002 |
| Float64 | TT | 33 | 1.293–1.296 | 1.455–1.461 |
| Float64 | TT | 48 | 1.010–1.043 | 1.235–1.239 |
| ComplexF64 | NN | 24 | 0.952–0.960 | 0.960–0.962 |
| ComplexF64 | NN | 31 | 0.958–0.980 | 0.900–0.903 |
| ComplexF64 | NN | 33 | 1.012–1.025 | 0.906–0.910 |
| ComplexF64 | NN | 48 | 1.035–1.052 | 1.044–1.047 |
| ComplexF64 | TT | 24 | 0.999–1.007 | 1.000 |
| ComplexF64 | TT | 31 | 1.067–1.085 | 0.999–1.001 |
| ComplexF64 | TT | 33 | 1.113–1.131 | 0.998–1.000 |
| ComplexF64 | TT | 48 | 1.037–1.042 | 1.041–1.045 |

The NEON choice can help normal complex products near orders 31/33 while
hurting order 48. This finite single-caller grid does not establish a
threshold with bounded regressions across transposes and layouts. Open
measurement work is in the [implementation plan](../../doc/implementation_plan.md). The apparent normal Float64
benefits are not included in the table because their runs were disturbed.

The [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-29_m1_gemm_heldout.csv) retains all measurements, including
repeats and failed calibration, with an explicit `disturbed` field. Filter out
those rows for performance claims. Do not pool the disturbed originals with
calibrated repeats.

## Records

| Type | Flags / inner dimension | ID | Rows | Drift | Use |
|:--|:--|:--|--:|--:|:--|
| Float64 | NN / both | 047e7eeb | 72 | 6.740% | Exploratory |
| Float64 | TT / both | a1757724 | 72 | 7.759% | Exploratory |
| ComplexF64 | NN / both | 92489077 | 72 | 1.873% | Calibrated |
| ComplexF64 | TT / both | 6bace661 | 72 | 0.486% | Calibrated |
| Float64 | NN / 1536 | 43b04f56 | 36 | 16.650% | Exploratory |
| Float64 | NN / 3072 | ef1a6803 | 36 | 7.611% | Exploratory |
| Float64 | TT / 1536 | d997069c | 36 | 0.466% | Calibrated |
| Float64 | TT / 3072 | b18a1a0e | 36 | 1.898% | Calibrated |

All records are complete and source-stable. IDs identify ignored TOML records
in `doc/measurements/`. The drift gate is 5%. Dates are October 30 UTC and
October 29 locally. These runs do not establish other machines, precisions,
layouts, mixed transpose pairs, conjugation, concurrent callers or compilation
costs. Numerical success does not make disturbed timings suitable for tuning.

## Reproduction

With the benchmark environment instantiated, execute the following from the
repository root in a fresh Julia 1.13 process with one thread, automatic bounds
checks, `JULIA_IMAGE_THREADS=1` and `OPENBLAS_NUM_THREADS=1`. Run processes
serially and prevent idle sleep only during the measurement.

```julia
include("bench/m1_variants.jl")
T = Float64 # also ComplexF64
flag = 'N'  # also 'T'
inners = (1536, 3072) # use (1536,) or (3072,) for the smaller repeats
portable = IB.gemm_profile(T, :default)
neon = IB.gemm_profile(T, :neon)
variants = FocusVariant[
    FocusVariant("default", portable.bysize, true),
    FocusVariant("default-unpacked", portable.unpacked, true),
    FocusVariant("neon", neon.bysize, true),
]
list = [(Case(GemmKernel(flag, flag, k), T, m, m; alpha=0.75, beta=0.5), variants)
        for m in (24, 31, 33, 48) for k in inners]
variants_main(list; suite="m1-gemm-heldout-$(T)-$(flag)", prewarm=true)
```

For the smaller repeats, set `suite` to `"m1-gemm-heldout-$(T)-$(flag)-k$(k)"`
with the single inner dimension `k`, for example
`"m1-gemm-heldout-Float64-T-k1536"`.
