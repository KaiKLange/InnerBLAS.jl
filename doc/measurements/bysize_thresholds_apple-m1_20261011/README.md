# Thresholds of BySize in the profile of NEON, Apple M1

## Question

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
julia --project=../../.. search.jl gemm_sample.tsv gemm_validate.tsv
julia --project=../../.. search.jl syrk_sample.tsv syrk_validate.tsv
```
