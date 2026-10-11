# Thresholds of BySize in the profile of NEON, Apple M1

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Measured on 2026-10-11 at `f76d5d64c226c335d30d108ca877a06014908d72`,
with Julia 1.13.0, native `apple-m1` code, one Julia thread, one package-image
partition, AC power and Low Power Mode off. The machine has 8 GB RAM and
substantial swap use; this is an interactive desktop. `environment.txt` and
`environment_end.txt` record the sweep conditions. The sweep ran with
`--startup-file=no`, `JULIA_IMAGE_THREADS=1`, `JULIA_NUM_THREADS=1` and
`OPENBLAS_NUM_THREADS=1`.

## Purpose

The profile of NEON (`gemm_profile(T, :neon)`) takes the thresholds of the
default, which were measured on a Xeon W-2145. A review on an Apple M1 found
shapes that `BySize` packs where the unpacked algorithm is faster:
`transpose(A)*B` in Float64 of 12 × 8 × 96 took 2.17 μs through `BySize`
with a workspace and 0.91 μs unpacked, and in Float32 of 6 × 12 × 24 0.464
μs against 0.144 μs. Which thresholds fit the M1?

## Method

`sweep.jl` times, for the `BySize` of the profile of NEON of each BLAS type,
`BySize` without a workspace, which runs the unpacked tiles on the blocks of
`kc` steps, and its packed algorithm with a workspace, on random shapes: 200
per type and case, `gemm!` with the four forms of `A` and `B` and 1 to 768
rows, columns and inner dimension, `syrk!` and `herk!` with both flags of
`op(A)` and 1 to 768 rows and inner dimension; two sets, `sample` and
`validate`. On the M1, on mains power without Low Power Mode, from the
repository root:

```sh
D=doc/measurements/bysize_thresholds_apple-m1_20261011
for k in gemm syrk; do for s in sample validate; do
    julia --project=bench $D/sweep.jl $k $s > $D/${k}_$s.tsv
done; done
```

The first line of stderr names the CPU and the targets of the loaded
package image. `search.jl` (with `thresholds.jl`) searches, for each group
of kernel, type and form, every `PackThreshold` of a grid of rows, columns,
inner dimension and multiply-adds for the least geometric mean of the time
of the chosen algorithm divided by that of the faster one, preferring the
simplest within 0.001 of the best. It searches `sample` and scores the
result on `validate`, and the other way round; a group changes its
threshold where both gained at least 0.001 on the set that they did not
see, to the threshold of the search on both sets. It compares with the
thresholds of `:neon` in the package that runs it:

```sh
cd doc/measurements/bysize_thresholds_apple-m1_20261011
julia --startup-file=no --project=../../.. search.jl gemm_sample.tsv gemm_validate.tsv baseline.tsv
julia --startup-file=no --project=../../.. search.jl syrk_sample.tsv syrk_validate.tsv baseline.tsv
```

`baseline.tsv` stores the 20 thresholds at the measured commit; each was
checked against the loaded package (`baseline_check.log`). Passing this
file as the third argument keeps the comparison reproducible after the
package table changes. Without it, the search compares with the loaded
package, as before.

## Repeated timings and finite cutoffs

The four unmodified sweep outputs contain 9600 timing pairs. The initial
search outputs are `gemm_search.tsv` and `syrk_search.tsv`. Some calls exceed
the 0.02-second timing budget, so they may receive only one timed sample.
The recorded machine conditions also permit transient delays.

`probe_cases.tsv` identifies 22 sweep records selected by one or more of:
a time above 0.02 seconds, the baseline choosing a path more than four times
slower, or the initial candidate choosing a path more than 1.5 times slower
than the baseline. `probe.jl` repeats these pairs for six rounds, reversing
the timing order in alternate rounds, with a 0.05-second budget and one
evaluation per sample. All recorded measurements allocate nothing, and
both algorithms give identical outputs on every probe, including a
NaN-filled output with beta zero. Eight additional cases check square
products of order 1024 and 2048, and two check the small
small row products. The matrix seed for the probes is 11102026.

`refine.py` copies the four original tables and replaces the 22 selected
timing pairs with the medians of the six round minima. It retains every
shape. `replacements.tsv` records both versions. The original files and
all 192 probe pairs remain available. For example, the Float64 normal
SYRK of order 514 and inner dimension 69 measured 62.56 ms unpacked in the
sweep and 0.423 ms in the repeated measurements; retaining that transient
would reject an otherwise useful threshold.

The initial grid chose no packing for ComplexF32 GEMM with A by columns,
normal ComplexF32 HERK, and normal Float32 SYRK. Packing pays again for
the larger probes, so these choices do not extend beyond the sweep's size
range. The search's fourth argument, `finite`, adds work cutoffs at
`384^3`, `512^3`, `768^3` and `1024^3`, and prefers a finite cutoff when
complexity and worst ratio tie those of no packing. It uses the same
two-way validation rule. The large probes do not enter the fit.

```sh
# From the repository root; overwrites the recorded measurement outputs.
sh doc/measurements/bysize_thresholds_apple-m1_20261011/run.sh
```

The final search reads `*_sample_refined.tsv` and `*_validate_refined.tsv`
with `baseline.tsv` and `finite`. Its results are
`gemm_refined_search.tsv` and `syrk_refined_search.tsv`. `summarize.py refined`
writes the selected table, scores, and changed decisions. The fixed probe
list is part of this measurement record; a new measurement campaign should
also inspect any new extreme timings.

## Findings

Nineteen thresholds meet the validation rule. The Float64 threshold for
both operands transposed stays at `PackThreshold(32, 16, 0, 0)`. Across all
shapes, the geometric mean of the selected driver's time divided by the
faster driver's time changes as follows:

| Family | Shapes | Baseline | Selected | Selected / baseline |
|---|---:|---:|---:|---:|
| GEMM | 6400 | 1.028715 | 1.005336 | 0.977274 |
| SYRK/HERK | 3200 | 1.049261 | 1.001078 | 0.954079 |

These are estimates from the two measured driver times, weighted equally
per shape, not wall-clock totals or a claim about every workload.
`scores_refined.tsv` gives every group, including its worst ratio.
`selected_refined.tsv` is the exact table used in `GEMM_THRESHOLDS.neon`.
All selected thresholds are finite.

Float64 TN 12 × 8 × 96 and Float32 TN 6 × 12 × 24
choose unpacked execution with the selected table. In the repeated probe, the median unpacked
and packed times were 0.917 / 2.083 microseconds and 0.083 / 0.416
microseconds, respectively. These probes use the current NEON row-block
settings; the Float32 setting differs from the earlier threshold probe.

The large square probes confirm why packing remains available. The median
within-round packed/unpacked ratios at 1024 and 2048 were:

| Kernel and form | 1024 | 2048 |
|---|---:|---:|
| ComplexF32 GEMM NN | 0.992 | 0.903 |
| ComplexF32 GEMM NC | 0.868 | 0.757 |
| ComplexF32 HERK LN | 0.872 | 0.884 |
| Float32 SYRK LN | 0.788 | 0.716 |

All four forms choose packing at both large sizes with the finite table.

## Limits

Both-transposed GEMM remains a tradeoff. For Float32 TT with C of
32 × 338 and k = 3, the new rule chooses unpacked at 3.375 microseconds,
where packing takes 1.750 microseconds. For ComplexF32 CC with C of
470 × 8 and k = 255, it chooses packing at 152.292 microseconds instead
of 98.916 microseconds unpacked. Both regressions were repeated; the
group-level gains survive on both held-out sets. The worst selected-driver
ratios in the full records are 2.11 for Float32 both-transposed GEMM and
2.13 for the unchanged Float64 rule. `changed_cases_refined.tsv` retains
every changed choice and its ratio.

The search covers one caller, dense arrays, alpha one and beta zero, four
GEMM forms, and the lower triangle of normal/transposed SYRK or HERK.
Complex GEMM uses complex scalars. The larger checks are square products
for the three groups whose initial candidates avoided packing. Other
layouts, scalars, caller counts, larger dimensions, and other NEON CPUs
may have different crossover points. The profile is an explicit input;
the kernel does not detect the machine.

## Validation

All 20 source thresholds match `selected_refined.tsv`. All 9600 shape
records are retained, and all 192 probe measurements passed the
zero-allocation assertion and their setup checks for identical outputs.

The local bounds-checked run passed 743331 assertions in ten test items
(`tests.log`): the three BySize items, the three profile items, and the four
SYRK/HERK items. The BySize and rank-k tests include the NEON profile,
transpose/conjugation variants, both triangles, beta-zero NaN outputs,
workspace variants, accuracy references, and allocation checks. Regression
checks cover the two small row products and continued packing at order
1024 for the groups whose initial candidates avoided packing.

```julia
using Pkg
Pkg.test(test_args=["gemm!: BySize", "gemm profiles", "syrk!, herk!"],
         julia_args=["--check-bounds=yes"])
```

This is a targeted local run; the full suite runs in CI on a code push.
