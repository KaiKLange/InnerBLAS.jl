# Tall Float64 projection on Apple M1

The [previous comparison](../2026-12-19_m1_projection_driver/README.md)
left a 21% gap to single-threaded OpenBLAS at 16,384 rows. The new
[Fast kernel](../../../src/level3/gemm/tall_update.jl) brings the complete
projection to about the same speed as OpenBLAS with one or two callers.

| Callers | Previous schedule (µs) | Fast (µs) | OpenBLAS (µs) | Fast / previous | Fast / OpenBLAS |
|---:|---:|---:|---:|---:|---:|
| 1 | 1,393 | 1,135 | 1,176 | 0.803 | 0.964 |
| 2 | 1,845 | 1,515 | 1,539 | 0.809 | 1.009 |

Times are medians of five process medians. Ratios are medians of the five
within-process paired ratios, so dividing the time columns gives a slightly
different answer. Two callers time the slower completion in each round.
The paired Fast/OpenBLAS medians ranged from 0.950 to 0.995 with one
caller and 0.964 to 1.042 with two. These differences are small enough
that the ordering can change with machine load.

Each projection resets the output, gathers coefficients, copies the
panel that spans the two input stores and applies two 32-step products
and a rank-one update. Both backends do the same work. The previous
schedule is the explicit default `BySize` used by Fast at these shapes
in commit `265c387b`. This control runs in the same process and uses
the same arrays and workspace as Fast.

## Where the time went

| Inner steps | Callers | Previous schedule (µs) | Fast (µs) | OpenBLAS (µs) |
|---:|---:|---:|---:|---:|
| 32 | 1 | 537 | 447 | 452 |
| 32 | 2 | 633 | 542 | 533 |
| 1 | 1 | 74 | 47 | 69 |
| 1 | 2 | 76 | 50 | 72 |

The isolated products use the four target runs. They reuse their operands
and exclude the reset. Their times do not add up to a projection with two
different panels. In the complete projection, adding the new rank-one
kernel to the new panel kernel saved 2.6% with one caller and 1.2%
with two. Adding the new panel kernel to the new rank-one kernel
saved 19% and 16%, respectively. These paired comparisons have different
baselines and the percentages do not add.

For 16 output columns the cost of a separate pass over A is substantial.
The new tile loads ten rows of A once, saves them in scratch while
computing the first four columns, then reuses that copy for the next
three groups of four. The stored right operand already has adjacent
coefficients for each pair of output columns. The M1 code uses 20
two-lane vector FMAs per inner step without spilling the accumulators.
The rank-one path needs no packing and reuses each load of A across four
columns. Both kernels accumulate from zero before subtracting from C.
Starting with C in the accumulator can hide an overflow in the product.

The [policy](../../../doc/src/fast_policy.md#matrix-products-and-triangular-kernels)
limits these changes to unprofiled AArch64 Fast calls. The coefficients
must be −1 and 1 after conversion. The output must have 16 columns,
8,192–24,576 rows and unit row stride. A and B must also have unit row
stride, with A stored and B transposed or conjugate-transposed. The inner
dimension is 1 or 24–48. Other shapes and CPUs need separate evidence.

## Checks and limits

The two grids each cover 80 cases across one and two callers, 8,192,
12,013, 16,384 and 24,576 rows, 1, 24, 32, 39 and 48 inner steps, and
zero or three elements of padding. Fast had a lower paired median than
the previous schedule in every case in both grids. In the repeat the
median reduction across multi-step cases was 18% with one caller and
15% with two. The smallest reduction was 2.3%.

The study checks equality with the previous schedule using `isequal`,
agreement with an independent BLAS result within a size-scaled tolerance
and zero warmed allocations. An extra copy of Fast in each randomized
round measures noise. Its paired process medians at the target were
within 3.4% of Fast. Memory-copy calibration changed by up to 12.2%
in the projection runs and 10.8% in the first grid. It changed by
at most 2.1% in the repeat grid. In run D, both calibration rates
changed by at most 1.1% and Fast/OpenBLAS was 0.969 and 1.012.
The evidence supports closing the gap on this machine, without a
consistent lead over OpenBLAS.

The focused GEMM package library grew from 63,708,992 to 63,924,400 bytes
(+0.34%) using the [same workload](../2026-12-19_m1_projection_driver/run.sh).
One build per revision took 50.20 and 50.65 seconds. The script prints
these values to the terminal; the archived files do not hold them. This
does not measure the full package image or establish a change in
compilation time.

## Reproduction

Use an instantiated root environment on an M1 with Julia 1.13.0 and
OpenBLAS 0.3.30. The measurement used AC power with Low Power Mode off.
The [study](study.jl) sets one BLAS thread. It uses four warmup rounds
followed by 11 interleaved rounds with a new random permutation each time.
Odd seeds run one caller first and even seeds run two first.

Run from the repository root at the commit introducing this report.
The first command builds the focused image and runs the earlier study.
Only the precompile workload differs from the repository source.

```sh
out=$(mktemp -d)
sh bench/results/2026-12-19_m1_projection_driver/run.sh "$out" new HEAD
export JULIA_DEPOT_PATH="$out/new/depot:$HOME/.julia:"
run_study() {
    julia +1.13 --startup-file=no --compiled-modules=existing --project="$out/new" \
        -t2,0 bench/results/2026-12-20_m1_tall_update/study.jl "$1" "$2" \
        > "$out/$3.csv" 2> "$out/$3.log"
}
run_study target 2023 a
run_study projection 2024 b
run_study gemm 2025 grid
run_study target 2026 c
run_study target 2031 d
run_study gemm 2032 grid2
run_study target 2034 e
```

The `records` branch holds the samples and calibration logs under the
same directory. For each shape, caller count and process, divide the
11 `fast` times by the corresponding `bysize` or `native` times and
take the median. The CSV ratio columns give the reciprocal comparison
because each method is divided by Fast. Isolated GEMM calls name the
OpenBLAS row `open`.
