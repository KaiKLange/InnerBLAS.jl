# Projection widths and complex rank-two updates on Apple M1

For a rectangular residual `C -= A * B'`, a single GEMM with two input
columns reads and writes each output once. Two separate rank-one calls
are useful if the second vector is unavailable when the first update
is needed. They round the intermediate residual, so they can differ
from GEMM even on the same machine.

HER2 and HER2K apply to a different problem. For a Hermitian residual
the update is `C += α*x*y' + conj(α)*y*x'`. Only one triangle is stored
and the diagonal is made real. HER2 accepts vectors. HER2K accepts
one-column matrices for this case and can also scale the old triangle.
The two operations have different rounding rules. Neither represents
two unrelated outer products on a rectangular residual.

## Complete real projections

The fixture uses 128 orbitals, 16,384 rows and 65 accumulated columns.
Each timed call resets C, gathers coefficients and applies two 32-step
products and one rank-one update. The second panel spans two input
stores, so copying that panel is also timed. The independent check
forms the entire 65-column product in one call. These are synthetic
arrays, with the output widths of the motivating workload.


Times are in microseconds for one caller. The last two columns give
the ratio of Fast to OpenBLAS time with one and two callers. Each
entry is the median of three batches. Ratios use paired rounds, so
they can differ from the quotient of the displayed times.

| Columns | General GEMM | Fast | OpenBLAS | Fast/general | Fast/OpenBLAS, one | Fast/OpenBLAS, two |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 9 | 1,529 | 894 | 1,005 | 0.641 | 0.908 | 0.984 |
| 16 | 1,695 | 1,315 | 1,409 | 0.790 | 0.957 | 1.004 |
| 18 | 2,070 | 1,611 | 1,753 | 0.815 | 0.961 | 1.052 |
| 25 | 3,062 | 2,266 | 2,240 | 0.717 | 1.052 | 1.099 |
| 50 | 4,493 | 3,838 | 3,663 | 0.854 | 1.033 | 1.053 |

At 9 columns Fast took 0.637 to 0.644 of the general schedule's
time across the three single-caller batches. At 25 columns the range
was 0.716 to 0.741, but the ratio to OpenBLAS varied from 0.941 to
1.076. The large gain over the general schedule is repeatable. The
ordering against OpenBLAS is less certain. The 16-column case already
had a [specialized driver](../2026-12-20_m1_tall_update/README.md).
Its comparison with the general schedule does not measure a change
from the previous Fast implementation.

For the isolated nine-column product with 32 inner steps and one
caller, median times across the two target batches were 361 µs for
Fast, 415 µs for the explicit NEON profile, 578 µs for the general
schedule and 384 µs for OpenBLAS. The isolated 50-column product still
favored OpenBLAS at 1.64 ms against 1.92 ms for Fast. Output reset and
the rest of the projection reduce the relative contribution of those
products to the complete call.

## Why width matters

The first four output columns pay for packing ten rows of A. Later
columns reuse that copy. A final tile of one, two or three columns
reads only the remaining coefficients of B. A nine-column result
therefore uses 4 + 4 + 1 columns. From 32 columns the loop processes
four ten-row panels together to finish more consecutive output rows
before crossing the matrix again. The one-step remainder streams
four columns at a time without packing.

This route requires unprofiled Fast on AArch64, homogeneous Float64
operands with unit row stride, 8,192 to 24,576 rows, untransposed A,
transposed or adjointed B, and converted scalars −1 and 1. With 24 to
48 inner steps the range is 8 to 52 columns, subject to scratch space.
The one-step route runs through 64 columns. A fixed 16-column tile
is no longer a reason to pad the projection. An explicit profile
bypasses the new selection.

## Choosing a complex update

For a rectangle with both vectors available, start with
`gemm!('N', 'C', -1.0, A, B, 1.0, C, ws, Fast())`. A and B have two
columns each. For separate updates, call
`gerc!(-1.0, view(A, :, p), view(B, :, p), C, Fast())` for each
`p` in `1:2`. GERC conjugates the second vector. Use the scalar type
required by the computation. A complex scalar with zero imaginary part
still invokes complex arithmetic, which matters for exceptional values.

The table gives the time of one ComplexF64 GEMM divided by the
alternative's time, across the five target widths and two batches.
A ratio below one favors the single GEMM.

| Callers | Scalar type | General GEMM | Two one-step GEMMs | Two GERC calls | OpenBLAS GEMM |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1 | Float64 | 0.65 | 0.65 | 0.94 | 0.80 |
| 1 | ComplexF64 | 0.63 | 0.65 | 1.01 | 1.04 |
| 2 | Float64 | 0.66 | 0.65 | 0.85 | 0.73 |
| 2 | ComplexF64 | 0.60 | 0.65 | 0.92 | 0.96 |

A single GEMM holds both inner steps in registers for three output
columns. The first four target widths were close to a tie with two
GERC calls for one caller and complex scalars. At 50 columns with two
callers, GEMM took 0.58 of the time of two GERC calls. When both inputs
are available but two separate roundings are required, applying the
two GERC updates to four columns at a time took 0.67 of the two full
passes there. For one caller the same blocking gave no clear gain.

On 8 to 32 columns, the Fast GERC path for ComplexF64 and `α = -1`
shares each input load over four columns, with one complex element per
NEON vector. Two GERC calls took 0.94 and 0.96 of the ordinary GERC
time on 56 cases per caller count across two batches. They were faster
in 55 cases with one caller and 44 with two. This smaller gain varied
with the shape. The cases used 8,192, 12,013, 16,384 or 24,576 rows
and widths 8, 11, 15, 20, 23, 28 and 32. The 12,013- and 24,576-row layouts
have three extra rows of storage per column.

For a Hermitian triangle, use `her2!` for a pair of vectors or
`her2k!` with stored one-column operands and `β = 1` for matrices.
The HER2 loop interleaves real and imaginary components. HER2K forms
each product by fused multiply-adds from zero, then applies its scalar.
Both keep the first update in registers while computing the second.

Across both triangles, two scalar types and orders 32, 64, 128, 256,
513 and 1,024, Fast HER2K took 0.42 of the general HER2K time with
either caller count. Fast HER2 took around 0.87 and 0.95 of its
general time at orders 32 and 64. Its one-pass loop is limited to
orders 32 through 64. The general HER2 loop remains effective at larger
orders. Overall, HER2 took 0.85 and 0.89 of Fast HER2K time for one
and two callers, respectively. These ratios compare implementations of
a Hermitian update, separate from the rectangular comparison.

## Other widths and row counts

The additional grid uses 8,192, 12,013, 16,384 and 24,576 rows, with
three rows of padding at 12,013 and 24,576. It includes 15 widths
from 8 to 64. The table compares Fast with the general GEMM schedule,
except that the one-step complex baseline is the previous Fast stream.
Only eligible shapes are included. Counts are per caller setting.

| Update | Cases | One caller | Two callers |
| --- | ---: | ---: | ---: |
| Float64, 24 to 48 steps | 52 | 0.805 | 0.830 |
| Float64, one step | 60 | 0.670 | 0.716 |
| ComplexF64, one step | 28 | 0.835 | 0.923 |
| ComplexF64, two steps | 32 | 0.585 | 0.572 |

The multi-step real path was faster in 49 of 52 cases with one caller
and 47 of 52 with two. The advantage was smaller on wide outputs.
The 63- and 64-column multi-step products used the general schedule and
are excluded. For the one-step real and two-step complex updates all
case medians favored the new paths.

The duplicate Fast call differed from Fast by a median of 0.8% with
one caller and 1.1% with two. Individual differences reached 25% and
61%. As a sensitivity check, keeping only cases with a paired median
Fast/control ratio within 5% of one changed the table's unrounded
ratios by less than 0.02. This leaves 45 of 47 and 43 of 47 multi-step
real cases faster. Close individual timings remain inconclusive.

## Method and limits

The [study](study.jl) reuses the [timing loop](../2026-12-19_m1_projection/study.jl).
There are four warm-up rounds and eleven measured rounds, each in a
fresh random order. Most groups include a second Fast call to measure noise. Two callers
work on separate data, synchronize before each timing and report the
slower completion. Ratios are medians of paired times. The isolated
calls reset C outside the timer. The projection includes its reset.

Each candidate must agree with a BLAS result within a size-scaled
tolerance and allocate zero bytes after warm-up. The study also checks
the bits of each new schedule against its corresponding explicit
algorithm with `isequal`. These comparisons use one inner block.
The two-GERC and one-GEMM strategies are compared numerically.

Measurements used Apple M1, Julia 1.13.0, OpenBLAS 0.3.30 at one BLAS
thread, AC power and Low Power Mode off. The package was loaded with
`--compiled-modules=existing`. The measurements cover warmed calls on
this machine. They do not establish image cost, first-call latency or
performance on other Arm processors.

The measured source is the implementation accompanying this report,
based on `041fd664`. The median calibration samples before and after
the groups ranged from 40.7 to 50.3 GF/s and 64.2 to 82.6 GB/s.
The median absolute deviation of the paired Fast/control ratio from
one for complete projections was 0.9% with one caller and 1.4% with
two. The largest deviations were 7.7% and 10.8%. In particular, the
small differences against OpenBLAS do not imply a general lead.
The `pairs` group compares GERC schedules directly without a duplicate
control.

## Reproduction

Run from the repository root. Each group accepts an integer seed.
Odd seeds start with one caller, even seeds with two.

```sh
d=bench/results/2026-12-21_m1_projection_widths
export OPENBLAS_NUM_THREADS=1
run_group() {
    julia +1.13 --startup-file=no --compiled-modules=existing -t2,0 --project=. \
        "$d/study.jl" "$1" "$2" >"$3.csv" 2>"$3.log"
}
run_group projection 2151 proj5
run_group strategies 2152 st5
run_group pairs 2153 pairs5
run_group target 2154 target5

run_group projection 2162 proj6
run_group strategies 2161 st6
run_group pairs 2164 pairs6
run_group target 2163 target6
run_group grid 2165 grid6

run_group projection 2171 proj7
```

The archived groups ran in the order shown, sharing a process per
batch. Running each group separately also works. The CSV columns
`us1` through `us11` give the individual times in microseconds.
The `ratio` column divides each time by the first method in its round
and takes the median. To compare any two methods, divide their times
within each round before taking the median. Across shapes or batches
each case median has equal weight.

- `projection` times the complete workload. `native` calls Julia's
  `mul!` with OpenBLAS. `target` isolates the individual products.
  `grid` varies row count, width, inner dimension, padding and scalars.
- `fast` and `control` call Fast. `auto` omits the workspace.
  `bysize` uses the explicit portable GEMM schedule, `neon` the explicit
  NEON profile and `stream` the previous one-column complex stream.
  `open` calls OpenBLAS directly.
- [The strategy comparison](strategies.jl) uses `fast` for one GEMM
  on a rectangle and HER2 on a triangle. `single` runs two one-step
  GEMMs. `gerc` runs two GERC calls. `blocked` applies both GERC calls
  to four columns at a time. `w22` runs GERC with `Vectorized{2,2}()`.
  `her2k` uses one-column matrices. Names beginning with `default_`
  select the corresponding reproducible algorithm. The `pairs` group
  uses `gerc` as its first method.
