# M1 GEMM profile measurements, 2026-10-29

The NEON profile is not uniformly faster than the portable profile on the
current M1 kernels. Its Float64 benefit for some normal products is offset by
regressions with both operands transposed. These samples justify further
shape-specific measurements, not a change to portable defaults.

## Conditions

Clean source `04d3684`, Apple M1 on AC power with low-power mode disabled,
Julia 1.13.0, native `apple-m1` image, automatic bounds checks, one Julia caller
and one BLAS thread. No source changed during measurement. The benchmark
manifest hash is `db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Each type/transpose pair runs in a separate process, using the existing
`m1_variants.jl` fixtures and runner with prewarming enabled, three shuffled
passes, restored inputs, and full calibration before and after measurement.
Numerical checks run once per case/variant and are reused in later passes;
allocation checks run for every row. All 252 rows pass, with no row errors.

| Type | Operand flags | Record ID | Rows | Calibration drift |
|:--|:--|:--|--:|--:|
| Float64 | NN | 85728d76 | 81 | 2.240% |
| Float64 | TT | 32fada86 | 45 | 1.836% |
| ComplexF64 | NN | 47f902a1 | 81 | 1.861% |
| ComplexF64 | TT | 0b4df5fc | 45 | 1.088% |

All records are complete, source-stable and below the 5% drift gate. IDs refer
to ignored TOML records under `doc/measurements/`. Dates are October 30 UTC,
October 29 locally. These are warmed single-caller measurements; they do not
measure compile time, concurrent callers, other layouts, mixed transpose
pairs, conjugation, other precisions or other machines.

## Results

Ratios are the median of three paired per-pass times divided by the portable
`default` variant. Lower is better. The [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-29_m1_gemm_profiles.csv)
records every variant's exact algorithm and time ratio. NN and TT describe
both operands; complex TT uses transpose without conjugation. All cases use
beta 0.5.

| Type | Flags | m × n × k | NEON/default | Portable unpacked/default |
|:--|:--|:--|--:|--:|
| Float64 | NN | 32 × 32 × 32 | 1.026 | 1.000 |
| Float64 | NN | 128 × 128 × 128 | 0.885 | 0.887 |
| Float64 | NN | 512 × 512 × 512 | 1.000 | 0.942 |
| Float64 | NN | 8 × 8 × 2048 | 1.006 | 0.976 |
| Float64 | NN | 32 × 32 × 2048 | 0.695 | 0.677 |
| Float64 | TT | 32 × 32 × 32 | 1.400 | 1.000 |
| Float64 | TT | 128 × 128 × 128 | 1.117 | 0.997 |
| Float64 | TT | 512 × 512 × 512 | 0.998 | 0.941 |
| ComplexF64 | NN | 32 × 32 × 32 | 0.925 | 0.925 |
| ComplexF64 | NN | 128 × 128 × 128 | 1.000 | 1.078 |
| ComplexF64 | NN | 512 × 512 × 512 | 0.999 | 1.135 |
| ComplexF64 | NN | 8 × 8 × 2048 | 1.000 | 0.989 |
| ComplexF64 | NN | 32 × 32 × 2048 | 0.923 | 0.918 |
| ComplexF64 | TT | 32 × 32 × 32 | 1.000 | 1.000 |
| ComplexF64 | TT | 128 × 128 × 128 | 1.070 | 1.068 |
| ComplexF64 | TT | 512 × 512 × 512 | 1.006 | 1.133 |

For Float64 32 × 32 × 2048, the portable unpacked algorithm takes 0.677 times
the default time. This is an opportunity to measure nearby held-out shapes
before proposing a packing rule. It does not justify always avoiding packing:
ComplexF64 512-square unpacked products take about 1.13 times the default time.
Always packing is also unsuitable for skinny output: at 8 × 8 × 2048 it takes
3.18 times the default time for Float64 and 1.69 times for ComplexF64. The
vectorized dot variant takes 1.67–2.21 times default across the four long-inner
cases. Reusing existing unpacked kernels is the first candidate to investigate.

## Reproduction

Instantiate `bench/Project.toml`. Run this from the repository root separately
for each type and flag combination, using one Julia thread, automatic bounds
checks, `JULIA_IMAGE_THREADS=1`, and `OPENBLAS_NUM_THREADS=1`:

```julia
include("bench/m1_variants.jl")
T = Float64 # also ComplexF64
flag = 'N'  # also 'T'
list = filter(variant_cases()) do item
    c = item[1]
    c.kernel isa GemmKernel && eltype_of(c) === T && c.kernel.transA == flag
end
variants_main(list; suite="m1-gemm-$(T)-$(flag)", prewarm=true)
```

Run heavy jobs serially and prevent idle sleep only while the job runs. The
same `variant_cases` inputs supply the comparison and numerical checks; no
external project data is needed.
