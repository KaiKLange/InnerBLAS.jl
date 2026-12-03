# M1 ComplexF64 TRSM packing diagnostic, 2026-10-30

The existing portable size selector avoids opposing regressions on the sampled
strided-A solves: forced unpacked is 18.9% slower at 48 right-hand sides,
whereas forced packed is 19.8% slower at seven. This supports retaining size
selection instead of adopting a blanket ComplexF64 unpacked preference.
No kernel or default changed.

## Method and checks

Clean source `2316adc`, Julia 1.13.0, Apple M1, native `apple-m1` image,
automatic bounds checks, AC power and low-power mode disabled. Manifest hash:
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Two callers use private operands and workspaces. Cases are ComplexF64 right-side
upper-unit conjugate-transpose solves, order 513, B row counts 7/16/48 and
alpha 0.75. Padded views have unit row stride; strided-A views use every second
row of A and padded B. Each process prewarms before calibration, then runs
three shuffled passes of 30 synchronized rounds, restoring inputs outside timing.
Every worker's residual and allocation status is checked on every pass.
All 108 rows in five records pass these checks and are complete and source-stable.

The baseline is `gemm_profile(ComplexF64, :default).trsm`. The alternatives
are its `right.unpacked`, its `right.packed`, and the full NEON TRSM profile.
Each variant receives its required workspace. The original padded batch failed
the 5% calibration gate; three single-shape repeats passed and replace it.
The seven-row repeat is close to the gate at 4.587%.

## Calibrated ratios

Candidate/default slowest-worker median times are paired per pass, then reduced
to the median of three ratios. Lower is better. This is a diagnostic grid,
not a general profile ranking.

| Layout | B rows | Forced unpacked | Forced packed | NEON |
|:--|--:|--:|--:|--:|
| padded | 7 | 1.005 | 1.098 | 0.921 |
| padded | 16 | 1.005 | 1.048 | 1.029 |
| padded | 48 | 0.973 | 0.998 | 0.991 |
| strided-a | 7 | 1.012 | 1.198 | 0.906 |
| strided-a | 16 | 0.993 | 0.984 | 0.968 |
| strided-a | 48 | 1.189 | 0.994 | 0.937 |

The selection predicate logged before timing chooses unpacked at 7/16 rows
and packed at 48 for both layouts. The right-side large-order rule reaches
the complex threshold at 48 × 513 elements, with the order above the packed
inner block size. A right-side strided A follows the same size rules and has
a supported packed path. Forced packed at 48 has nearly the baseline time,
while forced unpacked reproduces the earlier strided-A regression. This is
consistent with packing explaining that regression; it is not a hardware
counter analysis. The earlier smaller 16-row slowdown did not repeat here.

NEON wins these three strided-A cases but not every padded case. Earlier
[profile measurements](2026-10-29_m1_trsm_profiles.md) show other ComplexF64
regressions, so this does not establish a universal NEON preference.

## Workspace cost

The following are bytes allocated per caller from the existing workspace-size
query, including padding, for either layout. They are capacity bounds, not
measurements of bytes touched. The size-selected baseline reserves its packed
capacity even when it selects unpacked; forced unpacked needs no byte scratch.
Two independent callers need two separate workspaces.

| B rows | Portable / forced packed | Forced unpacked | NEON |
|--:|--:|--:|--:|
| 7 | 2,199,741 | 0 | 2,212,029 |
| 16 | 2,265,277 | 0 | 2,277,565 |
| 48 | 2,527,421 | 0 | 2,539,709 |

A zero-scratch choice can trade speed for memory at some shapes. These results
do not justify changing the workspace contract or selecting a profile globally.
The [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_trsm_packing_diagnostic.csv) retains all rows;
exclude the disturbed padded original from performance claims.

## Records

IDs identify raw TOML filename suffixes under ignored `doc/measurements/`.

| Batch | Layout | ID | Rows | Drift | Use |
|:--|:--|:--|--:|--:|:--|
| trsm-diagnostic-C | strided-a | 2d7b10f2 | 36 | 0.382% | Calibrated |
| trsm-diagnostic-C | padded | dc1430a6 | 36 | 5.759% | Exploratory |
| trsm-diagnostic-small-C-16 | padded | dde8ec84 | 12 | 0.437% | Calibrated |
| trsm-diagnostic-small-C-48 | padded | 81e3ae40 | 12 | 0.703% | Calibrated |
| trsm-diagnostic-small-C-7 | padded | 0c6caf7f | 12 | 4.587% | Calibrated |

## Reproduction

Instantiate the benchmark environment. Save the following script and run it
from the repository root in a fresh Julia 1.13 process with
`--project=bench --threads=2 --startup-file=no --check-bounds=auto`,
`JULIA_IMAGE_THREADS=1` and `OPENBLAS_NUM_THREADS=1`. Pass `padded` or
`strided-a` as its argument. The include path below is relative to the working
directory, so the script can be saved outside the repository.

```julia
include(joinpath(pwd(), "bench", "trsm_callers.jl"))
make_cases = T -> [Case(TrsmKernel('R', 'U', 'C', 'U'), T, width, 513; alpha=0.75)
                   for width in (7, 16, 48)]
function make_variants(T)
    p = IB.gemm_profile(T, :default).trsm
    return (FocusVariant("default", p, true),
            FocusVariant("unpacked", p.right.unpacked, true),
            FocusVariant("packed", p.right.packed, true),
            FocusVariant("neon", IB.gemm_profile(T, :neon).trsm, true))
end
for c in make_cases(ComplexF64), b in make_variants(ComplexF64)
    o = caller_operands(b, c, 1, ARGS[1])
    p = IB.gemm_profile(ComplexF64, :default).trsm.right
    lay = IB.layout(o.B)
    chosen = IB.trsm_packs(p, ComplexF64, false, true, c.m, c.n,
                          IB.column_bytes(lay, o.B), IB.columns_aligned(lay, o.B))
    println("Selection m=", c.m, " n=", c.n, " variant=", b.name,
            " portable_packs=", chosen, " workspace=", length(o.ws))
end
matrix_callers_main(["2", ARGS[1], "ComplexF64"]; make_cases, make_variants,
                   suite="trsm-diagnostic-C")
```

For the smaller padded repeats, replace `(7, 16, 48)` with `(7,)`, `(16,)`
or `(48,)`, one fresh process each, and set `suite` to
`"trsm-diagnostic-small-C-$(width)"` with that width, for example
`"trsm-diagnostic-small-C-7"`. Run heavy jobs serially and prevent idle
sleep only while jobs run. Inspect record checks and calibration before using
timings.
