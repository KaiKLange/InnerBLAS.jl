# Remedies for Level 3 with 8 and 16 callers on a Xeon W-2145

The [record of December 22](../2026-12-22_xeon_callers/README.md) compared
the Level 3 kernels with 8 and 16 concurrent callers against OpenBLAS and
MKL. This record holds the measurements of the changes that follow from it,
one section per change, with the scripts of each section.

| Section | Change |
|:--|:--|
| [Busy period of the timed rounds](#busy-period-of-the-timed-rounds) | `time_rounds` keeps every caller busy for 30 ms before its first timed round; the timing modes of small cases after idle, of callers that are not pinned, and of 512-bit work at a lower clock frequency |
| [Columns without lanes in padded tiles](#columns-without-lanes-in-padded-tiles) | On x86-64 the store of a padded tile executes nothing at the addresses of its columns without lanes; the time of `gemm!` and of packed rank-k products by the state of the pages after the output, with present pages, and with the outputs that the harness allocates |
| [Block rules of BySize](#block-rules-of-bysize) | `BySize` holds one block rule per family of products for its packed driver (`PackedBlocks`); in the trees of this section every rule of the profiles applies to no product; the times of the products on a triangle, the symmetric products and `trmm!` with 1 and 8 callers, the package image, the load and the first calls of the trees before and after |
| [Blocks of the rows of `A` under the `:avx512` profile](#blocks-of-the-rows-of-a-under-the-avx512-profile) | The times of the unpacked tiles of `:avx512` with blocks of 16, 32 and 64 bytes for transposed products and rank-k updates: no block passes for Float32 or Float64 and the table is unchanged; a measured ComplexF32 profile whose fastest tile is one of `:avx512` takes the block of the table |
| [Triangle orders and copy threshold of BySize](#triangle-orders-and-copy-threshold-of-bysize) | `BySize` holds a range of orders `triangle_orders`, whose products on a triangle run the unpacked driver at every inner dimension, and a threshold `a_copy` of the copy of a transposed `A` in `gemm!`; in the trees of this section the range is empty in every profile, and no product reaches the threshold; the times of the products on a triangle and of `gemm!` with a transposed `A` with 1 and 8 callers, the package image, the load and the first calls of the trees before and after |
| [Left `trmm!` under the `:avx512` profile](#left-trmm-under-the-avx512-profile) | Under the `:avx512` profile a left `trmm!` of Float64 of orders 768 to 1000 takes its columns in two blocks, complex left products pack from smaller sizes by the first tile of the register file, and `Fast` with a measured profile that holds that tile keeps the default tile for complex products with `op(A) = A`; the fits, the times before and after with 1, 8 and 16 callers, the cells of the same route in six processes per tree, the right products of Float32, the package image, the load and the first calls |
| [Triangle route](#triangle-route) | Under the `:avx512` profile the products on a triangle with `op(A) = A` run the unpacked driver with a tile of 8 columns at the orders of the table `TRIANGLE_ORDERS`, and the conflict rule packs there only from columns 3072 bytes apart; the fit of the tile, of the orders and of the stride with 1, 8 and 16 callers, the times of the tree after, their check in other processes, the target rows against MKL, the guard rows, the package image, the load and the first calls |
| [Blocks and diagonal blocks of `trsm!` with `Fast`](#blocks-and-diagonal-blocks-of-trsm-with-fast) | On x86-64, `trsm!` with `Fast` selects the diagonal blocks of its packed solves by the shape and takes the blocks of 64 rows for Float32 left solves of orders 449 to 896 and for transposed Float64 left solves of 24 to 31 columns; the candidates, the fitted ranges, the times before and after, the cells outside the rules, the image and the first calls |
| [`trsm!` row form](#trsm-row-form) | On x86-64 the row form of left `trsm!` runs the first `:avx512` tile for Float32 from order 48 and from order 16 with at least 48 columns, for Float64 at orders 96 to 320 with `op(A)` transposed and 96 to 128 with `op(A) = A`, and for the complex types with `Fast` at the orders of `TRSM_FAST_ROWS`, where `Fast()` runs the default right tile; the times before and after, the blocks of Float32 on the tree with the first commit, the image size and the first calls, and a verification with a second build of the tree before |
| [Thin and small `gemm!` routes](#thin-and-small-gemm-routes) | Under the `:avx512` profile the unpacked driver of the first real tile runs an output of exactly 8 columns and at most one vector of rows with `op(A) = A` and `op(B) = B` in one pass of a tile of 8 columns; the fit of the column counts and rows, the three forms of the driver that were measured, their times with 1 and 8 callers, builds of each tree at fixed operand addresses, the guard rows, the image, the load and the first calls; and the measurements of an inner-step bound of `a_rows` and of entries of `a_copy`, neither of which is entered |
| [Packed blocks of the triangle and symmetric products](#packed-blocks-of-the-triangle-and-symmetric-products) | Under the `:avx512` profile the products on a triangle and `symm!` and `hemm!` of Float32 and Float64 take blocks of `op(A)` of 128 KiB at the orders of the entries `triangle` and `symmetric` of `PACKED_BLOCKS`, for Float64 and ComplexF64 on a triangle with two blocks of columns; the fit of the blocks and of the orders with 1, 8 and 16 callers, the products with other inner dimensions and rectangular outputs, the ends of the ranges, the times of the tree after against the same algorithm without the rules and against MKL, the guard rows, the package image, the load and the first calls; and a verification at orders between those of the fit, with the forms that the fit did not time, with the compositions and with the left `trmm!` of the guard rows in two builds of each tree |

## Machine

Xeon W-2145: 8 cores, 16 logical CPUs (CPU `i` and CPU `i + 8` share a
core), 32 KiB of L1 and 1 MiB of L2 per core, 11 MiB of L3. Linux 6.8 with
`intel_pstate` in the active mode and hardware P-states: governor and
energy preference `performance`, turbo off, a frequency range of 1.2 to
3.7 GHz, and the idle states C1, C1E and C6 enabled. Julia 1.13.4 with the
full package image (AVX-512 code, one image thread); MKL 2025.2 at one
thread with its sequential layer.

## Busy period of the timed rounds

`time_rounds` of the harness times a case with several callers in
synchronized rounds and reports the minimum over the rounds of the time of
the slowest caller. Since `3e3c5926` every caller first runs the case
untimed for a busy period (`busy_seconds`, `--busy-seconds` of
`bench/run.jl`, 0.03 by default;
[concurrent callers](../../README.md#19-concurrent-callers)). The kernels are
those of `7ae72e7f`; the harness is not part of the package image.

Results:

- Without the busy period, callers whose threads slept before a case time
  `gemm!` of order 32 in a slow mode: the minimum over the 20 rounds is 3.0
  times the usual time, for the fastest caller as for the slowest and for
  MKL as for `Fast()`. After 10 ms to 0.5 s of sleep,
  282 of 480 calls of `time_rounds` were slow with 8 pinned callers
  (`Fast()` 2.48 µs against 0.83 µs, MKL 2.98 against 0.99) and 97 of 480
  with 16 pinned callers (5.04 against 1.68 µs, and 5.92 against 1.99).
  10 ms of sleep suffice.
- With the busy period none of 1280 calls of pinned callers was slow, after
  sleep or not.
- The mode needs neither two callers on one core nor callers that are not
  pinned. Its factor of 3.0 is the frequency range of the cores (1.2 to
  3.7 GHz). The slow rounds lie in the first 0.5 ms after the callers
  start, and with 8 callers the last of the 20 rounds of this case starts
  0.1 to 0.3 ms after it.
- Callers that are not pinned keep slow results with the busy period of
  0.03 s: 14 of 480 calls after sleep with 16 callers on the 16 logical
  CPUs and 5 of 480 with 8 callers on 8 cores, at 1.5 to 1.9 times the
  usual time, and none of 320 calls without sleep. The cause was not
  measured. A busy period of 0.1 s left none in 80 calls with 16 callers.
- The harness of the record of December 22 was exposed. Its path
  (`bench/run.jl` with 16 callers that are not pinned and 20 rounds) gave
  results above 1.5 times the usual time for 4 of 44 results of cases held
  in L1 with `Fast()` and for 8 of 44 with MKL without the busy period, and
  for none of 44 and 44 with it.
- The busy period raises the time of `gemm!` of order 128, which is held
  in L2: by 4 to 5% for `Fast()` and 8% for MKL with 8 pinned callers (42.6
  to 44.6 µs, and 40.7 to 43.8 µs), and by 5 to 8% and 9 to 12% with 16
  callers, pinned or not (88.7 to 94.3 µs, and 84.1 to 93.7 µs). The time
  of `Fast()` over that of MKL moves from 1.05 to between 0.99 and 1.04. On
  the path of the record the median of four runs rises from 88.6 to 93.7 µs
  for `Fast()` and from 83.7 to 94.6 µs for MKL. `gemm!` of order 32 takes
  5% longer with 16 callers (1.76 against 1.68 µs for `Fast()`, 2.08
  against 1.98 µs for MKL) and the same time with 8 callers.
- The longer times are those of a lower clock frequency under sustained
  512-bit arithmetic. While every caller repeats one workload for 1 s,
  Linux reports 3.7 GHz for integer arithmetic, 3.6 GHz with 8 callers and
  3.3 to 3.4 GHz with 16 for `gemm!` of order 32, and 3.2 to 3.3 GHz and
  3.1 to 3.2 GHz for `gemm!` of order 128, for both backends. Rounds of order
  128 that follow a start after sleep take the shorter time for about
  3 ms and the longer one afterwards; without a busy period the last of
  the 20 rounds starts 1.0 to 1.3 ms after the callers with 8 callers and
  2.3 to 4.9 ms with 16.
  The times without a busy period are therefore those of a caller that
  uses the kernel briefly, and the times with it those of a caller that
  uses it continuously.
- The other cases of the path of the record keep their times: the median
  of the runs with the busy period over the one without it is 0.97 to 1.03
  for every case and backend except `gemm!` of order 128, three cases held
  in L1 with MKL that have results of 1.2 to 1.4 times the least one
  without the period, and `trsm!` of 512 × 16 with `Fast()`, which has two
  times in either setting (366 to 379 µs and 397 to 425 µs).

### Callers after idle

`busy_idle.jl` times `gemm!` of 32 × 32 with 32 inner steps for `Float64`
(`alpha = 1`, `beta = 0.5`) with every Julia thread as a caller, pinned
with `JULIA_EXCLUSIVE=1` (8 callers on the 8 cores, 16 on the 16 logical
CPUs). The main task sleeps for the idle time and then calls `time_rounds`
with 20 rounds, the round count of the record of December 22. A call is
slow when its slowest-caller minimum is above 1.5 times the least one of
its backend in the process. Each caller count ran in two processes; a
process holds 40 calls per cell, in two passes that reverse the order of
the busy periods and of the backends. `Fast()` ran the wide tile.

| Callers | Busy period (s) | Start | `Fast()` slow | `Fast()` others (µs) | MKL slow | MKL others (µs) |
|--:|--:|:--|--:|--:|--:|--:|
| 8 | 0 | after idle | 143/240 | 0.83 | 139/240 | 0.99 |
| 8 | 0 | direct | 54/80 | 0.89 | 7/80 | 1.25 |
| 8 | 0.03 | after idle | 0/240 | 0.83 | 0/240 | 0.99 |
| 8 | 0.03 | direct | 0/80 | 0.84 | 0/80 | 0.99 |
| 16 | 0 | after idle | 50/240 | 1.68 | 47/240 | 1.99 |
| 16 | 0 | direct | 0/80 | 1.67 | 0/80 | 1.97 |
| 16 | 0.03 | after idle | 0/240 | 1.77 | 0/240 | 2.08 |
| 16 | 0.03 | direct | 0/80 | 1.77 | 0/80 | 2.08 |

"Others" is the median of the calls that are not slow. A start is direct
when the calls of a cell follow each other without sleep. The threads of
the callers have no work between two calls, while the main task makes the
operands of the first caller. With 8 callers the direct calls have a milder
mode without the busy period: the slowest caller takes 1.28 to 1.74 µs
against 0.83 µs for `Fast()` and the fastest caller the usual time. After
sleep the fastest caller is slow as well (2.40 µs for `Fast()` with 8
callers, 4.61 µs with 16).

By the time of sleep, without the busy period, `Fast()` was slow in 47, 51
and 45 of 80 calls after 0.01, 0.1 and 0.5 s with 8 callers and in 24, 14
and 12 of 80 with 16 callers; MKL in 47, 52 and 40, and in 20, 11 and 16.

The same script with the harness of `7ae72e7f`, whose `time_rounds` has no
busy period, in one process per caller count: 62 of 120 calls after idle
were slow with 8 callers for `Fast()` and 62 of 120 for MKL, and 24 and 22
of 120 with 16 callers.

### Callers that are not pinned

`busy_idle.jl` in the layouts of the record of December 22: 16 callers on
the 16 logical CPUs, and 8 callers confined to the CPUs 0 to 7, one per
core (`taskset -c 0-7`), without `JULIA_EXCLUSIVE`. Two processes per
layout, 40 calls per cell and process.

| Callers | Busy period (s) | Start | `Fast()` slow | `Fast()` others (µs) | MKL slow | MKL others (µs) |
|--:|--:|:--|--:|--:|--:|--:|
| 8 | 0 | after idle | 123/240 | 0.83 | 123/240 | 0.99 |
| 8 | 0 | direct | 2/80 | 0.83 | 1/80 | 0.99 |
| 8 | 0.03 | after idle | 4/240 | 0.83 | 1/240 | 0.99 |
| 8 | 0.03 | direct | 0/80 | 0.84 | 0/80 | 0.99 |
| 16 | 0 | after idle | 92/240 | 1.68 | 92/240 | 1.98 |
| 16 | 0 | direct | 0/80 | 1.67 | 0/80 | 1.97 |
| 16 | 0.03 | after idle | 10/240 | 1.76 | 4/240 | 2.08 |
| 16 | 0.03 | direct | 0/80 | 1.77 | 0/80 | 2.08 |

Without the busy period most slow calls have the time of the pinned
callers, 3.0 times the usual one (59 of 92 for `Fast()` with 16 callers,
109 of 125 with 8). The others are near 1.8 times (17 and 15 calls;
2.93 to 2.96 µs with 16 callers) and, with 16 callers, near 3.6 times (15
calls, 5.80 to 5.99 µs); for MKL near 1.6 and 3.3 times. With the busy
period every slow call followed 0.1 or 0.5 s of sleep, in both processes of
a layout; none of the 320 calls after 10 ms of sleep was slow. With 16
callers the slowest-caller minimum of a slow call is 2.92 to 2.96 µs for
`Fast()` and 3.09 to 3.11 µs for MKL, the fastest caller is slow as well in
11 of the 14 calls (2.68 to 2.99 µs), and the median over the rounds of the
slowest caller is 6.0 to 6.6 µs, the time of the calls near 3.6 times.
With 8 callers the slowest-caller minimum is 1.44 to 1.48 µs for `Fast()`
and 1.90 µs for MKL, and the fastest caller has the usual time.

`busy_case.jl` (next section) has the same calls after 0.1 s of sleep for
five busy periods, 40 calls per backend and period in two processes. With
16 callers that are not pinned, `Fast()` was slow in 18, 8, 5, 3 and 0
calls for periods of 0, 0.003, 0.01, 0.03 and 0.1 s, and MKL in 19, 5, 3,
1 and 0; for `Fast()` the slow calls of the periods of 0.003 and 0.01 s
are near 1.8 and 3.6 times the usual time and those of 0.03 s near 1.8
times; the slow call of MKL for 0.03 s took 6.49 µs, 3.3 times the usual
time. With 8 or 16 pinned callers no call was slow for a period of 0.003 s
or more (25 and 26 of 40 without a period with 8 callers, 14 and 10 with
16).

### `gemm!` of order 128 and the clock frequency under 512-bit work

`busy_case.jl` times `gemm!` of orders 32 and 128 (`alpha = 1`,
`beta = 0.5`, one call per round) after 0.1 s of sleep for busy periods of
0 to 0.1 s: 20 calls of `time_rounds` per cell and process, in two passes
of opposite order. Median of the slowest-caller minima in µs, in the two
processes, order 128:

| Callers | Backend | No busy period | 0.003 s | 0.01 s | 0.03 s | 0.1 s |
|:--|:--|:--|:--|:--|:--|:--|
| 8, pinned | `Fast()` | 42.54 42.72 | 44.78 45.07 | 45.32 45.14 | 44.71 44.50 | 44.67 44.94 |
| 8, pinned | MKL | 40.69 40.69 | 42.97 43.06 | 46.45 45.72 | 43.79 43.75 | 44.39 43.78 |
| 16, pinned | `Fast()` | 88.69 88.93 | 96.04 96.20 | 96.90 96.78 | 94.30 95.97 | 95.01 95.90 |
| 16, pinned | MKL | 84.02 84.18 | 95.82 94.42 | 97.23 97.22 | 94.44 92.10 | 94.42 94.59 |
| 16, not pinned | `Fast()` | 88.71 88.49 | 93.24 95.88 | 96.01 95.82 | 93.54 93.54 | 94.09 93.41 |
| 16, not pinned | MKL | 84.20 84.04 | 95.52 91.49 | 95.85 97.06 | 94.34 94.04 | 94.18 94.23 |

Order 32, without the slow calls:

| Callers | Backend | No busy period | 0.003 s | 0.01 s | 0.03 s | 0.1 s |
|:--|:--|:--|:--|:--|:--|:--|
| 8, pinned | `Fast()` | 0.82 0.83 | 0.82 0.83 | 0.82 0.83 | 0.83 0.83 | 0.83 0.83 |
| 8, pinned | MKL | 0.99 0.99 | 0.99 0.99 | 0.98 0.99 | 0.98 0.99 | 0.99 0.99 |
| 16, pinned | `Fast()` | 1.68 1.68 | 1.76 1.77 | 1.77 1.77 | 1.76 1.77 | 1.76 1.75 |
| 16, pinned | MKL | 1.98 1.98 | 1.97 1.98 | 2.08 2.09 | 2.08 2.09 | 2.08 2.09 |
| 16, not pinned | `Fast()` | 1.69 1.68 | 1.67 1.68 | 1.76 1.76 | 1.76 1.76 | 1.76 1.76 |
| 16, not pinned | MKL | 1.99 1.97 | 1.98 1.97 | 2.07 2.07 | 2.08 2.08 | 2.04 2.07 |

The calls of order 128 without a busy period lie within 41.9 to 43.5 µs
for `Fast()` with 8 callers and 40.6 to 42.4 µs for MKL; with a period of
0.03 s within 43.4 to 47.6 µs and 42.9 to 46.0 µs. With 16 callers that
are not pinned some calls with a busy period of 0.03 s have the time
without one (least times 88.3 and 83.7 µs; 90.4 and 89.0 µs with pinned
callers), so the least of a few runs can hide the difference: on the path
of the record one of the four runs of each backend did.

`busy_series.jl` continues the rounds of `time_rounds` without a busy
period for about 0.1 s after 0.1 s of sleep. Median in µs of the slowest
caller's time over the rounds that start in a window of the time since the
callers started, least and largest of the eight series of two processes,
order 128:

| Callers | Backend | 0.5–1 ms | 1–2 ms | 2–3 ms | 3–4 ms | 4–6 ms | 8–16 ms | 32–64 ms |
|:--|:--|--:|--:|--:|--:|--:|--:|--:|
| 8 | `Fast()` | 42.5–43.2 | 42.3–43.0 | 42.3–43.6 | 44.8–45.3 | 44.8–45.2 | 44.9–45.1 | 46.2–46.4 |
| 8 | MKL | 40.6–40.9 | 40.6–40.8 | 40.6–40.9 | 43.0–44.3 | 43.0–47.4 | 43.0–47.3 | 43.3–44.5 |
| 16 | `Fast()` | 88.8–89.0 | 88.4–141.0 | 88.3–103.8 | 88.0–93.5 | 88.0–102.0 | 95.3–102.9 | 95.5–97.6 |
| 16 | MKL | 85.9–91.0 | 84.5–85.1 | 84.6–86.9 | 85.0–98.2 | 84.9–104.3 | 89.3–104.2 | 94.5–95.4 |

With 8 callers the time steps up at 3 ms in every series, and round 20
starts at 1.04 to 1.25 ms. With 16 callers it steps up between 3 and
16 ms, and round 20 starts at 2.3 to 4.9 ms in 13 of the 16 series (5.9,
13.6 and 46.9 ms in three of MKL). For order 32 the rounds of a series keep
one time after the first 0.5 ms, also with 16 callers (1.68 to 1.70 µs for
`Fast()`, 1.99 to 2.02 µs for MKL): a caller of these rounds waits at two
barriers and restores its output for each call. In the first 0.5 ms the
medians of `Fast()` reach 2.59 µs with 8 callers and 5.08 µs with 16, and
round 20 starts at 0.10 to 0.28 ms with 8 callers in 15 of the 16 series.

`busy_frequency.jl` reads the frequency that Linux reports for the CPU of
each pinned caller (`scaling_cur_freq`, which the kernel derives from the
cycle counters between two scheduler ticks, 1 ms apart) while every caller
repeats one workload on restored operands for 1 s after 0.1 s of sleep: 27
samples of all CPUs per workload and process, two processes. Least and
largest frequency of a CPU in MHz:

| Workload | 8 callers | 16 callers |
|:--|--:|--:|
| Integer arithmetic | 3700 | 3700 |
| `gemm!` of order 32, `Fast()` | 3500–3600 | 3300–3472 |
| `gemm!` of order 32, MKL | 3400–3600 | 3200–3497 |
| `gemm!` of order 128, `Fast()` | 3200–3416 | 3100–3400 |
| `gemm!` of order 128, MKL | 3100–3399 | 3000–3250 |

The medians are 3600 MHz for order 32 with 8 callers and 3321 to 3400 MHz
with 16, and 3200 to 3300 MHz and 3100 to 3200 MHz for order 128. The
frequency during timed rounds was not sampled.

### The path of the record of December 22

`busy_record.sh` runs `bench/run.jl` as `run.py` of that record started it:
the suite `level3_focus` for `Float64` with 16 callers on all logical CPUs,
not pinned, 20 rounds, one backend per process, here for one tenth of the
suite (`--case-shard=6/10`: 23 cases, 11 of them held in L1, among them
eight `trmm!` cases of order 32). Each setting ran four times in
alternating order. For each case `bench/run.jl` times the rounds with one
caller first, so the threads of the other callers sleep before the rounds
with 16 callers, as they do while the main task checks the previous case.
The records were written before the commit of the harness change: they
store `7ae72e7f` and the fingerprint of a changed tree.

Slowest-caller minimum in µs of the four runs, cases held in L1:

| Case of order 32 | `Fast()`, no busy period | `Fast()`, 0.03 s | MKL, no busy period | MKL, 0.03 s |
|:--|:--|:--|:--|:--|
| `getrf!` | 6.61 6.59 6.59 6.61 | 6.58 6.59 6.57 6.58 | 11.26 11.26 11.24 11.23 | 11.28 11.26 11.22 11.24 |
| `symm!` left | 3.07 3.06 3.05 3.08 | 3.08 3.11 3.07 3.06 | 3.98 3.94 3.94 3.90 | 3.91 3.91 3.88 3.92 |
| `symm!` right | 3.07 **8.55** 3.13 3.14 | 3.08 3.30 3.09 3.09 | 3.54 4.77 3.59 4.73 | 3.60 3.58 3.55 3.55 |
| `trmm!` left, lower, N | 3.48 3.46 3.45 3.46 | 3.45 3.44 3.46 3.46 | 2.60 2.61 2.59 2.57 | 2.60 2.62 2.65 2.69 |
| `trmm!` left, lower, T | 4.35 4.31 4.51 4.50 | 4.31 4.31 4.32 4.32 | **6.84** 2.53 2.61 3.27 | 2.53 2.55 2.59 2.62 |
| `trmm!` left, upper, N | 3.53 3.49 3.70 3.50 | 3.48 3.50 3.48 3.49 | **6.16** 3.01 2.43 **6.16** | 2.49 2.49 2.51 2.48 |
| `trmm!` left, upper, T, unit | 4.87 4.66 4.72 4.77 | 4.63 4.64 4.63 4.64 | 2.81 2.76 2.84 **7.98** | 2.84 2.78 2.74 2.81 |
| `trmm!` right, lower, N | 2.03 2.48 1.98 1.99 | 1.98 2.00 1.98 1.98 | 2.33 2.22 **5.67** 2.30 | 2.33 2.27 2.27 2.27 |
| `trmm!` right, lower, T | **4.25** 2.25 1.94 1.91 | 1.94 1.93 1.94 1.92 | 2.25 **5.06** 2.80 **5.06** | 2.15 2.14 2.18 2.15 |
| `trmm!` right, upper, N, unit | **5.41** 1.95 **5.42** 1.96 | 1.95 1.93 1.93 1.94 | 2.37 2.37 **5.76** 2.80 | 2.31 2.31 2.37 2.31 |
| `trmm!` right, upper, T | 1.95 1.93 1.95 1.99 | 1.95 1.94 1.94 1.96 | 2.19 2.29 2.26 2.27 | 2.27 2.26 2.28 2.25 |

Largest over least time of a case in the four runs, geometric mean and
maximum over the cases:

| Level | Cases | `Fast()`, no busy period | `Fast()`, 0.03 s | MKL, no busy period | MKL, 0.03 s |
|:--|--:|--:|--:|--:|--:|
| L1 | 11 | 1.346 (2.78) | 1.013 (1.07) | 1.726 (2.89) | 1.021 (1.04) |
| L2 | 5 | 1.031 (1.09) | 1.039 (1.09) | 1.015 (1.02) | 1.047 (1.17) |
| Memory | 7 | 1.062 (1.15) | 1.072 (1.16) | 1.039 (1.08) | 1.024 (1.05) |

A result is slow here, and bold in the table, when it is above 1.5 times
the least time of its case and backend in the eight runs: 4 of 44 results
of `Fast()` and 8 of 44 of MKL without the busy period, none with it. Which
cases are slow changes from run to run. These records have no slow result
of the kind that callers without pinning keep in `busy_idle.jl`; 88 results
do not exclude a share of 1 to 3%. The calibration drift of the 16 records
is 0.4 to 4.6%, within the threshold of 5%.

Time with the busy period over time without it, geometric mean and range
over the cases of a level, for the least and for the median of the four
runs (a median leaves out the slow results):

| Level | Cases | `Fast()`, least | `Fast()`, median | MKL, least | MKL, median |
|:--|--:|--:|--:|--:|--:|
| L1 | 11 | 0.999 (0.99–1.01) | 0.991 (0.97–1.00) | 0.999 (0.95–1.03) | 0.959 (0.85–1.02) |
| L2 | 5 | 1.006 (0.99–1.04) | 1.011 (0.99–1.06) | 1.005 (0.99–1.02) | 1.031 (1.00–1.13) |
| Memory | 7 | 1.005 (0.99–1.04) | 1.006 (0.98–1.09) | 1.004 (0.98–1.05) | 0.992 (0.99–1.01) |

The medians are outside 0.97 to 1.03 for five cases. `gemm!` of
128 × 128 with 128 inner steps took 87.80, 89.91, 88.67 and 88.55 µs
without the busy period and 87.62, 95.29, 95.12 and 92.29 µs with it for
`Fast()` (1.057), and 83.48, 84.22, 83.48 and 83.90 µs against 93.73,
84.73, 95.36 and 98.81 µs for MKL (1.130): the least times agree, and the
ratio of `Fast()` to MKL is 1.06 by the medians without the period and
0.99 with it. `symm!` on the right and `trmm!` (left, upper, N, and right,
lower, T) of order 32 have ratios of 0.85 to 0.91 for MKL, because their
results without the period that are not slow include times of 1.2 to 1.4
times the least one. `trsm!` of 512 × 16 has 1.086 for `Fast()`, with
results of 366 to 379 µs and of 397 to 425 µs in either setting. The other
cases held in L2 (`potri!` and `syrk!` of order 128, `trtri!` of order
256) have 0.98 to 1.02.

### The record of December 22

In that record the two passes of a backend differ by more than 1.5 for 59
of the 772 pairs of results of cases held in L1 with 16 callers and for 18
of 772 with 8 callers, against 2 of 1552 for the cases held in L2 with
either caller count (`summarize.py` of that record prints the counts). A
slow result enters a ratio of that record when both passes of a backend
have the mode for a case.

That record timed its rounds without a busy period and without pinned
callers. Its times of `gemm!` of 128 × 128 with 128 inner steps are those
of the first 3 ms after a start, 5 to 12% below the times after a busy
period, and its ratio of `Fast()` to MKL for this case is about 0.05 above
the one after a busy period. A comparison of a time of that record with a
time of the current harness holds this difference for such a case. A
repetition with the busy period keeps a share of slow results for the cases
held in L1 unless the callers are pinned.

### Limits

- One machine and one frequency configuration. The idle time that the
  mode needs and the time that the frequency needs to rise depend on the
  P-state driver and its settings; 30 ms is the period measured here.
- The scripts measure `gemm!` of orders 32 and 128 for `Float64`. Which
  other cases take longer after a busy period was measured only for the 23
  cases of the shard on the path of the record.
- The frequency under 512-bit work was read from the kernel for continuous
  calls. The frequency during timed rounds, and the cause of the delay of
  3 ms before it falls, were not measured; the machine has no accessible
  hardware counters.
- The slow results of callers that are not pinned with the busy period
  have no measured cause. Their share (1 to 3% of the calls after 0.1 s or
  more of sleep) rests on 19 slow calls.
- The path of the record ran for `Float64`, one tenth of the suite and 16
  callers. The records of 8 callers were not repeated.
- The calibration of the harness (`bench/calibration.jl`) starts its
  callers without a busy period; it was not examined.

### Reproduction

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/busy_run.sh OUT [BASE]
sh bench/results/2026-12-24_xeon_caller_remedies/busy_record.sh OUT/busy_record_mkl 4 mkl
sh bench/results/2026-12-24_xeon_caller_remedies/busy_modes.sh OUT
python3 bench/results/2026-12-24_xeon_caller_remedies/busy_summarize.py idle OUT/busy_idle_c*_p*.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/busy_summarize.py idle OUT/busy_idle_u16_p*.csv OUT/busy_idle_u8_p*.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/busy_summarize.py record OUT/busy_record OUT/busy_record_mkl
python3 bench/results/2026-12-24_xeon_caller_remedies/busy_summarize.py case OUT/busy_case_*.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/busy_summarize.py series OUT/busy_series_*.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/busy_summarize.py frequency OUT/busy_frequency_*.csv
```

`BASE` is the directory `bench` of a tree at `7ae72e7f`, for the calls
without the keyword (`busy_idle_c8_base.csv`, `busy_idle_c16_base.csv`).
The data files of this
section are `busy_idle_c{8,16}_{p1,p2,base}.csv`, `busy_idle.log`, the
records `busy_record/*.toml.gz` and `busy_record_mkl/*.toml.gz` with their
logs, the files of `busy_modes.sh` (`busy_idle_{u8,u16}_p{1,2}.csv`,
`busy_case_{c8,c16,u16}_p{1,2}.csv`, `busy_series_{c8,c16}_p{1,2}.csv`,
`busy_frequency_{c8,c16}_p{1,2}.csv`, `busy_modes.log`), and the outputs of
the summary commands, `busy_idle_summary.txt`,
`busy_idle_base_summary.txt`, `busy_idle_unpinned_summary.txt`,
`busy_record_summary.txt`, `busy_case_summary.txt`,
`busy_series_summary.txt` and `busy_frequency_summary.txt`.

## Columns without lanes in padded tiles

A packed tile that covers the last columns of the output with all of its
columns stores no element in the columns after the last one, but before
`8753629c` its store by ranges of lanes executed their masked loads and stores,
at addresses outside the output. Since `8753629c` that store, on x86-64, tests
the last column of the tile and, when it has no lanes, ends at the last
column with lanes: it executes nothing at the addresses of the columns
after it ([design](../../../doc/design.md#7-unpacked-gemm),
`skips_dead_columns`, `padded_column_store`). The trees are `b5aa6c5b`
(before) and `8753629c` (after). The bits of the outputs do not change.

Results:

- A masked load or store without a lane takes 1.1 and 0.29 ns on a page in
  use, 12.8 and 11.1 ns when no memory backs the page (released with
  `MADV_DONTNEED`) or the page is inaccessible (`PROT_NONE`), and 5.5 and
  5.7 ns when the page is marked free (`MADV_FREE`).
- Before the change the time of a product with a padded tile of several
  vectors depended on the pages after the output: with no memory behind
  them `gemm!` of 4096 × 8 with 8 inner steps and a transposed `A` took 2.0
  times its time with present pages for `Float32`, 2.7 to 3.0 times for
  `Float64`, 1.6 to 1.7 times for `ComplexF32` and 1.9 to 2.1 times for
  `ComplexF64` with the packed tile of the profile `:avx512`; products of
  1024 × 16 with 16 inner steps 1.3 to 1.5 times and `Float32` products of
  1024 × 13 2.1 to 2.2 times; `Float64` products of order 32 1.3 times;
  and `syrk!` of order 32 with 64 inner steps 1.12 to 1.16 times. After the
  change these ratios are 0.95 to 1.05.
- With the outputs that the harness allocates, `Float32` products of
  4096 × 8 with the tuned profile took 22.1 to 22.3 µs or, when memory did
  not back the pages after the output, 43.8 to 44.7 µs before the change,
  and 17.4 to 18.1 µs after it. With 8 callers the slowest caller took 1.27
  and 1.71 times the time of the fastest in two of four processes before
  the change, and at most 1.04 times in the four processes after it.
- With present pages the thin products with the profile tile take 0.91 of
  their time with one caller and with 8 (class means; 0.70 to 1.007 by
  case). By the columns of the padded tile that exist,
  `Float32` products take 0.76 to 0.87 of their time with one column, 0.78
  to 0.93 with two, 0.92 with three, 0.95 to 0.96 with four and 0.90 to
  0.98 with five; `Float64` products 0.70 to 0.92, 0.77 to 0.94, 0.94 to
  0.96, 0.96 to 0.98 and 0.97 to 1.00. Products that do not read the
  output (`beta = 0`) take 0.80 to 1.01 of their time.
- The other classes of `gemm!` and the rank-k classes take 0.95 to 1.01 of
  their time as class means, and the rank-k products of orders 6 to 100
  0.996 to 1.009 (0.996 to 1.006 by order). Nine of the 556 pairs of a
  case and a caller count take more than 1.02 of their time, one of them
  with MKL; [the table](#present-pages) lists them. Two of them are the
  `Float64` product of 4096 × 8 with the tuned profile, which has two
  times by process (next result).
- `tuned_profile` measures its profile in each process, and the row block
  of the unpacked tile that the measurement selects for `Float64`, 4 or 8,
  differs between measurements. With the profile the `Float64` product of
  4096 × 8 takes one of two times in both trees: 16.6 to 16.8 µs or 18.2 to
  18.8 µs in 24 measurements of the profile per tree (`padmask_profile.jl`;
  the shorter time in 7 before the change and in 1 after it, each with a
  block of 4; one measurement after the change selected 4 and took
  18.5 µs). In the processes of this record the shorter time, 15.9 to
  16.7 µs, occurs in 4 of 12 before the change, in 3 of 4 with the store of
  two tests per column (below) and in none of 12 after it, which gives the
  ratios 1.080 and 1.055 of this case. Whether the change alters how often
  the measurement selects the faster profile is not established. The
  unpacked tile takes 15.8 to 17.1 µs in every tree, and `Fast()` 18.0 to
  18.9 µs before the change and 18.4 to 19.0 µs after it.
- The times of `ComplexF32` products of 4096 × 8 with the profile tile
  follow the build as well as the change: 61.0 and 70.2 µs for the two
  builds before, and 54.1 and 62.7 µs for the two builds after.
- The outputs keep their bits: each of the 278 pairs of a case and a
  variant has one digest of its output in the 14 processes of the seven
  builds of this section.
- The package image grows from 673,240,120 to 678,894,792 bytes (0.84%);
  the builds with padding from 673,277,248 to 678,926,200 bytes. These are
  the images of the clones; the image of `8753629c` built in the directory of
  the repository has 676,888,656 bytes. Loading
  the package takes 0.93 s before and 0.94 to 0.95 s after. The first call
  of `gemm!` with a packed tile outside the image takes 0.54 s before and
  0.67 to 0.68 s after for `Float32`, and 0.66 to 0.67 s and 0.81 s for
  `Float64`; that of `syrk!` after it 0.36 to 0.50 s and 0.36 to 0.37 s,
  and 0.37 to 0.38 s and 0.39 s.
- A dependence on the pages after the output remains where a masked vector
  of the last rows reaches past the last element of the output: squares of
  orders 30, 33, 40, 44 and 46 take up to 1.12 times their time with absent
  pages, with the default tile as with the profile tile, before and after
  the change; `Float32` products of 1000 × 16 1.01 to 1.04 times and
  `syrk!` of order 20 with the packed tiles 1.04 to 1.08 times after the
  change. The default algorithm and `Fast()` keep ratios up to 1.17 for
  `syrk!` and `herk!`.

### Method

`padmask_callers.jl` times `gemm!`, `syrk!` and `herk!` through
`time_rounds` of the harness with one caller and with 8 pinned callers
(`JULIA_EXCLUSIVE=1`, `-t 8`), 25 rounds, in two passes of opposite variant
order. Every case has `alpha = 1` and `beta = 0.5`, so that it reads its
output, except the three cases per real type named `beta=0` and the two
with complex scalars. Each caller times its own copy of the output, or
with `beta = 0` the output of its operands, which the script places: at the
end of an anonymous mapping whose following pages are written (`present`),
released with `MADV_DONTNEED` (`absent`) or made inaccessible with
`PROT_NONE` (`none`), or as the array that the harness allocates
(`natural`). The variants are the packed tiles of the profile `:avx512`
(`Packed{W,4,6,2}` for the real types, `Packed{W,2,6,1}` for the complex
ones) and of the default profile, the default algorithm, `Fast()`, the
tuned profile, an unpacked tile and MKL. The thin cases cover the columns
of the padded tile that exist: 1 to 5 of 6 for 13 to 17 columns of 1024
rows, 2 and 4 for 20 and 22 columns, 4 for 480 to 2048 rows of 16 columns,
and 1, 2 and 5 for 7, 8 and 11 columns of 4096 rows; 12 and 18 columns have
no padded tile. `triangle.jl` of the
[record of December 21](../2026-12-21_x86_masked_stores/README.md) times
rank-k products of orders 6 to 100 on the arrays that it allocates.
`padmask_micro.jl` times a masked load and a masked store of 16 `Float32`
lanes with an empty mask by the state of the page. `padmask_first_call.jl`
times the load of the package and the first calls of `gemm!` and `syrk!`
with the tile `Packed{W,3,5,2}`, whose code is not in the image.

A tree is measured in two builds, each in two processes: a clone, and a
clone with 5 steps of padding (`bench/placement.jl pad`), which places the
code of the image at other addresses. The time of a case is the least over
the passes and the processes of a build, and for a tree the geometric mean
over its builds ([same-bits changes](../../README.md#same-bits-changes)).
One build of a tree cannot be judged: the times of single cases differ by
up to 15% between the builds of one tree.

### Pages after the output

Time with the profile tile and present pages, least and largest over the
builds of a tree, and the time with absent and with inaccessible pages over
it, least and largest over the processes:

| Type | Case | Callers | Present before (µs) | Absent before | Inaccessible before | Present after (µs) | Absent after | Inaccessible after |
|:--|:--|--:|:--|:--|:--|:--|:--|:--|
| Float32 | gemm 4096x8x8 TN | 1 | 22.02 22.04 | 2.005 2.020 | 2.001 2.019 | 17.45 17.52 | 0.994 1.008 | 0.996 1.014 |
| Float32 | gemm 4096x8x8 TN | 8 | 22.96 22.98 | 2.001 2.011 | 1.998 2.013 | 18.30 18.46 | 1.001 1.006 | 0.999 1.008 |
| Float64 | gemm 4096x8x8 TN | 1 | 22.10 22.33 | 2.836 3.043 | 2.834 3.032 | 17.31 17.89 | 1.001 1.041 | 0.955 1.041 |
| Float64 | gemm 4096x8x8 TN | 8 | 24.76 24.86 | 2.746 2.818 | 2.747 2.805 | 19.10 19.24 | 0.974 1.019 | 0.970 1.009 |
| ComplexF32 | gemm 4096x8x8 TN | 1 | 61.00 70.23 | 1.604 1.698 | 1.599 1.701 | 54.09 62.70 | 0.999 1.017 | 1.002 1.017 |
| ComplexF32 | gemm 4096x8x8 TN | 8 | 64.00 72.79 | 1.601 1.686 | 1.601 1.685 | 56.68 65.41 | 0.996 1.002 | 0.999 1.007 |
| ComplexF32 | gemm 4096x8x8 TN complex scalars | 1 | 69.28 76.84 | 1.600 1.647 | 1.584 1.657 | 61.15 70.16 | 0.979 1.024 | 0.979 1.025 |
| ComplexF32 | gemm 4096x8x8 TN complex scalars | 8 | 73.21 81.02 | 1.581 1.627 | 1.569 1.638 | 64.76 73.64 | 1.000 1.018 | 0.997 1.005 |
| ComplexF64 | gemm 4096x8x8 TN | 1 | 77.50 77.55 | 2.074 2.098 | 2.072 2.096 | 64.39 64.62 | 0.988 1.024 | 0.992 1.026 |
| ComplexF64 | gemm 4096x8x8 TN | 8 | 90.16 90.17 | 1.878 1.892 | 1.877 1.891 | 71.80 71.94 | 0.988 1.005 | 0.988 1.011 |
| Float32 | gemm 1024x16x16 TN | 1 | 6.14 6.22 | 1.406 1.473 | 1.398 1.462 | 5.84 5.86 | 0.996 1.004 | 0.993 1.005 |
| Float32 | gemm 1024x16x16 TN | 8 | 6.53 6.54 | 1.430 1.440 | 1.431 1.443 | 6.19 6.21 | 0.997 1.011 | 0.997 1.007 |
| Float64 | gemm 1024x16x16 TN | 1 | 11.36 11.48 | 1.472 1.510 | 1.471 1.526 | 11.08 11.09 | 0.976 1.019 | 0.970 1.011 |
| Float64 | gemm 1024x16x16 TN | 8 | 12.15 12.22 | 1.465 1.482 | 1.471 1.489 | 11.86 11.87 | 0.995 1.002 | 0.996 0.999 |
| Float32 | gemm 1024x13x16 TN | 1 | 6.11 6.14 | 2.077 2.160 |  | 5.19 5.26 | 0.992 1.008 |  |
| Float32 | gemm 1024x13x16 TN | 8 | 6.46 6.52 | 2.100 2.118 |  | 5.61 5.64 | 0.996 1.002 |  |
| Float64 | gemm 32x32x32 TN | 1 | 1.33 1.36 | 1.281 1.314 | 1.282 1.308 | 1.31 1.32 | 0.992 1.017 | 0.985 1.002 |
| Float64 | gemm 32x32x32 TN | 8 | 1.42 1.43 | 1.291 1.303 | 1.288 1.296 | 1.39 1.40 | 0.994 1.006 | 0.996 1.008 |
| Float32 | gemm 4095x8x8 TN | 1 | 23.13 23.29 | 1.939 1.992 | 1.954 1.976 | 18.62 18.79 | 1.001 1.011 | 1.004 1.014 |
| Float32 | gemm 4095x8x8 TN | 8 | 24.23 24.26 | 1.948 1.959 | 1.950 1.958 | 19.61 19.65 | 1.006 1.009 | 1.005 1.014 |
| Float32 | gemm 1000x16x16 TN | 1 | 6.36 6.39 | 1.425 1.481 | 1.450 1.459 | 6.07 6.19 | 1.008 1.039 | 1.006 1.034 |
| Float32 | gemm 1000x16x16 TN | 8 | 6.79 6.83 | 1.432 1.444 | 1.432 1.448 | 6.50 6.51 | 1.021 1.031 | 1.016 1.031 |
| Float64 | gemm 4096x12x8 TN | 1 | 20.09 20.65 | 0.916 1.030 | 0.934 1.040 | 19.23 20.36 | 0.975 1.067 | 0.952 1.049 |
| Float64 | gemm 4096x12x8 TN | 8 | 22.43 22.51 | 0.977 0.996 | 0.989 1.030 | 21.93 22.30 | 0.977 1.024 | 0.984 1.038 |
| Float64 | syrk 32x64 UN | 1 | 2.98 3.00 | 1.128 1.147 | 1.126 1.157 | 2.96 2.98 | 0.984 0.997 | 1.001 1.016 |
| Float64 | syrk 32x64 UN | 8 | 3.15 3.15 | 1.123 1.142 | 1.125 1.133 | 3.12 3.14 | 0.993 1.001 | 0.996 1.001 |
| Float64 | syrk 20x64 UN | 1 | 2.31 2.34 | 1.173 1.199 | 1.168 1.196 | 2.31 2.32 | 1.040 1.066 | 1.039 1.067 |
| Float64 | syrk 20x64 UN | 8 | 2.46 2.47 | 1.177 1.190 | 1.176 1.187 | 2.44 2.46 | 1.044 1.061 | 1.045 1.059 |
| Float64 | syrk 100x64 UN | 1 | 13.65 13.76 | 1.042 1.067 | 1.045 1.065 | 13.66 13.68 | 1.005 1.017 | 1.004 1.011 |
| Float64 | syrk 100x64 UN | 8 | 14.30 14.31 | 1.054 1.057 | 1.053 1.057 | 14.27 14.30 | 1.009 1.014 | 1.008 1.011 |
| ComplexF32 | herk 32x64 UN | 1 | 4.58 4.65 | 1.080 1.086 | 1.082 1.091 | 4.55 4.57 | 1.003 1.005 | 1.002 1.010 |
| ComplexF32 | herk 32x64 UN | 8 | 4.77 4.86 | 1.080 1.085 | 1.080 1.089 | 4.75 4.79 | 0.997 1.004 | 0.996 1.001 |

The last columns of a product of 4096 × 12 lie in a full tile. A product of
4095 or of 1000 rows has a masked vector of the last rows that reaches past
the end of each column. The cases by the existing columns were not timed
with inaccessible pages.

Largest ratio of a class over its cases, builds and processes:

| Class | 1 caller before | 1 caller after | 8 callers before | 8 callers after |
|:--|--:|--:|--:|--:|
| gemm square, default packed | 1.110 | 1.119 | 1.106 | 1.095 |
| gemm square, innerblas-tuned | 1.289 | 1.099 | 1.281 | 1.009 |
| gemm square, profile packed | 1.314 | 1.114 | 1.303 | 1.115 |
| gemm thin, default packed | 1.049 | 1.050 | 1.053 | 1.048 |
| gemm thin, innerblas-fast | 1.513 | 1.103 | 1.485 | 1.025 |
| gemm thin, innerblas-tuned | 2.039 | 1.068 | 2.025 | 1.024 |
| gemm thin, profile packed | 3.408 | 1.067 | 3.308 | 1.045 |
| gemm, mkl (control) | 1.056 | 1.058 | 1.052 | 1.049 |
| gemm, unpacked (control) | 1.048 | 1.059 | 1.030 | 1.021 |
| rank-k, default | 1.170 | 1.164 | 1.159 | 1.156 |
| rank-k, default packed | 1.228 | 1.082 | 1.219 | 1.076 |
| rank-k, fast | 1.160 | 1.170 | 1.163 | 1.158 |
| rank-k, profile packed | 1.199 | 1.082 | 1.190 | 1.065 |

### Present pages

Time of the tree after over the tree before. `builds` is the range of the
ratios of one build after to one build before over the cases of the class.

| Class | Cases | 1 caller: mean (least to largest) | 8 callers: mean (least to largest) | builds |
|:--|--:|:--|:--|:--|
| gemm square, default packed | 24 | 0.997 (0.952 to 1.009) | 1.001 (0.993 to 1.015) | 0.900 to 1.088 |
| gemm square, innerblas-tuned | 2 | 0.965 (0.954 to 0.976) | 0.986 (0.973 to 1.000) | 0.913 to 1.004 |
| gemm square, profile packed | 24 | 0.997 (0.972 to 1.016) | 0.995 (0.977 to 1.006) | 0.964 to 1.034 |
| gemm thin, default packed | 54 | 1.001 (0.964 to 1.020) | 1.001 (0.985 to 1.018) | 0.935 to 1.045 |
| gemm thin, innerblas-fast | 6 | 0.987 (0.947 to 1.024) | 0.984 (0.956 to 1.008) | 0.943 to 1.033 |
| gemm thin, innerblas-tuned | 8 | 0.961 (0.792 to 1.080) | 0.952 (0.801 to 1.055) | 0.781 to 1.170 |
| gemm thin, profile packed | 54 | 0.913 (0.700 to 1.004) | 0.914 (0.724 to 1.007) | 0.682 to 1.028 |
| gemm, mkl (control) | 8 | 1.002 (0.994 to 1.022) | 0.998 (0.984 to 1.006) | 0.976 to 1.036 |
| gemm, unpacked (control) | 2 | 1.007 (1.000 to 1.015) | 1.003 (0.999 to 1.008) | 0.982 to 1.032 |
| rank-k, default | 24 | 1.002 (0.990 to 1.032) | 1.002 (0.993 to 1.011) | 0.953 to 1.072 |
| rank-k, default packed | 24 | 0.997 (0.964 to 1.027) | 0.999 (0.988 to 1.021) | 0.931 to 1.059 |
| rank-k, fast | 24 | 0.998 (0.970 to 1.015) | 1.002 (0.992 to 1.010) | 0.933 to 1.019 |
| rank-k, profile packed | 24 | 0.994 (0.977 to 1.013) | 0.993 (0.943 to 1.015) | 0.903 to 1.027 |

The cases of the table of the pages after the output, with the times of the
builds `before`, `before_pad5` and `after`, `after_pad5`:

| Type | Case | Callers | Before (µs) | After (µs) | Ratio |
|:--|:--|--:|:--|:--|--:|
| Float32 | gemm 4096x8x8 TN | 1 | 22.02 22.04 | 17.45 17.52 | 0.793 |
| Float32 | gemm 4096x8x8 TN | 8 | 22.98 22.96 | 18.30 18.46 | 0.800 |
| Float64 | gemm 4096x8x8 TN | 1 | 22.10 22.33 | 17.31 17.89 | 0.792 |
| Float64 | gemm 4096x8x8 TN | 8 | 24.76 24.86 | 19.10 19.24 | 0.773 |
| ComplexF32 | gemm 4096x8x8 TN | 1 | 61.00 70.23 | 54.09 62.70 | 0.890 |
| ComplexF32 | gemm 4096x8x8 TN | 8 | 64.00 72.79 | 56.68 65.41 | 0.892 |
| ComplexF32 | gemm 4096x8x8 TN complex scalars | 1 | 69.28 76.84 | 61.15 70.16 | 0.898 |
| ComplexF32 | gemm 4096x8x8 TN complex scalars | 8 | 73.21 81.02 | 64.76 73.64 | 0.897 |
| ComplexF64 | gemm 4096x8x8 TN | 1 | 77.55 77.50 | 64.39 64.62 | 0.832 |
| ComplexF64 | gemm 4096x8x8 TN | 8 | 90.17 90.16 | 71.94 71.80 | 0.797 |
| Float32 | gemm 1024x16x16 TN | 1 | 6.14 6.22 | 5.86 5.84 | 0.946 |
| Float32 | gemm 1024x16x16 TN | 8 | 6.53 6.54 | 6.21 6.19 | 0.949 |
| Float64 | gemm 1024x16x16 TN | 1 | 11.48 11.36 | 11.08 11.09 | 0.970 |
| Float64 | gemm 1024x16x16 TN | 8 | 12.15 12.22 | 11.87 11.86 | 0.973 |
| Float32 | gemm 1024x13x16 TN | 1 | 6.14 6.11 | 5.26 5.19 | 0.852 |
| Float32 | gemm 1024x13x16 TN | 8 | 6.52 6.46 | 5.61 5.64 | 0.866 |
| Float64 | gemm 32x32x32 TN | 1 | 1.36 1.33 | 1.32 1.31 | 0.975 |
| Float64 | gemm 32x32x32 TN | 8 | 1.42 1.43 | 1.40 1.39 | 0.981 |
| Float32 | gemm 4095x8x8 TN | 1 | 23.29 23.13 | 18.79 18.62 | 0.806 |
| Float32 | gemm 4095x8x8 TN | 8 | 24.26 24.23 | 19.61 19.65 | 0.810 |
| Float32 | gemm 1000x16x16 TN | 1 | 6.36 6.39 | 6.19 6.07 | 0.961 |
| Float32 | gemm 1000x16x16 TN | 8 | 6.83 6.79 | 6.51 6.50 | 0.955 |
| Float64 | gemm 4096x12x8 TN | 1 | 20.09 20.65 | 19.23 20.36 | 0.971 |
| Float64 | gemm 4096x12x8 TN | 8 | 22.43 22.51 | 22.30 21.93 | 0.984 |
| Float64 | syrk 32x64 UN | 1 | 3.00 2.98 | 2.98 2.96 | 0.993 |
| Float64 | syrk 32x64 UN | 8 | 3.15 3.15 | 3.14 3.12 | 0.994 |
| Float64 | syrk 20x64 UN | 1 | 2.34 2.31 | 2.32 2.31 | 0.996 |
| Float64 | syrk 20x64 UN | 8 | 2.47 2.46 | 2.46 2.44 | 0.993 |
| Float64 | syrk 100x64 UN | 1 | 13.76 13.65 | 13.66 13.68 | 0.997 |
| Float64 | syrk 100x64 UN | 8 | 14.30 14.31 | 14.30 14.27 | 0.998 |
| ComplexF32 | herk 32x64 UN | 1 | 4.58 4.65 | 4.55 4.57 | 0.986 |
| ComplexF32 | herk 32x64 UN | 8 | 4.77 4.86 | 4.79 4.75 | 0.990 |

`padmask_profile.jl`, three processes per tree with eight measurements of
the profile each: the row block of the unpacked tile of the profile and
the time of the product with `Fast` of the profile, in µs.

| Tree | Process | Block 4 | Block 8 |
|:--|--:|:--|:--|
| before | 1 | 16.61 16.58 16.61 16.62 | 18.55 to 18.59 (4) |
| before | 2 | | 18.19 to 18.31 (8) |
| before | 3 | 16.79 16.79 16.80 | 18.34 to 18.41 (5) |
| after | 1 | 16.69 | 18.30 to 18.45 (7) |
| after | 2 | | 18.28 to 18.43 (8) |
| after | 3 | 18.53 | 18.64 to 18.75 (7) |

After the change the `Float32` product of 4096 × 8, a full tile and a tile
with two of six columns per block of rows, takes 17.5 µs against 17.2 µs
for 4096 × 12, two full tiles: the padded tile computes its six columns.

The pairs of a case and a caller count above 1.02:

| Type | Case | Variant | Callers | Before (µs) | After (µs) | Ratio |
|:--|:--|:--|--:|:--|:--|--:|
| Float64 | gemm 4096x8x8 TN | innerblas-fast | 1 | 18.23 18.50 | 18.83 18.78 | 1.024 |
| ComplexF64 | gemm 4096x8x8 TN | innerblas-tuned | 1 | 55.57 54.17 | 57.03 56.07 | 1.031 |
| Float64 | gemm 4096x8x8 TN | innerblas-tuned | 1 | 18.67 16.14 | 18.62 18.88 | 1.080 |
| Float64 | gemm 4096x8x8 TN | innerblas-tuned | 8 | 19.44 18.10 | 19.70 19.87 | 1.055 |
| ComplexF32 | gemm 4096x8x8 TN | mkl | 1 | 27.08 26.70 | 27.66 27.31 | 1.022 |
| ComplexF32 | herk 100x64 UN | default | 1 | 35.16 35.18 | 34.97 37.68 | 1.032 |
| Float32 | syrk 20x256 LN | default packed | 1 | 6.19 6.47 | 6.46 6.48 | 1.022 |
| Float32 | syrk 20x256 UN | default packed | 1 | 5.79 6.11 | 6.08 6.13 | 1.027 |
| Float32 | syrk 20x256 UN | default packed | 8 | 6.06 6.35 | 6.33 6.33 | 1.021 |

The `Float64` product of 4096 × 8 with the tuned profile by process, one
caller, in µs: `padmask_modes_<build>_p{3,4,5,6}.csv` hold four further
processes of the four builds for the cases of this shape. The profile of a
process is not recorded.

| Build | Processes 1 to 6 |
|:--|:--|
| `before` | 18.69 18.67 16.68 18.30 18.42 18.37 |
| `before_pad5` | 18.43 16.14 16.53 15.95 18.81 19.00 |
| `after` | 19.00 18.62 18.39 18.61 18.53 18.75 |
| `after_pad5` | 18.98 18.88 18.58 18.92 18.66 18.64 |
| `twice`, `twice_pad5` | 16.26 15.95, 18.61 16.34 |
| `one` | 18.92 18.58 |

Thin `gemm!` cases of the real types with the profile tile by the columns
of the padded tile that exist: time over the tree before, with the least
and the largest ratio of one build to one build before, for the tree after
and for the store with two tests per column (next section):

| Type | Case | Existing columns | After, 1 caller | After, 8 callers | Two tests, 1 caller | Two tests, 8 callers |
|:--|:--|--:|:--|:--|:--|:--|
| Float32 | gemm 4095x8x8 TN | 2 | 0.806 (0.799 to 0.812) | 0.810 (0.808 to 0.811) | 0.875 (0.833 to 0.920) | 0.879 (0.842 to 0.918) |
| Float32 | gemm 4096x7x8 TN | 1 | 0.761 (0.759 to 0.762) | 0.764 (0.757 to 0.771) | 0.816 (0.775 to 0.859) | 0.820 (0.779 to 0.864) |
| Float32 | gemm 4096x8x8 NN | 2 | 0.779 (0.773 to 0.784) | 0.778 (0.775 to 0.782) | 0.850 (0.835 to 0.865) | 0.854 (0.851 to 0.856) |
| Float32 | gemm 4096x8x8 TN | 2 | 0.793 (0.792 to 0.795) | 0.800 (0.796 to 0.804) | 0.878 (0.837 to 0.921) | 0.883 (0.842 to 0.925) |
| Float32 | gemm 4096x11x8 TN | 5 | 0.900 (0.898 to 0.903) | 0.899 (0.896 to 0.903) | 1.066 (1.026 to 1.107) | 1.067 (1.025 to 1.111) |
| Float32 | gemm 4096x12x8 TN | 6 | 0.901 (0.899 to 0.902) | 0.912 (0.905 to 0.918) | 0.951 (0.907 to 0.996) | 0.953 (0.909 to 0.999) |
| Float32 | gemm 480x16x16 TN | 4 | 0.962 (0.958 to 0.966) | 0.958 (0.956 to 0.960) | 1.025 (1.023 to 1.028) | 1.022 (1.019 to 1.025) |
| Float32 | gemm 500x16x16 TN | 4 | 0.953 (0.950 to 0.956) | 0.958 (0.954 to 0.962) | 1.018 (1.015 to 1.022) | 1.016 (1.013 to 1.019) |
| Float32 | gemm 512x16x16 TN | 4 | 0.958 (0.957 to 0.959) | 0.951 (0.947 to 0.956) | 1.034 (1.030 to 1.038) | 1.027 (1.025 to 1.030) |
| Float32 | gemm 960x16x16 TN | 4 | 0.947 (0.940 to 0.955) | 0.951 (0.946 to 0.956) | 1.040 (1.035 to 1.046) | 1.038 (1.031 to 1.045) |
| Float32 | gemm 1000x16x16 TN | 4 | 0.961 (0.950 to 0.973) | 0.955 (0.951 to 0.959) | 1.037 (1.034 to 1.041) | 1.033 (1.027 to 1.038) |
| Float32 | gemm 1024x13x16 TN | 1 | 0.852 (0.844 to 0.861) | 0.866 (0.860 to 0.872) | 0.878 (0.867 to 0.890) | 0.873 (0.864 to 0.882) |
| Float32 | gemm 1024x14x16 TN | 2 | 0.888 (0.880 to 0.896) | 0.898 (0.894 to 0.902) | 0.931 (0.926 to 0.936) | 0.934 (0.929 to 0.938) |
| Float32 | gemm 1024x15x16 TN | 3 | 0.923 (0.908 to 0.939) | 0.920 (0.916 to 0.925) | 0.986 (0.982 to 0.991) | 0.985 (0.980 to 0.990) |
| Float32 | gemm 1024x16x16 NN | 4 | 0.949 (0.937 to 0.962) | 0.950 (0.946 to 0.954) | 1.037 (1.023 to 1.051) | 1.048 (1.047 to 1.050) |
| Float32 | gemm 1024x16x16 TN | 4 | 0.946 (0.938 to 0.954) | 0.949 (0.947 to 0.950) | 1.031 (1.018 to 1.044) | 1.037 (1.035 to 1.038) |
| Float32 | gemm 1024x17x16 TN | 5 | 0.978 (0.967 to 0.988) | 0.982 (0.980 to 0.984) | 1.097 (1.083 to 1.112) | 1.094 (1.088 to 1.099) |
| Float32 | gemm 1024x18x16 TN | 6 | 0.981 (0.960 to 1.002) | 1.004 (1.000 to 1.008) | 0.982 (0.961 to 1.003) | 1.002 (1.000 to 1.004) |
| Float32 | gemm 1024x20x16 TN | 2 | 0.926 (0.910 to 0.942) | 0.924 (0.921 to 0.927) | 0.945 (0.940 to 0.949) | 0.951 (0.948 to 0.955) |
| Float32 | gemm 1024x22x16 TN | 4 | 0.957 (0.952 to 0.963) | 0.964 (0.958 to 0.970) | 1.036 (1.029 to 1.043) | 1.031 (1.029 to 1.034) |
| Float32 | gemm 2048x16x16 TN | 4 | 0.955 (0.952 to 0.958) | 0.954 (0.948 to 0.959) | 1.046 (1.039 to 1.054) | 1.043 (1.039 to 1.046) |
| Float32 | gemm 4096x8x8 TN beta=0 | 2 | 0.804 (0.796 to 0.813) | 0.810 (0.807 to 0.813) | 0.827 (0.779 to 0.878) | 0.836 (0.790 to 0.885) |
| Float32 | gemm 1024x16x16 TN beta=0 | 4 | 0.960 (0.944 to 0.975) | 0.966 (0.964 to 0.969) | 0.942 (0.934 to 0.949) | 0.950 (0.949 to 0.951) |
| Float32 | gemm 1024x17x16 TN beta=0 | 5 | 0.983 (0.977 to 0.990) | 0.996 (0.984 to 1.008) | 0.976 (0.970 to 0.982) | 0.974 (0.971 to 0.976) |
| Float64 | gemm 4095x8x8 TN | 2 | 0.787 (0.779 to 0.794) | 0.784 (0.779 to 0.789) | 0.784 (0.776 to 0.791) | 0.798 (0.792 to 0.805) |
| Float64 | gemm 4096x7x8 TN | 1 | 0.700 (0.682 to 0.718) | 0.724 (0.712 to 0.735) | 0.720 (0.702 to 0.738) | 0.719 (0.710 to 0.728) |
| Float64 | gemm 4096x8x8 NN | 2 | 0.800 (0.788 to 0.812) | 0.793 (0.778 to 0.809) | 0.824 (0.818 to 0.829) | 0.805 (0.794 to 0.815) |
| Float64 | gemm 4096x8x8 TN | 2 | 0.792 (0.775 to 0.810) | 0.773 (0.768 to 0.777) | 0.808 (0.790 to 0.828) | 0.784 (0.779 to 0.788) |
| Float64 | gemm 4096x11x8 TN | 5 | 0.979 (0.960 to 0.999) | 0.968 (0.960 to 0.975) | 1.027 (1.005 to 1.050) | 1.008 (1.002 to 1.013) |
| Float64 | gemm 4096x12x8 TN | 6 | 0.971 (0.931 to 1.013) | 0.984 (0.974 to 0.994) | 0.989 (0.954 to 1.025) | 0.993 (0.989 to 0.997) |
| Float64 | gemm 480x16x16 TN | 4 | 0.961 (0.943 to 0.979) | 0.971 (0.969 to 0.973) | 0.972 (0.959 to 0.985) | 0.973 (0.970 to 0.977) |
| Float64 | gemm 500x16x16 TN | 4 | 0.961 (0.955 to 0.966) | 0.974 (0.968 to 0.981) | 0.974 (0.967 to 0.980) | 0.982 (0.977 to 0.988) |
| Float64 | gemm 512x16x16 TN | 4 | 0.970 (0.968 to 0.972) | 0.972 (0.966 to 0.978) | 0.982 (0.980 to 0.985) | 0.988 (0.979 to 0.997) |
| Float64 | gemm 960x16x16 TN | 4 | 0.971 (0.964 to 0.977) | 0.974 (0.963 to 0.985) | 0.981 (0.971 to 0.991) | 0.992 (0.985 to 1.000) |
| Float64 | gemm 1000x16x16 TN | 4 | 0.971 (0.969 to 0.974) | 0.970 (0.966 to 0.974) | 0.992 (0.990 to 0.995) | 0.986 (0.980 to 0.991) |
| Float64 | gemm 1024x13x16 TN | 1 | 0.919 (0.912 to 0.926) | 0.903 (0.899 to 0.907) | 0.905 (0.902 to 0.908) | 0.912 (0.908 to 0.915) |
| Float64 | gemm 1024x14x16 TN | 2 | 0.908 (0.902 to 0.914) | 0.922 (0.921 to 0.923) | 0.926 (0.922 to 0.931) | 0.925 (0.921 to 0.930) |
| Float64 | gemm 1024x15x16 TN | 3 | 0.956 (0.946 to 0.967) | 0.943 (0.937 to 0.950) | 0.971 (0.958 to 0.984) | 0.957 (0.954 to 0.960) |
| Float64 | gemm 1024x16x16 NN | 4 | 0.968 (0.960 to 0.976) | 0.968 (0.953 to 0.984) | 0.975 (0.958 to 0.992) | 0.995 (0.986 to 1.003) |
| Float64 | gemm 1024x16x16 TN | 4 | 0.970 (0.965 to 0.976) | 0.973 (0.970 to 0.977) | 0.988 (0.970 to 1.006) | 0.986 (0.982 to 0.989) |
| Float64 | gemm 1024x17x16 TN | 5 | 1.004 (0.993 to 1.016) | 0.991 (0.979 to 1.003) | 1.022 (1.006 to 1.039) | 1.002 (1.001 to 1.004) |
| Float64 | gemm 1024x18x16 TN | 6 | 0.993 (0.981 to 1.004) | 0.996 (0.984 to 1.009) | 0.997 (0.987 to 1.008) | 0.996 (0.988 to 1.004) |
| Float64 | gemm 1024x20x16 TN | 2 | 0.930 (0.924 to 0.935) | 0.941 (0.937 to 0.945) | 0.943 (0.939 to 0.947) | 0.943 (0.941 to 0.945) |
| Float64 | gemm 1024x22x16 TN | 4 | 0.969 (0.958 to 0.981) | 0.972 (0.970 to 0.974) | 0.977 (0.970 to 0.985) | 0.990 (0.988 to 0.992) |
| Float64 | gemm 2048x16x16 TN | 4 | 0.972 (0.959 to 0.985) | 0.980 (0.968 to 0.993) | 0.997 (0.975 to 1.019) | 0.986 (0.964 to 1.008) |
| Float64 | gemm 4096x8x8 TN beta=0 | 2 | 0.831 (0.801 to 0.863) | 0.837 (0.819 to 0.855) | 0.785 (0.769 to 0.800) | 0.785 (0.773 to 0.798) |
| Float64 | gemm 1024x16x16 TN beta=0 | 4 | 0.967 (0.953 to 0.981) | 0.983 (0.961 to 1.006) | 0.942 (0.932 to 0.952) | 0.948 (0.939 to 0.956) |
| Float64 | gemm 1024x17x16 TN beta=0 | 5 | 1.000 (0.982 to 1.018) | 1.007 (0.999 to 1.015) | 0.950 (0.936 to 0.964) | 0.959 (0.954 to 0.964) |

### Other forms of the store

Two other forms were built as patches of the tree after:

| Tree | Builds | Form |
|:--|:--|:--|
| `twice` (`padmask_twice.patch`) | `twice`, `twice_pad5` | The second store tests each column before its values and again before its stores, so that it computes the masks of a column twice when the product reads its output; for a tile of one vector it is out of line |
| `one` (`padmask_one.patch`) | `one` | The tests of the second store in the one store of a tile, without the test of the last column |

With two tests per column the `Float32` products with the profile tile take
1.02 to 1.05 of their time before the change when four of the six columns
of the padded tile exist and 1.07 to 1.10 when five exist (table above);
`Fast()` and the tuned profile, which run this tile for 1024 × 17, take
1.09 to 1.10. With `beta = 0` they take 0.83 to 0.98. The images have
678,242,768 and 678,284,024 bytes.

With one store the thin products take the times of the tree after (class
mean 0.91 with the profile tile), and the rank-k products of small orders
take longer. `triangle.jl`, class means by order over the tree before:

| Order | After | Two tests per column | One store |
|--:|--:|--:|--:|
| 6 | 1.006 | 1.012 | 1.042 |
| 12 | 1.000 | 1.010 | 1.052 |
| 20 | 1.004 | 1.012 | 1.063 |
| 31 | 1.004 | 1.012 | 1.051 |
| 48 | 0.996 | 1.001 | 1.033 |
| 100 | 0.998 | 1.001 | 1.017 |

By type, algorithm and `beta` for the one store:

| Type | Algorithm | beta | Cases | Mean | Least | Largest | Builds |
|:--|:--|--:|--:|--:|--:|--:|:--|
| ComplexF64 | default | 0 | 24 | 1.047 | 0.955 | 1.131 | 1.047 to 1.048 |
| ComplexF64 | default | 1 | 24 | 1.013 | 0.945 | 1.071 | 1.012 to 1.013 |
| ComplexF64 | fast | 0 | 24 | 1.047 | 0.952 | 1.128 | 1.047 to 1.047 |
| ComplexF64 | fast | 1 | 24 | 1.014 | 0.944 | 1.084 | 1.012 to 1.016 |
| ComplexF64 | wide | 0 | 24 | 1.024 | 0.949 | 1.090 | 1.023 to 1.025 |
| ComplexF64 | wide | 1 | 24 | 1.017 | 0.935 | 1.084 | 1.016 to 1.017 |
| Float32 | default | 0 | 24 | 1.058 | 1.019 | 1.133 | 1.056 to 1.060 |
| Float32 | default | 1 | 24 | 1.036 | 0.975 | 1.125 | 1.033 to 1.039 |
| Float32 | fast | 0 | 24 | 1.062 | 1.020 | 1.149 | 1.060 to 1.064 |
| Float32 | fast | 1 | 24 | 1.039 | 0.983 | 1.123 | 1.037 to 1.041 |
| Float32 | wide | 0 | 24 | 1.046 | 1.009 | 1.120 | 1.045 to 1.046 |
| Float32 | wide | 1 | 24 | 1.038 | 0.973 | 1.139 | 1.032 to 1.044 |
| Float64 | default | 0 | 24 | 1.048 | 1.004 | 1.134 | 1.047 to 1.050 |
| Float64 | default | 1 | 24 | 1.053 | 1.003 | 1.135 | 1.051 to 1.054 |
| Float64 | fast | 0 | 24 | 1.052 | 1.014 | 1.136 | 1.052 to 1.053 |
| Float64 | fast | 1 | 24 | 1.059 | 1.017 | 1.139 | 1.055 to 1.062 |
| Float64 | wide | 0 | 24 | 1.058 | 1.004 | 1.128 | 1.054 to 1.062 |
| Float64 | wide | 1 | 24 | 1.067 | 1.014 | 1.137 | 1.063 to 1.072 |

The image of the one store has 675,398,176 bytes.

### Outputs that the harness allocates

`Float32` `gemm!` of 4096 × 8 with 8 inner steps, a transposed `A` and the
tuned profile; the eight results of a cell in µs. `Backed` counts the
results for which memory backed every page after the outputs of all callers
when they were made.

| Callers | Build | Process | Least | Largest | Slowest over fastest | Backed |
|--:|:--|--:|--:|--:|--:|--:|
| 1 | before | 1 | 22.05 | 44.42 | 1.000 | 7/8 |
| 1 | before | 2 | 22.12 | 43.77 | 1.000 | 7/8 |
| 1 | before_pad5 | 1 | 22.05 | 44.08 | 1.000 | 7/8 |
| 1 | before_pad5 | 2 | 22.26 | 44.72 | 1.000 | 6/8 |
| 1 | after | 1 | 17.75 | 18.11 | 1.000 | 7/8 |
| 1 | after | 2 | 17.47 | 17.94 | 1.000 | 6/8 |
| 1 | after_pad5 | 1 | 17.46 | 17.88 | 1.000 | 7/8 |
| 1 | after_pad5 | 2 | 17.43 | 17.93 | 1.000 | 7/8 |
| 8 | before | 1 | 23.03 | 38.70 | 1.705 | 7/8 |
| 8 | before | 2 | 23.05 | 23.13 | 1.018 | 8/8 |
| 8 | before_pad5 | 1 | 23.02 | 28.83 | 1.273 | 7/8 |
| 8 | before_pad5 | 2 | 22.93 | 23.11 | 1.019 | 8/8 |
| 8 | after | 1 | 18.37 | 18.66 | 1.039 | 7/8 |
| 8 | after | 2 | 18.44 | 18.56 | 1.029 | 7/8 |
| 8 | after_pad5 | 1 | 18.36 | 18.52 | 1.032 | 8/8 |
| 8 | after_pad5 | 2 | 18.36 | 18.55 | 1.030 | 8/8 |

### Rank-k products of small orders

`triangle.jl`: orders 6, 12, 20, 31, 48 and 100, both triangles, 4 and 32
inner steps; time of the tree after over the tree before, and the least and
the largest mean of a class for one build after against one build before.

| Type | Algorithm | beta | Cases | Mean | Least | Largest | Builds |
|:--|:--|--:|--:|--:|--:|--:|:--|
| ComplexF64 | default | 0 | 24 | 0.999 | 0.977 | 1.019 | 0.995 to 1.003 |
| ComplexF64 | default | 1 | 24 | 0.999 | 0.979 | 1.022 | 0.998 to 1.000 |
| ComplexF64 | fast | 0 | 24 | 0.998 | 0.963 | 1.023 | 0.993 to 1.004 |
| ComplexF64 | fast | 1 | 24 | 0.999 | 0.977 | 1.011 | 0.997 to 1.001 |
| ComplexF64 | wide | 0 | 24 | 1.002 | 0.977 | 1.041 | 1.001 to 1.003 |
| ComplexF64 | wide | 1 | 24 | 1.005 | 0.985 | 1.028 | 1.002 to 1.008 |
| Float32 | default | 0 | 24 | 1.002 | 0.964 | 1.062 | 0.996 to 1.008 |
| Float32 | default | 1 | 24 | 1.002 | 0.978 | 1.060 | 0.995 to 1.008 |
| Float32 | fast | 0 | 24 | 1.002 | 0.961 | 1.064 | 0.995 to 1.010 |
| Float32 | fast | 1 | 24 | 1.002 | 0.980 | 1.057 | 0.995 to 1.008 |
| Float32 | wide | 0 | 24 | 1.000 | 0.979 | 1.034 | 0.995 to 1.004 |
| Float32 | wide | 1 | 24 | 0.996 | 0.966 | 1.040 | 0.988 to 1.004 |
| Float64 | default | 0 | 24 | 1.007 | 0.984 | 1.039 | 1.004 to 1.011 |
| Float64 | default | 1 | 24 | 0.997 | 0.967 | 1.020 | 0.994 to 1.001 |
| Float64 | fast | 0 | 24 | 1.009 | 0.986 | 1.051 | 1.007 to 1.011 |
| Float64 | fast | 1 | 24 | 1.001 | 0.973 | 1.030 | 0.997 to 1.006 |
| Float64 | wide | 0 | 24 | 1.001 | 0.983 | 1.022 | 0.996 to 1.006 |
| Float64 | wide | 1 | 24 | 1.005 | 0.991 | 1.022 | 1.001 to 1.009 |

| Order | Cases | Mean | Least | Largest | Builds |
|--:|--:|--:|--:|--:|:--|
| 6 | 72 | 1.006 | 0.977 | 1.041 | 1.003 to 1.010 |
| 12 | 72 | 1.000 | 0.961 | 1.030 | 0.995 to 1.005 |
| 20 | 72 | 1.004 | 0.963 | 1.064 | 1.003 to 1.005 |
| 31 | 72 | 1.004 | 0.977 | 1.060 | 1.000 to 1.009 |
| 48 | 72 | 0.996 | 0.966 | 1.034 | 0.994 to 0.997 |
| 100 | 72 | 0.998 | 0.972 | 1.011 | 0.995 to 1.000 |

### Load and first calls

`padmask_first_call.jl`, least of the two processes of a build:

| Quantity (s) | `before` | `before_pad5` | `after` | `after_pad5` | `twice` | `twice_pad5` | `one` |
|:--|--:|--:|--:|--:|--:|--:|--:|
| load | 0.932 | 0.934 | 0.954 | 0.937 | 0.941 | 0.955 | 0.937 |
| gemm Float32 first call | 0.543 | 0.540 | 0.678 | 0.671 | 0.655 | 0.669 | 0.723 |
| syrk Float32 first call | 0.504 | 0.355 | 0.360 | 0.372 | 0.341 | 0.346 | 0.355 |
| gemm Float64 first call | 0.663 | 0.666 | 0.809 | 0.808 | 0.788 | 0.794 | 0.711 |
| syrk Float64 first call | 0.375 | 0.373 | 0.389 | 0.389 | 0.371 | 0.375 | 0.385 |

### Limits

- One machine; AVX-512 code. The store with AVX2 code, on Zen and on
  AArch64 is not measured, and other architectures keep the masked
  operations of every column.
- Two builds per tree, and one of the one store. Single cases differ by
  more than 2% between the builds of one tree, so that the pairs above 1.02
  are not separated from the builds.
- The profiles of `tuned_profile` in the processes of the record are not
  recorded, and the frequency of its two row blocks is known from 12
  processes and 24 measurements per tree only.
- The first calls were timed for one tile outside the image; the time to
  build the image was not measured.
- The pages marked free were measured for the masked operation alone, not
  for a product.
- The outputs of `triangle.jl` are the arrays that Julia allocates; the
  state of the pages after them is not recorded.

### Reproduction

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/padmask_run.sh OUT after
python3 bench/results/2026-12-24_xeon_caller_remedies/padmask_summarize.py OUT
python3 bench/results/2026-12-24_xeon_caller_remedies/padmask_summarize.py OUT twice
python3 bench/results/2026-12-24_xeon_caller_remedies/padmask_summarize.py OUT one
```

`padmask_run.sh` runs in the root of a clone of a tree with the label of
its build and the scripts of this section copied into it: `before` and
`before_pad5` at `b5aa6c5b`, `after` and `after_pad5` at `8753629c`, and
`twice`, `twice_pad5` and `one` at `8753629c` with the patch of the form; the
clones with `pad5` after `julia bench/placement.jl pad CLONE 5`, and each
clone with a depot of its own in front of the user depot
(`JULIA_DEPOT_PATH`). The data files of this section are
`padmask_callers_<build>_p{1,2}.csv`, `padmask_triangle_<build>_p{1,2}.csv`,
`padmask_micro_<build>_p{1,2}.csv`, `padmask_first_call_<build>.csv` and
`padmask_<build>.log` for the seven builds, `padmask_modes_<build>_p{3,4,5,6}.csv`
for the four builds of the trees before and after (`padmask_callers.jl`
with the filter `"Float64 4096x8x8 TN"`), `padmask_profile.txt` (the lines
of `padmask_profile.jl`, run three times in the clones `before` and
`after`), and the outputs of the summary commands, `padmask_summary.txt`,
`padmask_twice_summary.txt` and `padmask_one_summary.txt`.

## Block rules of BySize

Since `fbdb1670` and `76db78b9` a `BySize` holds one block rule per family
of products (`PackedBlocks`): `triangle_blocks` for `syrk!`, `herk!`,
`gemmt!`, `syr2k!` and `her2k!`, `symmetric_blocks` for `symm!` and `hemm!`,
and `left_blocks` for `trmm!` on the left. A rule states a block of rows in
bytes, equal blocks of columns and the orders of the products that take
them, and the packed driver of the `BySize` runs a product in these orders
with the blocks of the rule in place of `mc` and `nc`
([design](../../../doc/design.md#10-profiles-and-setup-time-tuning),
`block_packed`). In the trees of this section every rule of the table
`PACKED_BLOCKS` is `PackedBlocks()`, which applies to no product, so every
call runs the blocks of its packed algorithm; the entries of `:avx512` are
those of
[Left `trmm!` under the `:avx512` profile](#left-trmm-under-the-avx512-profile)
and
[Packed blocks of the triangle and symmetric products](#packed-blocks-of-the-triangle-and-symmetric-products).
The trees are `a6774983` (before) and the
source of the two commits without four later corrections (after): the
bound of a block of columns without overflow, the constructor with the
tile parameters, the bound of the shapes of a left `trmm!` and the query of
the blocked `hegst!`. None of them changes the route of a measured cell.
The build `final` is the source of `76db78b9`, in two processes. The tree
`after` is named here in words: the repository holds it neither as a
commit nor as a patch of this directory, so its times cannot be rebuilt
from it. The commands of the reproduction of this section rebuild the
times of the two commits, `before` and `final`.

Results:

- The outputs and the workspace sizes of the 400 measured cells are equal
  in the four builds.
- The geometric mean over the 100 cells of a variant and caller count of
  the ratio after/before is 0.999 to 1.002. Between the two builds of one
  tree it is 1.002 to 1.017.
- 45 of the 400 cells have a ratio after/before outside 0.98 to 1.02: 39
  with one caller (0.916 to 1.099) and 6 with 8 callers (0.964 to 1.023).
  Between the two builds of one tree 56 cells (before) and 60 cells (after)
  are outside, at 0.906 to 1.170. Two builds per tree do not resolve a
  change of 2% of one cell.
- No repeated cell is slower after. Of the six cells that have the same
  ratio in both pairs of builds, one keeps it in a third pair, and that
  cell and two more with one caller, 1.06 to 1.11 in the trees of three
  builds, are 0.995 to 1.000 with six processes per tree
  ([repeats](#repeats)).
- The build `final` has the outputs and workspace sizes of the other
  builds. The geometric mean of its ratio to the build `before` in place
  is 0.999 to 1.011 and to the build `after` in place 1.000 to 1.006; 78
  and 57 of the 400 cells are outside 0.98 to 1.02, 61 and 49 of them with
  one caller.
- The package image has 676,318,824 bytes after and 676,888,656 before;
  with the padding, 678,381,304 and 678,995,216. The load takes 0.934 s
  after and 0.931 s before.
- The first calls with `Fast()` take 3.8 to 5.9 ms in every build. With
  `Fast` and the profile `:avx512`, whose code for these products is not in
  the image, the first call of `syrk!` takes 2.45 s after and 2.40 s
  before, of `symm!` 39.7 and 39.6 s, and of a left `trmm!` 12.9 and
  12.8 s.

### Method

`block_rules_guard.jl` times `syrk!` and `herk!` (lower with `op(A) = A`,
upper with the transposed form), `syr2k!`, `gemmt!`, `symm!` and `hemm!` on
both sides, and `trmm!` on both sides with and without a transposition, at
orders 64, 128, 256, 480 and 512 for Float64 and ComplexF64, with
`alpha = 1` and, for the products with an output, `beta = 0.5`. The
variants are `Fast()` and `Fast` with `gemm_profile(T, :avx512)`; every
call has a workspace of the size of its query. It times through
`time_rounds` of the harness with one caller and with 8 pinned callers
(`JULIA_EXCLUSIVE=1`, `-t 8`), 25 rounds, or 200 below order 256, in two
passes of opposite variant order, and records a digest of the output of
every case. `block_rules_first_call.jl` records the bytes of the loaded
package image and times the load and the first two calls of `syrk!`,
`symm!` and a left `trmm!` of order 256 for Float64 with both variants.

A tree is measured in two builds: the tree in place, in four processes, and
a copy with 5 steps of padding (`bench/placement.jl pad`), which places the
code of the image at other addresses, in two processes. The time of a cell
in a build is the least over the passes and the processes, and in a tree
the geometric mean over its builds
([same-bits changes](../../README.md#same-bits-changes)).

### Times

Ratios of the times of the 100 cells of a variant and caller count: of the
trees, of each pair of builds, and of the two builds of one tree.

| Ratio | Variant | Callers | Geometric mean | Least | Largest | Cells outside 0.98 to 1.02 |
|:--|:--|--:|--:|--:|--:|--:|
| after / before, trees | `Fast()` | 1 | 1.002 | 0.946 | 1.099 | 29 |
| after / before, trees | `Fast()` | 8 | 1.000 | 0.979 | 1.021 | 2 |
| after / before, trees | `:avx512` | 1 | 1.000 | 0.916 | 1.059 | 10 |
| after / before, trees | `:avx512` | 8 | 0.999 | 0.964 | 1.023 | 4 |
| `after` / `before` | `Fast()` | 1 | 1.005 | 0.929 | 1.108 | 20 |
| `after` / `before` | `Fast()` | 8 | 1.002 | 0.964 | 1.037 | 6 |
| `after` / `before` | `:avx512` | 1 | 0.998 | 0.908 | 1.099 | 19 |
| `after` / `before` | `:avx512` | 8 | 0.999 | 0.964 | 1.026 | 8 |
| `after_pad5` / `before_pad5` | `Fast()` | 1 | 0.999 | 0.903 | 1.100 | 31 |
| `after_pad5` / `before_pad5` | `Fast()` | 8 | 0.999 | 0.935 | 1.032 | 2 |
| `after_pad5` / `before_pad5` | `:avx512` | 1 | 1.002 | 0.887 | 1.115 | 21 |
| `after_pad5` / `before_pad5` | `:avx512` | 8 | 1.000 | 0.963 | 1.022 | 7 |
| `before_pad5` / `before`, one tree | `Fast()` | 1 | 1.017 | 0.923 | 1.170 | 26 |
| `before_pad5` / `before`, one tree | `Fast()` | 8 | 1.004 | 0.962 | 1.083 | 4 |
| `before_pad5` / `before`, one tree | `:avx512` | 1 | 1.003 | 0.911 | 1.100 | 17 |
| `before_pad5` / `before`, one tree | `:avx512` | 8 | 1.004 | 0.979 | 1.045 | 9 |
| `after_pad5` / `after`, one tree | `Fast()` | 1 | 1.011 | 0.906 | 1.097 | 30 |
| `after_pad5` / `after`, one tree | `Fast()` | 8 | 1.002 | 0.967 | 1.030 | 4 |
| `after_pad5` / `after`, one tree | `:avx512` | 1 | 1.007 | 0.906 | 1.083 | 21 |
| `after_pad5` / `after`, one tree | `:avx512` | 8 | 1.005 | 0.973 | 1.029 | 5 |

The cells with 8 callers whose ratio of the trees is outside 0.98 to 1.02,
with the ratio of each pair of builds:

| Cell | Trees | `after` / `before` | `after_pad5` / `before_pad5` | Time before (µs) |
|:--|--:|--:|--:|--:|
| `gemmt!` Float64, order 64, `Fast()` | 1.021 | 1.009 | 1.032 | 8.26 |
| `hemm!` ComplexF64, left, order 64, `:avx512` | 0.979 | 0.982 | 0.976 | 26.3 |
| `trmm!` ComplexF64, right lower, order 256, `:avx512` | 0.972 | 0.971 | 0.973 | 1344 |
| `trmm!` ComplexF64, right upper transposed, order 256, `Fast()` | 0.979 | 1.025 | 0.935 | 1442 |
| `trmm!` ComplexF64, right upper transposed, order 256, `:avx512` | 0.964 | 0.964 | 0.963 | 1451 |
| `trmm!` ComplexF64, left lower transposed, order 512, `:avx512` | 1.023 | 1.024 | 1.022 | 15909 |

Three of them have the same ratio in both pairs of builds. Two are products
on the right, which read no rule, and the third is a complex transposed
product on the left of order 512, which does not pack. Three cells with one
caller and `Fast()` also have the same ratio in both pairs: `trmm!`
ComplexF64, left lower, order 512 (1.099 and 1.100), `hemm!` ComplexF64,
right, order 64 (1.085 and 1.085), and `hemm!` ComplexF64, left, order 480
(1.030 and 1.032).

### Repeats

A third pair of builds has two processes each: `before_copy`, a copy of
`a6774983` built at another path, and `after_again`, two more processes of
the build `after`. Its geometric means are 1.003 and 1.000 for `Fast()` with
1 and 8 callers and 1.003 and 0.999 for `:avx512`, with 25, 7, 29 and 6
cells outside 0.98 to 1.02. The six cells above that have the same ratio in
the first two pairs do not keep it:

| Cell | `after` / `before` | `after_pad5` / `before_pad5` | `after_again` / `before_copy` |
|:--|--:|--:|--:|
| `trmm!` ComplexF64, right lower, order 256, `:avx512`, 8 callers | 0.971 | 0.973 | 1.014 |
| `trmm!` ComplexF64, right upper transposed, order 256, `:avx512`, 8 callers | 0.964 | 0.963 | 0.982 |
| `trmm!` ComplexF64, left lower transposed, order 512, `:avx512`, 8 callers | 1.024 | 1.022 | 0.989 |
| `trmm!` ComplexF64, left lower, order 512, `Fast()`, 1 caller | 1.099 | 1.100 | 1.130 |
| `hemm!` ComplexF64, right, order 64, `Fast()`, 1 caller | 1.085 | 1.085 | 1.000 |
| `hemm!` ComplexF64, left, order 480, `Fast()`, 1 caller | 1.030 | 1.032 | 0.934 |

With the three builds of each tree, the ratio of the trees is outside 0.98
to 1.02 in 24 cells of `Fast()` with one caller (0.961 to 1.109), in 1 with
8 callers (0.984 to 1.026), and in 9 and 3 cells of `:avx512` (0.958 to
1.069 and 0.970 to 1.015).

One of them is above 1.02 in all three pairs, the left lower `trmm!` of
ComplexF64 at order 512 with `Fast()` and one caller. The processes of one
build fall into modes there: the least times of the 8 processes of the
three builds are 8202, 8362, 8398, 8724, 8981, 9075, 9286 and 9495 µs
before and 9011 to 9521 µs after. This cell and two more of the cells with
one caller whose tree ratio is largest were repeated in six processes per
tree, before and after alternating, with the filter of
`block_rules_guard.jl`:

| Cell, `Fast()`, 1 caller | Trees, three builds | Processes before (µs) | Processes after (µs) | Least after / least before |
|:--|--:|--:|--:|--:|
| `trmm!` ComplexF64, left lower, order 512 | 1.109 | 8600 to 9008 | 8561 to 9044 | 0.995 |
| `trmm!` Float64, right lower, order 256 | 1.068 | 183.8 to 207.0 | 183.9 to 195.7 | 1.000 |
| `hemm!` ComplexF64, right, order 64 | 1.056 | 45.77 to 49.96 | 45.74 to 49.91 | 0.999 |

The same repeats give 0.999 for the second cell with `:avx512`, whose ratio
of the trees is 1.069. The modes occur in both trees, and two to four
processes of a build do not sample them evenly. A cell is judged on at
least six processes per tree.

### Image, load and first calls

`block_rules_first_call.jl`, least of the processes of a build:

| Quantity | `before` | `before_pad5` | `after` | `after_pad5` | `final` |
|:--|--:|--:|--:|--:|--:|
| image (bytes) | 676888656 | 678995216 | 676318824 | 678381304 | 676398376 |
| load (s) | 0.931 | 0.940 | 0.934 | 0.960 | 0.940 |
| `syrk!` `Fast()` first call (ms) | 4.12 | 4.15 | 4.16 | 4.19 | 4.20 |
| `symm!` `Fast()` first call (ms) | 3.81 | 3.86 | 3.83 | 3.86 | 3.87 |
| `trmm!` `Fast()` first call (ms) | 5.86 | 5.86 | 5.85 | 5.86 | 5.92 |
| `syrk!` `:avx512` first call (s) | 2.40 | 2.42 | 2.45 | 2.45 | 2.47 |
| `symm!` `:avx512` first call (s) | 39.6 | 39.7 | 39.7 | 39.6 | 40.0 |
| `trmm!` `:avx512` first call (s) | 12.8 | 13.3 | 12.9 | 13.3 | 13.4 |

### Limits

- One machine; AVX-512 code; Float64 and ComplexF64 at orders up to 512
  with 1 and 8 callers.
- Three builds per tree, two of them with two processes. Single cells
  differ by more than 2% between the builds of one tree, most with one
  caller, so that a cell outside 0.98 to 1.02 is not separated from the
  builds. Single processes of one build fall into modes of the time of a
  cell, 8.2 to 8.7 ms and 9.0 to 9.5 ms for the left lower `trmm!` of
  ComplexF64 at order 512; their cause was not measured. Of the 10 cells
  with one caller whose ratio of the trees of three builds is above 1.03,
  four were repeated with six processes per tree; the other six (1.032 to
  1.060) were not.
- Every rule is `PackedBlocks()`. The times of products with other rules
  are not part of this section.
- The first calls were timed for three kernels of Float64 at order 256; the
  time to build the image was not measured.

### Reproduction

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/block_rules_run.sh OUT after "1 2"
sh bench/results/2026-12-24_xeon_caller_remedies/block_rules_run.sh OUT after "3 4"
python3 bench/results/2026-12-24_xeon_caller_remedies/block_rules_summarize.py OUT
python3 bench/results/2026-12-24_xeon_caller_remedies/block_rules_summarize.py OUT before after
```

`block_rules_run.sh` runs in the root of a tree with the label of its
build: `before` at `a6774983` and `after` at the source without the four
corrections with the processes 1 to 4, `final` at `76db78b9` with the
processes 1 and 2, and `before_pad5` and `after_pad5`, with the processes 1 and 2, in
copies of the two trees after `julia bench/placement.jl pad COPY 5`, each
with the scripts of this section copied into it and a depot of its own in
front of the user depot (`JULIA_DEPOT_PATH`). The data files of this
section are `block_rules_guard_<build>_p<process>.csv`,
`block_rules_first_call_<build>.csv` and `block_rules_<build>.log` for the
five builds, the outputs of the two summary commands,
`block_rules_summary.txt` and `block_rules_first_builds_summary.txt`, and
those of the summary command with the builds `before final` and
`after final`, `block_rules_before_final_summary.txt` and
`block_rules_after_final_summary.txt`.

The repeats:

```sh
python3 bench/results/2026-12-24_xeon_caller_remedies/block_rules_summarize.py OUT before_copy after_again
python3 bench/results/2026-12-24_xeon_caller_remedies/block_rules_summarize.py OUT \
    before,before_pad5,before_copy after,after_pad5,after_again
julia --project=bench -t 8 bench/results/2026-12-24_xeon_caller_remedies/block_rules_guard.jl \
    OUT/block_rules_guard_cell_trmm512_before_p1.csv before 25 "trmm ComplexF64 512 LLNN"
python3 bench/results/2026-12-24_xeon_caller_remedies/block_rules_summarize.py OUT \
    cell_trmm512_before cell_trmm512_after
```

`before_copy` and `after_again` are the processes 1 and 2 of
`block_rules_run.sh` in a copy of `a6774983` without padding and in the
tree of `after`. A cell is repeated with the environment of
`block_rules_run.sh` in the processes 1 to 6 of each tree, with the files
`block_rules_guard_cell_<cell>_<tree>_p<process>.csv` for the cells
`trmm512`, `trmm256` (`"trmm Float64 256 RLNN"`) and `hemm64`
(`"hemm ComplexF64 64 RU"`). The outputs of the summary commands are
`block_rules_third_pair_summary.txt`, `block_rules_three_builds_summary.txt`
and `block_rules_cells_summary.txt`.

## Blocks of the rows of `A` under the `:avx512` profile

For `transpose(A)*B` and `adjoint(A)*B` with a stored `B`, and for the
transposed rank-k updates, the tiles of `Unpacked{W,R,NR,KU,KB}` load `KB`
steps of each row of `A` and transpose them in registers. The steps that do
not fill a block load elements: every step of an inner dimension below `KB`,
and the steps after the last whole block. `GEMM_ROW_BLOCK_BYTES` holds the
block of each register file in bytes; for `:avx512` it is 64 bytes for
every type, 16 steps of Float32 and 8 of Float64 and of ComplexF32. The
[record of December 22](../2026-12-22_xeon_callers/README.md) has thin
products with a short inner dimension, such as 4096 × 8 with 8 inner steps,
that load elements for the whole product.

This section times the first tile of `:avx512` with every block of 16, 32
and 64 bytes at `a6774983` and applies the rule of the choice below. No
block passes it for Float32 or Float64, and 64 bytes pass it for ComplexF32:
**the table is unchanged.** The times that follow are those of the three
blocks, for the work that the plan lists
([open work](../../../doc/implementation_plan.md)).

The measurement of a profile (`measure_gemm_profile`, `tuned_profile`,
`Tuned()`) chooses the block on a panel of rows, which a ComplexF32 tile of
`:avx512` reads by elements with every block. The change of this section
gives such a tile the block of the table, and holds the blocks that the
measurement times in a list of their own
([measured profiles](#measured-profiles)).

### Method

`kb_fit.jl` calls `gemm!`, `syrk!` and `herk!` with the explicit algorithm
`Unpacked{W,R,NR,KU,KB}()` of the first tile of `:avx512` (64-byte vectors;
4 vectors of rows, 6 columns and 2 steps for a real type, 2 vectors of rows,
6 columns and 1 step for a complex type) and each `KB` of 16, 32 and 64
bytes: 4, 8 and 16 steps of Float32 and 2, 4 and 8 steps of Float64 and of
ComplexF32. ComplexF64 is a control with three shapes: its tiles load
elements for every block. The cases have `alpha = 1`, `beta = 0.5` and a
stored `B`, with `transpose(A)` and for the complex types also `adjoint(A)`:

- *chosen shapes*: thin outputs of 4096 rows and 8, 12 or 16 columns with 4
  to 64 inner steps, and of 1000 or 1024 rows and 16 columns; square
  outputs of order 8, 16, 24 and 31 with 8 to 256 inner steps; and outputs
  of few rows with a long inner dimension (8 × 8 with 250, 256, 4000 and
  4096 steps, 24 × 8 with 1000 and 1024);
- *guards*: 64 × 64 with 1000 and 1024 inner steps, orders 120, 128, 250,
  256, 500 and 512, 250 × 8 with 2000 steps and 256 × 8 with 2048, 4096 ×
  4096 with 8, and the transposed rank-k updates of order 16, 24, 40 and 47
  with 8, 24, 64 and 256 inner steps;
- the transposed rank-k updates of order 32 to 128 around the packing
  thresholds of the profile, with the packed algorithm of the profile as a
  second variant.

The shapes with a power of two and those beside it differ in the spacing of
the rows of `A`: with 1024 inner steps of Float32 the rows of the
transposed operand are 4 KiB apart and share a set of the level 1 cache;
with 1000 they do not.

Each case runs with 1 and with 8 pinned callers (`time_rounds`, 20 rounds
after the busy period, MKL as a further variant) in two passes of opposite
variant order, with two sets of operands at other addresses per pass for
one caller, in two processes per type. The time of a process is the median
over its passes and repeats of the least time over the rounds of the
slowest caller; a table gives the median of the two processes unless it
names them. Before the timing, the output of every block is compared with
that of `Reference()` by `isequal`: all 1,164 outputs of a process are
equal (315 for each real type, 522 for ComplexF32 and 12 for ComplexF64).

The rule of the choice: per type the block with the least geometric mean,
over the chosen shapes, of the time relative to the fastest block of the
shape, provided that with 8 callers no chosen shape is more than 5% above
its fastest block and no guard takes more than 1.03 of the time of the
present block. A type without such a block keeps its present block.

### Results

| Type | Block (steps) | Geometric mean over the chosen shapes of time / least time, 1 and 8 callers | Largest time / least time, 8 callers | Chosen shapes above 1.05, 8 callers | Largest time / present time of a guard, 1 and 8 callers | Guards above 1.03, 1 and 8 callers |
|:--|--:|:--|:--|--:|:--|:--|
| Float32 | 4 | 1.044, 1.045 | 1.22 (24 × 8, 1024 steps) | 16 | 1.74, 1.77 (64 × 64, 1024 steps) | 13, 13 |
| Float32 | 8 | 1.150, 1.146 | 1.83 (4096 × 8, 4 steps) | 36 | 1.28, 1.29 | 14, 14 |
| Float32 | 16, present | 1.223, 1.209 | 2.22 (4096 × 8, 12 steps) | 27 | | |
| Float64 | 2 | 1.140, 1.129 | 1.37 (16 × 16, 256 steps) | 45 | 1.71, 1.69 (64 × 64, 1024 steps) | 12, 10 |
| Float64 | 4 | 1.002, 1.002 | 1.04 (24 × 8, 1024 steps) | 0 | 1.22 (64 × 64, 1024 steps), 1.22 (`syrk!` 16, 8 steps) | 4, 4 |
| Float64 | 8, present | 1.109, 1.109 | 1.57 (4096 × 8, 4 steps) | 38 | | |
| ComplexF32 | 2 | 1.112, 1.110 | 1.65 (8 × 8, 4096 steps) | 43 | 1.06, 1.13 | 3, 3 |
| ComplexF32 | 4 | 1.035, 1.036 | 1.19 (8 × 8, 4096 steps) | 22 | 1.05, 1.13 | 2, 5 |
| ComplexF32 | 8, present | 1.005, 1.009 | 1.19 (16 × 16, 16 steps) | 4 | | |

- **Float32 keeps 16 steps.** Blocks of 4 steps have the least mean and
  take 0.47 of the time of the present block for 4096 × 8 with 8 inner
  steps, but 16 chosen shapes are more than 5% above their fastest block
  and 13 guards are above 1.03.
- **Float64 keeps 8 steps.** Blocks of 4 steps are within 4% of the fastest
  block for every chosen shape with 8 callers; four guards fail, each with
  rows of `A` a multiple of 4 KiB apart or, for `syrk!` of order 16 with 8
  steps and 8 callers, in one of the two processes (0.360 and 0.243 µs
  against 0.245 and 0.248).
- **ComplexF32 keeps 8 steps**, the only block without a guard above 1.03.
  Its four chosen shapes above 1.05 with 8 callers are within 1.01 with one
  caller.
- ComplexF64, the control: blocks of 4 and 8 steps are within 3.1% for the
  three shapes.

Times in µs, `transpose(A)*B`; the columns name the block and the caller
count:

#### Float32

| Case | KB 4, 1 | KB 8, 1 | KB 16, 1 | KB 4, 8 | KB 8, 8 | KB 16, 8 | MKL, 8 |
|:--|--:|--:|--:|--:|--:|--:|--:|
| 4096x8x4 TN | 7.4 | 14.1 | 14.2 | 8.09 | 14.8 | 14.8 | 10.5 |
| 4096x8x8 TN | 11.8 | 14.3 | 26 | 12.8 | 15.2 | 26.9 | 12.6 |
| 4096x8x12 TN | 16.1 | 24.3 | 37.8 | 17.6 | 25.4 | 39 | 14.6 |
| 4096x8x24 TN | 29.8 | 36.7 | 44.3 | 31.3 | 38.5 | 46.7 | 23.5 |
| 8x8x8 TN | 0.0824 | 0.077 | 0.0774 | 0.0847 | 0.0784 | 0.0782 | 0.318 |
| 8x8x256 TN | 1.25 | 1.04 | 1.05 | 1.26 | 1.08 | 1.07 | 0.407 |
| 8x8x4096 TN | 20.3 | 17.1 | 17.1 | 20.4 | 17.2 | 17.2 | 4.93 |
| 24x24x24 TN | 0.544 | 0.554 | 0.607 | 0.575 | 0.58 | 0.633 | 1.24 |
| 24x8x1000 TN | 8.86 | 8.43 | 8.01 | 9.23 | 8.79 | 8.36 | 3.89 |
| 24x8x1024 TN | 10.4 | 9.37 | 8.41 | 10.8 | 9.85 | 8.8 | 3.34 |
| 64x64x1000 TN | 118 | 127 | 134 | 123 | 132 | 138 | 106 |
| 64x64x1024 TN | 259 | 186 | 149 | 272 | 194 | 154 | 120 |
| 120x120x250 TN | 107 | 124 | 122 | 112 | 129 | 126 | 67.2 |
| 128x128x256 TN | 171 | 158 | 143 | 178 | 163 | 148 | 71.6 |
| 250x8x2000 TN | 183 | 205 | 195 | 255 | 289 | 279 | 434 |
| 256x8x2048 TN | 396 | 308 | 240 | 477 | 394 | 337 | 467 |
| 250x250x250 TN | 486 | 557 | 563 | 503 | 576 | 581 | 202 |
| 256x256x256 TN | 683 | 625 | 572 | 715 | 647 | 588 | 196 |
| 500x500x500 TN | 3371 | 4044 | 4244 | 3826 | 4516 | 4619 | 1735 |
| 512x512x512 TN | 5681 | 5094 | 4549 | 6132 | 5507 | 4946 | 1850 |
| 4096x4096x8 TN | 7879 | 8797 | 10947 | 18760 | 18787 | 18796 | 39826 |

#### Float64

| Case | KB 2, 1 | KB 4, 1 | KB 8, 1 | KB 2, 8 | KB 4, 8 | KB 8, 8 | MKL, 8 |
|:--|--:|--:|--:|--:|--:|--:|--:|
| 4096x8x4 TN | 11.9 | 10.3 | 17.2 | 12.6 | 11.5 | 18 | 17.9 |
| 4096x8x8 TN | 19.9 | 17 | 18.7 | 20.6 | 18 | 22.4 | 23.7 |
| 4096x8x12 TN | 27.8 | 24 | 33.4 | 30.2 | 25.9 | 35 | 29.9 |
| 4096x8x24 TN | 60.2 | 53.7 | 57.4 | 67.7 | 65.7 | 66.1 | 61.8 |
| 8x8x8 TN | 0.0703 | 0.0659 | 0.0677 | 0.0783 | 0.0704 | 0.073 | 0.229 |
| 8x8x256 TN | 0.945 | 0.795 | 0.875 | 1 | 0.837 | 0.907 | 3.02 |
| 8x8x4096 TN | 18.1 | 15.5 | 14.7 | 20.2 | 16.6 | 16.1 | 44.9 |
| 24x24x24 TN | 0.707 | 0.605 | 0.662 | 0.738 | 0.718 | 0.774 | 1.07 |
| 24x8x1000 TN | 10.6 | 8.47 | 8.71 | 10.9 | 8.8 | 9.04 | 27.6 |
| 24x8x1024 TN | 12.6 | 10.1 | 9.64 | 13.7 | 10.4 | 10 | 32 |
| 64x64x1000 TN | 192 | 156 | 173 | 199 | 166 | 184 | 145 |
| 64x64x1024 TN | 367 | 261 | 215 | 383 | 275 | 227 | 159 |
| 120x120x250 TN | 158 | 148 | 175 | 163 | 152 | 181 | 97.5 |
| 128x128x256 TN | 255 | 196 | 190 | 280 | 205 | 202 | 115 |
| 250x8x2000 TN | 281 | 250 | 254 | 630 | 634 | 656 | 684 |
| 256x8x2048 TN | 534 | 375 | 338 | 773 | 636 | 804 | 895 |
| 250x250x250 TN | 722 | 676 | 790 | 760 | 715 | 830 | 461 |
| 256x256x256 TN | 1046 | 812 | 790 | 1105 | 860 | 854 | 474 |
| 500x500x500 TN | 5598 | 4597 | 5852 | 6639 | 5666 | 6809 | 3830 |
| 512x512x512 TN | 11299 | 8332 | 6895 | 12413 | 9326 | 7755 | 4313 |
| 4096x4096x8 TN | 14550 | 13898 | 14643 | 37442 | 37287 | 37464 | 78288 |

#### ComplexF32

| Case | KB 2, 1 | KB 4, 1 | KB 8, 1 | KB 2, 8 | KB 4, 8 | KB 8, 8 | MKL, 8 |
|:--|--:|--:|--:|--:|--:|--:|--:|
| 4096x8x4 TN | 19.9 | 19.9 | 19.8 | 20.6 | 20.7 | 23.8 | 22.2 |
| 4096x8x8 TN | 33.7 | 33.5 | 33.8 | 35.2 | 35.3 | 35.5 | 29.6 |
| 4096x8x12 TN | 47.3 | 47.9 | 48.8 | 50.5 | 49.7 | 50.3 | 45.8 |
| 4096x8x24 TN | 96.2 | 96 | 95.4 | 103 | 104 | 104 | 75.4 |
| 8x8x8 TN | 0.168 | 0.146 | 0.135 | 0.177 | 0.152 | 0.142 | 0.327 |
| 8x8x256 TN | 3.82 | 2.72 | 2.35 | 3.98 | 2.96 | 2.51 | 2.06 |
| 8x8x4096 TN | 65.5 | 48.2 | 39.4 | 70 | 50.5 | 42.4 | 28.1 |
| 24x24x24 TN | 1.64 | 1.47 | 1.44 | 1.69 | 1.53 | 1.49 | 1.09 |
| 24x8x1000 TN | 29 | 24.8 | 23.4 | 29.9 | 25.6 | 24.2 | 13.9 |
| 24x8x1024 TN | 32.9 | 28.4 | 26.6 | 34.2 | 29.7 | 27.9 | 14.5 |
| 64x64x1000 TN | 330 | 329 | 333 | 353 | 354 | 354 | 212 |
| 64x64x1024 TN | 618 | 642 | 627 | 735 | 733 | 688 | 217 |
| 120x120x250 TN | 302 | 292 | 296 | 311 | 304 | 308 | 150 |
| 128x128x256 TN | 420 | 421 | 402 | 458 | 439 | 450 | 180 |
| 250x8x2000 TN | 495 | 485 | 484 | 722 | 763 | 718 | 563 |
| 256x8x2048 TN | 967 | 969 | 972 | 1147 | 1134 | 1144 | 607 |
| 250x250x250 TN | 1266 | 1270 | 1332 | 1380 | 1366 | 1382 | 767 |
| 256x256x256 TN | 1627 | 1585 | 1617 | 1796 | 1798 | 1783 | 780 |
| 500x500x500 TN | 10076 | 10126 | 10052 | 10966 | 10960 | 11074 | 6060 |
| 512x512x512 TN | 19659 | 19861 | 20338 | 21461 | 21450 | 21659 | 6463 |
| 4096x4096x8 TN | 19061 | 19097 | 18961 | 37494 | 37206 | 37492 | 77488 |

Three effects explain the tables of the real types.

- *Element loads.* A thin product whose inner dimension is below the block,
  or is not a multiple of it, loads elements: 4096 × 8 of Float32 with 8
  inner steps takes 26 µs with blocks of 16 steps and 11.8 µs with blocks
  of 4, 12 inner steps 37.8 and 16.1 µs, and 4 inner steps of Float64 17.2
  µs with blocks of 8 steps and 10.3 µs with blocks of 4.
- *Rows a power of two of bytes apart.* With blocks of 4 steps a tile of 64
  rows holds 64 streams of rows for several iterations per cache line.
  Where the rows are a multiple of 4 KiB apart and share a set of the level
  1 cache, 64 × 64 with 1024 inner steps takes 1.74 to 1.77 times the time
  of the 64-byte block for Float32 and 1.21 for Float64, order 512 of
  Float64 takes 1.21, and 256 × 8 with 2048 steps 1.65 and 1.11 with one
  caller. Float32 is slower with rows 1 and 2 KiB apart as well: 128 × 128
  with 256 inner steps takes 1.20, order 256 takes 1.19 and order 512 takes
  1.25. Float64 with rows 2 KiB apart (128 × 128 with 256 steps, order 256)
  takes 1.03.
- *Rows at other spacings.* For products of order 64 to 500 beside those
  shapes (64 × 64 with 1000 steps, orders 120, 250 and 500) blocks of 4
  steps take 0.79 to 0.90 of the time of the 64-byte block for both real
  types. Float32 outputs of 8 rows with 250 or more inner steps take 1.2
  times as long with blocks of 4 steps at every spacing; Float64 ones take
  0.91 to 1.07 of the time.

For ComplexF32 the full tile loads elements with every block and only the
edge tiles of one vector of 8 elements read blocks: the thin shapes and the
orders from 64 are equal within the spread of the processes, and outputs of
8 to 31 rows take up to 1.65 times as long with blocks of 2 steps as with
blocks of 8.

### Rows of the record

The rows 4096 × 8 with 8 inner steps of Float32 and ComplexF32, `'T'` and
`'C'` with a stored `B`, on the unpacked route with the algorithm of the
profile, before and after this section (the table is unchanged, so both
are the present block), and with the other blocks:

| Type, form | Callers | Present block | 4 steps (Float32), 2 steps (ComplexF32) | MKL |
|:--|--:|--:|--:|--:|
| Float32, `'T'` | 1 | 26 / 26 | 11.8 / 11.8 | 11.1 / 11.1 |
| Float32, `'T'` | 8 | 26.7 / 27 | 12.5 / 13.1 | 12.3 / 12.9 |
| ComplexF32, `'T'` | 1 | 33.7 / 33.9 | 33.8 / 33.6 | 28.5 / 28.6 |
| ComplexF32, `'T'` | 8 | 35.4 / 35.6 | 35.1 / 35.2 | 29.7 / 29.6 |
| ComplexF32, `'C'` | 1 | 32.8 / 33.9 | 33.7 / 33.7 | 27.8 / 28.5 |
| ComplexF32, `'C'` | 8 | 35.2 / 35.4 | 34.7 / 35 | 29.8 / 29.8 |

The Float32 rows need a block below 16 steps for the steps that do not
fill a block; the ComplexF32 rows do not depend on the block.

### Transposed rank-k updates and the packing thresholds

The transposed rank-k updates read the same blocks, and the thresholds of
the profile (`rank_k_transposed`) choose between the unpacked and the
packed driver. Time of the unpacked driver relative to the packed one with
8 callers at the orders around the thresholds, by the bytes of the block:

| Type | Order | Inner steps | Driver of the table | 16 bytes | 32 bytes | 64 bytes |
|:--|--:|--:|:--|--:|--:|--:|
| Float32 | 48 | 8 | unpacked | 0.82 | 0.85 | 1.18 |
| Float32 | 48 | 24 | unpacked | 0.85 | 0.91 | 1.01 |
| Float32 | 48 | 64 | unpacked | 0.86 | 0.94 | 0.80 |
| Float32 | 48 | 256 | unpacked | 0.68 | 0.74 | 0.61 |
| Float32 | 56 | 8 | unpacked | 0.79 | 0.80 | 1.15 |
| Float32 | 56 | 24 | unpacked | 0.82 | 0.87 | 0.98 |
| Float32 | 56 | 64 | unpacked | 0.83 | 0.98 | 0.78 |
| Float32 | 56 | 256 | unpacked | 0.70 | 0.75 | 0.63 |
| Float32 | 64 | 8 | packed | 0.73 | 0.74 | 1.05 |
| Float32 | 64 | 24 | packed | 0.96 | 1.02 | 1.14 |
| Float32 | 64 | 64 | packed | 1.12 | 1.22 | 1.05 |
| Float32 | 64 | 256 | packed | 1.16 | 1.24 | 1.05 |
| Float32 | 80 | 8 | packed | 0.95 | 0.99 | 1.44 |
| Float32 | 80 | 24 | packed | 1.05 | 1.11 | 1.26 |
| Float32 | 80 | 64 | packed | 1.12 | 1.23 | 1.04 |
| Float32 | 80 | 256 | packed | 1.21 | 1.29 | 1.09 |
| Float32 | 96 | 8 | packed | 1.10 | 1.12 | 1.64 |
| Float32 | 96 | 24 | packed | 1.10 | 1.16 | 1.52 |
| Float32 | 96 | 64 | packed | 1.31 | 1.44 | 1.22 |
| Float32 | 96 | 256 | packed | 1.36 | 1.45 | 1.21 |
| Float64 | 40 | 8 | unpacked | 0.86 | 0.82 | 0.84 |
| Float64 | 40 | 24 | unpacked | 0.92 | 0.86 | 0.94 |
| Float64 | 40 | 64 | unpacked | 0.97 | 0.87 | 0.97 |
| Float64 | 40 | 256 | unpacked | 1.13 | 1.09 | 0.99 |
| Float64 | 48 | 8 | unpacked | 0.84 | 0.80 | 0.83 |
| Float64 | 48 | 24 | packed | 0.95 | 0.88 | 0.97 |
| Float64 | 48 | 64 | packed | 1.02 | 0.89 | 1.00 |
| Float64 | 48 | 256 | packed | 1.23 | 1.15 | 1.14 |
| Float64 | 56 | 8 | unpacked | 0.98 | 0.89 | 0.94 |
| Float64 | 56 | 24 | packed | 1.07 | 0.99 | 1.10 |
| Float64 | 56 | 64 | packed | 1.15 | 1.01 | 1.15 |
| Float64 | 56 | 256 | packed | 1.38 | 1.13 | 1.13 |
| Float64 | 64 | 8 | packed | 1.03 | 0.97 | 1.02 |
| Float64 | 64 | 24 | packed | 1.18 | 1.08 | 1.21 |
| Float64 | 64 | 64 | packed | 1.29 | 1.13 | 1.29 |
| Float64 | 64 | 256 | packed | 1.63 | 1.33 | 1.34 |
| ComplexF32 | 24 | 8 | unpacked | 0.69 | 0.69 | 0.72 |
| ComplexF32 | 24 | 24 | unpacked | 0.74 | 0.74 | 0.75 |
| ComplexF32 | 24 | 64 | unpacked | 0.76 | 0.76 | 0.76 |
| ComplexF32 | 24 | 256 | unpacked | 0.49 | 0.49 | 0.49 |
| ComplexF32 | 32 | 8 | unpacked | 0.77 | 0.77 | 0.79 |
| ComplexF32 | 32 | 24 | unpacked | 0.94 | 0.93 | 0.94 |
| ComplexF32 | 32 | 64 | packed | 1.13 | 1.13 | 1.14 |
| ComplexF32 | 32 | 256 | packed | 1.24 | 1.24 | 1.25 |
| ComplexF32 | 40 | 8 | unpacked | 0.79 | 0.81 | 0.80 |
| ComplexF32 | 40 | 24 | packed | 0.94 | 0.94 | 0.95 |
| ComplexF32 | 40 | 64 | packed | 1.10 | 1.10 | 1.10 |
| ComplexF32 | 40 | 256 | packed | 1.06 | 1.20 | 1.06 |
| ComplexF32 | 48 | 8 | unpacked | 0.91 | 0.92 | 0.93 |
| ComplexF32 | 48 | 24 | packed | 1.06 | 1.06 | 1.07 |
| ComplexF32 | 48 | 64 | packed | 1.19 | 1.19 | 1.20 |
| ComplexF32 | 48 | 256 | packed | 1.06 | 1.06 | 1.07 |

With the blocks of the table the thresholds choose the faster driver
within 3%, with three exceptions: Float32 of order 48 and 56 with 8 inner
steps, where the unpacked driver that they choose takes 1.18 and 1.15 of
the packed time, and ComplexF32 of order 40 with 24 inner steps, where the
packed driver that they choose takes 1.05 of the unpacked time. With blocks
of 4 steps, which a measured profile of Float32 takes on this machine, the
unpacked driver takes 0.73 to 0.96 of the packed time at order 64 with 8
and 24 inner steps and at order 80 with 8, where the thresholds pack.

The right triangular solves of the profile do not read the block: the
drivers of `trsm!` take the tile without it.

### Measured profiles

`measure_gemm_profile` times the fastest tile with several blocks on a
panel of rows of `PROFILE_KC` steps and takes the first within 3% of the
fastest. At `a6774983` the blocks are those of `GEMM_ROW_BLOCK_BYTES` for
the requested register files in their order and for the default: for the
default register files (`:avx2`, `:avx512`, `:neon`) 2, 8, 1 and 4 steps
of Float64, 4 and 16 of Float32, and 2 and 8 of ComplexF32. The change:

- The blocks that the measurement times are a list by register file and
  default, `ROW_BLOCK_CANDIDATE_BYTES`, with the present values. An entry
  of `GEMM_ROW_BLOCK_BYTES` fitted for one register file changes the
  candidates and their order on no machine.
- A ComplexF32 tile of several vectors, or of 64-byte vectors, loads
  elements from the panel with every block, so its blocks tie and the
  first of the list won: 2 steps, the block of `:avx2`, for the tiles of
  `:avx512`. Such a tile now takes the block of `GEMM_ROW_BLOCK_BYTES` for
  the first requested register file that lists it, 8 steps for `:avx512`.
  The measurement with `row_shapes`, which times whole products, is
  unchanged.

The tiles concerned are the complex tiles of `:avx512` alone: every complex
tile of `:avx2` and `:neon` has one vector of 32 bytes per row group and
reads the panel in blocks. A machine whose fastest ComplexF32 tile is one
of `:avx2` or `:neon`, and every measurement of a real type or of
ComplexF64, has the candidates, the order and the choice of before.

`kb_candidates.jl` in 12 processes per tree, one thread: the unpacked
algorithm of the measured profile, and the time of the panel for the first
tile of `:avx512` by block.

| Tree | Type | Unpacked algorithm of the measured profile: processes | Block: least, median and largest time of the panel (ps per multiply-add) |
|:--|:--|:--|:--|
| before | Float32 | `Unpacked{16,4,6,2,4}`: 12 | 4: 26.3, 27.1, 27.4; 16: 32.0, 32.2, 32.5 |
| before | Float64 | `Unpacked{8,4,6,2,4}`: 6, `Unpacked{8,4,6,2,8}`: 6 | 1: 72.4, 75.5, 76.0; 2: 45.2, 46.8, 47.3; 4: 38.8, 40.0, 40.4; 8: 40.3, 40.8, 41.4 |
| before | ComplexF32 | `Unpacked{16,2,6,1,2}`: 12 | 2: 92.8, 93.3, 93.8; 8: 92.5, 93.1, 94.0 |
| after | Float32 | `Unpacked{16,4,6,2,4}`: 12 | 4: 26.9, 27.1, 27.8; 16: 32.0, 32.3, 32.6 |
| after | Float64 | `Unpacked{8,4,6,2,4}`: 1, `Unpacked{8,4,6,2,8}`: 11 | 1: 72.4, 75.3, 75.8; 2: 45.2, 46.9, 50.0; 4: 38.7, 40.2, 40.5; 8: 40.3, 40.6, 41.8 |
| after | ComplexF32 | `Unpacked{16,2,6,1,8}`: 12 | 2: 87.8, 93.2, 94.2; 8: 88.0, 93.3, 94.9 |

Float32 takes blocks of 4 steps in every process (the panel favours them by
14% to 23%) and Float64 blocks of 8 or 4 steps by the process, since the
two are within 3% and the list has 8 first; both as before.

`gemm!` of ComplexF32 with the measured profile of the process (the backend
`tuned` of the harness) in the trees before and after, in µs: the least
over the rounds of the slowest caller, two processes per tree, MKL in the
processes of the tree after.

| Case | Callers | Before, processes | After, processes | After / before | After / MKL |
|:--|--:|--:|--:|--:|--:|
| 8x8x8 TN | 1 | 0.209 / 0.207 | 0.182 / 0.172 | 0.85 | 0.56 |
| 8x8x8 TN | 8 | 0.216 / 0.214 | 0.185 / 0.181 | 0.85 | 0.55 |
| 8x8x256 TN | 1 | 1.33 / 1.33 | 1.33 / 1.33 | 1.00 | 0.71 |
| 8x8x256 TN | 8 | 1.37 / 1.37 | 1.38 / 1.38 | 1.01 | 0.67 |
| 8x8x4096 TN | 1 | 18.4 / 18.4 | 18.3 / 18.4 | 1.00 | 0.68 |
| 8x8x4096 TN | 8 | 19.6 / 19.9 | 19.6 / 19.8 | 1.00 | 0.70 |
| 16x16x16 TN | 1 | 0.503 / 0.502 | 0.509 / 0.503 | 1.01 | 0.96 |
| 16x16x16 TN | 8 | 0.521 / 0.517 | 0.524 / 0.524 | 1.01 | 0.86 |
| 24x24x24 TN | 1 | 1.66 / 1.69 | 1.48 / 1.49 | 0.89 | 1.49 |
| 24x24x24 TN | 8 | 1.74 / 1.74 | 1.54 / 1.54 | 0.88 | 1.42 |
| 24x24x24 CN | 1 | 1.66 / 1.69 | 1.48 / 1.48 | 0.88 | 1.45 |
| 24x24x24 CN | 8 | 1.74 / 1.75 | 1.55 / 1.54 | 0.88 | 1.34 |
| 24x8x1024 TN | 1 | 12.9 / 13 | 13 / 13.1 | 1.01 | 0.94 |
| 24x8x1024 TN | 8 | 16.1 / 13.6 | 13.9 / 13.8 | 0.93 | 0.96 |
| 31x31x24 TN | 1 | 4.22 / 4.23 | 3.95 / 3.94 | 0.93 | 1.49 |
| 31x31x24 TN | 8 | 4.37 / 4.37 | 4.08 / 4.08 | 0.93 | 1.41 |
| 4096x8x8 TN | 1 | 55.2 / 55.5 | 71.5 / 71.7 | 1.29 | 2.51 |
| 4096x8x8 TN | 8 | 57.2 / 57.8 | 73.9 / 74.4 | 1.29 | 2.51 |
| 4096x8x8 CN | 1 | 57 / 57.2 | 57.4 / 57.2 | 1.00 | 2.02 |
| 4096x8x8 CN | 8 | 59 / 59.2 | 59.3 / 59 | 1.00 | 1.67 |
| 64x64x1000 TN | 1 | 215 / 216 | 217 / 213 | 1.00 | 1.15 |
| 64x64x1000 TN | 8 | 235 / 234 | 235 / 236 | 1.00 | 1.12 |
| 256x256x256 TN | 1 | 733 / 725 | 734 / 735 | 1.01 | 1.12 |
| 256x256x256 TN | 8 | 871 / 875 | 877 / 875 | 1.00 | 1.12 |
| 4096x4096x8 TN | 1 | 13802 / 13756 | 13977 / 13790 | 1.01 | 0.52 |
| 4096x4096x8 TN | 8 | 37289 / 37253 | 37676 / 37117 | 1.00 | 0.49 |

Outputs of 8 to 31 rows read the block in their edge tiles: 8 × 8 with 8 to
64 inner steps takes 0.66 to 0.86 of the time of before, order 24 takes
0.86 to 0.93 and order 31 takes 0.93 to 0.97, with 1 and with 8 callers.

The thin products do not read the block on the routes of `gemm!`, and
their time with `transpose(A)` differs by the build of the image. `gemm!`
of ComplexF32 with the `bysize` algorithm of the table profile, whose
source the change does not touch, one caller, µs; `Fast()` without a
profile and the measured profile take the same times within 2% in each
build:

| Build | Source | 4096 × 8, 8 steps, `'T'` | 4096 × 8, 8 steps, `'C'` | 4096 × 8, 12 steps, `'T'` | 4096 × 12, 12 steps, `'T'` | 4096 × 8, 8 steps, `'T'`, unpacked |
|:--|:--|--:|--:|--:|--:|--:|
| `before` | `a6774983` | 55.0 | 57.0 | 76.2 | 76.5 | 33.7 |
| `pad5before` | `a6774983`, padded | 55.1 | 56.9 | 77.0 | 76.9 | 34.0 |
| `after` | with the change, without its condition for elements of 16 bytes | 71.4 | 56.9 | 101.2 | 100.9 | 33.7 |
| `pad5after` | with the change, padded | 63.3 | 57.0 | 89.1 | 89.0 | 32.7 |
| `head` | with the change | 54.3 | 56.9 | 76.8 | 76.4 | 31.3 |
| `pad3before` | `a6774983`, padded by 3 steps | 54.4 | 56.8 | 76.1 | 76.6 | 31.1 |
| `pad3head` | with the change, padded by 3 steps | 63.1 | 56.9 | 88.9 | 88.2 | 31.3 |

The builds `pad5before` and `pad5after` have 5 steps of padding code at the
head of the module (`bench/placement.jl pad`), which moves the kernels to
other addresses, and `pad3before` and `pad3head` have 3; the last three
rows are the least of two processes of a second driver with the same
operands. The rows with `transpose(A)` take 54 to 55 µs in the three builds
of `a6774983` and in the build of the change without padding, and 63 to 71
µs in the three other builds with the change. The same source gives both
times, so the placement of the code decides them, and seven builds do not
separate the change from it: the grid of the rule for changes that keep
the bits ([same-bits changes](../../README.md#same-bits-changes)) was not
run, so these rows are not judged. The rows with `adjoint(A)` and the
unpacked algorithm called directly are the same in the seven builds. In
the table of the measured profile above, the 11 thin shapes with
`transpose(A)` and 4 to 12 inner steps are 1.16 to 1.32 of before for this
reason, with the three algorithms alike.

Three more groups of rows of that comparison are above 1.03 of before in
both processes, on the routes of `gemm!` and of the rank-k updates and not
with the unpacked algorithm called directly: 31 × 31 with 64 inner steps
and `adjoint(A)` (1.09 to 1.15), 4096 × 8, 12 and 16 with 24 inner steps
and `transpose(A)` (1.03 to 1.09, and 1.12 to 1.16 where one process has a
second timing mode), and `herk!` of order 47, 48 and 56 with 64 inner steps under the
profiles (1.02 to 1.04). In the builds of the second driver the first
takes 6.3 to 6.4 µs in `head` and `pad3head` and 6.8 to 7.2 µs in
`pad3before` with one caller, and the second, for 8 columns, 117 to 120 µs
in `head`, 118 to 122 µs in `pad3before` and 122 to 125 µs in `pad3head`:
they move with the build and not with the change. The rank-k rows were not repeated.

### Size of the image

The package image of the bench environment (one image thread, native
target) has 678,339,880 bytes at `a6774983`, 678,611,064 bytes in the
build `after` and 678,344,120 bytes in the build `head`; the builds padded
by 5 steps have 678,572,312 and 678,589,152 bytes, and those padded by 3
steps 678,865,712 and 678,863,056 bytes.

### Limits

- The times of the thin ComplexF32 products with `transpose(A)` on the
  routes of `gemm!` depend on the build of the image by more than the
  bounds of this section; three builds of the tree before and four with
  the change do not separate the change from the placement of the code for
  them.
- One machine, one CPU model, and the first tile of `:avx512` alone. The
  other tiles of the register file and the tiles of `:avx2` and `:neon`
  were not timed with other blocks.
- The guards with rows a power of two of bytes apart depend on the leading
  dimension of `A`, which is the inner dimension here; a caller's operand
  inside a larger array has another spacing.
- The choice of a measured profile is a property of its panel, 256 steps
  with rows `PROFILE_KC + 8` elements apart; it does not see the element
  loads of a short inner dimension.
- With 8 callers some cases have a second timing mode in one process
  (`syrk!` of order 16 above; `gemm!` 24 × 24 × 24 of Float64 at 0.63 and
  0.80 µs); the tables give both processes where a statement rests on one
  case.

### Reproduction

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/kb_run.sh OUT fit before 1 Float32
sh bench/results/2026-12-24_xeon_caller_remedies/kb_run.sh OUT profile after 1 ComplexF32
JULIA_EXCLUSIVE=1 julia -t 1 --project=bench \
    bench/results/2026-12-24_xeon_caller_remedies/kb_candidates.jl after 1 >> OUT/kb_candidates_after.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/kb_summarize.py fit OUT
python3 bench/results/2026-12-24_xeon_caller_remedies/kb_summarize.py selected OUT
python3 bench/results/2026-12-24_xeon_caller_remedies/kb_summarize.py candidates OUT
python3 bench/results/2026-12-24_xeon_caller_remedies/kb_summarize.py profile OUT
```

`kb_run.sh` runs in the root of a tree with the label of its build:
`before` at `a6774983` with the scripts of this section copied into it,
`after` with the change, `pad5before` and `pad5after` the same after
`julia bench/placement.jl pad TREE 5`, each with a depot of its own in
front of the user depot (`JULIA_DEPOT_PATH`). The build `after` precedes
the condition for elements of 16 bytes in `panel_ranks_row_blocks`, which
only a ComplexF64 tile reads and no measurement reaches; `pad5after` has
it. The padded builds ran the filter `"^ComplexF32 gemm 4096x(8|12)x(8|12) [TC]N"`
with the tag `thin`. The fit ran for each of the four types in the
processes 1 and 2 of the tree before; the shapes beside the powers of two
ran for process 1 in a job of their own (filter
`"^<type> gemm .*x(250|500|1000|2000|4000) [TC]N"`, tag `<type>_more`).
The data files of this section are
`kb_fit_before_<type>_p{1,2}.csv`, `kb_fit_before_<type>_more_p1.csv`,
`kb_profile_{before,after}_ComplexF32_p{1,2}.csv`,
`kb_profile_pad5{before,after}_thin_p{1,2}.csv`, each with its log,
`kb_candidates_{before,after}.csv` with their logs, and the outputs of the
summary commands, `kb_fit_summary.txt`, `kb_selected_summary.txt`,
`kb_candidates_summary.txt` and `kb_profile_summary.txt`.

## Triangle orders and copy threshold of BySize

Since `78900413` a `BySize` holds the keyword field `triangle_orders`, a
unit range of orders: for `op(A) = A` and an order in the range, `syrk!`,
`herk!`, `gemmt!`, `syr2k!` and `her2k!` run the unpacked driver with the
tile of the algorithm at every inner dimension, on the blocks of `kc`
steps. Since `5e73ce77` it also holds the keyword field `a_copy`, a
`PackThreshold` from which a `gemm!` with a transposed `A` and a stored `B`
copies `op(A)` into the workspace, as the products of 128 columns and more
with 4 columns per row do
([design](../../../doc/design.md#10-profiles-and-setup-time-tuning)). In
the trees of this section the range is empty, and no product reaches the
threshold in any algorithm or profile of the package, so no call changes
its route or its workspace; the orders of the `:avx512` profiles are those
of [Triangle route](#triangle-route).
This section compares the tree `075dd1ef` (`before`) with the tree
`88b99053` (`after`), which holds both fields and the tile test
`first_avx512_tile`, which no kernel calls.

Results:

- The outputs and the workspace sizes of the 408 measured cells are equal
  in both trees.
- The geometric mean over the 102 cells of a variant and caller count of
  the ratio after / before is 0.999 to 1.005, with six processes
  per tree, before and after alternating with the same environment.
- By the least of the six processes 28 of the 408 cells are above 1.02
  and count as slower by the check of this section: 25 with one caller, 13
  of them above 1.03 and the largest at 1.094, and 3 with 8 callers, the
  largest at 1.031
  ([cells](#cells-above-102-of-the-route-fields)). In all 28 the ratio of
  the medians of the six processes is 0.983 to 1.020. Between two runs of
  six processes of the image of the tree before with the same environment,
  the check counts 8 cells, the largest at 1.093.
- By the median of the six processes 12 other cells are above 1.02, all
  but one with one caller; between the two runs of the tree before 17 are.
- With one caller the time of a cell has levels 4 to 9% apart, and a
  process of one image runs on one of them
  ([levels](#levels-of-a-cell-by-process)). In each of the 28 cells one
  or two processes of the tree before are on a lower level and no process
  of the tree after is. With other sizes of the environment the tree
  after reaches the lower level in eight of the ten cells of ComplexF32
  that were measured again. The least of six processes holds the lower
  level only when one of the six reaches it, so it does not resolve 2% of
  one cell.
- The package image has 676,404,968 bytes before and 677,137,200 after, both
  built in place, 732,232 bytes or 0.11% more. The load takes
  0.936 s before, from the image of the copy, and 0.936 s
  after.
- The first calls of the products on a triangle of one element type with
  `Fast` and the profile `:avx512`, whose code is not in the image, take
  36.2 s before and 36.3 s after in total over the
  four BLAS types. With `Fast()` the seven calls whose code is in the
  image take 3 to 7 ms in both trees, and the product on a view with a row
  step, whose code is not, 8.02 s before and 8.23 s
  after over the four types, at most 4.5% more for one type. The
  first `gemm!` with a transposed `A` takes 4 to 7 ms in both trees with
  both variants. The unpacked driver of the products on a triangle
  (`rank_k_blocks!`) then has compiled code for 5 tiles in both
  trees, the four tiles of the default algorithms, which the image holds,
  and the tile of the profile, and for no tile with groups of 8 columns.

### Method of the route fields

`route_fields_guard.jl` times, with the functions of
`block_rules_guard.jl`, `syrk!` and `herk!` (lower and upper with
`op(A) = A`, upper with the transposed form), `syr2k!`, `her2k!` and
`gemmt!` (lower, `A` times the transposed `B`), and `gemm!` with a
transposed `A` and with both operands transposed, at orders 24, 64, 96,
128, 256, 480 and 512 for Float64 and ComplexF32, and `gemm!` with a
transposed `A` of 32 × 128 with 64 inner steps and of 32 × 512 with 256,
which copy `op(A)` in both trees. The scalars are `alpha = 1` and
`beta = 0.5`. The variants are `Fast()` and `Fast` with
`gemm_profile(T, :avx512)`; every call has a workspace of the size of its
query. The timing is that of the [block rules](#block-rules-of-bysize): one
caller and 8 pinned callers, 25 rounds, or 200 below order 256, in two
passes of opposite variant order, and a digest of the output of every case.
A cell has the name of its case in the data: the kernel, the type, the
order or the shape, and the flags of the call.

`route_fields_run.sh` runs the grid in six processes per tree, the tree
before and the tree after alternating. The tree after is in place, and the
tree before is a copy of `075dd1ef` with a depot of its own for its image;
both run with the same environment variables, so the processes differ in
the working directory and the image. The time of a cell in a tree is the
least over the passes and the processes. The checks are: the outputs and
the workspace sizes are equal in every cell; the geometric mean of the
ratio after / before is within 0.99 to 1.01 for every variant and caller
count; and a cell counts as slower when the least of its six processes is
above 1.02 of that of the tree before.

`route_fields_first_call.jl` runs in a process of its own for each BLAS
type, twice per tree. It records the bytes of the loaded package image and
the load time, and times the first call of eight products on a triangle of
order 128 (the rank-k product on the lower and the upper triangle, without
a workspace, with the transposed form and on views, the rank-2k product,
and `gemmt!` with a transposed and with a stored `B`) and of `gemm!` with a
transposed `A`, first with `Fast()` and then with `Fast` and the profile.
After the calls it counts the tiles for which the unpacked driver of the
products on a triangle has compiled code.

### Times of the route fields

Ratios of the times of the 102 cells of a variant and caller count, by
the least and by the median of the six processes of a tree: the tree after
to the tree before, and the six processes of the tree before of this
section to its six processes in the data of the
[levels](#levels-of-a-cell-by-process), which ran the same image with the
same environment (`route_fields_modes_summary_runs.txt`).

| Ratio | Variant | Callers | Geometric mean | Least | Largest | Above 1.03 | Above 1.02 | Below 0.97 | Geometric mean of the medians | Above 1.02 by the median |
|:--|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| `after` / `before` | `Fast()` | 1 | 1.005 | 0.914 | 1.094 | 10 | 15 | 3 | 1.002 | 7 |
| `after` / `before` | `Fast()` | 8 | 1.000 | 0.965 | 1.029 | 0 | 2 | 1 | 1.000 | 0 |
| `after` / `before` | `:avx512` | 1 | 1.001 | 0.959 | 1.047 | 3 | 10 | 1 | 1.000 | 4 |
| `after` / `before` | `:avx512` | 8 | 0.999 | 0.976 | 1.031 | 1 | 1 | 0 | 0.999 | 1 |
| `before` of this section / `before` of the levels | `Fast()` | 1 | 1.001 | 0.923 | 1.093 | 5 | 6 | 6 | 1.000 | 6 |
| `before` of this section / `before` of the levels | `Fast()` | 8 | 1.000 | 0.984 | 1.013 | 0 | 0 | 0 | 1.000 | 1 |
| `before` of this section / `before` of the levels | `:avx512` | 1 | 0.999 | 0.955 | 1.048 | 1 | 1 | 4 | 1.001 | 8 |
| `before` of this section / `before` of the levels | `:avx512` | 8 | 1.000 | 0.980 | 1.031 | 1 | 1 | 0 | 1.001 | 2 |

### Cells above 1.02 of the route fields

Every cell whose ratio by the least is above 1.02, with the least time of
the six processes of each tree, the ratio of the medians and the time of
each process, in µs.

| Cell | Variant | Callers | Before | After | Ratio | Ratio of the medians | Processes before | Processes after |
|:--|:--|--:|--:|--:|--:|--:|:--|:--|
| `gemm Float64 128x128x128 TT` | `Fast()` | 1 | 49.251 | 50.257 | 1.020 | 1.008 | 49.251, 50.201, 50.134, 50.393, 50.095, 50.471 | 50.679, 50.550, 50.257, 50.468, 51.020, 50.578 |
| `gemm Float64 24x24x24 TN` | `Fast()` | 1 | 0.642 | 0.658 | 1.025 | 1.020 | 0.642, 0.653, 0.660, 0.649, 0.702, 0.692 | 0.666, 0.673, 0.658, 0.700, 0.665, 0.704 |
| `gemm Float64 256x256x256 TT` | `Fast()` | 1 | 402.119 | 411.572 | 1.024 | 0.993 | 402.119, 416.342, 417.166, 412.527, 418.606, 421.419 | 414.001, 412.458, 417.397, 411.572, 415.421, 413.788 |
| `gemm Float64 32x512x256 TN` | `Fast()` | 8 | 97.045 | 98.987 | 1.020 | 0.996 | 97.045, 103.229, 99.871, 100.477, 104.486, 100.408 | 99.631, 102.186, 100.302, 101.471, 98.987, 99.805 |
| `gemm Float64 32x512x256 TN` | `:avx512` | 8 | 96.824 | 99.801 | 1.031 | 0.983 | 101.811, 103.404, 102.465, 100.558, 96.824, 102.867 | 100.328, 99.801, 101.239, 100.100, 100.480, 101.039 |
| `gemm Float64 64x64x64 TT` | `Fast()` | 1 | 5.777 | 5.939 | 1.028 | 1.008 | 5.914, 5.950, 5.950, 5.777, 5.958, 5.926 | 6.015, 5.940, 6.042, 5.971, 5.939, 6.003 |
| `gemm Float64 64x64x64 TT` | `Fast()` | 8 | 6.182 | 6.360 | 1.029 | 1.013 | 6.289, 6.307, 6.303, 6.182, 6.303, 6.382 | 6.360, 6.362, 6.380, 6.384, 6.393, 6.430 |
| `gemm Float64 64x64x64 TT` | `:avx512` | 1 | 5.807 | 5.957 | 1.026 | 1.016 | 5.904, 5.856, 5.943, 5.807, 5.922, 5.905 | 6.024, 6.009, 5.991, 5.957, 5.972, 6.015 |
| `gemmt ComplexF32 64 LNC` | `Fast()` | 1 | 15.645 | 16.335 | 1.044 | 1.006 | 15.683, 16.339, 16.355, 15.645, 16.360, 16.374 | 16.445, 16.335, 16.505, 16.445, 16.429, 16.449 |
| `gemmt ComplexF32 64 LNC` | `:avx512` | 1 | 11.477 | 12.001 | 1.046 | 1.008 | 11.484, 11.477, 11.945, 12.052, 11.927, 12.074 | 12.034, 12.001, 12.080, 12.025, 12.064, 12.008 |
| `gemmt Float64 64 LNT` | `:avx512` | 1 | 5.495 | 5.614 | 1.022 | 1.010 | 5.495, 5.511, 5.661, 5.659, 5.746, 5.697 | 5.760, 5.672, 5.614, 5.711, 5.724, 5.746 |
| `herk ComplexF32 128 UC` | `Fast()` | 1 | 109.362 | 115.202 | 1.053 | 0.998 | 109.362, 116.939, 117.466, 116.657, 116.948, 117.210 | 116.911, 115.202, 116.732, 116.760, 116.705, 116.690 |
| `herk ComplexF32 128 UN` | `Fast()` | 1 | 105.615 | 112.959 | 1.070 | 0.998 | 113.482, 105.615, 113.896, 113.993, 113.088, 113.613 | 113.537, 113.601, 112.959, 113.258, 113.192, 113.371 |
| `herk ComplexF32 24 UC` | `:avx512` | 1 | 1.599 | 1.645 | 1.029 | 1.000 | 1.599, 1.650, 1.651, 1.655, 1.647, 1.655 | 1.657, 1.645, 1.650, 1.647, 1.655, 1.651 |
| `herk ComplexF32 24 UN` | `:avx512` | 1 | 1.214 | 1.240 | 1.021 | 1.013 | 1.214, 1.239, 1.233, 1.222, 1.250, 1.250 | 1.248, 1.252, 1.251, 1.240, 1.271, 1.258 |
| `herk ComplexF32 64 LN` | `Fast()` | 1 | 15.578 | 16.456 | 1.056 | 1.009 | 15.667, 16.376, 16.345, 15.578, 16.382, 16.334 | 16.492, 16.521, 16.481, 16.476, 16.483, 16.456 |
| `herk ComplexF32 64 LN` | `:avx512` | 1 | 11.131 | 11.432 | 1.027 | 1.008 | 11.131, 11.870, 11.809, 11.288, 11.850, 11.801 | 11.951, 11.972, 11.871, 11.852, 11.934, 11.432 |
| `herk ComplexF32 64 UN` | `Fast()` | 1 | 16.277 | 17.076 | 1.049 | 1.003 | 16.277, 17.079, 17.050, 16.294, 17.075, 17.042 | 17.076, 17.100, 17.107, 17.089, 17.117, 17.117 |
| `herk ComplexF32 64 UN` | `:avx512` | 1 | 11.096 | 11.553 | 1.041 | 1.004 | 11.183, 11.561, 11.601, 11.096, 11.617, 11.499 | 11.628, 11.576, 11.567, 11.553, 11.697, 11.572 |
| `herk ComplexF32 96 LN` | `Fast()` | 1 | 45.264 | 48.003 | 1.061 | 1.004 | 45.264, 48.303, 48.297, 48.418, 48.381, 48.326 | 48.563, 48.003, 48.506, 48.462, 48.531, 48.646 |
| `herk ComplexF32 96 UC` | `Fast()` | 1 | 46.874 | 47.867 | 1.021 | 0.998 | 50.911, 50.865, 46.874, 50.869, 50.837, 50.893 | 50.776, 50.969, 50.742, 50.762, 50.774, 47.867 |
| `herk ComplexF32 96 UN` | `Fast()` | 1 | 45.299 | 47.939 | 1.058 | 1.001 | 45.299, 48.345, 48.576, 48.574, 48.399, 48.590 | 48.464, 47.939, 48.530, 48.500, 48.629, 48.575 |
| `syr2k ComplexF32 128 LN` | `Fast()` | 1 | 201.032 | 213.649 | 1.063 | 1.001 | 215.669, 201.032, 216.476, 215.821, 217.012, 215.649 | 215.997, 214.862, 216.106, 213.649, 216.534, 215.969 |
| `syr2k ComplexF32 64 LN` | `:avx512` | 1 | 22.959 | 24.031 | 1.047 | 1.008 | 22.959, 23.968, 24.050, 23.027, 24.105, 23.858 | 24.097, 24.036, 24.166, 24.129, 24.155, 24.031 |
| `syr2k ComplexF32 96 LN` | `Fast()` | 1 | 88.628 | 96.950 | 1.094 | 1.004 | 96.774, 88.628, 97.086, 96.772, 96.449, 96.711 | 96.950, 96.972, 97.228, 97.164, 97.002, 97.198 |
| `syr2k Float64 64 LN` | `:avx512` | 1 | 10.819 | 11.114 | 1.027 | 0.993 | 11.222, 11.194, 10.819, 11.310, 11.382, 11.447 | 11.255, 11.263, 11.114, 11.199, 11.173, 11.133 |
| `syrk Float64 128 UN` | `:avx512` | 1 | 35.895 | 36.661 | 1.021 | 1.001 | 37.199, 36.804, 36.904, 36.020, 35.895, 37.027 | 36.661, 36.952, 37.268, 37.101, 36.795, 36.783 |
| `syrk Float64 24 UT` | `Fast()` | 1 | 0.675 | 0.697 | 1.032 | 0.995 | 0.675, 0.706, 0.710, 0.686, 0.709, 0.710 | 0.704, 0.708, 0.704, 0.697, 0.712, 0.703 |

In each of the 28 cells one or two processes of the tree before are within
1.5% of its least time, the fourth of its six times is 1.7 to 9.2% above
that least, and no process of the tree after is within 1.5% of it.

Sixteen of the cells are products of ComplexF32 on a triangle with one
caller. `herk ComplexF32 64 UN` with `Fast()` takes 16.28 and 16.29 µs in
the processes 1 and 4 of the tree before, 17.04 to 17.08 µs in its other
four and 17.08 to 17.12 µs in the six of the tree after. With another
environment the tree after reaches the lower level in eight of the ten of
these cells with `Fast()` at orders 64, 96 and 128
([levels](#levels-of-a-cell-by-process)).

The other twelve cells are of Float64. `gemm Float64 64x64x64 TT` is in
the table with `Fast()` and one caller, with `Fast()` and 8 callers and
with the profile and one caller; `gemm Float64 32x512x256 TN` with both
variants and 8 callers, where one process of the tree before is 2.9% and
3.9% below the next of its six. The ratios of the medians of the twelve
are 0.983 to 1.020.

The 12 cells that are above 1.02 by the median alone are
`herk ComplexF32 480 UC` (1.106), `herk ComplexF32 480 UN` (1.097),
`herk ComplexF32 512 UN` (1.052), `gemmt ComplexF32 256 LNC` (1.044),
`herk ComplexF32 256 UN` (1.036), `gemmt ComplexF32 512 LNC` (1.025) and
`syr2k ComplexF32 24 LN` (1.025) with `Fast()` and one caller;
`gemm ComplexF32 24x24x24 CN` (1.056), `syr2k ComplexF32 24 LN` (1.026),
`syr2k Float64 24 LN` (1.026) and `gemmt Float64 24 LNT` (1.025) with the
profile and one caller; and `gemmt Float64 24 LNT` (1.023) with the profile
and 8 callers. Their ratios by the least are 0.989 to 1.018
(`route_fields_cells_summary.txt`).

### Levels of a cell by process

Three cells of `herk!` of ComplexF32 with `Fast()` and one caller show the
levels. The first table holds their times in µs in the six processes of
each tree of this section. The second holds six processes of the tree
before and of two builds, in place (`tiles`) and in a copy (`tiles2`), of
a source that held the two fields and compiled a second tile for the range
of a `BySize` of the first `:avx512` tiles; the range was empty, so no
measured call ran that tile. The three trees alternated.

| Cell | Tree | Times of the six processes |
|:--|:--|:--|
| `herk ComplexF32 128 LN` | `before` | 107.862, 107.784, 106.347, 107.772, 107.901, 107.308 |
| `herk ComplexF32 128 LN` | `after` | 107.961, 108.368, 100.761, 108.025, 107.913, 100.774 |
| `herk ComplexF32 64 UN` | `before` | 16.277, 17.079, 17.050, 16.294, 17.075, 17.042 |
| `herk ComplexF32 64 UN` | `after` | 17.076, 17.100, 17.107, 17.089, 17.117, 17.117 |
| `herk ComplexF32 96 UC` | `before` | 50.911, 50.865, 46.874, 50.869, 50.837, 50.893 |
| `herk ComplexF32 96 UC` | `after` | 50.776, 50.969, 50.742, 50.762, 50.774, 47.867 |

| Cell | Tree | Times of the six processes |
|:--|:--|:--|
| `herk ComplexF32 128 LN` | `before` | 108.230, 107.858, 97.949, 107.771, 107.854, 108.202 |
| `herk ComplexF32 128 LN` | `tiles` | 100.513, 100.278, 108.179, 107.744, 107.878, 108.373 |
| `herk ComplexF32 128 LN` | `tiles2` | 101.655, 108.176, 108.095, 108.226, 108.303, 108.519 |
| `herk ComplexF32 64 UN` | `before` | 17.041, 16.300, 17.082, 17.055, 17.070, 16.233 |
| `herk ComplexF32 64 UN` | `tiles` | 17.089, 17.058, 17.155, 16.314, 17.125, 17.138 |
| `herk ComplexF32 64 UN` | `tiles2` | 17.211, 16.213, 16.441, 16.405, 17.104, 17.185 |
| `herk ComplexF32 96 UC` | `before` | 50.988, 50.839, 50.960, 50.770, 51.033, 51.100 |
| `herk ComplexF32 96 UC` | `tiles` | 47.808, 50.803, 47.542, 50.619, 50.856, 50.780 |
| `herk ComplexF32 96 UC` | `tiles2` | 50.773, 47.946, 50.802, 48.190, 50.842, 50.889 |

In the first table the tree after is on the lower level of
`herk ComplexF32 128 LN` in two processes and the tree before in none; in
the second the tree before is on it in one process and the builds of the
other source in two and in one. The tree before is on the lower level of
`herk ComplexF32 64 UN` in two of six processes in both tables, and the
tree after in none.

The level follows the environment of the process. The third table holds
the times of both trees of this section in six processes with an unused
environment variable `PAD` of 0, 100, 1000, 2000, 3000 and 4000 bytes, for
the ComplexF32 products on a triangle of orders 64, 96 and 128 that are
above 1.02 in the grid. The tree after reaches the lower level in every
cell of the table but `herk ComplexF32 64 UN` and
`syr2k ComplexF32 128 LN`, where neither tree does, and its ratios by the
least are 0.941 to 1.025
(`route_fields_pad_summary.txt`).

| Cell | Tree | Times of the six processes |
|:--|:--|:--|
| `gemmt ComplexF32 64 LNC` | `before` | 15.537, 16.332, 16.394, 16.364, 16.458, 16.371 |
| `gemmt ComplexF32 64 LNC` | `after` | 15.603, 15.576, 16.454, 16.441, 16.533, 15.597 |
| `herk ComplexF32 128 UC` | `before` | 117.161, 117.092, 116.992, 116.977, 117.225, 116.697 |
| `herk ComplexF32 128 UC` | `after` | 109.825, 116.518, 116.340, 116.692, 116.514, 116.853 |
| `herk ComplexF32 128 UN` | `before` | 113.231, 112.774, 113.318, 113.278, 113.139, 113.178 |
| `herk ComplexF32 128 UN` | `after` | 106.358, 113.116, 113.651, 113.322, 113.511, 113.353 |
| `herk ComplexF32 64 LN` | `before` | 16.335, 15.507, 15.498, 16.317, 15.531, 15.547 |
| `herk ComplexF32 64 LN` | `after` | 15.895, 16.521, 16.610, 16.418, 15.613, 15.613 |
| `herk ComplexF32 64 UN` | `before` | 17.087, 17.060, 17.098, 17.009, 17.041, 17.048 |
| `herk ComplexF32 64 UN` | `after` | 17.120, 17.115, 17.091, 17.100, 17.173, 17.056 |
| `herk ComplexF32 96 LN` | `before` | 48.303, 48.438, 48.285, 48.134, 48.175, 48.187 |
| `herk ComplexF32 96 LN` | `after` | 45.828, 48.522, 48.643, 48.500, 48.473, 48.499 |
| `herk ComplexF32 96 UC` | `before` | 50.855, 50.771, 51.059, 50.754, 46.797, 50.712 |
| `herk ComplexF32 96 UC` | `after` | 47.988, 50.747, 50.985, 50.710, 50.809, 50.636 |
| `herk ComplexF32 96 UN` | `before` | 48.618, 45.651, 48.368, 48.404, 48.519, 48.273 |
| `herk ComplexF32 96 UN` | `after` | 45.859, 48.629, 48.467, 48.641, 48.239, 48.434 |
| `syr2k ComplexF32 128 LN` | `before` | 215.974, 215.238, 215.494, 215.638, 216.476, 216.403 |
| `syr2k ComplexF32 128 LN` | `after` | 216.577, 216.631, 216.970, 216.279, 216.822, 216.925 |
| `syr2k ComplexF32 96 LN` | `before` | 96.759, 96.957, 96.806, 96.473, 96.733, 96.409 |
| `syr2k ComplexF32 96 LN` | `after` | 92.064, 96.961, 97.376, 96.961, 97.157, 97.191 |

The image of `tiles` gives `herk ComplexF32 128 LN` in 108.2, 100.5,
100.3, 107.7, 108.2 and 107.5 µs with an unused environment variable of 0,
100, 1000, 2000, 3000 and 4000 bytes, and in 108.3 and 108.2 µs without
`JULIA_DEPOT_PATH`; the tree before gives 107.8 to 108.2 µs with the six
variables (`route_fields_env_summary.txt`).

### Image, load and first calls of the route fields

The least of the two processes of a tree and type, in seconds; the image
in bytes. The columns `Fast()` and Profile hold the total of the eight
first calls of the products on a triangle with that variant, `gemm!` the
first call of `gemm!` with a transposed `A` and the profile, and Tiles the
number of tiles with compiled code of the unpacked driver after the calls;
no tile has groups of 8 columns in either tree. The times of every form
are in `route_fields_summary.txt`. The image of the tree before in the
copy has 678,337,544 bytes; a build of `075dd1ef` in place has 676,404,968
bytes (`route_fields_image_before.csv`), 732,232 fewer than the tree after
in place, and an image at the path of the copy is about 2 MB larger than
one of the same source in place.

| Type | Image before | Image after | Load before | Load after | `Fast()` before | `Fast()` after | Profile before | Profile after | `gemm!` before | `gemm!` after | Tiles before | Tiles after |
|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Float64 | 678337544 | 677137200 | 0.936 | 0.940 | 1.59 | 1.59 | 5.16 | 5.26 | 0.0042 | 0.0042 | 5 | 5 |
| Float32 | 678337544 | 677137200 | 0.943 | 0.937 | 1.68 | 1.75 | 5.75 | 5.80 | 0.0041 | 0.0041 | 5 | 5 |
| ComplexF32 | 678337544 | 677137200 | 0.939 | 0.937 | 2.46 | 2.57 | 13.19 | 13.26 | 0.0067 | 0.0067 | 5 | 5 |
| ComplexF64 | 678337544 | 677137200 | 0.940 | 0.936 | 2.40 | 2.42 | 12.08 | 12.03 | 0.0068 | 0.0068 | 5 | 5 |

### Limits of the route fields

- The trees hold no order in a range and no threshold of the copy. The
  times of the routes that the fields select are not part of this section.
- The least of six processes does not resolve 2% of one cell with one
  caller: a cell has levels 4 to 9% apart, and the share of the processes
  on the lower level differs between runs of one image. Whether that share
  differs between the trees at one environment was not measured. No build
  with padding (`bench/placement.jl`) and no second build of the tree
  after was measured.
- The two trees run from different working directories, and the tree
  before has its image at another path than a build in place.
- In the data of `tiles` and `tiles2` the environments differ: the tree
  before ran with a depot of its own and the depot of the user in
  `JULIA_DEPOT_PATH`, `tiles` with the depot of the user alone and `tiles2`
  with another depot of its own, so the lengths of the variable differ
  between the trees.
- The first calls were timed at order 128; the time to build the image was
  not measured.

### Reproduction of the route fields

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/route_fields_run.sh OUT BEFORE DEPOT "1 2 3" ""
sh bench/results/2026-12-24_xeon_caller_remedies/route_fields_run.sh OUT BEFORE DEPOT "4 5 6" ""
sh bench/results/2026-12-24_xeon_caller_remedies/route_fields_run.sh OUT BEFORE DEPOT "" "1 2"
python3 bench/results/2026-12-24_xeon_caller_remedies/route_fields_summarize.py OUT before after \
    route_fields_guard "herk ComplexF32 (128 LN|64 UN|96 UC)"
python3 bench/results/2026-12-24_xeon_caller_remedies/route_fields_summarize.py OUT before after
```

`route_fields_run.sh` runs in the root of the tree after, with a checkout
BEFORE of `075dd1ef` that holds the scripts of this section and a depot
DEPOT that holds its image. The data files of this section are
`route_fields_guard_<tree>_p<process>.csv`,
`route_fields_first_call_<tree>.csv` and `route_fields.log`, and the
outputs of the two summary commands, `route_fields_cells_summary.txt` and
`route_fields_summary.txt`. The files of the levels are
`route_fields_modes_<tree>_p<process>.csv` for the trees `before`, `tiles`
and `tiles2`, with the summaries `route_fields_modes_summary.txt`
(`before tiles`), `route_fields_modes_summary2.txt` (`before tiles2`) and
`route_fields_modes_summary_builds.txt` (`tiles tiles2`), each with the
prefix `route_fields_modes` and the three cells as arguments, and
`route_fields_env_<tree>_p<process>.csv` with `route_fields_env_summary.txt`
(`before tiles`, prefix `route_fields_env`): the processes 1 to 6 have the
unused variable of 0, 100, 1000, 2000, 3000 and 4000 bytes, and the
processes 7 and 8 of `tiles` run without `JULIA_DEPOT_PATH`. The summary
of the two runs of the tree before, `route_fields_modes_summary_runs.txt`
(`before again`, prefix `route_fields_modes`), reads copies of the files
of the tree before of this section with the label `again`. The files of
the third table of the levels are `route_fields_pad_<tree>_p<process>.csv`
and `route_fields_pad.log` with `route_fields_pad_summary.txt`
(`before after`, prefix `route_fields_pad`, cells `.`): for the process
`i`, `route_fields_run.sh` ran with a directory of its own as OUT, the
process `i`, no replicate, the filter
`herk ComplexF32 (64|96|128) |syr2k ComplexF32 (64|96|128) |gemmt ComplexF32 64 `
and an exported variable `PAD` of the length `i` of the list, and the
files have `pad` in place of `guard` in their names. The image of the tree
before built in place is in `route_fields_image_before.csv`, the lines of
the image and the load of eight processes of that build.

## Left `trmm!` under the `:avx512` profile

Three changes of the left `trmm!` with the tiles of `:avx512` on x86-64.
None changes a bit of a result.

- `d10e7d41`: the entry `left` of Float64 in the block rules of `:avx512`
  is `PackedBlocks(0, 512, 1, 768:1000)`. A left product of Float64 whose
  rows and columns both lie in 768 to 1000 takes its columns in two equal
  blocks in the packed driver.
- `464ca051`: a complex left product with a workspace packs from smaller
  sizes when the packed tile of its `BySize` is the first of `:avx512`
  (`TRMM_LEFT_TILE_PACK`). With `m` rows and `n` columns of `B`, a product
  with `op(A)` transposed or conjugated packs from order 192 for ComplexF32
  and 512 for ComplexF64 when `4n >= m`, and for ComplexF64 from order 480
  when `n >= m`; a product with `op(A) = A` packs from order 960 when
  `4n >= m`, also under `Fast` with the profile, which ran the default tile
  there. `trtri!`, `potri!` and the split congruence, whose left products
  all have `op(A) = A`, size them by that flag.
- `f384f56f`: `Fast` with a profile that holds the first unpacked tile of
  `:avx512` under another label, as a measured profile does, runs a complex
  left product with `op(A) = A` on the default tile from order 32 for
  ComplexF64 and 96 for ComplexF32, as `Fast(gemm_profile(T, :avx512))`
  does.

This section holds the measurements that fitted the rules on the tree
`0a7a71dc` (`before`) and the comparison of that tree with the tree of the
three changes (`after`). The trees after were timed before the callers
with one flag of `op(A)` sized their products by it; the times and queries
of that change are in
[Callers with one flag](#callers-with-one-flag-of-left-trmm). The policy is in
[Fast](../../../doc/src/fast_policy.md) and in
[the design](../../../doc/design.md#10-profiles-and-setup-time-tuning).

Results:

- Column blocks of Float64. With blocks of at most 512 columns the
  products of orders 768, 960 and 1000 take 0.87 to 0.91 of the time with
  one block with 8 callers, in every process, and 0.90 to 0.93 with 16
  callers at orders 960 and 1000. With one caller they take 0.96 to 1.03
  in single processes and 0.97 to 1.01 by the least of the processes
  ([table](#column-blocks-of-left-trmm)).
- At order 1024 the same blocks take 0.87 to 0.91 with 8 callers, and the
  transposed upper product, which `Fast` packs, 1.02 with one caller by the
  least of six processes for 0.89 to 0.90 with 8. A case may lose more
  than 2% with one caller only where it gains 10% with 8 in every process,
  so the range ends at 1000, the last measured order below. At orders 1536
  and 2048 and for 512 × 1024 and 1000 × 2000 the blocks take 0.79 to 0.91
  with 8 callers and at most 1.02 with one in a single process. A rule
  holds one range of orders, and a range that reaches these shapes holds
  order 1024.
- Column blocks of the other types. For Float32 the blocks of 512 columns
  take 0.90 to 0.95 with 8 callers at orders 960 and 1000, 0.94 to 0.99 at
  768, where a process gains less than 2%, and the transposed upper product
  takes 1.08 with one caller from order 1024. Two measured orders pass, and
  an entry needs three. For ComplexF64 the conjugated upper product takes
  1.03 with one caller at orders 768 and 1000, and the products with
  `op(A) = A` were not measured with blocks of 512; for ComplexF32 no
  order has every flag measured. These types have no rule.
- Packing of complex products. On the shapes that the rule packs, the
  packed driver of the profile took, in the fit, 0.43 to 0.91 of the
  unpacked time with 8 callers for ComplexF64 with `op(A)` transposed or
  conjugated (0.48 to 0.82 with one caller, 0.50 to 0.65 with 16) and 0.59
  to 0.90 for ComplexF32 (0.54 to 0.88, and 0.73 to 0.93). With
  `op(A) = A` from order 960 it took 0.35 to 0.86 of the time of the
  default tile for ComplexF64 (0.49 to 0.78, and 0.72 to 0.90) and 0.66 to
  0.82 for ComplexF32 (0.68 to 0.81, and 0.79 to 0.89).
- The trees agree with the fit. `Fast` with the profile takes, after over
  before with 8 callers, 0.47 to 0.91 for ComplexF64 and 0.60 to 0.94 for
  ComplexF32 on the packed shapes with `op(A)` transposed or conjugated,
  and 0.76 to 0.87 and 0.77 to 0.82 on those with `op(A) = A`, at orders
  960, 1000 and 1024 with as many columns as rows and with a quarter as
  many, and at 1000 × 4000, in both processes
  ([table](#complex-products-that-pack-by-the-tile)). The time over that
  of MKL with 8 callers falls from 1.30 to 3.01 to 1.05 to 1.50 for
  ComplexF64 and from 1.34 to 2.25 to 1.05 to 1.68 for ComplexF32.
- The shapes that the rule leaves unpacked for ComplexF64 took, packed over
  unpacked with 8 callers, 0.61 to 1.06 in the fit: the conjugated upper
  product 1.02 and 1.06 at 320 × 320, 1.06 at 320 × 80, 1.01 to 1.02 at
  192 × 48 and 1.00 at 480 × 120, and the product with `op(A) = A` 0.91
  and 0.97 of the default tile at 768 × 768. The orders of the rule are
  measured orders.
- The tile of `Fast` with a measured profile. Before, `Fast` with the
  profile of the table under the label `:measured` took 1.03 to 1.25 times
  the time of `Fast` with the profile of the table for ComplexF64 at
  orders 32 to 960 and 1.01 to 1.17 times for ComplexF32 at orders 96 to
  960. After, the ratio is 0.98 to 1.04 with 8 callers and 0.95 to 1.06
  with one, without a workspace argument and with one
  ([table](#tile-of-fast-with-a-measured-profile)).
- The outputs are equal in both trees in every cell of the modes `routes`,
  `packs` and `tile`. The workspace bytes are equal in every cell whose
  shape packs with no flag of `op(A)`. The query has no flag of `op(A)`,
  so a product with `op(A) = A` at a shape that packs with the transposed
  form takes the packed bytes and runs the route of the tree before: the
  complex left products of orders 256 to 512 of the grid, 512 for
  ComplexF64.
- Over the cells whose route is the same in both trees, 106 per variant
  with the profile and caller count and 120 of `Fast()`, the geometric
  mean of after over before is 1.000 to 1.002 by the least of four
  processes ([table](#routes-of-both-sides)). 28 of these cells are above
  1.03, 21 with one caller, and 6 of the 132 unpacked cells of the mode
  `packs` by the least of two.
- These cells were timed again in six processes per tree, before and after
  alternating, 126 cells of the mode `routes` and 24 of `packs`. By the
  least of six, 20 are above 1.02 and 13 above 1.03
  ([cells](#cells-above-102-of-left-trmm)). In 10 of the 20 the ratio of
  the medians is 0.95 to 1.02: the tree before has a process on a lower
  level that no process of the tree after reached.
- The right product of ComplexF64 with `op(A) = A` of order 64 takes 14.4
  to 14.8 µs after and 14.0 to 14.5 µs before with one caller, 1.02 to
  1.03 by the least and by the median, with every variant and with 8
  callers as well; in the images built in place it takes 1.03 to 1.04 by
  the least of four processes, and at order 128 1.01 with 8 callers. The
  transposed right product of the same orders, which passes the same
  entry, takes 0.98 to 1.02. The changes hold no line of the right
  kernels. The cause was not measured.
- The left product of ComplexF32 with `op(A) = A` of 512 × 512 under
  `BySize` takes 1.04 with one caller by the least and by the median, and
  1.00 with 8 callers. It runs the unpacked tile in both trees, after with
  the workspace of the query.
- Right products of Float32 with `op(A) = A`, which no change of this
  section touches, were timed on the tree after with the unpacked route
  and with the packed driver of the profile at four placements of the
  operands ([table](#right-products-of-float32)). At 500 × 500 the packed
  driver takes 0.69 to 0.83 of the unpacked time with 8 callers and 0.69
  to 0.79 with one, at every placement and in both processes. At
  512 × 512 it takes 0.69 to 1.33 with 8 callers by the placement and the
  process, and at orders 544 to 640 a placement gains less than 2% with 8
  callers. From order 704 the squares take 0.29 to 0.96 with 8 callers
  and 0.33 to 0.95 with one. With 256 rows the packed driver takes up to
  1.53 times the unpacked time at orders 448 to 640. No rule entered:
  these products pack from order 1024 as before (`TRMM_RIGHT_PACK`).
- The package image has 677,137,200 bytes before and 677,660,744 after,
  both built in place, 523,544 bytes or 0.08% more. The load takes 0.934
  to 0.949 s before and 0.937 to 0.967 s after. The first calls of `trmm!`
  of one element type with `Fast()` take 1.23 and 1.28 s in total over the
  four types before and 1.29 and 1.23 s after, and those with `Fast` and
  the profile, whose tiles are not in the image, 59.2 s in both trees
  ([table](#image-load-and-first-calls-of-left-trmm)).

### Method of left TRMM

`trmm_fit.jl` times `trmm!` with `alpha = 0.7` for one element type in one
process: one caller and 8 pinned callers, or 16 callers in a process with
16 threads, 12 rounds, in two passes of opposite variant order with new
operands. The time of a cell in a process is the least over the passes of
the time of the slowest caller; a digest of one output and the workspace
bytes are recorded with it. MKL runs in the same process. A flag string
names the side, the triangle, `op(A)` and the diagonal of a call.

- Mode `blocks` (real types): the packed driver of the profile with its
  one column block and with equal blocks of at most 192, 256, 384 and 512
  columns, as a rule `PackedBlocks(0, columns, 1, orders)` gives them, at
  the squares of orders 480 to 2048 and at 512 × 1024 and 1000 × 2000.
- Mode `left` (complex types): the unpacked route of the profile's
  `BySize`, the packed driver with the same column blocks, and for
  `op(A) = A` also the default tile; `op(A)` transposed or conjugated at
  orders 192 to 1024 with as many columns as rows, a quarter and four
  times as many, and `op(A) = A` at orders 768 to 2048.
- Mode `tile` (complex types): `Fast()`, `Fast` with the profile of the
  table and `Fast` with the same profile under the label `:measured`,
  without a workspace argument, and the last also with one, for
  `op(A) = A` at orders 32 to 960.
- Mode `packs` (complex types): `Fast` with the profile and the profile's
  `BySize`, each with a workspace of the size of its query, at orders and
  shapes on both sides of the rule.
- Mode `routes`: `Fast()`, `Fast` with the profile and the profile's
  `BySize`, each with a workspace, for five flag strings of both sides at
  orders 64, 128, 256, 384, 512 and 1024.

- Mode `right` (Float32): the unpacked route of the profile's `BySize`
  and the packed driver of the profile for right products with
  `op(A) = A`, lower and upper, at orders 384 to 1000 with as many rows as
  the order, and lower with 256 and 384 rows, at the four placements of
  the operands that the head of `trmm_fit.jl` lists; the default algorithm
  and MKL at the first placement.

The fit ran the modes `blocks` and `left` on the tree before in two
processes per type with 8 threads and one with 16, and four more of
Float64, two at orders 1000 and 1024 and two at order 1024. A rule entered
the tables for a range of orders when, in every process, every measured
case gained at least 2% with 8 callers and the cases the rule was made for
at least 5%; when no case was more than 2% slower with one caller by the
least of the processes, or up to 5% where the same case gains 10% with 8
callers; and when both ends of the range are measured orders.

The comparison of the trees ran the mode `routes` in four processes per
tree and the modes `packs` and `tile` in two, every process with the same
environment variables. The tree after is in place and the tree before ran
from the same directory before the changes, so the images of both were
built in place. `trmm_first_call.jl` runs in a process of its own for each
type, twice per tree. It records the bytes of the loaded package image and
the load time, and times the first call of `trmm!` for both sides, both
triangles and every flag of `op(A)` at orders 128 and 320, with a
workspace, without one and on views, with `Fast()` and then with `Fast`
and the profile.

### Column blocks of left TRMM

Float64: the time with equal column blocks of at most 512 columns over the
time with one block, per process, and for one caller also by the least
over the processes. The rule holds the shapes of orders 768 to 1000.

| Shape | Flags | 8 callers | One caller | One caller, by the least | 16 callers |
|:--|:--|:--|:--|--:|:--|
| 512 × 1024 | `LLNN` | 0.831, 0.843 | 1.002, 0.997 | 1.002 | – |
| 512 × 1024 | `LUTU` | 0.849, 0.846 | 0.990, 1.019 | 0.992 | – |
| 768 × 768 | `LLNN` | 0.870, 0.894 | 0.965, 1.013 | 0.969 | – |
| 768 × 768 | `LUTU` | 0.907, 0.911 | 1.013, 1.010 | 1.010 | – |
| 960 × 960 | `LLNN` | 0.902, 0.893 | 0.989, 0.987 | 0.988 | 0.928 |
| 960 × 960 | `LLTN` | 0.897, 0.889 | 0.971, 0.994 | 0.971 | 0.903 |
| 960 × 960 | `LUNN` | 0.892, 0.898 | 0.987, 0.969 | 0.987 | 0.912 |
| 960 × 960 | `LUTU` | 0.907, 0.898 | 0.973, 0.974 | 0.974 | 0.906 |
| 1000 × 1000 | `LLNN` | 0.891, 0.900, 0.893, 0.899 | 0.957, 0.990, 1.000, 0.995 | 1.000 | 0.910 |
| 1000 × 1000 | `LLTN` | 0.893, 0.890, 0.881, 0.896 | 0.985, 1.020, 0.989, 0.987 | 1.003 | 0.915 |
| 1000 × 1000 | `LUNN` | 0.901, 0.884, 0.893, 0.882 | 0.987, 0.960, 0.988, 0.965 | 0.988 | 0.905 |
| 1000 × 1000 | `LUTU` | 0.905, 0.902, 0.901, 0.908 | 0.991, 1.022, 1.029, 1.000 | 1.004 | 0.910 |
| 1000 × 2000 | `LLNN` | 0.800, 0.794 | 0.954, 0.939 | 0.954 | – |
| 1000 × 2000 | `LUTU` | 0.800, 0.813 | 0.978, 0.957 | 0.957 | – |
| 1024 × 1024 | `LLNN` | 0.883, 0.901, 0.891, 0.895, 0.909, 0.896 | 0.977, 0.983, 1.019, 1.020, 0.999, 1.011 | 0.996 | 0.981 |
| 1024 × 1024 | `LLTN` | 0.898, 0.870, 0.870, 0.877, 0.874, 0.875 | 0.991, 1.021, 1.035, 1.026, 1.005, 1.016 | 1.014 | 0.973 |
| 1024 × 1024 | `LUNN` | 0.888, 0.881, 0.883, 0.877, 0.894, 0.884 | 1.028, 1.037, 1.026, 1.018, 0.977, 0.997 | 0.996 | 0.967 |
| 1024 × 1024 | `LUTU` | 0.902, 0.894, 0.901, 0.891, 0.904, 0.897 | 1.025, 1.011, 1.058, 1.021, 1.001, 1.045 | 1.021 | 0.982 |
| 1536 × 1536 | `LLNN` | 0.878, 0.876 | 0.990, 0.978 | 0.990 | – |
| 1536 × 1536 | `LUTU` | 0.884, 0.880 | 1.013, 0.981 | 1.004 | – |
| 2048 × 2048 | `LLNN` | 0.895, 0.891 | 0.947, 0.953 | 0.947 | – |
| 2048 × 2048 | `LUTU` | 0.913, 0.907 | 1.012, 0.950 | 0.972 | – |

A second measurement of the range with `trmm_check.jl` on the tree after,
at flags, orders and rectangles that the fit did not hold: the time of
`Fast` with the profile of the table over that of `Fast` with the same
profile without the block rule. The processes 1 and 2 are of the mode
`blocks` (12 rounds in each of two passes) and the processes 3 and 4 of the
mode `blocks768` (20 rounds). Each process also timed a rule of the same
blocks over orders 640 to 1024, which runs the same route inside the range
of the table: the last column takes the least of both samples of that
route over the least of the one sample without the rule.

| Shape | Flags | Processes | 8 callers | One caller | One caller, by the least | One caller, by the least of both samples |
|:--|:--|:--|:--|:--|--:|--:|
| 768 × 768 | `LLNN` | 1, 2 | 0.885, 0.907 | 0.969, 0.998 | 0.998 | 0.971 |
| 768 × 768 | `LLTN` | 1, 2, 3, 4 | 0.894, 0.898, 0.908, 0.902 | 0.966, 0.994, 0.977, 0.983 | 0.989 | 0.974 |
| 768 × 768 | `LUNN` | 1, 2 | 0.895, 0.884 | 0.958, 0.982 | 0.960 | 0.939 |
| 768 × 768 | `LUTU` | 1, 2, 3, 4 | 0.913, 0.904, 0.922, 0.912 | 1.028, 1.003, 1.001, 1.011 | 1.021 | 0.996 |
| 768 × 1000 | `LLNN` | 1, 2 | 0.862, 0.871 | 0.947, 0.999 | 0.999 | 0.999 |
| 768 × 1000 | `LUTU` | 1, 2 | 0.857, 0.865 | 1.007, 1.028 | 1.028 | 1.012 |
| 800 × 800 | `LUTU` | 3, 4 | 0.864, 0.861 | 1.007, 1.016 | 1.012 | 0.996 |
| 832 × 832 | `LUTU` | 3, 4 | 0.873, 0.878 | 0.967, 0.995 | 0.968 | 0.968 |
| 896 × 896 | `LLNN` | 1, 2 | 0.889, 0.877 | 0.946, 0.985 | 0.958 | 0.958 |
| 896 × 896 | `LLTN` | 1, 2 | 0.880, 0.888 | 0.987, 1.006 | 1.006 | 1.006 |
| 896 × 896 | `LUNN` | 1, 2 | 0.889, 0.894 | 0.967, 0.992 | 0.992 | 0.992 |
| 896 × 896 | `LUTU` | 1, 2 | 0.895, 0.882 | 1.003, 0.997 | 0.997 | 0.997 |
| 1000 × 768 | `LLNN` | 1, 2 | 0.901, 0.906 | 0.995, 0.957 | 0.966 | 0.956 |
| 1000 × 768 | `LUTU` | 1, 2 | 0.924, 0.921 | 1.017, 1.008 | 1.008 | 1.006 |
| 1000 × 1000 | `LLNN` | 1, 2 | 0.897, 0.890 | 0.986, 1.015 | 0.990 | 0.990 |
| 1000 × 1000 | `LLTN` | 1, 2 | 0.892, 0.892 | 1.032, 1.019 | 1.025 | 0.998 |
| 1000 × 1000 | `LUNN` | 1, 2, 3, 4 | 0.889, 0.890, 0.885, 0.892 | 1.031, 1.029, 1.027, 0.992 | 1.029 | 0.999 |
| 1000 × 1000 | `LUTU` | 1, 2, 3, 4 | 0.901, 0.894, 0.903, 0.911 | 1.035, 1.020, 1.018, 0.974 | 0.999 | 0.999 |

Every cell takes 0.86 to 0.92 of the time with 8 callers in every process.
With one caller four cells are above 1.02 by the least of the sample of
the table (768 × 768 `LUTU` 1.021, 768 × 1000 `LUTU` 1.028, 1000 × 1000
`LLTN` 1.025 and `LUNN` 1.029) and none by the least of both samples
(0.94 to 1.012); the four processes of the fit give 0.988 to 1.004 for the
squares of 1000. In the same processes order 704, below the range, took
0.89 to 0.92 of the time with 8 callers under the rule over orders 640 to
1024 and 0.96 to 0.98 with one caller by the least, for four flags, and
order 1024 took 0.87 to 0.91 with 8 callers and 1.034 (`LLNN`), 1.010
(`LLTN`), 0.965 (`LUNN`) and 1.029 (`LUTU`) with one caller.

### Complex products that pack by the tile

`Fast` with the profile `:avx512`, with a workspace: the time before per
process, the time after over the time before per process, and the time
over that of MKL in the same process with 8 callers. The column Packs
states whether the rule packs the shape in the tree after. The rows of
the profile's `BySize`, which ran the unpacked tile of the profile for
`op(A) = A` before, and the fit of the mode `left` are in the data
(`trmm_packs_summary_<type>.txt`, `trmm_left_summary_<type>.txt`).

#### ComplexF64 products

| Shape | Flags | Variant | Packs | Before, 8 callers (ms) | After / before, 8 callers | After / before, one caller | × MKL before, 8 callers | × MKL after, 8 callers |
|:--|:--|:--|:--|:--|:--|:--|:--|:--|
| 128 × 128 | `LLTN` | `Fast` with the profile | no | 0.168, 0.168 | 1.005, 1.002 | 1.004, 1.007 | 1.60, 1.58 | 1.60, 1.60 |
| 128 × 128 | `LUCU` | `Fast` with the profile | no | 0.175, 0.174 | 1.001, 1.013 | 1.006, 1.049 | 1.61, 1.58 | 1.64, 1.60 |
| 192 × 48 | `LLTN` | `Fast` with the profile | no | 0.130, 0.130 | 1.001, 1.001 | 1.061, 0.997 | 1.50, 1.49 | 1.50, 1.48 |
| 192 × 48 | `LUCU` | `Fast` with the profile | no | 0.133, 0.133 | 1.002, 1.001 | 0.951, 0.949 | 1.49, 1.49 | 1.49, 1.50 |
| 192 × 192 | `LLTN` | `Fast` with the profile | no | 0.521, 0.523 | 1.008, 1.000 | 0.951, 0.997 | 1.39, 1.39 | 1.41, 1.39 |
| 192 × 192 | `LUCU` | `Fast` with the profile | no | 0.538, 0.541 | 1.012, 1.001 | 0.986, 1.054 | 1.40, 1.40 | 1.41, 1.40 |
| 240 × 240 | `LLTN` | `Fast` with the profile | no | 1.028, 1.026 | 1.000, 0.992 | 0.991, 1.004 | 1.36, 1.31 | 1.34, 1.33 |
| 240 × 240 | `LUCU` | `Fast` with the profile | no | 1.068, 1.078 | 1.005, 0.988 | 1.017, 0.989 | 1.38, 1.36 | 1.35, 1.35 |
| 320 × 320 | `LLTN` | `Fast` with the profile | no | 2.773, 2.737 | 0.985, 1.006 | 0.998, 0.998 | 1.28, 1.26 | 1.29, 1.28 |
| 320 × 320 | `LUCU` | `Fast` with the profile | no | 2.900, 2.874 | 0.993, 1.004 | 0.984, 1.005 | 1.34, 1.33 | 1.34, 1.34 |
| 480 × 120 | `LLTN` | `Fast` with the profile | no | 1.973, 1.987 | 1.006, 0.993 | 0.949, 1.045 | 1.20, 1.19 | 1.19, 1.18 |
| 480 × 120 | `LUCU` | `Fast` with the profile | no | 2.047, 2.069 | 1.017, 1.000 | 1.079, 1.000 | 1.20, 1.21 | 1.22, 1.22 |
| 480 × 480 | `LLTN` | `Fast` with the profile | yes | 12.864, 12.843 | 0.676, 0.684 | 0.769, 0.815 | 1.97, 1.97 | 1.33, 1.34 |
| 480 × 480 | `LUCU` | `Fast` with the profile | yes | 15.010, 15.050 | 0.619, 0.633 | 0.750, 0.763 | 2.27, 2.31 | 1.42, 1.47 |
| 500 × 500 | `LLTN` | `Fast` with the profile | yes | 15.014, 14.945 | 0.663, 0.667 | 0.742, 0.787 | 2.03, 1.99 | 1.33, 1.35 |
| 500 × 500 | `LUCU` | `Fast` with the profile | yes | 17.384, 17.247 | 0.618, 0.630 | 0.755, 0.784 | 2.32, 2.33 | 1.45, 1.45 |
| 512 × 128 | `LLTN` | `Fast` with the profile | yes | 2.733, 2.718 | 0.817, 0.831 | 0.787, 0.791 | 1.31, 1.31 | 1.07, 1.10 |
| 512 × 128 | `LUCU` | `Fast` with the profile | yes | 2.799, 2.774 | 0.895, 0.911 | 0.887, 0.853 | 1.32, 1.30 | 1.19, 1.20 |
| 512 × 512 | `LLTN` | `Fast` with the profile | yes | 16.551, 16.540 | 0.652, 0.656 | 0.698, 0.729 | 2.03, 2.02 | 1.32, 1.33 |
| 512 × 512 | `LUCU` | `Fast` with the profile | yes | 18.667, 18.816 | 0.611, 0.608 | 0.714, 0.734 | 2.29, 2.30 | 1.40, 1.41 |
| 768 × 768 | `LLTN` | `Fast` with the profile | yes | 64.898, 61.837 | 0.530, 0.557 | 0.668, 0.704 | 2.52, 2.37 | 1.33, 1.31 |
| 768 × 768 | `LUCU` | `Fast` with the profile | yes | 69.338, 68.535 | 0.518, 0.516 | 0.669, 0.713 | 2.70, 2.64 | 1.40, 1.37 |
| 1000 × 250 | `LLTN` | `Fast` with the profile | yes | 26.584, 26.632 | 0.579, 0.582 | 0.699, 0.730 | 1.88, 1.87 | 1.08, 1.09 |
| 1000 × 250 | `LUCU` | `Fast` with the profile | yes | 29.937, 29.958 | 0.556, 0.560 | 0.728, 0.748 | 2.10, 2.07 | 1.15, 1.14 |
| 1000 × 1000 | `LLTN` | `Fast` with the profile | yes | 142.503, 142.431 | 0.501, 0.497 | 0.671, 0.682 | 2.69, 2.69 | 1.35, 1.33 |
| 1000 × 1000 | `LUCU` | `Fast` with the profile | yes | 157.475, 158.814 | 0.472, 0.466 | 0.600, 0.578 | 2.98, 3.01 | 1.40, 1.39 |
| 1000 × 4000 | `LLTN` | `Fast` with the profile | yes | 611.345, 610.826 | 0.488, 0.489 | 0.585, 0.578 | 2.99, 2.98 | 1.45, 1.44 |
| 512 × 512 | `LLNN` | `Fast` with the profile | no | 11.598, 11.739 | 1.008, 0.969 | 0.933, 0.997 | 1.40, 1.41 | 1.41, 1.36 |
| 768 × 192 | `LLNN` | `Fast` with the profile | no | 9.139, 9.157 | 0.990, 0.988 | 1.099, 0.979 | 1.22, 1.21 | 1.20, 1.20 |
| 768 × 768 | `LLNN` | `Fast` with the profile | no | 37.541, 37.152 | 0.999, 0.998 | 1.020, 0.995 | 1.43, 1.41 | 1.44, 1.41 |
| 768 × 768 | `LUNN` | `Fast` with the profile | no | 36.088, 36.160 | 1.038, 1.004 | 0.995, 0.992 | 1.36, 1.37 | 1.43, 1.38 |
| 960 × 240 | `LLNN` | `Fast` with the profile | yes | 18.142, 18.035 | 0.796, 0.800 | 0.721, 0.757 | 1.32, 1.31 | 1.05, 1.06 |
| 960 × 960 | `LLNN` | `Fast` with the profile | yes | 76.978, 77.132 | 0.854, 0.851 | 0.782, 0.775 | 1.61, 1.63 | 1.37, 1.38 |
| 960 × 960 | `LUNN` | `Fast` with the profile | yes | 78.275, 76.927 | 0.817, 0.826 | 0.760, 0.773 | 1.62, 1.62 | 1.34, 1.33 |
| 1000 × 250 | `LLNN` | `Fast` with the profile | yes | 20.057, 20.285 | 0.802, 0.789 | 0.736, 0.738 | 1.35, 1.37 | 1.08, 1.07 |
| 1000 × 1000 | `LLNN` | `Fast` with the profile | yes | 85.659, 85.578 | 0.855, 0.859 | 0.773, 0.757 | 1.62, 1.61 | 1.37, 1.36 |
| 1000 × 1000 | `LUNN` | `Fast` with the profile | yes | 86.058, 85.238 | 0.838, 0.839 | 0.772, 0.753 | 1.61, 1.61 | 1.36, 1.33 |
| 1000 × 4000 | `LLNN` | `Fast` with the profile | yes | 351.710, 352.401 | 0.873, 0.871 | 0.748, 0.751 | 1.71, 1.72 | 1.50, 1.48 |
| 1024 × 256 | `LLNN` | `Fast` with the profile | yes | 22.611, 23.045 | 0.776, 0.758 | 0.698, 0.764 | 1.37, 1.39 | 1.06, 1.05 |
| 1024 × 1024 | `LLNN` | `Fast` with the profile | yes | 95.330, 95.741 | 0.811, 0.805 | 0.767, 0.742 | 1.63, 1.64 | 1.30, 1.31 |
| 1024 × 1024 | `LUNN` | `Fast` with the profile | yes | 93.549, 96.034 | 0.810, 0.783 | 0.717, 0.736 | 1.61, 1.64 | 1.29, 1.28 |

#### ComplexF32 products

| Shape | Flags | Variant | Packs | Before, 8 callers (ms) | After / before, 8 callers | After / before, one caller | × MKL before, 8 callers | × MKL after, 8 callers |
|:--|:--|:--|:--|:--|:--|:--|:--|:--|
| 128 × 128 | `LLTN` | `Fast` with the profile | no | 0.123, 0.123 | 1.001, 0.998 | 1.001, 1.008 | 1.95, 1.96 | 1.96, 1.96 |
| 128 × 128 | `LUCU` | `Fast` with the profile | no | 0.133, 0.132 | 0.999, 1.000 | 0.977, 1.023 | 1.92, 1.92 | 1.92, 1.92 |
| 192 × 48 | `LLTN` | `Fast` with the profile | yes | 0.092, 0.092 | 0.800, 0.799 | 0.787, 0.799 | 1.78, 1.78 | 1.42, 1.42 |
| 192 × 48 | `LUCU` | `Fast` with the profile | yes | 0.097, 0.097 | 0.939, 0.878 | 0.946, 0.904 | 1.79, 1.79 | 1.68, 1.58 |
| 192 × 192 | `LLTN` | `Fast` with the profile | yes | 0.364, 0.363 | 0.699, 0.701 | 0.693, 0.698 | 1.87, 1.87 | 1.31, 1.31 |
| 192 × 192 | `LUCU` | `Fast` with the profile | yes | 0.385, 0.385 | 0.748, 0.734 | 0.731, 0.738 | 1.85, 1.84 | 1.38, 1.35 |
| 240 × 240 | `LLTN` | `Fast` with the profile | yes | 0.682, 0.682 | 0.677, 0.676 | 0.689, 0.667 | 1.81, 1.81 | 1.23, 1.22 |
| 240 × 240 | `LUCU` | `Fast` with the profile | yes | 0.714, 0.715 | 0.730, 0.719 | 0.720, 0.714 | 1.79, 1.80 | 1.31, 1.29 |
| 320 × 320 | `LLTN` | `Fast` with the profile | yes | 1.573, 1.575 | 0.674, 0.673 | 0.632, 0.665 | 1.78, 1.78 | 1.21, 1.20 |
| 320 × 320 | `LUCU` | `Fast` with the profile | yes | 1.640, 1.635 | 0.794, 0.799 | 0.743, 0.726 | 1.76, 1.75 | 1.39, 1.41 |
| 480 × 120 | `LLTN` | `Fast` with the profile | yes | 1.247, 1.247 | 0.722, 0.715 | 0.638, 0.681 | 1.79, 1.80 | 1.30, 1.29 |
| 480 × 120 | `LUCU` | `Fast` with the profile | yes | 1.292, 1.290 | 0.866, 0.862 | 0.797, 0.796 | 1.75, 1.75 | 1.52, 1.52 |
| 480 × 480 | `LLTN` | `Fast` with the profile | yes | 5.087, 5.258 | 0.760, 0.732 | 0.639, 0.664 | 1.71, 1.76 | 1.29, 1.28 |
| 480 × 480 | `LUCU` | `Fast` with the profile | yes | 5.350, 5.443 | 0.800, 0.783 | 0.702, 0.706 | 1.72, 1.76 | 1.37, 1.37 |
| 500 × 500 | `LLTN` | `Fast` with the profile | yes | 6.079, 6.104 | 0.730, 0.724 | 0.627, 0.616 | 1.76, 1.77 | 1.29, 1.27 |
| 500 × 500 | `LUCU` | `Fast` with the profile | yes | 6.479, 6.494 | 0.774, 0.772 | 0.679, 0.664 | 1.82, 1.82 | 1.39, 1.40 |
| 512 × 128 | `LLTN` | `Fast` with the profile | yes | 1.596, 1.576 | 0.686, 0.689 | 0.629, 0.652 | 1.85, 1.84 | 1.27, 1.26 |
| 512 × 128 | `LUCU` | `Fast` with the profile | yes | 1.622, 1.637 | 0.835, 0.825 | 0.767, 0.766 | 1.82, 1.83 | 1.52, 1.51 |
| 512 × 512 | `LLTN` | `Fast` with the profile | yes | 6.515, 6.552 | 0.745, 0.739 | 0.625, 0.643 | 1.73, 1.77 | 1.31, 1.31 |
| 512 × 512 | `LUCU` | `Fast` with the profile | yes | 7.146, 7.120 | 0.747, 0.750 | 0.682, 0.659 | 1.87, 1.87 | 1.38, 1.37 |
| 768 × 768 | `LLTN` | `Fast` with the profile | yes | 22.763, 22.722 | 0.681, 0.683 | 0.636, 0.639 | 1.84, 1.84 | 1.26, 1.26 |
| 768 × 768 | `LUCU` | `Fast` with the profile | yes | 24.518, 24.637 | 0.684, 0.678 | 0.650, 0.647 | 1.94, 1.97 | 1.33, 1.32 |
| 1000 × 250 | `LLTN` | `Fast` with the profile | yes | 10.808, 10.836 | 0.702, 0.696 | 0.615, 0.607 | 1.64, 1.63 | 1.15, 1.14 |
| 1000 × 250 | `LUCU` | `Fast` with the profile | yes | 11.434, 11.397 | 0.767, 0.771 | 0.701, 0.673 | 1.68, 1.68 | 1.30, 1.29 |
| 1000 × 1000 | `LLTN` | `Fast` with the profile | yes | 47.495, 47.615 | 0.693, 0.690 | 0.627, 0.649 | 1.84, 1.84 | 1.28, 1.28 |
| 1000 × 1000 | `LUCU` | `Fast` with the profile | yes | 58.387, 58.432 | 0.601, 0.601 | 0.665, 0.645 | 2.25, 2.24 | 1.34, 1.35 |
| 1000 × 4000 | `LLTN` | `Fast` with the profile | yes | 200.573, 200.840 | 0.690, 0.683 | 0.627, 0.597 | 2.01, 2.02 | 1.39, 1.37 |
| 512 × 512 | `LLNN` | `Fast` with the profile | no | 5.258, 5.420 | 1.005, 0.981 | 1.060, 0.988 | 1.36, 1.37 | 1.33, 1.36 |
| 768 × 192 | `LLNN` | `Fast` with the profile | no | 4.286, 4.279 | 1.003, 0.986 | 1.058, 1.008 | 1.28, 1.27 | 1.28, 1.24 |
| 768 × 768 | `LLNN` | `Fast` with the profile | no | 18.727, 19.105 | 1.012, 1.006 | 1.047, 0.994 | 1.49, 1.51 | 1.48, 1.51 |
| 768 × 768 | `LUNN` | `Fast` with the profile | no | 18.664, 19.048 | 0.996, 0.988 | 0.929, 1.013 | 1.50, 1.53 | 1.48, 1.50 |
| 960 × 240 | `LLNN` | `Fast` with the profile | yes | 8.485, 8.538 | 0.786, 0.783 | 0.760, 0.731 | 1.34, 1.35 | 1.05, 1.06 |
| 960 × 960 | `LLNN` | `Fast` with the profile | yes | 36.314, 37.280 | 0.824, 0.811 | 0.785, 0.766 | 1.55, 1.58 | 1.29, 1.29 |
| 960 × 960 | `LUNN` | `Fast` with the profile | yes | 36.350, 36.957 | 0.802, 0.789 | 0.752, 0.787 | 1.57, 1.60 | 1.27, 1.27 |
| 1000 × 250 | `LLNN` | `Fast` with the profile | yes | 9.783, 9.747 | 0.786, 0.784 | 0.786, 0.726 | 1.39, 1.38 | 1.09, 1.09 |
| 1000 × 1000 | `LLNN` | `Fast` with the profile | yes | 41.961, 41.457 | 0.808, 0.819 | 0.728, 0.755 | 1.60, 1.57 | 1.29, 1.30 |
| 1000 × 1000 | `LUNN` | `Fast` with the profile | yes | 41.538, 41.985 | 0.784, 0.768 | 0.785, 0.780 | 1.62, 1.62 | 1.25, 1.24 |
| 1000 × 4000 | `LLNN` | `Fast` with the profile | yes | 172.790, 174.060 | 0.820, 0.809 | 0.778, 0.726 | 1.71, 1.72 | 1.40, 1.40 |
| 1024 × 256 | `LLNN` | `Fast` with the profile | yes | 10.435, 10.564 | 0.786, 0.777 | 0.784, 0.776 | 1.36, 1.38 | 1.07, 1.07 |
| 1024 × 1024 | `LLNN` | `Fast` with the profile | yes | 44.900, 45.366 | 0.815, 0.806 | 0.755, 0.767 | 1.56, 1.59 | 1.28, 1.29 |
| 1024 × 1024 | `LUNN` | `Fast` with the profile | yes | 44.542, 44.381 | 0.793, 0.798 | 0.758, 0.739 | 1.58, 1.58 | 1.27, 1.26 |

### Tile of `Fast` with a measured profile

The time of `Fast` with the profile of the table under the label
`:measured` over that of `Fast` with the profile of the table, per
process, for left products with `op(A) = A`.

| Type | Flags | Order | Before, one caller | Before, 8 callers | After, one caller | After, 8 callers | After, with a workspace, 8 callers |
|:--|:--|--:|:--|:--|:--|:--|:--|
| ComplexF32 | `LLNN` | 32 | 1.005, 1.004 | 0.998, 0.999 | 1.004, 1.002 | 0.993, 0.993 | 0.997, 1.000 |
| ComplexF32 | `LLNN` | 64 | 1.010, 1.002 | 0.999, 0.999 | 1.007, 0.996 | 0.997, 0.996 | 1.002, 0.996 |
| ComplexF32 | `LLNN` | 96 | 1.050, 1.030 | 1.029, 1.033 | 1.004, 0.998 | 1.001, 1.000 | 1.001, 1.000 |
| ComplexF32 | `LLNN` | 128 | 1.063, 1.068 | 1.050, 1.046 | 1.003, 1.000 | 1.004, 1.005 | 1.001, 1.000 |
| ComplexF32 | `LLNN` | 240 | 1.094, 1.084 | 1.077, 1.082 | 0.977, 1.039 | 1.000, 0.999 | 0.997, 0.999 |
| ComplexF32 | `LLNN` | 256 | 1.139, 1.131 | 1.121, 1.123 | 0.998, 0.964 | 1.000, 0.994 | 1.000, 0.992 |
| ComplexF32 | `LLNN` | 320 | 1.164, 1.174 | 1.126, 1.127 | 0.958, 1.037 | 1.002, 0.998 | 0.994, 0.992 |
| ComplexF32 | `LLNN` | 480 | 1.130, 1.139 | 1.146, 1.123 | 0.999, 0.997 | 0.993, 1.000 | 0.999, 1.010 |
| ComplexF32 | `LLNN` | 512 | 1.133, 1.159 | 1.149, 1.158 | 1.056, 0.955 | 1.024, 0.982 | 1.010, 0.989 |
| ComplexF32 | `LLNN` | 960 | 1.111, 1.167 | 1.093, 1.112 | 0.976, 0.953 | 0.997, 1.008 | 1.003, 1.010 |
| ComplexF32 | `LUNN` | 32 | 0.998, 1.011 | 0.999, 1.003 | 0.999, 0.997 | 1.002, 1.001 | 1.010, 1.011 |
| ComplexF32 | `LUNN` | 64 | 1.007, 0.987 | 1.005, 1.002 | 1.001, 0.995 | 0.996, 1.000 | 1.001, 0.995 |
| ComplexF32 | `LUNN` | 96 | 1.027, 1.008 | 1.020, 1.018 | 1.004, 1.000 | 1.002, 0.999 | 0.999, 0.998 |
| ComplexF32 | `LUNN` | 128 | 1.056, 1.042 | 1.041, 1.037 | 0.990, 0.971 | 1.001, 0.998 | 0.994, 0.998 |
| ComplexF32 | `LUNN` | 240 | 1.103, 1.125 | 1.100, 1.096 | 1.044, 1.020 | 0.999, 1.001 | 0.998, 0.997 |
| ComplexF32 | `LUNN` | 256 | 1.115, 1.102 | 1.119, 1.115 | 0.976, 0.951 | 0.999, 1.003 | 0.998, 0.998 |
| ComplexF32 | `LUNN` | 320 | 1.161, 1.169 | 1.118, 1.127 | 1.006, 1.003 | 0.996, 1.002 | 0.997, 0.999 |
| ComplexF32 | `LUNN` | 480 | 1.121, 1.131 | 1.139, 1.127 | 1.005, 1.001 | 0.994, 0.991 | 1.005, 1.003 |
| ComplexF32 | `LUNN` | 512 | 1.118, 1.141 | 1.126, 1.140 | 1.001, 0.974 | 1.006, 1.010 | 1.013, 0.999 |
| ComplexF32 | `LUNN` | 960 | 1.167, 1.158 | 1.101, 1.099 | 0.962, 0.952 | 0.998, 1.005 | 1.012, 1.005 |
| ComplexF64 | `LLNN` | 32 | 1.060, 1.046 | 1.039, 1.031 | 0.984, 0.990 | 0.999, 0.993 | 1.005, 1.005 |
| ComplexF64 | `LLNN` | 64 | 1.052, 1.040 | 1.066, 1.056 | 0.998, 1.000 | 1.000, 1.000 | 0.996, 0.998 |
| ComplexF64 | `LLNN` | 96 | 1.129, 1.132 | 1.131, 1.123 | 1.001, 1.003 | 0.996, 1.003 | 0.998, 1.003 |
| ComplexF64 | `LLNN` | 128 | 1.151, 1.138 | 1.149, 1.156 | 1.013, 1.005 | 0.998, 1.002 | 0.998, 1.003 |
| ComplexF64 | `LLNN` | 240 | 1.114, 1.160 | 1.166, 1.164 | 1.019, 1.051 | 1.002, 1.000 | 0.997, 0.994 |
| ComplexF64 | `LLNN` | 256 | 1.202, 1.163 | 1.166, 1.182 | 1.018, 0.990 | 0.998, 1.004 | 1.002, 1.006 |
| ComplexF64 | `LLNN` | 320 | 1.174, 1.201 | 1.169, 1.168 | 1.012, 0.968 | 0.976, 0.997 | 0.999, 0.989 |
| ComplexF64 | `LLNN` | 480 | 1.172, 1.054 | 1.148, 1.145 | 0.996, 0.976 | 1.014, 1.005 | 1.021, 1.004 |
| ComplexF64 | `LLNN` | 512 | 1.233, 1.250 | 1.193, 1.178 | 0.976, 1.048 | 1.039, 1.000 | 1.030, 1.012 |
| ComplexF64 | `LLNN` | 960 | 1.158, 1.181 | 1.123, 1.128 | 1.012, 1.039 | 1.008, 0.996 | 1.010, 1.001 |
| ComplexF64 | `LUNN` | 32 | 1.048, 1.082 | 1.052, 1.055 | 0.991, 0.995 | 1.002, 0.994 | 1.010, 0.998 |
| ComplexF64 | `LUNN` | 64 | 1.068, 1.080 | 1.077, 1.084 | 1.005, 1.004 | 1.000, 1.007 | 0.997, 1.003 |
| ComplexF64 | `LUNN` | 96 | 1.112, 1.140 | 1.147, 1.143 | 0.967, 0.977 | 0.998, 0.997 | 0.999, 0.996 |
| ComplexF64 | `LUNN` | 128 | 1.153, 1.125 | 1.148, 1.139 | 0.998, 0.964 | 0.997, 0.997 | 0.998, 1.001 |
| ComplexF64 | `LUNN` | 240 | 1.222, 1.197 | 1.168, 1.167 | 1.005, 1.018 | 1.005, 1.010 | 1.007, 1.008 |
| ComplexF64 | `LUNN` | 256 | 1.216, 1.173 | 1.176, 1.177 | 0.958, 1.009 | 1.005, 1.011 | 0.993, 1.001 |
| ComplexF64 | `LUNN` | 320 | 1.213, 1.199 | 1.176, 1.172 | 0.986, 1.011 | 1.002, 0.999 | 1.002, 0.994 |
| ComplexF64 | `LUNN` | 480 | 1.231, 1.233 | 1.143, 1.151 | 1.021, 0.999 | 1.003, 0.995 | 0.999, 0.979 |
| ComplexF64 | `LUNN` | 512 | 1.201, 1.174 | 1.188, 1.190 | 0.961, 0.981 | 0.977, 1.005 | 1.001, 1.011 |
| ComplexF64 | `LUNN` | 960 | 1.216, 1.171 | 1.100, 1.114 | 1.012, 0.971 | 1.003, 0.999 | 1.007, 1.010 |

### Routes of both sides

After over before for the mode `routes`, by the least and by the median
of the four processes of a tree. A cell has another route in the tree
after when the rule of this section packs it; the outputs of all cells
are equal in both trees.

| Variant | Callers | Cells of the same route | Geometric mean | Least | Largest | Above 1.03 | Above 1.02 | Geometric mean of the medians | Cells of another route | Their least | Their largest |
|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| `BySize` | 1 | 106 | 1.001 | 0.936 | 1.103 | 6 | 11 | 1.003 | 14 | 0.565 | 0.711 |
| `BySize` | 8 | 106 | 1.000 | 0.951 | 1.040 | 4 | 8 | 1.000 | 14 | 0.467 | 0.811 |
| `Fast` with the profile | 1 | 106 | 1.000 | 0.903 | 1.090 | 8 | 10 | 1.003 | 14 | 0.556 | 0.770 |
| `Fast` with the profile | 8 | 106 | 1.000 | 0.919 | 1.027 | 0 | 1 | 1.000 | 14 | 0.473 | 0.806 |
| `Fast()` | 1 | 120 | 1.002 | 0.934 | 1.129 | 7 | 12 | 1.003 | 0 | – | – |
| `Fast()` | 8 | 120 | 1.002 | 0.964 | 1.040 | 3 | 7 | 1.001 | 0 | – | – |

### Cells above 1.02 of left TRMM

The cells of the same route that were above 1.03 by the least of the
first processes, timed again in six processes per tree: the tree before
and the tree after alternating, both from copies of the trees at paths of
equal length, each with a depot of its own for its image, and with the
same environment variables. Every cell above 1.02 by the least of the six
processes, with the ratio of the medians and the time of each process.
The first table holds the mode `routes` and the second the mode `packs`.

| Type | Flags | Shape | Variant | Callers | By the least | By the median | Before (ms) | After (ms) |
|:--|:--|:--|:--|--:|--:|--:|:--|:--|
| ComplexF32 | `LLNN` | 512 × 512 | `BySize` | 1 | 1.042 | 1.045 | 4.766, 5.114, 4.941, 5.151, 5.196, 4.992 | 5.301, 5.172, 5.320, 5.287, 5.279, 4.966 |
| ComplexF32 | `LLNN` | 1024 × 1024 | `Fast()` | 1 | 1.050 | 0.949 | 34.480, 37.095, 32.317, 36.612, 37.219, 36.719 | 37.200, 34.323, 34.026, 35.243, 33.928, 37.449 |
| ComplexF32 | `LLNN` | 1024 × 1024 | `Fast()` | 8 | 1.054 | 1.024 | 46.042, 46.126, 43.780, 45.127, 45.075, 45.319 | 46.218, 46.602, 46.296, 46.670, 46.337, 46.166 |
| ComplexF32 | `RLTN` | 512 × 512 | `Fast()` | 1 | 1.025 | 0.989 | 5.791, 5.790, 5.401, 5.182, 5.793, 5.403 | 5.745, 5.776, 5.779, 5.311, 5.324, 5.314 |
| ComplexF64 | `LLNN` | 512 × 512 | `Fast` with the profile | 1 | 1.031 | 0.984 | 9.708, 9.156, 9.744, 9.711, 9.753, 9.642 | 9.459, 9.522, 9.662, 9.584, 9.651, 9.443 |
| ComplexF64 | `LUCU` | 1024 × 1024 | `Fast()` | 1 | 1.060 | 1.038 | 104.460, 105.053, 96.397, 102.850, 97.035, 95.206 | 100.958, 102.364, 105.382, 103.742, 103.795, 104.179 |
| ComplexF64 | `RLNN` | 64 × 64 | `BySize` | 1 | 1.034 | 1.029 | 0.0140, 0.0145, 0.0141, 0.0140, 0.0140, 0.0144 | 0.0148, 0.0144, 0.0145, 0.0144, 0.0144, 0.0145 |
| ComplexF64 | `RLNN` | 64 × 64 | `Fast` with the profile | 1 | 1.029 | 1.034 | 0.0140, 0.0140, 0.0141, 0.0140, 0.0141, 0.0144 | 0.0146, 0.0147, 0.0145, 0.0145, 0.0145, 0.0147 |
| ComplexF64 | `RLNN` | 64 × 64 | `Fast()` | 1 | 1.031 | 1.027 | 0.0141, 0.0141, 0.0141, 0.0140, 0.0144, 0.0141 | 0.0144, 0.0147, 0.0145, 0.0145, 0.0145, 0.0144 |
| ComplexF64 | `RLNN` | 64 × 64 | `BySize` | 8 | 1.029 | 1.027 | 0.0149, 0.0148, 0.0148, 0.0148, 0.0149, 0.0148 | 0.0152, 0.0153, 0.0152, 0.0152, 0.0152, 0.0153 |
| ComplexF64 | `RLNN` | 64 × 64 | `Fast` with the profile | 8 | 1.025 | 1.027 | 0.0149, 0.0149, 0.0148, 0.0149, 0.0149, 0.0149 | 0.0153, 0.0153, 0.0152, 0.0153, 0.0153, 0.0153 |
| ComplexF64 | `RLNN` | 64 × 64 | `Fast()` | 8 | 1.022 | 1.030 | 0.0148, 0.0149, 0.0149, 0.0148, 0.0148, 0.0149 | 0.0153, 0.0153, 0.0153, 0.0152, 0.0153, 0.0152 |
| ComplexF64 | `RLTN` | 256 × 256 | `Fast()` | 8 | 1.027 | 1.000 | 1.581, 1.657, 1.618, 1.600, 1.531, 1.632 | 1.612, 1.607, 1.572, 1.626, 1.621, 1.572 |
| Float32 | `RLNN` | 512 × 512 | `Fast` with the profile | 1 | 1.453 | 1.017 | 1.1542, 1.1366, 0.7362, 1.1009, 1.2180, 1.0300 | 1.0767, 1.1272, 1.1477, 1.2376, 1.0695, 1.2265 |
| Float32 | `RLNN` | 512 × 512 | `BySize` | 8 | 1.033 | 0.958 | 1.492, 1.420, 1.459, 1.321, 1.481, 1.445 | 1.420, 1.384, 1.364, 1.376, 1.398, 1.398 |
| Float32 | `RLNN` | 512 × 512 | `Fast` with the profile | 8 | 1.040 | 0.993 | 1.435, 1.423, 1.310, 1.375, 1.480, 1.384 | 1.401, 1.441, 1.362, 1.593, 1.367, 1.386 |
| Float64 | `RLNN` | 128 × 128 | `Fast()` | 8 | 1.054 | 1.017 | 0.0284, 0.0291, 0.0299, 0.0281, 0.0297, 0.0294 | 0.0299, 0.0296, 0.0299, 0.0297, 0.0296, 0.0298 |
| Float64 | `RLNN` | 256 × 256 | `Fast` with the profile | 1 | 1.046 | 0.973 | 0.2142, 0.1929, 0.2132, 0.2021, 0.1835, 0.1969 | 0.2232, 0.1934, 0.1930, 0.1920, 0.1951, 0.1948 |

126 cells, 18 above 1.02 and 12 above 1.03 by the least.

| Type | Flags | Shape | Variant | Callers | By the least | By the median | Before (ms) | After (ms) |
|:--|:--|:--|:--|--:|--:|--:|:--|:--|
| ComplexF32 | `LLNN` | 512 × 512 | `BySize` | 1 | 1.035 | 1.046 | 5.005, 4.991, 4.965, 4.958, 4.679, 5.001 | 5.155, 5.262, 5.294, 4.939, 5.288, 4.843 |
| ComplexF32 | `LLNN` | 512 × 512 | `Fast` with the profile | 1 | 1.027 | 1.000 | 4.565, 4.576, 4.364, 4.535, 4.267, 4.574 | 4.606, 4.619, 4.587, 4.384, 4.410, 4.512 |

24 cells, 2 above 1.02 and 1 above 1.03 by the least.

The right product of ComplexF64 with `op(A) = A` of order 64 is the one
cell above 1.02 with every algorithm and with 1 and 8 callers. Its kernel
has the same instructions in both images. `trmm_right_code.jl` prints the
native code of the path in the image of a tree: `trmm_right!` of the default
`Vectorized{8,2}` on the operands of the call has 1047 instruction lines
with one hash in the tree before and in the tree after, and `trmm_arrays!`
of that algorithm is equal as well. `trmm_checked!` has 1 instruction line
more after for `Vectorized` and 11 more for the `BySize`, and `trmm_arrays!`
of the `BySize` 16 more, the test of the tile on the left side, each with
the same number of calls as before. The address of the kernel in the image is 32 modulo
64 before and 16 after, and that of the transposed kernel 48 and 32. In a
second measurement of two processes per tree (`trmm_check.jl`, mode
`guard`) the cell took 1.022 to 1.054 of the time before with the three
algorithms, 14.0 to 14.1 µs before and 14.4 to 14.8 µs after with one
caller. The upper product of the same order, which runs the same entry and
the same compiled kernel with another value of one argument, took 0.963 to
1.000 in the same processes, and the transposed lower product 0.961 to
0.996. The cell therefore follows the place of the loop of the lower
product in the image and not the code of the changes.

### Right products of Float32

The tree after, two processes: the least and the largest ratio of the
packed driver of the profile to the unpacked route over the processes and
the four placements, and the times over that of MKL at the first
placement per process.

| Shape | Flags | Packed / unpacked, 8 callers | Packed / unpacked, one caller | Unpacked × MKL, 8 callers | Packed × MKL, 8 callers |
|:--|:--|:--|:--|:--|:--|
| 384 × 384 | `RLNN` | 0.860 to 0.995 | 0.845 to 1.067 | 0.89, 0.89 | 0.87, 0.86 |
| 384 × 384 | `RUNN` | 0.971 to 1.091 | 0.900 to 1.134 | 0.93, 0.95 | 1.01, 1.02 |
| 448 × 448 | `RLNN` | 0.879 to 0.991 | 0.793 to 1.031 | 1.07, 1.06 | 1.02, 1.02 |
| 448 × 448 | `RUNN` | 0.923 to 1.047 | 0.845 to 1.044 | 0.82, 1.08 | 0.81, 1.11 |
| 480 × 480 | `RLNN` | 0.874 to 0.980 | 0.842 to 1.077 | 1.09, 1.08 | 1.03, 1.04 |
| 480 × 480 | `RUNN` | 0.921 to 1.031 | 0.850 to 1.058 | 1.12, 1.10 | 1.12, 1.12 |
| 500 × 500 | `RLNN` | 0.691 to 0.825 | 0.688 to 0.793 | 1.29, 1.27 | 1.04, 1.03 |
| 500 × 500 | `RUNN` | 0.751 to 0.833 | 0.723 to 0.782 | 1.34, 1.35 | 1.11, 1.08 |
| 512 × 512 | `RLNN` | 0.691 to 0.974 | 0.683 to 1.034 | 1.41, 1.43 | 1.01, 0.99 |
| 512 × 512 | `RUNN` | 0.693 to 1.332 | 0.664 to 1.047 | 1.21, 1.40 | 0.84, 1.06 |
| 544 × 544 | `RLNN` | 0.867 to 0.941 | 0.783 to 1.044 | 1.08, 1.06 | 1.00, 0.99 |
| 544 × 544 | `RUNN` | 0.887 to 1.003 | 0.865 to 1.014 | 1.15, 1.13 | 1.09, 1.09 |
| 576 × 576 | `RLNN` | 0.826 to 0.943 | 0.825 to 0.976 | 1.05, 1.06 | 0.96, 0.95 |
| 576 × 576 | `RUNN` | 0.885 to 0.985 | 0.777 to 1.014 | 1.09, 1.12 | 1.04, 1.08 |
| 640 × 640 | `RLNN` | 0.820 to 0.940 | 0.784 to 0.979 | 1.00, 1.00 | 0.92, 0.91 |
| 640 × 640 | `RUNN` | 0.859 to 0.987 | 0.817 to 0.990 | 1.08, 1.10 | 1.00, 1.03 |
| 704 × 704 | `RLNN` | 0.827 to 0.947 | 0.728 to 0.953 | 1.01, 1.02 | 0.94, 0.92 |
| 704 × 704 | `RUNN` | 0.839 to 0.963 | 0.726 to 0.930 | 1.06, 1.06 | 0.97, 0.97 |
| 768 × 768 | `RLNN` | 0.291 to 0.931 | 0.337 to 0.910 | 1.02, 1.04 | 0.95, 0.94 |
| 768 × 768 | `RUNN` | 0.294 to 0.912 | 0.334 to 0.916 | 1.07, 1.11 | 0.98, 0.99 |
| 896 × 896 | `RLNN` | 0.742 to 0.865 | 0.633 to 0.823 | 1.14, 1.16 | 0.98, 0.97 |
| 896 × 896 | `RUNN` | 0.733 to 0.834 | 0.659 to 0.789 | 1.32, 1.30 | 1.05, 1.04 |
| 960 × 960 | `RLNN` | 0.701 to 0.796 | 0.644 to 0.777 | 1.26, 1.27 | 0.96, 1.00 |
| 960 × 960 | `RUNN` | 0.712 to 0.814 | 0.576 to 0.772 | 1.39, 1.36 | 1.07, 1.06 |
| 1000 × 1000 | `RLNN` | 0.632 to 0.757 | 0.540 to 0.759 | 1.48, 1.50 | 0.99, 1.01 |
| 1000 × 1000 | `RUNN` | 0.648 to 0.767 | 0.553 to 0.743 | 1.63, 1.62 | 1.05, 1.06 |
| 256 × 384 | `RLNN` | 0.907 to 1.073 | 0.895 to 1.173 | 0.84, 0.84 | 0.88, 0.88 |
| 256 × 448 | `RLNN` | 0.897 to 1.095 | 0.867 to 1.185 | 0.96, 0.97 | 1.06, 1.05 |
| 256 × 480 | `RLNN` | 0.828 to 1.126 | 0.756 to 1.097 | 0.96, 0.95 | 1.06, 1.05 |
| 256 × 500 | `RLNN` | 0.804 to 1.160 | 0.738 to 1.094 | 0.94, 0.92 | 1.06, 1.06 |
| 256 × 512 | `RLNN` | 0.725 to 1.145 | 0.693 to 1.087 | 0.95, 0.96 | 1.06, 1.07 |
| 256 × 544 | `RLNN` | 0.737 to 1.147 | 0.703 to 1.187 | 0.95, 0.93 | 1.06, 1.06 |
| 256 × 576 | `RLNN` | 0.693 to 1.530 | 0.736 to 1.169 | 0.71, 0.95 | 1.08, 1.04 |
| 256 × 640 | `RLNN` | 0.581 to 1.098 | 0.613 to 1.212 | 0.95, 0.99 | 1.03, 1.04 |
| 256 × 704 | `RLNN` | 0.529 to 1.060 | 0.548 to 1.170 | 1.04, 0.97 | 1.02, 1.02 |
| 256 × 768 | `RLNN` | 0.486 to 1.054 | 0.532 to 1.127 | 1.03, 1.00 | 1.03, 1.02 |
| 256 × 896 | `RLNN` | 0.409 to 0.988 | 0.466 to 1.025 | 1.07, 1.09 | 1.06, 1.03 |
| 256 × 960 | `RLNN` | 0.388 to 0.856 | 0.415 to 0.914 | 1.27, 1.24 | 1.07, 1.06 |
| 256 × 1000 | `RLNN` | 0.382 to 0.813 | 0.406 to 0.853 | 1.35, 1.47 | 1.10, 1.13 |
| 384 × 448 | `RLNN` | 0.902 to 1.016 | 0.841 to 1.067 | 0.77, 1.08 | 0.78, 1.06 |
| 384 × 480 | `RLNN` | 0.892 to 1.011 | 0.836 to 1.052 | 1.09, 1.06 | 1.07, 1.07 |
| 384 × 500 | `RLNN` | 0.902 to 1.027 | 0.826 to 1.084 | 1.10, 1.08 | 1.10, 1.07 |
| 384 × 512 | `RLNN` | 0.901 to 1.004 | 0.853 to 1.031 | 1.09, 1.08 | 1.08, 1.07 |
| 384 × 544 | `RLNN` | 0.878 to 1.005 | 0.839 to 1.089 | 1.05, 1.10 | 1.06, 1.07 |
| 384 × 576 | `RLNN` | 0.664 to 0.989 | 0.899 to 1.081 | 1.14, 1.09 | 1.10, 1.04 |
| 384 × 640 | `RLNN` | 0.848 to 0.982 | 0.803 to 0.995 | 1.08, 1.07 | 1.00, 1.00 |
| 384 × 704 | `RLNN` | 0.839 to 0.976 | 0.776 to 0.991 | 1.09, 1.09 | 0.99, 0.99 |
| 384 × 768 | `RLNN` | 0.814 to 1.005 | 0.768 to 0.999 | 1.10, 1.15 | 0.95, 1.01 |
| 384 × 896 | `RLNN` | 0.755 to 0.933 | 0.707 to 0.880 | 1.22, 1.25 | 1.01, 1.02 |
| 384 × 960 | `RLNN` | 0.719 to 0.889 | 0.710 to 0.847 | 1.36, 1.34 | 1.04, 1.05 |
| 384 × 1000 | `RLNN` | 0.679 to 0.875 | 0.676 to 0.827 | 1.42, 1.44 | 1.09, 1.05 |

### Callers with one flag of left TRMM

`trmm!` checks its workspace before it reads the flag of `op(A)`, so
`trmm_workspace_size` holds the bytes of every flag. `trtri!`, `potri!`
and the split congruence call the left product with `op(A) = A` only. Each
sizes that product by the internal query of the flag, which is zero where
no product with `op(A) = A` packs, and then calls `trmm!` without the
workspace, which takes the same unpacked route. The bytes of three trees,
with `p = gemm_profile(T, :avx512)`: the tree before the changes, the
source of the three changes with these callers sized by the bound of
`trmm!` (`bound`), and the tree of this record (`flag`).

| Query | Before | Bound | Flag |
|:--|--:|--:|--:|
| `trtri_workspace_size(ComplexF32, 256, Fast(p))` | 234685 | 433341 | 234685 |
| `trtri_workspace_size(ComplexF32, 1000, Fast(p))` | 234685 | 565437 | 234685 |
| `potri_workspace_size(ComplexF32, 256, Fast(p))` | 234685 | 433341 | 234685 |
| `trtri_workspace_size(ComplexF64, 1000, Fast(p))` | 272573 | 272573 | 272573 |
| `sycong_workspace_size(ComplexF64, 'C', 520, 260, Fast(p))` | 7964412 | 8038203 | 7964412 |
| `sycong_workspace_size(ComplexF64, 'C', 1000, 500, Fast(p))` | 26457852 | 26531643 | 26531643 |
| `sycong_workspace_size(ComplexF32, 'C', 1000, 500, Fast(p))` | 13425660 | 13462587 | 13462587 |
| `trmm_workspace_size(ComplexF64, 'L', 512, 512, p.bysize)` | 0 | 2580669 | 2580669 |

At orders 200 to 2100 of the four BLAS types, with `Fast()`, `Fast(p)`,
the same profile under another label and `Blocked` of 64 to 300 columns
with the `BySize` panel or with `Fast(p)` in every role, the queries of
`trtri!` and of `potri!` (352 values each) are those before the changes,
as are those of `hegst!` (512 values) and of the pullbacks of the
factorizations, inverses, solves and `trmm!` (160 cases). The queries of
the congruence with `A` of these orders and half as many columns differ in
8 of 320 values: the conjugate-transposed product of orders 1000 and 1300
under `Fast` with the profile of either label, whose left product with
`op(A) = A` packs by the tile.
The test item "trmm!: the callers of one flag of op(A) at the orders at
which their products pack" calls each of these callers with the bytes of
its query, compares the bits with those of a larger workspace and requires
an error with one byte less.

`trmm_check.jl`, mode `inverses`, times `trtri!` and `potri!` of both
triangles at orders 256 and 1000 with the workspace of the query, two
processes per tree, 1 and 8 callers. The times of a cell are those of the
two processes, the ratios are flag over bound by process, and the rows are
those of `Fast` with the profile. The outputs have the same digests in the
two trees in all 64 cells.

| Type | Kernel | Order | Callers | Bound (ms) | Flag (ms) | Ratio | Bytes, bound | Bytes, flag |
|:--|:--|--:|--:|:--|:--|:--|--:|--:|
| ComplexF32 | `potri!` `L` | 256 | 1 | 0.497, 0.496 | 0.505, 0.499 | 1.015, 1.006 | 433341 | 234685 |
| ComplexF32 | `potri!` `L` | 256 | 8 | 0.523, 0.524 | 0.522, 0.522 | 0.999, 0.996 | 433341 | 234685 |
| ComplexF32 | `potri!` `L` | 1000 | 1 | 23.385, 23.425 | 22.463, 22.452 | 0.961, 0.958 | 1446014 | 1446014 |
| ComplexF32 | `potri!` `L` | 1000 | 8 | 29.527, 28.788 | 28.718, 28.955 | 0.973, 1.006 | 1446014 | 1446014 |
| ComplexF32 | `potri!` `U` | 256 | 1 | 0.406, 0.409 | 0.405, 0.406 | 0.996, 0.992 | 433341 | 234685 |
| ComplexF32 | `potri!` `U` | 256 | 8 | 0.430, 0.427 | 0.429, 0.429 | 0.996, 1.006 | 433341 | 234685 |
| ComplexF32 | `potri!` `U` | 1000 | 1 | 21.081, 21.002 | 21.188, 22.447 | 1.005, 1.069 | 1446014 | 1446014 |
| ComplexF32 | `potri!` `U` | 1000 | 8 | 27.942, 26.455 | 26.815, 26.689 | 0.960, 1.009 | 1446014 | 1446014 |
| ComplexF32 | `trtri!` `L` | 256 | 1 | 0.224, 0.223 | 0.223, 0.224 | 0.995, 1.002 | 433341 | 234685 |
| ComplexF32 | `trtri!` `L` | 256 | 8 | 0.243, 0.243 | 0.242, 0.244 | 0.993, 1.004 | 433341 | 234685 |
| ComplexF32 | `trtri!` `L` | 1000 | 1 | 12.592, 12.567 | 12.538, 12.556 | 0.996, 0.999 | 565437 | 234685 |
| ComplexF32 | `trtri!` `L` | 1000 | 8 | 16.924, 16.796 | 15.482, 15.501 | 0.915, 0.923 | 565437 | 234685 |
| ComplexF32 | `trtri!` `U` | 256 | 1 | 0.230, 0.235 | 0.230, 0.226 | 1.000, 0.961 | 433341 | 234685 |
| ComplexF32 | `trtri!` `U` | 256 | 8 | 0.242, 0.240 | 0.242, 0.241 | 1.000, 1.004 | 433341 | 234685 |
| ComplexF32 | `trtri!` `U` | 1000 | 1 | 12.348, 11.417 | 11.999, 11.830 | 0.972, 1.036 | 565437 | 234685 |
| ComplexF32 | `trtri!` `U` | 1000 | 8 | 15.676, 15.251 | 16.474, 15.821 | 1.051, 1.037 | 565437 | 234685 |
| ComplexF64 | `potri!` `L` | 256 | 1 | 0.828, 0.871 | 0.837, 0.825 | 1.011, 0.947 | 399486 | 399486 |
| ComplexF64 | `potri!` `L` | 256 | 8 | 0.917, 0.919 | 0.911, 0.915 | 0.994, 0.996 | 399486 | 399486 |
| ComplexF64 | `potri!` `L` | 1000 | 1 | 46.308, 45.568 | 48.457, 45.475 | 1.046, 0.998 | 2891902 | 2891902 |
| ComplexF64 | `potri!` `L` | 1000 | 8 | 65.114, 64.744 | 65.079, 66.176 | 0.999, 1.022 | 2891902 | 2891902 |
| ComplexF64 | `potri!` `U` | 256 | 1 | 0.773, 0.787 | 0.791, 0.782 | 1.023, 0.994 | 399486 | 399486 |
| ComplexF64 | `potri!` `U` | 256 | 8 | 0.855, 0.850 | 0.856, 0.863 | 1.001, 1.015 | 399486 | 399486 |
| ComplexF64 | `potri!` `U` | 1000 | 1 | 44.089, 42.825 | 44.049, 42.883 | 0.999, 1.001 | 2891902 | 2891902 |
| ComplexF64 | `potri!` `U` | 1000 | 8 | 63.636, 62.387 | 61.807, 61.870 | 0.971, 0.992 | 2891902 | 2891902 |
| ComplexF64 | `trtri!` `L` | 256 | 1 | 0.422, 0.424 | 0.425, 0.423 | 1.007, 0.998 | 272573 | 272573 |
| ComplexF64 | `trtri!` `L` | 256 | 8 | 0.465, 0.466 | 0.464, 0.457 | 0.998, 0.982 | 272573 | 272573 |
| ComplexF64 | `trtri!` `L` | 1000 | 1 | 28.034, 26.116 | 26.307, 28.472 | 0.938, 1.090 | 272573 | 272573 |
| ComplexF64 | `trtri!` `L` | 1000 | 8 | 36.737, 36.434 | 37.257, 36.695 | 1.014, 1.007 | 272573 | 272573 |
| ComplexF64 | `trtri!` `U` | 256 | 1 | 0.447, 0.448 | 0.430, 0.426 | 0.962, 0.952 | 272573 | 272573 |
| ComplexF64 | `trtri!` `U` | 256 | 8 | 0.469, 0.469 | 0.468, 0.467 | 0.999, 0.995 | 272573 | 272573 |
| ComplexF64 | `trtri!` `U` | 1000 | 1 | 26.315, 26.240 | 26.329, 26.330 | 1.001, 1.003 | 272573 | 272573 |
| ComplexF64 | `trtri!` `U` | 1000 | 8 | 38.373, 37.116 | 37.301, 37.357 | 0.972, 1.006 | 272573 | 272573 |

The geometric means of the ratios by the least of the two processes are
0.997 with 1 caller and 0.997 with 8 callers for `Fast` with the profile
(0.953 to 1.036 and 0.922 to 1.037 over 16 cells each) and 0.999 and 1.001
for `Fast()` (0.974 to 1.033 and 0.995 to 1.007). The upper triangle of
`trtri!` of ComplexF32 at order 1000 with 8 callers is at 1.051 and 1.037
and the lower one at 0.915 and 0.923; the routes of both are the same in
the two trees.

The route grid of [Routes of both sides](#routes-of-both-sides), two
processes per tree, has the same digests and bytes in all 720 cells of the
two trees. The geometric means of flag over bound by the least of the two
processes, over 120 cells each:

| Variant | 1 caller | 8 callers |
|:--|:--|:--|
| `Fast()` | 1.002 (0.914 to 1.109) | 1.000 (0.951 to 1.062) |
| `Fast` with the profile | 1.001 (0.851 to 1.116) | 0.998 (0.961 to 1.086) |
| `BySize` | 0.997 (0.910 to 1.083) | 0.998 (0.945 to 1.026) |

15 cells are above 1.03 and 7 below 0.97 in each of the four pairings of a
process of one tree with a process of the other. The source of `trmm!`
and of its drivers is the same in the two trees. Two of these cells
against the processes of the comparison above:

- Float64 `LUTU` of order 64, `Fast` with the profile, 1 caller: 6.67 to
  6.80 µs in the build of the bound and 7.29 to 7.50 µs in the build of
  the flag (1.08 to 1.11); the four processes of each tree of the
  comparison above have 7.28 to 7.41 µs before and 7.32 to 7.58 µs after
  the three changes. The build of the bound is the one that differs.
- ComplexF64 `LLNN` of order 1024, `Fast()`, 1 caller: 73.9 to 79.7 ms
  with the bound and 81.9 to 82.5 ms with the flag (1.09 to 1.11); the
  processes of the comparison above hold both levels in each tree, 73.3
  to 76.8 ms in one process of four and 81.2 to 83.8 ms in the others
  ([Levels of a cell by process](#levels-of-a-cell-by-process)).

### Image, load and first calls of left TRMM

The two processes of a tree and type: the image in bytes, the times in
seconds.

| Type | Quantity | Before | After |
|:--|:--|:--|:--|
| ComplexF32 | bytes of the package image | 677137200, 677137200 | 677660744, 677660744 |
| ComplexF32 | load (s) | 0.937, 0.949 | 0.939, 0.939 |
| ComplexF32 | first calls with `Fast()` (s) | 0.518, 0.516 | 0.519, 0.464 |
| ComplexF32 | first calls with `Fast` and the profile (s) | 6.05, 6.06 | 6.10, 6.12 |
| ComplexF64 | bytes of the package image | 677137200, 677137200 | 677660744, 677660744 |
| ComplexF64 | load (s) | 0.938, 0.937 | 0.967, 0.939 |
| ComplexF64 | first calls with `Fast()` (s) | 0.490, 0.545 | 0.546, 0.545 |
| ComplexF64 | first calls with `Fast` and the profile (s) | 5.82, 5.79 | 5.85, 5.82 |
| Float32 | bytes of the package image | 677137200, 677137200 | 677660744, 677660744 |
| Float32 | load (s) | 0.937, 0.938 | 0.939, 0.938 |
| Float32 | first calls with `Fast()` (s) | 0.100, 0.100 | 0.103, 0.103 |
| Float32 | first calls with `Fast` and the profile (s) | 28.54, 28.58 | 28.42, 28.47 |
| Float64 | bytes of the package image | 677137200, 677137200 | 677660744, 677660744 |
| Float64 | load (s) | 0.934, 0.936 | 0.938, 0.937 |
| Float64 | first calls with `Fast()` (s) | 0.119, 0.119 | 0.121, 0.121 |
| Float64 | first calls with `Fast` and the profile (s) | 18.82, 18.81 | 18.85, 18.78 |
| all four | load (s) | 3.745, 3.760 | 3.783, 3.753 |
| all four | first calls with `Fast()` (s) | 1.227, 1.280 | 1.288, 1.232 |
| all four | first calls with `Fast` and the profile (s) | 59.23, 59.24 | 59.22, 59.19 |

With the callers of one flag the image built in place has 677752784 bytes,
92040 more than after the three changes. Two processes per type give
loads of 3.784 and 3.766 s over the four types and first calls of 1.233
and 1.290 s with `Fast()` and of 59.49 and 59.19 s with `Fast` and the
profile (`trmm_first_call_final.csv`). The native code of the right path
has the instruction lines and hashes of the tree after
(`trmm_right_code_final.log`).

### Limits of left TRMM

- One CPU. The orders of `TRMM_LEFT_TILE_PACK` and of the block rule are
  measured orders of this machine; no order between two measured ones was
  timed, and the rule packs from the lower one.
- The packing by the tile (`TRMM_LEFT_TILE_PACK`) and the default tile
  under `Fast` apply to the first tile of `:avx512` of an element type; the
  other tiles of the register file, the default tile, `:avx2` and `:neon`
  were not measured and keep their rules. The block rule was fitted with
  that tile and holds in a measured profile with the thresholds of
  `:avx512` with every tile.
- The block rule was fitted with blocks of 192, 256, 384 and 512 columns.
  The products with more columns than rows gain more with blocks of 192
  to 384 columns than with 512; a rule by the least and the largest
  dimension does not select them without the squares.
- The fit of the mode `left` held two triangle and flag forms of the
  transposed products (`LLTN`, `LUCU`) and, for `op(A) = A`, the lower
  form and at three orders the upper form.
- With one caller the time of a cell has levels several percent apart,
  and a process runs on one of them; the least of the processes holds the
  lower level only when one of them reaches it
  ([levels](#levels-of-a-cell-by-process)), so the check of six processes
  does not resolve 2% of one cell.
- The 2 to 3% of the right product of ComplexF64 with `op(A) = A` at
  order 64 follow the address of its kernel in the image, whose code is
  equal in both trees ([cells](#cells-above-102-of-left-trmm)). No build
  with padding (`bench/placement.jl`) was timed.
- The second measurement of the block rule has two samples of the route
  with the rule and one of the route without it in each process.
- In the repeat both trees ran from copies, whose images are about 2 MB
  larger than those built in place.
- The right products were timed at four placements with 12 rounds, with
  as many rows as the order, 256 and 384, and the upper products with as
  many rows as the order alone. More rows than the order, the transposed
  forms and the default packed tile were not timed. Why 500 × 500 gains
  at every placement and 480 × 480 and 512 × 512 do not was not measured.
- The time to build the image was not measured.

### Reproduction of left TRMM

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT blocks fit 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT left fit 1 ComplexF64
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT blocks fit 16 Float64 16
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT routes before 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT packs after 1 ComplexF64
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT tile after 1 ComplexF64
sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT right after 1 Float32
julia --project=bench bench/results/2026-12-24_xeon_caller_remedies/trmm_first_call.jl after Float64 >> OUT/trmm_first_call_after.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/trmm_tables.py OUT blocks Float64 512
python3 bench/results/2026-12-24_xeon_caller_remedies/trmm_tables.py OUT packs ComplexF64 "Fast(table)"
python3 bench/results/2026-12-24_xeon_caller_remedies/trmm_tables.py OUT routes
python3 bench/results/2026-12-24_xeon_caller_remedies/trmm_summarize.py OUT blockfit Float64
JULIA_EXCLUSIVE=1 julia --project=bench -t 8 bench/results/2026-12-24_xeon_caller_remedies/trmm_check.jl blocks OUT/trmm_check_blocks_after_Float64_p1.csv after 1 Float64
python3 bench/results/2026-12-24_xeon_caller_remedies/trmm_check_ratio.py "Fast table" "Fast plain" OUT/trmm_check_blocks_after_Float64_p1.csv
julia --project=bench bench/results/2026-12-24_xeon_caller_remedies/trmm_right_code.jl OUT/trmm_right_code_after > OUT/trmm_right_code_after.log
JULIA_EXCLUSIVE=1 julia --project=bench -t 8 bench/results/2026-12-24_xeon_caller_remedies/trmm_check.jl inverses OUT/trmm_check_inverses_flag_ComplexF64_p1.csv flag 1 ComplexF64
julia --project=bench bench/results/2026-12-24_xeon_caller_remedies/trmm_first_call.jl final Float64 >> OUT/trmm_first_call_final.csv
```

`trmm_run.sh` runs one process of one mode and type in the root of the tree
that its label names, with the bench environment precompiled.
`trmm_tables.py` prints the tables of this section and `trmm_summarize.py`
the times of every variant. The data files are
`trmm_<mode>_<label>_<type>_p<process>.csv` with a log of the same name:
the modes `blocks` and `left` with the label `fit` (processes 1 and 2, the
process 16 with 16 callers, the processes 3 to 6 of Float64 at orders 1000
and 1024, and the label `fitn` for processes of the mode `left` that hold
the products with `op(A) = A` alone), the modes `routes` (processes 1 to
4), `packs` and `tile` (processes 1 and 2) with the labels `before` and
`after`, the mode `right` (processes 1 and 2) with the label `after`, and
`trmm_first_call_before.csv` and `trmm_first_call_after.csv`. The files of
the repeat have the same names in the subdirectory `guard`, with the
processes 1 to 6 of each tree and the tables `trmm_guard_cells_routes.txt`
and `trmm_guard_cells_packs.txt`. The outputs of `trmm_tables.py` are
`trmm_blocks_summary_<type>.txt`, `trmm_left_summary_<type>.txt`,
`trmm_packs_summary_<type>.txt`, `trmm_tile_summary.txt`,
`trmm_routes_summary.txt`, `trmm_right_summary.txt` and
`trmm_first_call_summary.txt`. `trmm_check.jl` runs one process of a mode
of the second measurement with the environment variables of `trmm_run.sh`,
and `trmm_check_ratio.py` prints the ratios of two of its variants. Its
data files are `trmm_check_<mode>_<label>_<type>_p<process>.csv` with a
log of the same name: the modes `blocks` (processes 1 and 2), `blocks768`
(3 and 4), `packs` and `tile` (1 and 2) and `packs16` (16 callers) with
the label `after`, and the mode `guard` (1 and 2) with both labels; the
column `label` of these files holds `ga` for the tree after and `gb` for
the tree before. `trmm_right_code.jl` writes the native code of the right
path: `trmm_right_code_before.log`, `trmm_right_code_after.log` and
`trmm_right_code_final.log`, with the instructions in the directories of
the same names. The files of
[Callers with one flag](#callers-with-one-flag-of-left-trmm) are those of
the mode `inverses` of `trmm_check.jl` and of the mode `routes` (processes
1 and 2) with the labels `noflag` for the bound and `flag`, and
`trmm_first_call_final.csv`. The source directory of the tree `flag` is
that of `f384f56f`; the tree `noflag` holds the same source without the
query of the flag and its three callers. The logs of these processes name
the clones that were timed by revision ids of their own.

## Triangle route

Two changes of the products on a triangle with `op(A) = A` (`syrk!`,
`herk!`, `gemmt!`, `syr2k!` and `her2k!`) under the `:avx512` profile.
Neither changes a bit of a result or a workspace query.

- `f993c03d`: for an order in `triangle_orders` of a `BySize`, the unpacked
  driver runs a tile of 8 columns in place of the first tile of `:avx512`
  of the element type (`triangle_tile`): 3 vectors of 64 bytes by 8 columns
  with 1 step for the real tile of 4 vectors by 6 columns with 2 steps,
  and 1 vector by 8 columns for the complex tile of 2 by 6. Every other
  tile runs as it is.
- `aca5552a`: the `:avx512` profiles hold triangle orders, the entries of
  the table `TRIANGLE_ORDERS`: `128:240` for Float32, `120:264` for Float64,
  `24:48` for ComplexF32 and `24:64` for ComplexF64. At these orders the
  products run the unpacked driver with the narrow tile at every inner
  dimension. In the range the conflict rule packs a stored `A` with a
  workspace only from columns 3072 bytes apart
  (`RANK_K_TRIANGLE_CONFLICT_BYTES`); columns 1024 and 2048 bytes apart
  run the unpacked driver. `GemmProfile`, `gemm_profile` and
  `measure_gemm_profile` take the keyword `triangle_orders`. Without it a
  measured profile holds the entry only with the first tile of `:avx512`.

This section holds the fit of the tiles, of the orders and of the stride
on the tree `b4f9d4d4`, in which a `BySize` built by keyword names any tile
and any orders, and the times, the package image and the first calls of
the trees before (`b4f9d4d4`) and after (`aca5552a`).

The times of the tree after are those of the image of 677,993,752 bytes,
built from the tree of `aca5552a` without three of its rules, which no
timed call reaches: the least stride of the conflict rule counts columns in
reversed order by the distance of their addresses, where that tree read
the signed stride and ran such columns unpacked; a measured profile holds
the orders only with the first tile of `:avx512`, where that tree gave them
to every measured tile; and the profiles and `BySize` reject a range of
`Bool`. The image of `aca5552a` has 678,031,792 bytes, 38,040 more than
the timed one; its load and its first calls were not timed.

Results:

- The route with the tile of the profile does not meet the bounds. With
  every order in the range and the tile of 4 by 6 or 2 by 6, a product at
  an order of the ranges takes 0.92 to 1.14 times the time of the
  selection by the thresholds. It gains only where that selection packs,
  for Float64 at 128, 256 and 264 with 16 callers (0.57 to 0.85), and at
  256 it loses up to 23% with one caller (`syr2k!`).
- On the same route the narrow tile takes 0.69 to 1.02 times the time of
  the tile of the profile at the orders of the ranges, by the least times
  over the processes. The ranges exist only with it, so the tile enters
  for all four types.
- Inside the ranges every measured case meets the bounds against both
  routes of the tree before, the selection by the thresholds with a
  workspace and the unpacked tile of the profile without one: 36 cases of
  Float32, 56 of Float64, 20 of ComplexF32 and 33 of ComplexF64. The
  geometric mean over the cases of the larger 8-caller ratio of a case is
  0.91 for Float32, 0.82 for Float64, 0.85 for ComplexF32 and 0.84 for
  ComplexF64.
- Each range ends where a measured case fails a bound. Float64: `syrk!` on
  the upper triangle at 96 gains less than 2% with 8 callers in three of
  six processes, and from 288 `gemmt!` and `syr2k!` lose with 16 callers
  and with one. Float32: the upper triangle gains nothing at 120, and at
  256 `syr2k!` loses 3% with one caller and gains 2% with 8. ComplexF32:
  `herk!` on padded operands gains 1 to 2% at 64, and nothing gains at 96
  and 128 with 8 callers. ComplexF64: at 96 the upper triangle and
  `gemmt!` gain 2% or less.
- Columns of `A` 1024 and 2048 bytes apart, which the conflict rule packs
  outside the range, run faster unpacked on the narrow tile at 32, 64 and
  128 steps in all four types. At 3072 bytes and 128 steps the packed
  driver is 3 to 8% faster for Float32, ComplexF32 and ComplexF64 at order
  64, and at 4096 and 8192 bytes from 64 steps. No modulus of the stride
  separates these cases, so the rule of the range is a least stride of
  3072 bytes.
- On the tree after, the `BySize` of the table meets the bounds against
  the selection before with a workspace in every case of Float32 (36),
  Float64 (56) and ComplexF32 (20), and without one in every case of
  Float32, ComplexF32 and ComplexF64 (33). Five cells are outside in one
  process of six and inside in the other five
  ([tree after](#tree-after-of-the-triangle-route)).
- A second set of processes on the same image
  ([check](#check-of-the-triangle-route-in-other-processes)) confirms the
  ends of the ranges and finds every bound met by the least time over the
  processes. In single processes more cells show no gain of 2% with 8
  callers: `gemmt!` UNT of Float64 at order 256 in one process of four with
  a workspace and in one without, `syrk!` LN of Float32 at order 128 with
  64 steps in one of four, and the padded `herk!` LN of ComplexF64 at order
  48 without a workspace in one of four.
- Eight of the rows that the change targets are inside the ranges and take
  0.70 to 0.94 times the time before with 8 callers in every process; six
  of them are then faster than MKL with 8 callers and all eight are at
  most 5% slower with 16. Five target rows at order 64 are outside the
  ranges and unchanged ([target rows](#target-rows-of-the-triangle-route)).
- On the tree after a product of an order in the range with columns of
  `A` 1024 or 2048 bytes apart takes 0.61 to 0.97 times the time before,
  and one that packs from 3072 bytes 0.96 to 1.04 times.
- The 272 cells of the guard grid have equal digests and workspace sizes
  in both trees. Outside the ranges the geometric mean of the ratios is
  0.999 to 1.001 per variant and count of callers; the two cells above
  1.03 take 0.999 and 1.002 times the time before by the least of six
  processes per tree.
- The package image grows by 240,968 bytes, 181,552 of them with the
  tile, and by 279,008 bytes with the three rules that followed the
  timings. The load does not change. The first calls of the products on a
  triangle with `Fast` and the profile take 3.2 to 3.7 s more per element
  type, the compilation of one more tile of the unpacked driver; those
  with `Fast()` do not change.

### Method of the triangle route

`triangle_route_fit.jl` times the products with `alpha = 1` and
`beta = 0.5` for one element type in one process: one caller and 8 pinned
callers, or 16 callers in a process with 16 threads, 60 rounds below order
256 and 20 from it, in two passes of opposite variant order with new
operands. The time of a variant in a process is the least over the passes
of the time of the slowest caller; a digest of one output is recorded with
it, and the digests of the variants of a case agree in every file. MKL
runs in the same process. The variants are explicit algorithms:

- `old`: the `BySize` of the profile with an empty range and the workspace
  of its query, which selects by the thresholds and by the conflict rule.
- `plain`: the same without a workspace: the unpacked driver with the tile
  of the profile, the route of a call without a workspace.
- `tile`: the same `BySize` with every order in the range, without a
  workspace. On `b4f9d4d4` the route runs the tile of the profile.
- `narrow`: a `BySize` whose unpacked tile is the narrow one, with every
  order in the range, without a workspace, and `narrow+workspace` with the
  workspace of its query.
- `packed`: the packed algorithm of the profile.
- `profile` and `profile+workspace`: the `BySize` of the table, without a
  workspace and with the workspace of its query.

Mode `orders` holds `syrk!` or `herk!` on both triangles with `k = n` at
orders 24 to 512, on the lower triangle with `k` of 32, 64, 128, `n/4` and
`3n` at nine orders and with the padded layout of `bench/matrix_callers.jl`
at eight, `syr2k!` or `her2k!` and `gemmt!` with `op(B)` transposed at
orders to 384, both on the upper triangle at five orders, and `gemmt!` with
`op(B) = B`. Mode `strides` holds `syrk!` or `herk!` on the lower triangle
with `A` in the first rows of a matrix whose columns are 1024, 2048, 3072,
4096 and 8192 bytes apart, and 8 elements more, with 32, 64 and 128 steps.

A range must meet these bounds on every measured case with an order in it
(`triangle_route_summarize.py bounds`): with 8 callers at least 2% faster
than the route before in every process; with one caller at most 2% slower
by the least times over the processes, or 5% where 8 callers gain 10%;
with 16 callers at most 3% slower. Its ends are measured orders. A cell
that fails a bound in one process ran again in more processes. The fit on
`b4f9d4d4` meets the bound of 8 callers in each of its two processes; on
the tree after, single processes of six and of four show cells without
that gain, which the sections on the tree after and on its check name, and
each of these cells meets the bounds by the least time over its processes.

The processes: 1 and 2 with 8 threads and 3 with 16 threads on `b4f9d4d4`
for both modes; the repeats of the cells that failed a bound in one
process (4 to 7 with 8 threads for `syrk!` of Float64 on the upper
triangle at 96 and 240, 4 and 5 for the padded `herk!` of ComplexF32 at
64, 8 to 10 with 16 threads for two cells of the complex types) and the
strides of 3072 bytes (4 and 5 with 8 threads); the padded `herk!` of the
complex types at 24, 32 and 48 on `f993c03d`, where `old`, `plain` and
`narrow` run the same code (processes 11 and 12 with 8 threads and 13 with
16, subdirectory `mapping`); and the tree after (subdirectory `after`).

### Tiles and orders of the triangle route

The time of `narrow` over that of `old`, by the least times over the
processes, with 1, 8 and 16 callers, for `k = n` and dense operands on
`b4f9d4d4`. The flags name the triangle, `op(A)` and, for `gemmt!`,
`op(B)`.

Float32:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.81 0.83 0.81 | 0.82 0.83 0.81 | 0.84 0.83 1.01 | 0.83 0.82 0.82 |  |  |  |
| 32 | 0.79 0.79 0.80 | 0.73 0.72 0.75 | 0.77 0.79 0.81 | 0.78 0.79 0.82 |  |  |  |
| 48 | 0.88 0.87 0.87 | 0.90 0.90 0.91 | 0.88 0.87 0.86 | 0.90 0.90 0.89 |  |  |  |
| 64 | 0.89 0.89 0.91 | 0.87 0.87 0.88 | 0.95 0.89 0.84 | 0.92 0.90 0.81 | 0.91 0.85 0.85 | 0.91 0.90 0.72 | 0.95 0.94 0.86 |
| 96 | 0.91 0.91 0.83 | 0.98 0.96 0.89 | 0.89 0.90 0.80 | 0.93 0.93 0.80 |  |  | 0.95 0.95 0.86 |
| 120 | 0.93 0.92 0.86 | 1.00 1.01 0.90 | 0.88 0.91 0.83 | 0.89 0.91 0.83 |  |  |  |
| 128 | 0.96 0.91 0.86 | 0.93 0.93 0.89 | 0.87 0.88 0.88 | 0.92 0.85 0.79 | 0.94 0.91 0.85 | 0.91 0.90 0.86 | 0.91 0.88 0.84 |
| 136 | 0.89 0.93 0.83 | 0.94 0.97 0.91 | 0.90 0.90 0.83 | 0.87 0.95 0.86 |  |  |  |
| 192 | 0.88 0.89 0.85 | 0.95 0.96 0.89 | 0.86 0.88 0.83 | 0.86 0.88 0.82 |  |  |  |
| 200 | 0.87 0.90 0.84 | 1.02 0.96 0.90 | 0.83 0.86 0.83 | 0.85 0.87 0.82 | 0.88 0.92 0.87 | 0.90 0.92 0.87 | 0.91 0.93 0.88 |
| 240 | 0.83 0.85 0.83 | 0.93 0.91 0.90 | 0.82 0.86 0.85 | 0.85 0.82 0.85 |  |  |  |
| 256 | 0.93 0.95 0.72 | 0.85 0.84 0.61 | 1.03 0.98 0.79 | 0.97 0.92 0.78 | 0.93 0.91 0.72 | 0.90 0.87 0.71 | 0.81 0.82 0.71 |
| 264 | 0.78 0.83 0.69 | 0.84 0.86 0.60 | 0.92 0.87 0.67 | 0.91 0.83 0.70 |  |  |  |
| 288 | 0.88 0.88 0.66 | 0.82 0.81 0.55 | 0.97 0.93 0.73 | 0.85 0.89 0.74 |  |  | 0.82 0.80 0.66 |
| 320 | 0.96 1.00 0.66 | 0.87 0.87 0.57 | 1.01 0.97 0.82 | 0.92 0.93 0.84 | 0.92 0.88 0.78 | 0.82 0.86 0.82 | 0.88 0.88 0.75 |
| 352 | 0.95 0.95 0.65 | 0.86 0.83 0.59 | 0.98 0.94 0.83 | 1.05 0.92 0.85 |  |  |  |
| 384 | 1.03 0.98 0.77 | 0.94 0.86 0.64 | 1.07 1.03 0.93 | 1.00 0.94 0.94 |  |  | 0.89 0.95 0.91 |
| 480 | 1.13 1.04 0.91 | 1.03 0.89 0.73 |  |  |  |  |  |
| 512 | 1.16 1.08 1.10 | 1.03 0.87 0.92 |  |  |  |  |  |

Float64:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.78 0.78 0.80 | 0.81 0.82 0.84 | 0.83 0.82 0.84 | 0.82 0.85 0.83 |  |  |  |
| 32 | 0.77 0.77 0.78 | 0.70 0.70 0.72 | 0.79 0.76 1.15 | 0.79 0.79 0.77 |  |  |  |
| 48 | 0.81 0.83 0.81 | 0.87 0.87 0.95 | 0.86 1.21 0.65 | 0.86 0.87 0.75 |  |  |  |
| 64 | 0.83 0.82 0.70 | 0.86 0.88 0.75 | 0.78 0.78 0.68 | 0.78 0.78 0.72 | 0.86 0.84 0.81 | 0.85 0.84 0.79 | 0.85 0.76 0.72 |
| 96 | 0.89 0.82 0.75 | 0.98 0.98 0.93 | 0.83 0.78 0.77 | 0.79 0.82 0.73 |  |  | 0.78 0.79 0.69 |
| 120 | 0.78 0.78 0.76 | 0.97 0.95 0.88 | 0.76 0.77 0.76 | 0.76 0.79 0.76 |  |  |  |
| 128 | 0.79 0.76 0.59 | 0.75 0.78 0.57 | 0.78 0.81 0.61 | 0.76 0.79 0.55 | 0.76 0.78 0.58 | 0.77 0.79 0.56 | 0.72 0.78 0.48 |
| 136 | 0.81 0.76 0.74 | 0.97 0.87 0.85 | 0.80 0.77 0.78 | 0.81 0.79 0.76 |  |  |  |
| 192 | 0.74 0.77 0.79 | 0.99 0.91 0.90 | 0.78 0.81 0.80 | 0.80 0.81 0.83 |  |  |  |
| 200 | 0.74 0.80 0.77 | 0.87 0.90 0.86 | 0.79 0.80 0.82 | 0.73 0.82 0.83 | 0.89 0.91 0.90 | 0.79 0.90 0.92 | 0.79 0.80 0.86 |
| 240 | 0.72 0.82 0.81 | 0.96 0.93 0.83 | 0.80 0.83 0.81 | 0.82 0.83 0.82 |  |  |  |
| 256 | 0.86 0.74 0.68 | 0.86 0.72 0.55 | 1.02 0.86 0.96 | 1.02 0.85 0.95 | 0.97 0.88 0.95 | 0.97 0.87 0.97 | 0.86 0.75 0.90 |
| 264 | 0.84 0.74 0.60 | 0.78 0.71 0.51 | 0.91 0.76 0.90 | 0.89 0.80 0.89 |  |  |  |
| 288 | 0.88 0.78 0.71 | 0.78 0.72 0.63 | 1.00 0.85 1.03 | 0.97 0.89 1.04 |  |  | 0.91 0.85 1.00 |
| 320 | 0.92 0.77 0.84 | 0.88 0.76 0.74 | 1.04 0.92 1.13 | 1.02 0.98 1.12 | 1.01 1.00 1.14 | 0.98 1.01 1.16 | 0.93 0.87 1.09 |
| 352 | 0.97 0.87 0.96 | 0.94 0.74 0.84 | 1.08 0.98 1.24 | 1.03 1.06 1.23 |  |  |  |
| 384 | 0.98 0.91 1.03 | 0.95 0.77 0.94 | 1.10 1.16 1.32 | 1.12 1.12 1.25 |  |  | 1.07 1.07 1.19 |
| 480 | 1.07 1.17 1.44 | 1.40 0.90 1.31 |  |  |  |  |  |
| 512 | 1.59 1.42 1.72 | 1.54 1.39 1.40 |  |  |  |  |  |

ComplexF32:

| Order | herk LN | herk UN | her2k LN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.81 0.82 0.84 | 0.84 0.84 0.85 | 0.83 0.82 0.85 | 0.79 0.82 0.83 |  |  |  |  |
| 32 | 0.82 0.82 0.81 | 0.80 0.79 0.77 | 0.81 0.81 0.69 | 0.81 0.82 0.78 |  |  |  |  |
| 48 | 0.87 0.89 0.84 | 0.94 0.92 0.88 | 0.85 0.86 0.82 | 0.86 0.86 0.81 |  |  |  |  |
| 64 | 0.87 0.85 0.82 | 0.87 0.87 0.86 | 0.85 0.85 0.84 | 0.91 0.84 0.82 | 0.82 0.88 0.86 | 0.85 0.87 0.86 | 0.84 0.80 0.81 | 0.89 0.85 0.82 |
| 96 | 0.93 0.98 0.93 | 0.94 0.98 0.92 | 0.95 0.99 0.99 | 0.94 1.00 0.96 |  |  | 0.87 0.91 0.86 |  |
| 120 | 0.86 0.89 0.81 | 0.90 0.96 0.85 | 0.86 0.93 0.83 | 0.85 0.92 0.75 |  |  |  |  |
| 128 | 0.98 1.02 0.85 | 0.93 0.99 0.81 | 0.98 1.07 0.86 | 0.99 1.06 0.80 | 0.96 1.05 0.84 | 0.92 1.04 0.79 | 0.90 0.96 0.75 | 1.00 1.06 0.80 |
| 136 | 0.87 0.90 0.74 | 0.91 0.98 0.78 | 0.90 0.99 0.78 | 0.91 0.98 0.73 |  |  |  |  |
| 192 | 1.06 1.08 0.85 | 0.98 1.06 0.76 | 0.92 1.10 0.91 | 0.92 1.06 0.93 |  |  |  |  |
| 200 | 1.00 1.02 0.76 | 0.88 1.04 0.71 | 1.03 1.05 0.87 | 0.86 1.01 0.89 | 0.97 1.06 0.88 | 1.05 1.02 0.89 | 0.95 0.95 0.82 | 0.92 1.00 0.91 |
| 240 | 0.96 1.10 0.88 | 0.98 1.06 0.76 | 1.16 1.17 1.17 | 1.07 1.13 1.19 |  |  |  |  |
| 256 | 1.11 1.15 1.07 | 0.97 1.06 0.94 | 1.28 1.24 1.37 | 1.13 1.20 1.36 | 1.40 1.24 1.32 | 1.29 1.24 1.36 | 1.09 1.14 1.30 |  |
| 264 | 0.96 1.07 0.89 | 0.96 1.06 0.79 | 1.22 1.10 1.19 | 1.23 1.10 1.15 |  |  |  |  |
| 288 | 1.15 1.17 1.05 | 1.12 1.07 0.92 | 1.33 1.23 1.42 | 1.33 1.25 1.42 |  |  | 1.25 1.19 1.30 |  |
| 320 | 1.08 1.17 1.16 | 1.12 1.03 1.00 | 1.40 1.34 1.55 | 1.40 1.41 1.59 | 1.31 1.27 1.45 | 1.32 1.31 1.44 | 1.27 1.29 1.44 |  |
| 352 | 1.26 1.17 1.37 | 1.16 1.05 1.12 | 1.46 1.40 1.64 | 1.44 1.48 1.65 |  |  |  |  |
| 384 | 1.39 1.29 1.45 | 1.16 1.13 1.22 | 1.57 1.55 1.74 | 1.55 1.59 1.73 |  |  | 1.38 1.42 1.56 |  |
| 480 | 1.44 1.64 1.95 | 1.57 1.31 1.68 |  |  |  |  |  |  |
| 512 | 1.98 2.11 2.30 | 2.23 1.89 1.95 |  |  |  |  |  |  |

ComplexF64:

| Order | her2k LN | herk LN | herk UN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.80 0.80 0.79 | 0.75 0.83 0.80 | 0.81 0.81 0.81 | 0.81 0.81 0.79 |  |  |  |  |
| 32 | 0.76 0.75 0.73 | 0.81 0.78 0.77 | 0.72 0.71 0.67 | 0.77 0.77 0.75 |  |  |  |  |
| 48 | 0.89 0.84 0.83 | 0.79 0.85 0.85 | 0.87 0.88 0.90 | 0.84 0.79 0.83 |  |  |  |  |
| 64 | 0.85 0.85 0.85 | 0.84 0.83 0.82 | 0.80 0.80 0.79 | 0.80 0.84 0.82 | 0.75 0.81 0.83 | 0.76 0.81 0.78 | 0.78 0.81 0.75 | 0.82 0.85 0.83 |
| 96 | 0.94 0.97 0.95 | 0.85 0.93 0.95 | 1.02 0.98 0.96 | 0.93 0.98 0.95 |  |  | 0.92 0.87 0.92 |  |
| 120 | 0.94 0.97 0.97 | 0.95 0.97 0.97 | 0.91 1.01 1.02 | 0.82 0.98 0.99 |  |  |  |  |
| 128 | 1.04 1.06 0.88 | 0.95 0.98 0.77 | 0.90 0.92 0.71 | 1.00 0.98 0.89 | 0.98 0.99 0.85 | 0.97 0.93 0.88 | 0.92 0.86 0.80 | 1.01 0.99 0.88 |
| 136 | 1.04 1.03 0.87 | 1.08 0.96 0.76 | 0.95 0.96 0.73 | 0.99 0.97 0.93 |  |  |  |  |
| 192 | 1.13 1.19 1.37 | 1.15 1.04 0.94 | 1.07 0.97 0.86 | 1.36 1.23 1.46 |  |  |  |  |
| 200 | 1.13 1.19 1.48 | 1.16 1.04 1.04 | 1.04 0.95 0.95 | 1.31 1.29 1.52 | 1.28 1.17 1.49 | 1.29 1.28 1.52 | 1.24 1.13 1.26 | 1.31 1.26 1.54 |
| 240 | 1.42 1.52 1.95 | 1.19 1.26 1.52 | 1.38 1.07 1.35 | 1.42 1.69 1.90 |  |  |  |  |
| 256 | 2.16 2.01 2.12 | 1.85 1.58 1.86 | 1.84 1.44 1.66 | 2.29 2.01 2.16 | 2.16 2.02 2.12 | 2.06 2.07 2.06 | 2.14 1.82 1.94 |  |
| 264 | 1.69 1.64 1.89 | 1.51 1.07 1.62 | 1.42 1.02 1.30 | 1.74 1.63 1.87 |  |  |  |  |
| 288 | 1.82 1.79 2.15 | 1.62 1.41 1.76 | 1.30 1.19 1.64 | 1.71 1.79 2.16 |  |  | 1.63 1.65 1.95 |  |
| 320 | 1.90 1.92 2.34 | 1.41 1.51 1.96 | 1.69 1.33 1.85 | 1.89 1.87 2.33 | 1.91 1.82 2.17 | 1.90 1.79 2.20 | 1.83 1.62 2.11 |  |
| 352 | 1.90 2.01 2.53 | 1.83 1.66 2.28 | 1.64 1.46 2.13 | 1.88 2.04 2.54 |  |  |  |  |
| 384 | 2.01 2.15 2.69 | 1.90 1.78 2.41 | 1.86 1.53 2.32 | 2.09 2.11 2.66 |  |  | 1.87 1.95 2.52 |  |
| 480 |  | 2.20 2.31 3.44 | 2.13 2.05 3.39 |  |  |  |  |  |
| 512 |  | 2.66 2.66 3.69 | 2.60 2.51 3.68 |  |  |  |  |  |

The time of `tile` over that of `old`, the route with the tile of the
profile against the selection by the thresholds:

Float32:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.95 0.98 0.96 | 0.96 0.97 0.95 | 1.01 0.98 0.97 | 0.97 0.94 0.95 |  |  |  |
| 32 | 0.99 0.98 0.99 | 1.01 0.99 0.98 | 0.97 0.98 0.99 | 0.96 0.97 0.97 |  |  |  |
| 48 | 0.98 1.00 1.00 | 1.00 0.98 0.98 | 1.00 0.98 0.98 | 0.98 0.99 1.00 |  |  |  |
| 64 | 1.01 1.00 1.02 | 1.00 0.99 0.99 | 1.00 0.98 1.01 | 1.00 0.97 1.08 | 1.01 0.95 1.01 | 1.01 0.99 0.84 | 0.99 1.01 0.97 |
| 96 | 1.00 1.00 1.00 | 1.00 1.00 0.95 | 1.00 0.98 1.01 | 1.01 1.03 0.97 |  |  | 1.01 1.01 1.03 |
| 120 | 1.00 1.00 1.03 | 1.00 1.00 1.00 | 1.00 1.01 1.00 | 1.01 1.01 1.00 |  |  |  |
| 128 | 1.06 1.00 1.00 | 1.00 1.00 1.02 | 1.00 1.00 1.00 | 1.06 0.99 0.97 | 1.03 1.01 1.03 | 1.00 1.00 0.97 | 1.04 1.00 1.01 |
| 136 | 0.99 1.00 0.98 | 1.00 1.00 1.00 | 1.06 1.00 1.00 | 1.00 1.05 1.00 |  |  |  |
| 192 | 1.00 1.00 1.00 | 1.00 1.00 1.00 | 1.01 1.01 1.00 | 1.00 1.00 1.00 |  |  |  |
| 200 | 0.99 0.99 1.00 | 1.00 0.99 1.00 | 1.02 1.00 0.99 | 1.01 0.99 1.00 | 1.01 0.99 1.00 | 0.99 1.01 1.00 | 1.01 0.99 1.00 |
| 240 | 0.98 0.99 0.99 | 1.00 1.00 0.99 | 0.99 1.01 0.99 | 1.00 1.01 0.99 |  |  |  |
| 256 | 1.15 1.10 0.87 | 0.92 0.92 0.70 | 1.19 1.12 0.92 | 1.15 1.07 0.91 | 1.00 0.99 0.80 | 0.99 0.91 0.77 | 0.93 0.93 0.79 |
| 264 | 1.03 0.95 0.78 | 0.94 0.91 0.68 | 1.07 0.99 0.74 | 1.06 0.95 0.76 |  |  |  |
| 288 | 1.08 1.03 0.78 | 0.93 0.88 0.63 | 1.14 1.06 0.82 | 1.12 1.02 0.80 |  |  | 0.92 0.90 0.74 |
| 320 | 1.16 1.13 0.78 | 0.95 0.95 0.64 | 1.18 1.09 0.91 | 1.19 1.05 0.89 | 1.04 0.96 0.83 | 1.04 0.90 0.86 | 1.02 0.96 0.80 |
| 352 | 1.15 1.07 0.75 | 0.94 0.89 0.65 | 1.13 1.06 0.90 | 1.12 1.01 0.92 |  |  |  |
| 384 | 1.23 1.12 0.86 | 1.00 0.91 0.70 | 1.27 1.12 1.04 | 1.22 1.12 1.03 |  |  | 1.07 1.01 0.96 |
| 480 | 1.30 1.12 1.05 | 1.07 0.93 0.82 |  |  |  |  |  |
| 512 | 1.29 1.15 1.29 | 1.05 0.90 0.99 |  |  |  |  |  |

Float64:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.93 0.95 0.96 | 0.95 0.96 1.78 | 1.00 0.99 0.97 | 1.00 1.05 0.97 |  |  |  |
| 32 | 0.99 0.99 0.98 | 0.98 0.97 0.98 | 1.01 0.98 0.99 | 0.99 0.98 0.98 |  |  |  |
| 48 | 0.99 1.01 1.31 | 0.99 0.99 0.98 | 1.00 1.33 0.87 | 0.99 0.97 0.98 |  |  |  |
| 64 | 0.98 0.98 0.93 | 0.99 0.99 0.92 | 0.97 0.98 0.99 | 0.98 0.98 1.03 | 1.04 1.00 1.02 | 1.00 0.98 1.00 | 1.00 0.99 1.03 |
| 96 | 1.07 1.00 0.94 | 1.01 0.99 1.03 | 1.02 1.00 1.00 | 0.96 1.03 1.03 |  |  | 1.00 1.00 0.93 |
| 120 | 1.00 1.00 1.06 | 1.02 1.00 0.99 | 1.01 1.01 1.00 | 1.00 1.00 1.00 |  |  |  |
| 128 | 1.04 1.01 0.79 | 0.88 0.89 0.69 | 1.03 1.05 0.79 | 1.03 1.03 0.71 | 0.89 0.91 0.70 | 0.90 0.89 0.69 | 0.95 0.99 0.64 |
| 136 | 1.06 1.01 1.00 | 1.08 0.99 0.99 | 1.05 1.00 1.00 | 1.06 1.00 0.99 |  |  |  |
| 192 | 1.00 1.00 0.98 | 1.01 1.01 1.00 | 1.00 1.00 1.01 | 1.00 1.00 1.01 |  |  |  |
| 200 | 0.95 1.01 0.98 | 0.98 1.03 0.97 | 1.00 0.99 1.01 | 0.93 1.01 1.02 | 0.99 1.00 1.01 | 0.98 1.00 0.99 | 1.00 0.98 0.97 |
| 240 | 0.99 1.00 0.96 | 0.95 1.00 0.95 | 0.97 1.00 1.02 | 1.01 1.00 1.01 |  |  |  |
| 256 | 0.94 0.92 0.85 | 0.90 0.77 0.61 | 1.21 1.04 1.17 | 1.23 1.03 1.18 | 1.09 0.95 1.09 | 1.06 0.95 1.12 | 1.02 0.86 1.04 |
| 264 | 0.99 0.87 0.68 | 0.78 0.75 0.57 | 1.12 0.92 1.06 | 1.12 0.92 1.01 |  |  |  |
| 288 | 1.08 0.94 0.87 | 0.83 0.76 0.74 | 1.18 0.96 1.23 | 1.17 1.02 1.23 |  |  | 1.08 0.95 1.09 |
| 320 | 1.11 0.94 0.97 | 0.85 0.70 0.84 | 1.27 1.13 1.34 | 1.26 1.08 1.32 | 1.07 1.07 1.27 | 1.06 1.07 1.28 | 1.12 1.03 1.23 |
| 352 | 1.08 0.94 1.13 | 0.96 0.76 0.91 | 1.30 1.19 1.43 | 1.33 1.24 1.42 |  |  |  |
| 384 | 1.23 1.02 1.20 | 0.93 0.77 0.98 | 1.31 1.31 1.52 | 1.34 1.32 1.43 |  |  | 1.24 1.20 1.37 |
| 480 | 1.41 1.23 1.57 | 1.29 0.89 1.47 |  |  |  |  |  |
| 512 | 1.74 1.67 2.20 | 1.36 1.51 1.92 |  |  |  |  |  |

ComplexF32:

| Order | herk LN | herk UN | her2k LN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.98 0.98 0.99 | 0.98 0.98 0.99 | 1.00 0.98 0.99 | 0.97 0.97 0.97 |  |  |  |  |
| 32 | 0.98 0.99 0.99 | 0.99 1.00 0.99 | 0.99 0.99 0.99 | 0.99 0.99 0.99 |  |  |  |  |
| 48 | 0.99 0.99 1.00 | 1.02 1.00 1.00 | 0.99 1.00 1.00 | 1.00 1.00 0.99 |  |  |  |  |
| 64 | 1.00 0.99 1.00 | 1.01 0.99 1.00 | 0.99 0.99 0.99 | 1.01 1.00 1.00 | 0.95 1.00 1.01 | 1.00 0.99 1.00 | 1.00 1.00 1.00 | 1.05 0.96 0.99 |
| 96 | 1.07 1.11 1.10 | 1.01 1.04 1.00 | 1.08 1.14 1.14 | 1.07 1.13 1.12 |  |  | 1.01 1.09 1.03 |  |
| 120 | 0.96 1.01 0.94 | 0.97 1.00 0.90 | 0.99 1.04 0.94 | 0.98 1.04 0.85 |  |  |  |  |
| 128 | 1.09 1.13 0.98 | 1.04 1.07 0.90 | 1.10 1.18 0.98 | 1.10 1.16 0.91 | 1.07 1.11 0.91 | 1.06 1.10 0.85 | 1.04 1.12 0.86 | 1.12 1.17 0.91 |
| 136 | 0.96 1.00 0.85 | 0.99 1.03 0.84 | 1.00 1.08 0.87 | 1.01 1.06 0.81 |  |  |  |  |
| 192 | 1.11 1.11 0.91 | 1.04 1.01 0.75 | 1.00 1.14 0.94 | 1.12 1.09 0.97 |  |  |  |  |
| 200 | 1.08 1.04 0.81 | 0.95 1.01 0.73 | 1.07 1.06 0.90 | 1.05 1.00 0.92 | 1.05 1.03 0.88 | 1.04 0.98 0.92 | 0.98 0.97 0.84 | 1.04 1.01 0.92 |
| 240 | 1.24 1.15 0.88 | 1.06 0.94 0.73 | 1.07 1.17 1.21 | 1.07 1.12 1.23 |  |  |  |  |
| 256 | 1.19 1.05 1.11 | 0.96 1.01 0.89 | 1.28 1.19 1.43 | 1.12 1.24 1.49 | 1.09 1.18 1.33 | 1.22 1.14 1.43 | 1.25 1.15 1.29 |  |
| 264 | 1.02 1.08 0.91 | 0.95 0.98 0.78 | 1.20 1.09 1.25 | 1.08 1.10 1.21 |  |  |  |  |
| 288 | 1.20 1.14 1.05 | 1.05 0.98 0.91 | 1.23 1.15 1.44 | 1.39 1.20 1.44 |  |  | 1.24 1.17 1.28 |  |
| 320 | 1.08 1.12 1.18 | 1.08 0.95 1.01 | 1.26 1.23 1.56 | 1.33 1.23 1.61 | 1.18 1.17 1.46 | 1.34 1.21 1.47 | 1.25 1.18 1.40 |  |
| 352 | 1.30 1.15 1.35 | 1.10 0.97 1.14 | 1.29 1.37 1.69 | 1.34 1.38 1.68 |  |  |  |  |
| 384 | 1.13 1.20 1.43 | 1.03 0.99 1.22 | 1.39 1.47 1.79 | 1.45 1.51 1.77 |  |  | 1.31 1.40 1.53 |  |
| 480 | 1.37 1.47 1.93 | 1.30 1.13 1.63 |  |  |  |  |  |  |
| 512 | 1.77 1.83 2.37 | 1.94 1.62 1.99 |  |  |  |  |  |  |

ComplexF64:

| Order | her2k LN | herk LN | herk UN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 1.04 0.99 0.99 | 0.94 1.02 0.99 | 0.98 0.99 0.98 | 0.97 0.98 1.00 |  |  |  |  |
| 32 | 1.00 0.99 0.97 | 0.99 1.00 1.00 | 1.00 0.99 0.96 | 0.97 1.00 0.99 |  |  |  |  |
| 48 | 1.06 1.00 1.00 | 0.94 1.00 0.97 | 0.99 1.00 1.03 | 1.00 1.00 1.00 |  |  |  |  |
| 64 | 0.92 0.97 0.97 | 0.97 0.96 0.93 | 0.92 0.92 0.85 | 0.94 0.97 0.98 | 0.88 0.93 0.94 | 0.89 0.92 0.96 | 0.91 0.94 0.89 | 0.95 0.97 0.96 |
| 96 | 1.02 1.00 1.00 | 1.00 1.00 1.00 | 1.04 1.00 1.00 | 1.02 1.00 1.02 |  |  | 1.01 1.00 0.99 |  |
| 120 | 1.00 1.00 1.00 | 1.02 1.00 1.00 | 0.95 1.00 1.00 | 1.02 1.00 1.00 |  |  |  |  |
| 128 | 0.99 1.08 0.89 | 0.98 1.01 0.78 | 0.95 0.95 0.70 | 1.04 0.99 0.92 | 0.99 1.03 0.85 | 0.99 0.94 0.88 | 0.99 0.90 0.81 | 1.03 0.98 0.88 |
| 136 | 1.04 1.02 0.86 | 1.02 0.99 0.79 | 0.95 0.93 0.72 | 0.88 0.95 0.86 |  |  |  |  |
| 192 | 1.22 1.13 1.44 | 1.08 1.01 0.93 | 0.99 0.93 0.84 | 1.21 1.15 1.48 |  |  |  |  |
| 200 | 1.16 1.13 1.50 | 0.98 0.96 1.03 | 0.99 0.91 0.96 | 1.12 1.23 1.56 | 1.20 1.11 1.50 | 1.17 1.16 1.54 | 1.24 1.05 1.20 | 1.22 1.21 1.55 |
| 240 | 1.48 1.50 1.96 | 1.37 1.12 1.44 | 1.00 1.01 1.34 | 1.50 1.58 1.95 |  |  |  |  |
| 256 | 1.91 1.83 2.21 | 1.34 1.45 1.76 | 1.64 1.33 1.52 | 1.96 1.83 2.24 | 1.92 1.84 2.09 | 1.97 1.85 2.04 | 2.05 1.66 1.97 |  |
| 264 | 1.57 1.50 1.93 | 1.38 1.09 1.57 | 1.30 0.92 1.33 | 1.55 1.47 1.91 |  |  |  |  |
| 288 | 1.60 1.64 2.14 | 1.28 1.22 1.79 | 1.41 1.05 1.61 | 1.69 1.61 2.17 |  |  | 1.57 1.46 1.95 |  |
| 320 | 1.69 1.70 2.31 | 1.60 1.36 1.97 | 1.50 1.20 1.86 | 1.66 1.69 2.30 | 1.71 1.65 2.16 | 1.71 1.63 2.20 | 1.54 1.56 2.08 |  |
| 352 | 1.68 1.82 2.48 | 1.55 1.49 2.16 | 1.41 1.29 2.04 | 1.65 1.75 2.49 |  |  |  |  |
| 384 | 1.74 1.91 2.63 | 1.83 1.58 2.35 | 1.59 1.38 2.20 | 1.75 1.84 2.63 |  |  | 1.94 1.76 2.44 |  |
| 480 |  | 2.17 2.01 3.32 | 1.84 1.78 3.03 |  |  |  |  |  |
| 512 |  | 2.23 2.40 3.75 | 2.32 2.27 3.53 |  |  |  |  |  |

The time of `narrow` over that of `tile`, the two tiles on the same
route without a workspace:

Float32:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.85 0.84 0.85 | 0.86 0.85 0.85 | 0.84 0.85 1.04 | 0.85 0.87 0.86 |  |  |  |
| 32 | 0.80 0.80 0.81 | 0.73 0.73 0.77 | 0.79 0.80 0.82 | 0.82 0.82 0.84 |  |  |  |
| 48 | 0.89 0.88 0.87 | 0.90 0.91 0.93 | 0.88 0.89 0.88 | 0.91 0.91 0.88 |  |  |  |
| 64 | 0.88 0.90 0.90 | 0.87 0.87 0.89 | 0.94 0.91 0.83 | 0.93 0.93 0.75 | 0.91 0.89 0.84 | 0.89 0.91 0.86 | 0.95 0.94 0.88 |
| 96 | 0.90 0.91 0.84 | 0.98 0.97 0.94 | 0.89 0.92 0.80 | 0.92 0.90 0.82 |  |  | 0.94 0.94 0.83 |
| 120 | 0.92 0.92 0.84 | 1.00 1.00 0.90 | 0.88 0.91 0.83 | 0.88 0.91 0.84 |  |  |  |
| 128 | 0.91 0.90 0.86 | 0.93 0.93 0.87 | 0.88 0.88 0.87 | 0.87 0.86 0.82 | 0.91 0.90 0.82 | 0.91 0.90 0.89 | 0.87 0.88 0.83 |
| 136 | 0.90 0.92 0.85 | 0.94 0.97 0.92 | 0.85 0.90 0.83 | 0.88 0.91 0.86 |  |  |  |
| 192 | 0.88 0.89 0.85 | 0.95 0.96 0.89 | 0.85 0.87 0.83 | 0.86 0.88 0.82 |  |  |  |
| 200 | 0.87 0.91 0.84 | 1.01 0.97 0.90 | 0.82 0.86 0.84 | 0.85 0.87 0.82 | 0.88 0.93 0.87 | 0.91 0.91 0.88 | 0.90 0.94 0.88 |
| 240 | 0.85 0.86 0.83 | 0.93 0.92 0.91 | 0.83 0.86 0.85 | 0.85 0.81 0.86 |  |  |  |
| 256 | 0.81 0.86 0.84 | 0.92 0.91 0.87 | 0.87 0.87 0.85 | 0.84 0.86 0.85 | 0.92 0.92 0.91 | 0.91 0.96 0.92 | 0.87 0.88 0.89 |
| 264 | 0.76 0.87 0.88 | 0.89 0.94 0.89 | 0.86 0.87 0.89 | 0.86 0.88 0.92 |  |  |  |
| 288 | 0.82 0.85 0.85 | 0.88 0.92 0.87 | 0.85 0.88 0.88 | 0.76 0.88 0.92 |  |  | 0.89 0.89 0.89 |
| 320 | 0.82 0.89 0.85 | 0.91 0.92 0.89 | 0.86 0.89 0.90 | 0.77 0.88 0.93 | 0.89 0.92 0.94 | 0.79 0.95 0.96 | 0.87 0.91 0.94 |
| 352 | 0.83 0.89 0.87 | 0.91 0.93 0.90 | 0.86 0.89 0.92 | 0.93 0.91 0.93 |  |  |  |
| 384 | 0.84 0.88 0.89 | 0.93 0.94 0.92 | 0.84 0.92 0.89 | 0.82 0.85 0.91 |  |  | 0.83 0.94 0.95 |
| 480 | 0.87 0.92 0.86 | 0.96 0.96 0.88 |  |  |  |  |  |
| 512 | 0.90 0.94 0.86 | 0.98 0.97 0.94 |  |  |  |  |  |

Float64:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.85 0.82 0.84 | 0.85 0.85 0.47 | 0.83 0.83 0.87 | 0.82 0.81 0.85 |  |  |  |
| 32 | 0.78 0.78 0.80 | 0.71 0.72 0.73 | 0.78 0.78 1.16 | 0.80 0.80 0.79 |  |  |  |
| 48 | 0.81 0.82 0.62 | 0.88 0.87 0.96 | 0.86 0.91 0.75 | 0.87 0.90 0.76 |  |  |  |
| 64 | 0.85 0.84 0.75 | 0.88 0.89 0.82 | 0.81 0.80 0.69 | 0.80 0.80 0.70 | 0.82 0.84 0.80 | 0.86 0.86 0.79 | 0.85 0.77 0.71 |
| 96 | 0.83 0.82 0.80 | 0.97 1.00 0.91 | 0.82 0.78 0.77 | 0.82 0.80 0.71 |  |  | 0.78 0.78 0.74 |
| 120 | 0.78 0.78 0.72 | 0.95 0.95 0.89 | 0.75 0.77 0.76 | 0.76 0.79 0.76 |  |  |  |
| 128 | 0.76 0.75 0.75 | 0.85 0.87 0.82 | 0.76 0.76 0.78 | 0.74 0.77 0.77 | 0.86 0.86 0.82 | 0.86 0.89 0.81 | 0.75 0.78 0.75 |
| 136 | 0.76 0.75 0.74 | 0.90 0.88 0.85 | 0.76 0.77 0.78 | 0.77 0.79 0.77 |  |  |  |
| 192 | 0.74 0.77 0.80 | 0.98 0.91 0.90 | 0.78 0.81 0.80 | 0.80 0.81 0.82 |  |  |  |
| 200 | 0.78 0.80 0.79 | 0.89 0.88 0.89 | 0.79 0.80 0.81 | 0.78 0.82 0.82 | 0.89 0.91 0.89 | 0.81 0.91 0.93 | 0.78 0.81 0.88 |
| 240 | 0.73 0.82 0.84 | 1.01 0.94 0.88 | 0.82 0.83 0.80 | 0.82 0.83 0.81 |  |  |  |
| 256 | 0.91 0.81 0.79 | 0.95 0.94 0.91 | 0.84 0.83 0.82 | 0.82 0.83 0.81 | 0.89 0.93 0.87 | 0.92 0.91 0.86 | 0.85 0.88 0.87 |
| 264 | 0.85 0.85 0.88 | 1.00 0.96 0.89 | 0.81 0.83 0.85 | 0.79 0.87 0.88 |  |  |  |
| 288 | 0.81 0.83 0.82 | 0.94 0.96 0.85 | 0.84 0.88 0.83 | 0.83 0.87 0.85 |  |  | 0.84 0.89 0.91 |
| 320 | 0.83 0.83 0.86 | 1.04 1.08 0.87 | 0.82 0.81 0.85 | 0.81 0.91 0.85 | 0.94 0.93 0.90 | 0.93 0.95 0.90 | 0.84 0.85 0.88 |
| 352 | 0.90 0.93 0.85 | 0.98 0.98 0.93 | 0.83 0.82 0.87 | 0.78 0.86 0.87 |  |  |  |
| 384 | 0.79 0.89 0.85 | 1.02 0.99 0.96 | 0.84 0.88 0.87 | 0.83 0.85 0.87 |  |  | 0.87 0.89 0.87 |
| 480 | 0.76 0.95 0.92 | 1.09 1.01 0.89 |  |  |  |  |  |
| 512 | 0.92 0.85 0.78 | 1.13 0.92 0.73 |  |  |  |  |  |

ComplexF32:

| Order | herk LN | herk UN | her2k LN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.82 0.83 0.85 | 0.85 0.85 0.86 | 0.83 0.84 0.86 | 0.81 0.84 0.85 |  |  |  |  |
| 32 | 0.84 0.83 0.82 | 0.81 0.79 0.78 | 0.82 0.82 0.69 | 0.82 0.83 0.79 |  |  |  |  |
| 48 | 0.88 0.89 0.84 | 0.92 0.93 0.88 | 0.86 0.86 0.82 | 0.86 0.86 0.82 |  |  |  |  |
| 64 | 0.87 0.85 0.83 | 0.86 0.87 0.86 | 0.85 0.85 0.85 | 0.90 0.85 0.82 | 0.87 0.88 0.85 | 0.85 0.88 0.86 | 0.85 0.80 0.81 | 0.85 0.88 0.82 |
| 96 | 0.86 0.88 0.85 | 0.94 0.95 0.92 | 0.88 0.88 0.87 | 0.88 0.88 0.86 |  |  | 0.86 0.84 0.84 |  |
| 120 | 0.89 0.89 0.86 | 0.93 0.96 0.94 | 0.87 0.89 0.88 | 0.87 0.89 0.89 |  |  |  |  |
| 128 | 0.90 0.90 0.87 | 0.89 0.92 0.90 | 0.89 0.91 0.88 | 0.90 0.92 0.88 | 0.90 0.94 0.93 | 0.86 0.94 0.93 | 0.87 0.86 0.87 | 0.89 0.91 0.89 |
| 136 | 0.91 0.90 0.87 | 0.92 0.95 0.93 | 0.90 0.92 0.90 | 0.91 0.93 0.90 |  |  |  |  |
| 192 | 0.96 0.97 0.93 | 0.94 1.06 1.01 | 0.92 0.96 0.96 | 0.82 0.98 0.96 |  |  |  |  |
| 200 | 0.92 0.98 0.93 | 0.92 1.03 0.97 | 0.96 0.99 0.97 | 0.82 1.01 0.97 | 0.92 1.03 1.00 | 1.01 1.04 0.97 | 0.97 0.98 0.98 | 0.88 1.00 0.99 |
| 240 | 0.77 0.96 1.00 | 0.92 1.13 1.05 | 1.08 0.99 0.97 | 1.00 1.01 0.97 |  |  |  |  |
| 256 | 0.93 1.09 0.97 | 1.01 1.05 1.06 | 1.00 1.04 0.96 | 1.00 0.97 0.92 | 1.29 1.06 0.99 | 1.06 1.08 0.95 | 0.88 0.99 1.01 |  |
| 264 | 0.94 0.99 0.98 | 1.01 1.08 1.01 | 1.02 1.01 0.95 | 1.14 1.01 0.95 |  |  |  |  |
| 288 | 0.96 1.02 1.01 | 1.06 1.10 1.01 | 1.09 1.07 0.98 | 0.96 1.05 0.99 |  |  | 1.01 1.02 1.02 |  |
| 320 | 1.00 1.04 0.98 | 1.04 1.08 0.99 | 1.11 1.09 0.99 | 1.05 1.15 0.99 | 1.11 1.09 0.99 | 0.99 1.08 0.98 | 1.01 1.09 1.03 |  |
| 352 | 0.97 1.02 1.01 | 1.05 1.09 0.99 | 1.13 1.02 0.97 | 1.08 1.07 0.98 |  |  |  |  |
| 384 | 1.23 1.07 1.01 | 1.13 1.14 0.99 | 1.13 1.06 0.97 | 1.07 1.05 0.98 |  |  | 1.06 1.01 1.02 |  |
| 480 | 1.05 1.11 1.01 | 1.21 1.15 1.03 |  |  |  |  |  |  |
| 512 | 1.12 1.15 0.97 | 1.15 1.17 0.98 |  |  |  |  |  |  |

ComplexF64:

| Order | her2k LN | herk LN | herk UN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.77 0.81 0.80 | 0.79 0.82 0.81 | 0.82 0.82 0.83 | 0.83 0.82 0.79 |  |  |  |  |
| 32 | 0.76 0.76 0.75 | 0.82 0.78 0.76 | 0.72 0.72 0.69 | 0.79 0.77 0.76 |  |  |  |  |
| 48 | 0.85 0.85 0.83 | 0.84 0.85 0.88 | 0.88 0.88 0.88 | 0.83 0.79 0.83 |  |  |  |  |
| 64 | 0.92 0.88 0.89 | 0.86 0.87 0.88 | 0.87 0.88 0.92 | 0.85 0.87 0.84 | 0.85 0.88 0.89 | 0.85 0.87 0.81 | 0.85 0.86 0.84 | 0.87 0.88 0.86 |
| 96 | 0.92 0.97 0.95 | 0.86 0.93 0.95 | 0.98 0.98 0.96 | 0.91 0.97 0.93 |  |  | 0.91 0.87 0.93 |  |
| 120 | 0.94 0.97 0.97 | 0.93 0.97 0.97 | 0.96 1.01 1.02 | 0.80 0.99 0.99 |  |  |  |  |
| 128 | 1.05 0.99 0.99 | 0.96 0.97 0.99 | 0.94 0.97 1.01 | 0.97 0.99 0.97 | 0.99 0.97 1.00 | 0.97 0.99 1.00 | 0.94 0.96 0.99 | 0.98 1.01 1.01 |
| 136 | 1.00 1.01 1.02 | 1.06 0.97 0.96 | 1.00 1.03 1.01 | 1.12 1.02 1.08 |  |  |  |  |
| 192 | 0.93 1.06 0.95 | 1.06 1.03 1.01 | 1.08 1.04 1.02 | 1.13 1.07 0.99 |  |  |  |  |
| 200 | 0.97 1.05 0.99 | 1.19 1.08 1.00 | 1.06 1.04 1.00 | 1.17 1.05 0.98 | 1.07 1.05 0.99 | 1.11 1.10 0.99 | 1.00 1.08 1.05 | 1.07 1.05 1.00 |
| 240 | 0.96 1.01 0.99 | 0.87 1.12 1.06 | 1.38 1.06 1.01 | 0.95 1.07 0.98 |  |  |  |  |
| 256 | 1.13 1.10 0.96 | 1.38 1.09 1.06 | 1.13 1.09 1.09 | 1.17 1.10 0.96 | 1.13 1.10 1.02 | 1.04 1.12 1.01 | 1.05 1.09 0.99 |  |
| 264 | 1.07 1.09 0.98 | 1.09 0.99 1.03 | 1.09 1.11 0.98 | 1.13 1.11 0.98 |  |  |  |  |
| 288 | 1.14 1.09 1.01 | 1.26 1.15 0.99 | 0.92 1.13 1.02 | 1.01 1.11 1.00 |  |  | 1.04 1.13 1.00 |  |
| 320 | 1.12 1.13 1.01 | 0.88 1.11 1.00 | 1.13 1.10 0.99 | 1.14 1.11 1.01 | 1.11 1.10 1.00 | 1.11 1.10 1.00 | 1.19 1.04 1.02 |  |
| 352 | 1.13 1.10 1.02 | 1.18 1.12 1.06 | 1.16 1.14 1.04 | 1.14 1.16 1.02 |  |  |  |  |
| 384 | 1.16 1.12 1.02 | 1.04 1.13 1.03 | 1.17 1.11 1.05 | 1.20 1.15 1.01 |  |  | 0.96 1.11 1.03 |  |
| 480 |  | 1.01 1.15 1.03 | 1.16 1.15 1.12 |  |  |  |  |  |
| 512 |  | 1.19 1.11 0.99 | 1.12 1.10 1.04 |  |  |  |  |  |

### Other shapes of the triangle route

The time of `narrow` over that of `old` for the cases of the ranges with
another inner dimension and with padded operands, by the least times over
the processes. The padded products of the complex types at orders 24, 32
and 48 ran on `f993c03d`.

Float32:

| Order | Steps | Operands | Product | 1 caller | 8 callers | 16 callers |
|--:|--:|:--|:--|--:|--:|--:|
| 128 | 32 | dense | syrk LN | 0.89 | 0.91 | 0.86 |
| 128 | 64 | dense | syrk LN | 0.89 | 0.90 | 0.87 |
| 128 | 128 | padded | syrk LN | 0.96 | 0.96 | 0.94 |
| 128 | 384 | dense | syrk LN | 0.95 | 0.90 | 0.85 |
| 200 | 32 | dense | syrk LN | 0.97 | 0.93 | 0.87 |
| 200 | 50 | dense | syrk LN | 0.86 | 0.94 | 0.87 |
| 200 | 64 | dense | syrk LN | 1.02 | 0.94 | 0.83 |
| 200 | 128 | dense | syrk LN | 0.99 | 0.92 | 0.84 |
| 200 | 200 | padded | syrk LN | 0.94 | 0.95 | 0.91 |
| 200 | 600 | dense | syrk LN | 0.97 | 0.89 | 0.86 |

Float64:

| Order | Steps | Operands | Product | 1 caller | 8 callers | 16 callers |
|--:|--:|:--|:--|--:|--:|--:|
| 128 | 32 | dense | syrk LN | 0.68 | 0.70 | 0.69 |
| 128 | 64 | dense | syrk LN | 0.77 | 0.77 | 0.69 |
| 128 | 128 | padded | syrk LN | 0.88 | 0.95 | 0.89 |
| 128 | 384 | dense | syrk LN | 0.68 | 0.70 | 0.52 |
| 200 | 32 | dense | syrk LN | 0.80 | 0.79 | 0.74 |
| 200 | 50 | dense | syrk LN | 0.74 | 0.76 | 0.73 |
| 200 | 64 | dense | syrk LN | 0.74 | 0.73 | 0.72 |
| 200 | 128 | dense | syrk LN | 0.73 | 0.74 | 0.78 |
| 200 | 200 | padded | syrk LN | 0.89 | 0.93 | 0.89 |
| 200 | 600 | dense | syrk LN | 0.79 | 0.80 | 0.82 |
| 256 | 32 | dense | syrk LN | 0.85 | 0.81 | 0.82 |
| 256 | 64 | dense | syrk LN | 0.80 | 0.82 | 0.85 |
| 256 | 128 | dense | syrk LN | 0.89 | 0.84 | 0.86 |
| 256 | 256 | padded | syrk LN | 1.02 | 0.89 | 0.64 |
| 256 | 768 | dense | syrk LN | 0.79 | 0.89 | 0.85 |

ComplexF32:

| Order | Steps | Operands | Product | 1 caller | 8 callers | 16 callers |
|--:|--:|:--|:--|--:|--:|--:|
| 24 | 24 | padded | herk LN | 0.84 | 0.86 | 0.86 |
| 32 | 32 | padded | herk LN | 0.83 | 0.83 | 0.84 |
| 48 | 12 | dense | herk LN | 0.89 | 0.92 | 0.91 |
| 48 | 32 | dense | herk LN | 0.90 | 0.91 | 0.87 |
| 48 | 48 | padded | herk LN | 0.99 | 0.94 | 0.92 |
| 48 | 64 | dense | herk LN | 0.90 | 0.89 | 0.82 |
| 48 | 128 | dense | herk LN | 0.86 | 0.82 | 0.80 |
| 48 | 144 | dense | herk LN | 0.83 | 0.83 | 0.80 |

ComplexF64:

| Order | Steps | Operands | Product | 1 caller | 8 callers | 16 callers |
|--:|--:|:--|:--|--:|--:|--:|
| 24 | 24 | padded | herk LN | 0.86 | 0.83 | 0.84 |
| 32 | 32 | padded | herk LN | 0.79 | 0.83 | 0.77 |
| 48 | 12 | dense | herk LN | 0.87 | 0.89 | 0.87 |
| 48 | 32 | dense | herk LN | 0.86 | 0.87 | 0.84 |
| 48 | 48 | padded | herk LN | 0.88 | 0.92 | 0.88 |
| 48 | 64 | dense | herk LN | 0.83 | 0.84 | 0.83 |
| 48 | 128 | dense | herk LN | 0.82 | 0.84 | 0.84 |
| 48 | 144 | dense | herk LN | 0.88 | 0.83 | 0.80 |
| 64 | 16 | dense | herk LN | 0.88 | 0.90 | 0.88 |
| 64 | 32 | dense | herk LN | 0.78 | 0.82 | 0.77 |
| 64 | 64 | padded | herk LN | 0.92 | 0.86 | 0.96 |
| 64 | 128 | dense | herk LN | 0.77 | 0.84 | 0.68 |
| 64 | 192 | dense | herk LN | 0.84 | 0.83 | 0.49 |

### Strides of the triangle route

The time of `narrow` over that of `old` on `b4f9d4d4` for `syrk!` or
`herk!` on the lower triangle with the columns of `A` a multiple of 1024
bytes apart, with 1, 8 and 16 callers; the columns of 3072 bytes hold 1
and 8 callers. `narrow` runs the unpacked driver. `old` packs by the
conflict rule when its workspace holds the packed blocks of
`gemm_workspace_size`. The workspace of the query holds them at the
orders of these tables except for Float64 from order 200: at order 200
with 32 steps the query returns 101,502 bytes and the blocks take
109,694. There `old` runs the unpacked driver with the tile of the
profile in both trees, and the ratio is that of the tiles.

Float32:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 200 | 32 | 0.72 0.75 0.71 | 0.82 0.83 0.75 | 0.81 0.82 | 0.86 0.86 0.80 | 0.87 0.93 0.86 |
| 200 | 64 | 0.85 0.85 0.75 | 0.83 0.89 0.83 | 0.92 0.92 | 0.94 1.01 0.91 | 1.12 1.04 0.96 |
| 200 | 128 | 0.82 0.87 0.72 | 0.94 0.93 0.85 | 1.08 1.07 | 1.15 1.13 1.27 | 1.09 1.14 1.00 |

Float64:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 120 | 32 | 0.71 0.70 0.65 | 0.76 0.76 0.69 | 0.76 0.76 | 0.80 0.80 0.77 | 0.86 0.85 0.87 |
| 120 | 64 | 0.71 0.75 0.69 | 0.76 0.79 0.77 | 0.80 0.83 | 0.94 0.91 0.86 | 0.99 0.99 0.87 |
| 120 | 128 | 0.71 0.75 0.60 | 0.82 0.84 0.72 | 0.95 0.94 | 0.99 0.98 0.89 | 0.98 1.06 1.06 |
| 200 | 32 |  | 0.74 0.80 0.68 | 0.82 0.81 | 0.76 0.83 0.74 | 0.87 0.87 0.82 |
| 200 | 64 |  | 0.75 0.81 0.69 | 0.78 0.82 | 0.94 0.88 0.76 | 0.98 0.96 0.78 |
| 200 | 128 |  | 0.75 0.80 0.65 | 0.89 0.89 | 0.93 0.95 0.90 | 0.96 0.97 0.93 |
| 248 | 32 |  | 0.83 0.85 0.72 | 0.89 0.87 | 0.84 0.87 0.77 | 0.88 0.92 0.82 |
| 248 | 64 |  | 0.81 0.82 0.75 | 0.86 0.84 | 0.88 0.94 0.81 | 1.08 1.00 0.84 |
| 248 | 128 |  | 0.82 0.80 0.69 | 0.92 0.89 | 0.96 0.95 0.97 | 1.08 0.96 0.99 |

ComplexF32:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 48 | 32 | 0.87 0.85 0.81 | 0.90 0.90 0.85 | 0.85 0.87 | 0.87 0.90 0.90 | 0.95 0.97 0.95 |
| 48 | 64 | 0.89 0.86 0.82 | 0.87 0.90 0.90 | 0.89 0.93 | 1.03 1.03 0.99 | 1.06 1.12 0.98 |
| 48 | 128 | 0.83 0.84 0.83 | 0.95 0.94 0.91 | 1.03 1.07 | 1.04 1.09 0.96 | 1.15 1.20 0.95 |

ComplexF64:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 48 | 32 | 0.74 0.79 0.76 | 0.83 0.83 0.79 | 0.78 0.84 | 0.84 0.84 0.83 | 0.87 0.90 0.93 |
| 48 | 64 | 0.74 0.79 0.76 | 0.83 0.83 0.87 | 0.80 0.87 | 0.93 0.94 0.91 | 1.01 1.00 0.99 |
| 48 | 128 | 0.72 0.77 0.74 | 0.80 0.85 0.81 | 0.96 0.97 | 0.89 0.97 1.07 | 0.90 1.20 1.08 |
| 64 | 32 | 0.82 0.82 0.77 | 0.85 0.87 0.83 | 0.82 0.88 | 0.88 0.88 0.90 | 0.91 0.95 0.95 |
| 64 | 64 | 0.81 0.84 0.80 | 0.86 0.88 0.90 | 0.91 0.91 | 0.89 0.98 0.95 | 0.99 1.06 1.04 |
| 64 | 128 | 0.81 0.83 0.75 | 0.90 0.90 0.77 | 1.04 1.03 | 0.96 1.01 1.03 | 0.95 1.02 0.95 |

The times of the packed algorithm against `narrow` at these cases are in
the files of the mode `strides` (`triangle_route_summarize.py strides OUT
TYPE narrow packed`). Columns 8 elements further apart, which the
conflict rule does not pack, are in the same files.

### Tree after of the triangle route

The time of `profile+workspace` over that of `old` on `aca5552a`, by the
least times over the processes, with 1, 8 and 16 callers, for `k = n` and
dense operands at the orders of the ranges and their neighbours. The
processes 1 and 2 have 8 threads and the process 3 has 16; the processes
4 to 7 with 8 threads repeat the cells that were outside a bound in one
process.

Float32:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 120 | 1.00 1.00 1.00 | 1.01 1.00 1.03 | 1.00 1.02 1.00 | 1.07 1.02 1.00 |  |  |  |
| 128 | 0.95 0.91 0.86 | 0.96 0.93 0.89 | 0.87 0.89 0.84 | 0.89 0.89 0.83 | 0.95 0.91 0.83 | 0.90 0.91 0.83 | 0.85 0.89 0.84 |
| 136 | 0.95 0.92 0.89 | 0.94 0.97 0.94 | 0.90 0.91 0.86 | 0.96 0.91 0.84 |  |  |  |
| 192 | 0.95 0.90 0.85 | 1.01 0.96 0.91 | 0.82 0.87 0.83 | 0.85 0.87 0.83 |  |  |  |
| 200 | 0.87 0.91 0.85 | 1.01 0.95 0.90 | 0.83 0.88 0.83 | 0.80 0.87 0.84 | 0.98 0.92 0.86 | 0.88 0.92 0.87 | 0.89 0.95 0.86 |
| 240 | 0.76 0.85 0.84 | 0.92 0.91 0.91 | 0.83 0.86 0.83 | 0.78 0.86 0.85 |  |  |  |
| 256 | 0.98 1.00 1.01 | 1.00 1.00 1.02 | 1.00 1.00 1.06 | 1.00 1.00 1.00 | 1.00 1.00 1.00 | 1.00 1.00 1.00 | 1.00 1.00 1.00 |

Float64:

| Order | syrk LN | syrk UN | syr2k LN | gemmt LNT | syr2k UN | gemmt UNT | gemmt LNN |
|--:|:--|:--|:--|:--|:--|:--|:--|
| 96 | 0.93 1.00 1.02 | 1.00 0.98 0.93 | 1.00 0.99 1.02 | 1.00 1.03 1.01 |  |  | 1.00 0.99 1.03 |
| 120 | 0.85 0.78 0.77 | 0.95 0.95 0.88 | 0.81 0.77 0.76 | 0.78 0.78 0.73 |  |  |  |
| 128 | 0.78 0.74 0.59 | 0.75 0.75 0.59 | 0.73 0.79 0.60 | 0.77 0.80 0.61 | 0.77 0.80 0.62 | 0.76 0.79 0.52 | 0.77 0.75 0.47 |
| 136 | 0.76 0.76 0.73 | 0.97 0.89 0.83 | 0.71 0.77 0.76 | 0.73 0.77 0.74 |  |  |  |
| 192 | 0.84 0.80 0.79 | 0.90 0.91 0.83 | 0.76 0.81 0.80 | 0.86 0.81 0.81 |  |  |  |
| 200 | 0.77 0.81 0.79 | 0.88 0.89 0.83 | 0.93 0.80 0.81 | 0.82 0.82 0.83 | 0.91 0.90 0.90 | 0.76 0.90 0.92 | 0.79 0.82 0.88 |
| 240 | 0.79 0.82 0.80 | 0.92 0.93 0.85 | 0.81 0.83 0.78 | 0.81 0.78 0.81 |  |  |  |
| 256 | 0.74 0.75 0.66 | 0.83 0.71 0.58 | 0.78 0.83 0.93 | 1.01 0.88 0.99 | 0.97 0.82 0.93 | 0.97 0.83 0.97 | 0.85 0.75 0.90 |
| 264 | 0.82 0.74 0.59 | 0.83 0.69 0.52 | 0.92 0.78 0.90 | 0.91 0.80 0.89 |  |  |  |
| 288 | 0.99 0.99 1.00 | 1.01 1.00 0.98 | 0.99 1.00 0.97 | 1.00 1.00 1.00 |  |  | 1.00 1.01 1.02 |

ComplexF32:

| Order | herk LN | herk UN | her2k LN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.83 0.85 0.84 | 0.88 0.85 0.86 | 0.84 0.83 0.84 | 0.80 0.84 0.85 |  |  |  |  |
| 32 | 0.84 0.83 0.81 | 0.78 0.78 0.77 | 0.84 0.81 0.92 | 0.82 0.82 0.62 |  |  |  |  |
| 48 | 0.89 0.89 0.84 | 0.92 0.92 0.88 | 0.85 0.86 0.81 | 0.92 0.87 0.81 |  |  |  |  |
| 64 | 1.04 1.01 1.00 | 1.03 1.00 1.00 | 1.00 1.01 1.00 | 1.04 1.00 0.99 | 1.00 1.00 1.00 | 1.03 1.00 0.99 | 1.05 1.00 1.00 | 1.03 1.00 1.03 |

ComplexF64:

| Order | herk LN | herk UN | her2k LN | gemmt LNC | her2k UN | gemmt UNC | gemmt LNN | gemmt LNT |
|--:|:--|:--|:--|:--|:--|:--|:--|:--|
| 24 | 0.78 0.81 0.80 | 0.84 0.83 0.83 | 0.86 0.81 0.80 | 0.78 0.81 0.80 |  |  |  |  |
| 32 | 0.79 0.79 0.76 | 0.73 0.72 0.70 | 0.76 0.77 0.80 | 0.78 0.78 0.75 |  |  |  |  |
| 48 | 0.88 0.80 0.85 | 0.87 0.88 0.82 | 0.85 0.85 0.86 | 0.90 0.80 0.85 |  |  |  |  |
| 64 | 0.81 0.84 0.80 | 0.81 0.82 0.73 | 0.86 0.85 0.80 | 0.86 0.85 0.80 | 0.82 0.82 0.80 | 0.77 0.83 0.75 | 0.73 0.80 0.77 | 0.85 0.85 0.78 |
| 96 | 1.05 1.01 1.00 | 1.04 1.01 1.03 | 1.00 0.99 1.00 | 1.00 0.99 0.97 |  |  | 1.08 1.00 1.01 |  |

The bounds (`triangle_route_summarize.py bounds OUT/after TYPE LO HI old
profile+workspace` and `... plain profile`):

| Type | Range | Cases | Outside with a workspace | Outside without one | Mean with a workspace | Mean without one |
|:--|:--|--:|--:|--:|--:|--:|
| Float32 | 128:240 | 36 | 0 | 0 | 0.913 | 0.912 |
| Float64 | 120:264 | 56 | 0 | 2 | 0.819 | 0.845 |
| ComplexF32 | 24:48 | 20 | 0 | 0 | 0.861 | 0.861 |
| ComplexF64 | 24:64 | 33 | 3 | 0 | 0.879 | 0.861 |

The mean is the geometric mean over the cases of the largest 8-caller
ratio of a case over its processes. The cells outside, with the 8-caller
ratio of each process:

| Type | Case | Pair | 8 callers by process |
|:--|:--|:--|:--|
| Float64 | `syrk!` UN, order 120 | `profile` / `plain` | 0.914 0.937 1.003 0.946 0.933 0.911 |
| Float64 | `gemmt!` UNT, order 256 | `profile` / `plain` | 0.995 0.884 0.872 0.925 0.959 0.898 |
| ComplexF64 | `herk!` UN, order 24 | `profile+workspace` / `old` | 0.826 2.034 0.825 0.823 0.838 0.811 |
| ComplexF64 | `herk!` LN, order 32, padded | `profile+workspace` / `old` | 1.324 0.832 0.849 0.832 0.828 0.817 |
| ComplexF64 | `herk!` LN, order 48, padded | `profile+workspace` / `old` | 0.982 0.929 0.931 0.922 0.919 0.922 |

Each is outside in one process of six. A call without a workspace against
the selection before with one (`profile` / `old`), a pair that the bounds
do not hold, is outside in three more cells: `gemmt!` LNT of Float64 at
order 256 with one caller (1.021 by the least of two processes, with 0.847
and 0.902 with 8 callers), `syrk!` LN of Float32 at order 128 with 64
steps (0.990 with 8 callers in one process of two) and the padded `herk!`
of ComplexF64 at order 48 (0.991 in one process of six).

The strides on the tree after, `profile+workspace` over `old` with 1, 8
and 16 callers. From 3072 bytes both variants pack, except for Float64
from order 200, where the workspace of the query does not hold the packed
blocks and both run unpacked:

Float32:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 200 | 32 | 0.71 0.76 0.72 | 0.78 0.83 0.76 | 1.00 1.00 0.99 | 1.00 1.00 1.01 | 1.01 1.00 0.98 |
| 200 | 64 | 0.85 0.86 0.74 | 0.84 0.87 0.82 | 1.01 1.00 0.98 | 0.99 1.00 1.00 | 1.02 0.99 1.01 |
| 200 | 128 | 0.82 0.87 0.72 | 0.94 0.92 0.85 | 1.00 0.99 0.99 | 1.02 0.99 0.98 | 1.03 1.00 0.98 |

Float64:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 120 | 32 | 0.68 0.71 0.67 | 0.78 0.77 0.70 | 1.00 1.00 1.02 | 1.00 1.00 0.99 | 0.99 1.00 0.99 |
| 120 | 64 | 0.77 0.75 0.69 | 0.74 0.79 0.74 | 1.00 1.00 1.00 | 1.02 0.97 0.97 | 1.01 0.99 0.96 |
| 120 | 128 | 0.72 0.75 0.61 | 0.84 0.82 0.72 | 1.01 1.02 0.99 | 1.04 1.02 1.02 | 1.01 1.00 0.99 |
| 200 | 32 |  | 0.76 0.80 0.81 | 0.94 0.87 0.84 | 0.83 0.82 0.83 | 0.78 0.85 0.80 |
| 200 | 64 |  | 0.79 0.80 0.81 | 0.82 0.86 0.86 | 0.83 0.85 0.83 | 0.86 0.85 0.81 |
| 200 | 128 |  | 0.87 0.83 0.80 | 0.82 0.86 0.85 | 0.80 0.85 0.86 | 0.84 0.85 0.78 |
| 248 | 32 |  | 0.85 0.81 0.82 | 0.89 0.92 0.90 | 0.81 0.83 0.84 | 0.80 0.84 0.84 |
| 248 | 64 |  | 0.79 0.82 0.85 | 0.92 0.87 0.87 | 0.84 0.85 0.86 | 0.79 0.83 0.95 |
| 248 | 128 |  | 0.82 0.83 0.80 | 0.80 0.86 0.89 | 0.86 0.85 0.87 | 0.92 0.86 0.88 |

ComplexF32:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 48 | 32 | 0.80 0.85 0.81 | 0.84 0.88 0.85 | 1.00 1.00 1.00 | 1.01 1.00 0.99 | 1.02 1.00 1.00 |
| 48 | 64 | 0.85 0.85 0.82 | 0.92 0.89 0.89 | 1.03 1.01 1.00 | 1.03 1.00 1.00 | 1.01 1.00 1.00 |
| 48 | 128 | 0.88 0.84 0.83 | 0.97 0.94 0.93 | 1.04 1.00 1.03 | 1.04 1.01 0.98 | 1.00 1.00 0.96 |

ComplexF64:

| Order | Steps | 1024 bytes | 2048 bytes | 3072 bytes | 4096 bytes | 8192 bytes |
|--:|--:|:--|:--|:--|:--|:--|
| 48 | 32 | 0.74 0.79 0.76 | 0.83 0.83 0.78 | 1.00 1.00 1.00 | 1.00 1.00 0.96 | 1.00 1.00 1.00 |
| 48 | 64 | 0.73 0.75 0.76 | 0.83 0.84 0.85 | 1.01 1.00 1.00 | 1.01 1.00 1.03 | 1.01 0.99 0.98 |
| 48 | 128 | 0.77 0.79 0.75 | 0.84 0.86 0.83 | 1.01 1.00 1.00 | 1.01 1.00 1.00 | 1.01 1.00 1.01 |
| 64 | 32 | 0.82 0.81 0.80 | 0.87 0.86 0.85 | 1.01 1.00 1.02 | 1.01 1.00 1.01 | 1.00 1.00 1.03 |
| 64 | 64 | 0.83 0.83 0.80 | 0.88 0.88 0.87 | 1.00 1.00 0.99 | 1.01 1.00 0.99 | 1.01 1.00 0.97 |
| 64 | 128 | 0.83 0.82 0.73 | 0.92 0.82 0.74 | 1.00 1.00 0.99 | 1.01 1.00 0.99 | 1.01 1.00 1.00 |

### Check of the triangle route in other processes

A second set of processes ran `triangle_route_fit.jl` on the image of the
tree after (subdirectory `verify`): the processes 1 and 2 with 8 threads
and 3 with 16 for the cases of the range ends, one order inside and the
orders next to the ranges of every type, 4 and 5 with 8 threads for the
cells that were outside a bound on the tree after, and 6 and 7 with 8
threads and 8 and 9 with 16 for the cells that these runs flagged. The
ratios of the least times over the processes, and for 8 callers the ratio
in each process with 8 threads:

| Cell | Pair | 8 callers | By process | 1 caller |
|:--|:--|--:|:--|--:|
| Float64 `syrk!` UN, order 120 | `profile` / `plain` | 0.914 | 0.913 0.948 0.912 0.916 | 0.951 |
| Float64 `gemmt!` UNT, order 256 | `profile` / `plain` | 0.905 | 1.030 0.905 0.918 0.885 | 0.960 |
| Float64 `gemmt!` UNT, order 256 | `profile+workspace` / `old` | 0.855 | 0.897 0.855 0.989 0.895 | 0.979 |
| ComplexF64 `herk!` UN, order 24 | `profile+workspace` / `old` | 0.825 | 0.827 0.802 0.835 0.827 | 0.812 |
| ComplexF64 `herk!` LN, order 32, padded | `profile+workspace` / `old` | 0.799 | 0.787 0.808 0.835 0.823 | 0.862 |
| ComplexF64 `herk!` LN, order 48, padded | `profile+workspace` / `old` | 0.868 | 0.932 0.926 0.866 0.928 | 0.864 |
| Float64 `gemmt!` LNT, order 256 | `profile` / `old` | 0.878 | 0.887 0.872 0.871 0.874 | 1.029 |
| Float32 `syrk!` LN, order 128, 64 steps | `profile` / `old` | 0.960 | 0.897 0.960 0.875 0.924 | 0.893 |
| ComplexF64 `herk!` LN, order 48, padded | `profile` / `old` | 0.901 | 0.934 0.925 0.900 0.908 | 0.861 |

The first six rows are the cells that were outside a bound in one process
of six on the tree after; the ratios of 1.003, 2.034 and 1.324 did not
occur again. The last three compare a call without a workspace with the
selection before with one. Every row meets the bounds by the least times.
`gemmt!` LNT of Float64 at order 256 without a workspace takes 1.029 times
the time of the selection before with a workspace with one caller (1.075,
1.029, 1.054 and 1.058 by process), inside the bound of 5% because 8
callers gain 12%; against a call without a workspace before, the pair of
the same call, it takes 0.832 times the time. With 16 callers `gemmt!` UNT
of Float64 at order 256 with a workspace takes 1.000 times the time of
`old`.

The cells without a gain of 2% with 8 callers in a single process of this
set, each inside the bound by the least times:

| Cell | Pair | 8 callers by process |
|:--|:--|:--|
| Float64 `gemmt!` UNT, order 256 | `profile` / `plain` | 1.030 0.905 0.918 0.885 |
| Float64 `gemmt!` UNT, order 256 | `profile+workspace` / `old` | 0.897 0.855 0.989 0.895 |
| Float32 `syrk!` LN, order 128, 64 steps | `profile+workspace` / `old` | 0.916 0.987 0.860 0.886 |
| ComplexF64 `herk!` LN, order 48, padded | `profile` / `plain` | 0.938 0.996 0.905 0.911 |
| ComplexF64 `herk!` LN, order 32, padded | `profile` / `plain` | 1.350 0.839 0.843 0.860 |
| ComplexF32 `her2k!` LN, order 32 | `profile+workspace` / `old` | 0.821 1.151 0.848 0.821 |

In the last two rows one caller of the 8 took 1.4 to 2 times the time of
the fastest caller for the whole cell. Such cells occur in every variant,
also in `old`, `plain` and `packed`: for ComplexF64 with 8 callers in 5 of
184 cells of `old`, 3 of `plain` and 5 of `profile`. With 16 callers the
`herk!` LN of ComplexF64 at order 24 without a workspace has two such
processes of three (1.319, 0.800 and 1.364; 0.806 by the least times, and
0.810, 0.827 and 0.816 with a workspace).

With one caller, the cells of this set above 1.02 in a single process:

| Cell | Pair | 1 caller | By process | 8 callers |
|:--|:--|--:|:--|--:|
| Float32 `syrk!` LN, order 136 | `profile+workspace` / `old` | 0.911 | 0.976 1.024 0.924 0.820 | 0.925 |
| Float32 `syrk!` LN, order 200, 64 steps | `profile+workspace` / `old` | 1.022 | 1.029 1.029 0.993 0.937 | 0.940 |
| Float64 `syrk!` UN, order 256 | `profile` / `plain` | 0.985 | 1.041 0.940 0.985 0.954 | 0.947 |
| ComplexF64 `herk!` LN, order 64, padded | `profile+workspace` / `old` | 0.936 | 1.040 0.954 0.947 0.936 | 0.943 |

`syrk!` LN of Float32 at order 200 with 64 steps is 0.2% above the bound
of 2% by the least of the four processes of this set. Its times with one
caller have two levels in both variants, 19.3 and 21.2 µs for `old` and
17.7 and 19.8 µs for `profile+workspace`, and no process of this set ran
the lower level of `profile+workspace`: with the two processes of the tree
after, which ran the same image, the least times are 17.75 and 19.26 µs
and the ratio is 0.922. Without a workspace the call runs the same code
and takes 0.925 times the time of `plain` in this set. The padded `herk!`
of ComplexF64 at order 64, the end of its range, gains 2% or more with 8
callers in each of the four processes (0.968, 0.979, 0.979 and 0.941).

The orders next to the ranges fail a bound in this set as well: Float64 at
96 and 288, Float32 at 120 and 256, ComplexF32 at 64 and ComplexF64 at 96.
Outside the ranges, where `profile+workspace` and `old` run the same code,
single cells with 8 callers differ by up to 1.07 to 1.09 between the two
processes. The geometric mean over the cases of this set of the larger
8-caller ratio of a case, with and without a workspace, is 0.916 and 0.912
for Float32 (32 cases), 0.816 and 0.848 for Float64 (48), 0.877 and 0.858
for ComplexF32 (20) and 0.843 and 0.869 for ComplexF64 (33).

The narrow tile against the tile of the profile on the same route (`narrow`
over `tile`) with 8 callers in the two processes: `syrk!` of Float64 at
order 128 0.757 and 0.776 on the lower and 0.853 and 0.822 on the upper
triangle, at 256 0.761 and 0.837 and 0.944 and 0.957; `syrk!` of Float32
at 128 0.907 and 0.906 and 0.927 and 0.930; `her2k!` LN of ComplexF64 at
64 0.878 and 0.870 and its `gemmt!` 0.871 and 0.870. `syrk!` UN of Float64
at 256 gains 4.3% in one process and 5.5% by the least times.

The strides in this set (mode `strides`, processes 1 and 2 with 8
threads): with 8 callers, columns 1024 and 2048 bytes apart take 0.71 to
0.94 times the time of `old`, and from 3072 bytes, where both pack, 0.99
to 1.02 times. For Float64 the unpacked driver with the narrow tile is
faster than the packed driver also where the rule packs: `narrow` over
`packed` with 8 callers in the two processes is 0.99 and 0.89 at order
120, 0.92 and 0.89 at 200 and 0.93 and 0.90 at 248 for columns 4096 bytes
apart, and 0.77 to 0.90 for 3072 bytes. For the other types the packed
driver is faster at 4096 bytes: `narrow` over `packed` is 1.02 to 1.38 for
Float32, 1.03 to 1.09 for ComplexF32 and 1.04 to 1.08 for ComplexF64 at
order 64.

The guard grid of this set, four processes per tree in alternation with
the tree before at another path and environments of equal size, holds the
48 cells of `potrf!`: the digests and the workspace sizes are equal, the
geometric mean of the ratios is 1.0018 with one caller and 0.9972 with 8
with the profile, 1.0040 and 0.9965 with the empty range, and the largest
cell is 1.023 (Float64, order 512, lower triangle, one caller). The first
calls of this set, one process per type, take 5.22, 5.82, 13.29 and
12.11 s before and 8.49, 9.08, 16.98 and 15.63 s after for Float64,
Float32, ComplexF32 and ComplexF64.

### Target rows of the triangle route

The rows of the comparison with 8 and 16 callers that the change targets,
as the time of the product over that of MKL in the same process, by the
least times over the processes: `old` before and `profile+workspace`
after, on the image of the tree after in the processes of the tree after
(1 and 2 with 8 threads, 3 with 16) and of the check. All have `k = n` and
dense operands.

| Row | Callers | Before, tree after | After, tree after | Before, check | After, check |
|:--|--:|--:|--:|--:|--:|
| Float64 `syrk!` LN, order 128 | 8 | 1.172 | 0.870 | 1.153 | 0.917 |
| Float64 `syrk!` LN, order 128 | 16 | 1.258 | 0.744 | 1.227 | 0.747 |
| Float64 `syrk!` UN, order 128 | 8 | 1.274 | 0.959 | 1.244 | 0.934 |
| Float64 `syrk!` UN, order 128 | 16 | 1.365 | 0.807 | 1.356 | 0.759 |
| Float64 `syrk!` LN, order 256 | 8 | 1.252 | 0.934 | 1.227 | 0.919 |
| Float64 `syrk!` LN, order 256 | 16 | 1.051 | 0.698 | 1.024 | 0.694 |
| Float64 `syrk!` UN, order 256 | 8 | 1.196 | 0.850 | 1.192 | 0.844 |
| Float64 `syrk!` UN, order 256 | 16 | 1.114 | 0.651 | 1.106 | 0.700 |
| Float32 `syrk!` LN, order 128 | 8 | 1.260 | 1.143 | 1.256 | 1.137 |
| Float32 `syrk!` LN, order 128 | 16 | 1.156 | 0.989 | 1.168 | 0.997 |
| Float32 `syrk!` UN, order 128 | 8 | 1.124 | 1.047 | 1.120 | 1.044 |
| Float32 `syrk!` UN, order 128 | 16 | 1.007 | 0.893 | 1.078 | 0.896 |
| ComplexF64 `her2k!` LN, order 64 | 8 | 1.172 | 0.999 | 1.163 | 0.987 |
| ComplexF64 `her2k!` LN, order 64 | 16 | 1.208 | 0.970 | 1.221 | 1.042 |
| ComplexF64 `gemmt!` LNC, order 64 | 8 | 1.117 | 0.948 | 1.117 | 0.947 |
| ComplexF64 `gemmt!` LNC, order 64 | 16 | 1.121 | 0.900 | 1.097 | 0.947 |

With 8 callers each row takes 0.70 to 0.94 times the time before in every
process with 8 threads, the least gain being that of `syrk!` UN of Float32
(0.930 to 0.934). Float32 at order 128 stays 4 to 14% slower than MKL with
8 callers; its time for the work is larger at 128 than at 120 and 136 on
both routes.

The target rows outside the ranges keep their route and their times. The
time over that of MKL of `old` and, for the size of what stays open, of
`narrow` with every order in its range, with 8 and with 16 callers; the
first three rows on `b4f9d4d4`, the fourth on the tree after:

| Row | `old`, 8 | `old`, 16 | `narrow`, 8 | `narrow`, 16 | Reason |
|:--|--:|--:|--:|--:|:--|
| Float64 `syr2k!` LN, order 64 | 1.324 | 1.542 | 1.034 | 1.054 | below the range: at 96 `syrk!` UN gains less than 2% with 8 callers |
| Float32 `syr2k!` LN, order 64 | 1.173 | 1.553 | 1.047 | 1.302 | below the range: at 120 the upper triangle gains nothing |
| ComplexF32 `her2k!` LN, order 64 | 1.511 | 1.602 | 1.278 | 1.347 | above the range: at 64 the padded `herk!` gains 1 to 2% |
| ComplexF32 `gemmt!` LNC, order 64 | 1.301 | 1.259 | 1.099 | 1.036 | above the range, as `her2k!` |

`syr2k!` LN of ComplexF32 at order 64, the fifth such row, was not timed:
the fit holds `her2k!` for the complex types. The range of ComplexF32,
`24:48`, holds no target row. One range per type serves both triangles and
the three families, so these rows need a rule by family or by triangle
with its own measurement.

### Guard rows of the triangle route

`triangle_route_guard.jl` times 68 cases outside the change with 1 and 8
callers and 25 rounds in two variants, `Fast` with the `:avx512` profile
and the same with an empty range (`fast avx512, no orders`): `syrk!` or
`herk!` on the lower triangle at orders 128, 480 and 512, the transposed
forms on both triangles at 64, 128 and 256, transposed `syr2k!` or
`her2k!` and `gemmt!` at 128, the weighted products at 128 and 512,
`potrf!` at 512 on both triangles and at 1024, and `gemm!` at 512, for
the four types. Four processes per tree; the
time of a cell is the least over the processes
(`triangle_route_summarize.py guard OUT before after`).

The digests and the workspace sizes are equal in the 272 cells. The cells
of `syrk!` and of the weighted product of Float32 and Float64 at order
128, which is in the ranges, take 0.73 to 0.91 times the time before with
the profile. The other cells:

| Variant | Callers | Cells | Geometric mean | Least | Largest |
|:--|--:|--:|--:|--:|--:|
| `fast avx512` | 1 | 64 | 0.9994 | 0.962 | 1.019 |
| `fast avx512` | 8 | 64 | 1.0012 | 0.982 | 1.035 |
| `fast avx512, no orders` | 1 | 64 | 1.0010 | 0.977 | 1.025 |
| `fast avx512, no orders` | 8 | 64 | 1.0014 | 0.965 | 1.033 |

Two cells are above 1.03: `syrk!` of Float64 at order 512 with the
profile and 8 callers (1.035) and the weighted `herk!` of ComplexF32 at
order 512 with the empty range and 8 callers (1.033). Both ran again in
six processes per tree in alternation, the tree before from a copy of
`b4f9d4d4` at another path (subdirectory `guard_repeat`). The least times
in microseconds:

| Cell | Variant | Callers | Before | After | Ratio |
|:--|:--|--:|--:|--:|--:|
| `syrk!` Float64 512 LN | `fast avx512` | 1 | 1735.7 | 1740.8 | 1.003 |
| `syrk!` Float64 512 LN | `fast avx512` | 8 | 3021.1 | 3016.7 | 0.999 |
| `syrk!` Float64 512 LN | `fast avx512, no orders` | 1 | 1766.8 | 1740.1 | 0.985 |
| `syrk!` Float64 512 LN | `fast avx512, no orders` | 8 | 3063.8 | 3053.7 | 0.997 |
| weighted `herk!` ComplexF32 512 LN | `fast avx512` | 1 | 3489.7 | 3493.5 | 1.001 |
| weighted `herk!` ComplexF32 512 LN | `fast avx512` | 8 | 5032.1 | 5045.2 | 1.003 |
| weighted `herk!` ComplexF32 512 LN | `fast avx512, no orders` | 1 | 3495.3 | 3485.6 | 0.997 |
| weighted `herk!` ComplexF32 512 LN | `fast avx512, no orders` | 8 | 5083.2 | 5090.9 | 1.002 |

### Image, load and first calls of the triangle route

The two processes of a tree and type (`route_fields_first_call.jl`): the
image in bytes, the times in seconds. The first calls are the total of
the eight first calls of the products on a triangle with `Fast()` and
with `Fast` and the `:avx512` profile; Tiles is the number of tiles with
compiled code of the unpacked driver after the calls, and the tiles of 8
columns among them.

| Type | Quantity | `b4f9d4d4` | `f993c03d` | `aca5552a` |
|:--|:--|:--|:--|:--|
| all four | bytes of the package image | 677752784 | 677934336 | 677993752 |
| Float64 | load (s) | 0.939, 0.935 | 0.937, 0.950 | 0.957, 0.933 |
| Float64 | first calls with `Fast()` (s) | 1.58, 1.58 | 1.61, 1.63 | 1.63, 1.63 |
| Float64 | first calls with `Fast` and the profile (s) | 5.26, 5.23 | 8.48, 8.42 | 8.42, 8.41 |
| Float32 | load (s) | 0.942, 0.936 | 0.935, 0.937 | 0.933, 0.935 |
| Float32 | first calls with `Fast()` (s) | 1.69, 1.70 | 1.78, 1.78 | 1.77, 1.77 |
| Float32 | first calls with `Fast` and the profile (s) | 5.80, 5.77 | 9.10, 9.08 | 9.05, 9.07 |
| ComplexF32 | load (s) | 0.939, 0.952 | 0.939, 0.962 | 0.932, 0.947 |
| ComplexF32 | first calls with `Fast()` (s) | 2.56, 2.47 | 2.50, 2.49 | 2.48, 2.57 |
| ComplexF32 | first calls with `Fast` and the profile (s) | 13.29, 13.28 | 16.92, 16.94 | 16.92, 16.77 |
| ComplexF64 | load (s) | 0.963, 0.938 | 0.937, 0.934 | 0.933, 0.933 |
| ComplexF64 | first calls with `Fast()` (s) | 2.51, 2.41 | 2.51, 2.53 | 2.52, 2.52 |
| ComplexF64 | first calls with `Fast` and the profile (s) | 12.00, 12.05 | 15.44, 15.45 | 15.54, 15.53 |
| each | tiles of the unpacked driver, of 8 columns | 5, 0 | 6, 1 | 6, 1 |

The column of `aca5552a` is that of the timed tree. The image of
`aca5552a` itself has 678031792 bytes.

### Limits of the triangle route

- One CPU. The ends of a range are measured orders; the measured orders
  are 24, 32, 48, 64, 96, 120, 128, 136, 192, 200, 240, 256, 264, 288,
  320, 352, 384, 480 and 512, and no order between two of them was timed.
- The neighbours of the ranges where only some products gain stay
  outside: Float64 at 24 to 96 and from 288, Float32 at 24 to 120 and
  from 256, ComplexF32 from 64 and ComplexF64 from 96. The transposed
  forms keep their routes.
- The stride rule was fitted at 32, 64 and 128 steps and five strides.
  For Float64 the unpacked driver is as fast or faster at 3072 and 4096
  bytes at order 120 (0.76 to 0.99 times the time of `old`), and the
  rule packs there. More steps and other multiples of 1024 bytes were
  not timed.
- For Float64 from order 200 the workspace of the query does not hold the
  packed blocks of the conflict rule, in both trees. A product with a
  larger workspace and columns from 3072 bytes apart packs, as it did
  before. The variant `packed` of the mode `strides` times that route:
  with 8 callers the unpacked driver with the narrow tile takes 0.77 to
  0.90 times its time for columns 3072 bytes apart and 0.89 to 0.99 times
  for 4096 bytes at orders 120, 200 and 248
  ([check](#check-of-the-triangle-route-in-other-processes)). The rule has
  one least stride for the four types, so it packs Float64 where the
  unpacked driver is 1 to 23% faster.
- The orders were fitted with the first tile of `:avx512` and its narrow
  tile. A measured profile with another tile holds no order; the route
  with the second and third tiles of `:avx512` was not timed. The keyword
  gives a range to any tile, which then runs as it is on the route.
- Columns in reversed order were not timed. In the range they pack from
  3072 bytes apart, as columns in forward order do and as they did before.
- The times of the tree after and of its check precede three rules of
  `aca5552a` that no timed call reaches (reversed columns, measured
  profiles of another tile, ranges of `Bool`); the load and the first
  calls of its image were not timed.
- The entries apply wherever a caller names `:avx512`, also on AArch64,
  where they were not measured.
- With one caller the time of a cell has levels several percent apart
  ([levels](#levels-of-a-cell-by-process)); the bound of one caller is
  taken by the least of the processes, two for most cells.
- On the tree after five cells are outside a bound in one process of six,
  and in the check four cells of the ranges show no gain of 2% with 8
  callers in one process of four and two more have a slow caller in one
  process. The bounds hold by the least times over the processes, not in
  every process.
- In the repeat of the guard cells the tree before ran from a copy at
  another path and the tree after in place.
- The time to build the image was not measured.

### Reproduction of the triangle route

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT fit orders 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT fit orders 3 Float64 16
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT fit strides 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT fit orders 4 Float64 8 '^syrk UN (96x96|240x240) dense'
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT guard before 1
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT guard after 5 '^(syrk Float64|herkw ComplexF32) 512 LN'
sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT first after
python3 bench/results/2026-12-24_xeon_caller_remedies/triangle_route_summarize.py bounds OUT Float64 120 264 old narrow
python3 bench/results/2026-12-24_xeon_caller_remedies/triangle_route_summarize.py bounds OUT/after Float64 120 264 old profile+workspace
python3 bench/results/2026-12-24_xeon_caller_remedies/triangle_route_summarize.py table OUT Float64 old narrow
python3 bench/results/2026-12-24_xeon_caller_remedies/triangle_route_summarize.py strides OUT Float64 narrow old
python3 bench/results/2026-12-24_xeon_caller_remedies/triangle_route_summarize.py guard OUT before after
```

`triangle_route_run.sh` runs one process in the root of the tree that is
checked out, with the bench environment precompiled. The data files are
`triangle_route_<mode>_<type>_t<threads>_p<process>.csv` with a log of the
same name: the fit on `b4f9d4d4` in the directory itself (the modes
`orders` and `strides`, processes 1 and 2 with 8 threads and 3 with 16,
and the repeats 4 to 10), the padded products of the complex types on
`f993c03d` in the subdirectory `mapping` (processes 11 to 13) and the
tree after in the subdirectory `after` (processes 1 to 7). The guard
files are `triangle_route_guard_<label>_p<process>.csv`, the processes 1
to 4 of each tree in the directory itself and the processes 5 to 10 of
the two repeated cells in the subdirectory `guard_repeat`. The first
calls are `triangle_route_first_call_before.csv`,
`triangle_route_first_call_mapping.csv` (`f993c03d`) and
`triangle_route_first_call_after.csv`. The subdirectory `verify` holds the
files of the check under the same names: `fit` (the modes `orders`,
processes 1 to 9, and `strides`, processes 1 and 2), `guard` (four
processes per tree) and `first` (the first calls before and after).
`triangle_route_summarize.py`
prints the times of every variant (`fit`), the tables of this section
(`table`, `strides`), the cases of a range outside the bounds (`bounds`)
and the comparison of the guard grid of two trees (`guard`).

## Blocks and diagonal blocks of `trsm!` with `Fast`

On x86-64, `trsm!` with `Fast` and a workspace selects the unknowns per
diagonal block of its packed solves by the shape (`TRSM_FAST_DIAGONAL`,
`dda9558c` and `4e22ee85`) and takes the blocks of 64 rows for Float32 left
solves of orders 449 to 896 (`TRSM_FAST_SINGLE`, `a1bfe10a`) and for
transposed Float64 left solves of 24 to 31 columns at orders 448 to 1024
(`TRSM_FAST_THIN`, `a0db3866`); `potrs!` and `getrs!` with `Fast` give
their packed solves the diagonal blocks of a thin complex `B` (`0f546ddb`,
`c2cfbac7`). This section holds the times of the candidates in the tree
before, `0a7a71dc`, from which the ranges are fitted, the times, the
image, the load and the first calls of `0a7a71dc` and of a first tree with
the rules, and the measurements that led from that tree to `c2cfbac7`
([second builds and the corrected tree](#second-builds-and-the-corrected-tree-of-trsm)).
The first tree with the rules differs from `c2cfbac7` in three points: its
right rule for `op(A) = A` had no upper bound on the rows of `B`, its entry
called the out-of-line solve (`trsm_fast_side!`) for every algorithm, and
it required the workspace of the blocks of `TRSM_FAST_THIN` of a solve
with `op(A) = A` too. That tree, and the tree of the first commit in its
form, are named here in words: the repository holds them neither as
commits nor as patches of this directory, so their times cannot be rebuilt
from it. The commands of this section rebuild the times of `0a7a71dc` and
those of the rules in their committed form on the corrected tree, the
changes of the commits of this section on `0a7a71dc`.

Every timed tree is `0a7a71dc` or `0a7a71dc` with changes of these commits.
The commits of left `trmm!` and of the triangle route that the history
holds between `0a7a71dc` and `dda9558c` were in no timed tree; where this
section names the source of a commit, it means the changes of the commits
of the section on `0a7a71dc`.

Results:

- With the `:avx512` profile and 8 callers, the packed right solves with
  diagonal blocks of 128 unknowns take 0.73 to 0.97 of their time for the
  complex types with `op(A)` transposed or conjugated at orders 448 to
  896, 0.87 to 0.97 for the complex types with `op(A) = A` at orders 448
  to 640, and 0.83 to 0.93 for the real types with `op(A) = A` at orders
  512 to 640.
- The packed left solves of a complex `B` of fewer than 32 columns with
  diagonal blocks of 64 unknowns take 0.74 to 0.90 of their time at orders
  960 to 1536 and 0.48 to 0.64 for ComplexF64 with 12 to 31 columns at
  orders 448 to 512. The solves with 8 columns at orders 448 to 512, which
  the profile runs unpacked, run the same code in both trees (0.95 to
  1.06). The solves of `potrs!` take 0.79 to 0.90 and those of `getrs!`
  0.78 to 0.87 at orders 960 to 1536.
- The Float32 left solves of orders 449 to 896 with 32 columns up to the
  order take 0.56 to 0.92 of their time with `Fast()` and 0.59 to 0.95
  with the profile; the transposed Float64 left solves of 24 and 31
  columns 0.54 to 0.92 and 0.71 to 0.88. Their bits and their workspace
  queries change.
- The cells that no rule reaches have a geometric mean of 0.975 to 1.011
  of their time before in the first tree with the rules, except the
  Float32 cells with `Fast()` (1.039 with one caller, 1.031 with 8). These
  ratios are those of one pair of builds: the explicit default algorithm,
  which does not pass the entry of `Fast`, shows them too
  ([cells outside the rules](#cells-outside-the-rules-of-trsm)), two builds
  of `0a7a71dc` differ by 0.88 to 1.15 in the same cells, and the loops of
  these cells have the same bytes in every image and other addresses
  ([second builds](#second-builds-and-the-corrected-tree-of-trsm)).
- A right solve with `op(A) = A` takes the diagonal blocks of 128 unknowns
  for a `B` of at most as many rows as the order: a Float64 `B` of 2048 by
  512 or 1500 by 640 takes 0.99 to 1.06 of its time with them
  ([a `B` of more rows than the order](#a-b-of-more-rows-than-the-order)).
- The image of `c2cfbac7` is 304,232 bytes larger than that of `0a7a71dc`.
  Its first calls with `Fast()` take the time of the tree before, on views
  and on matrices; in the first tree with the rules the first left solve
  on views took 0.2 to 0.3 s longer
  ([first calls](#image-load-and-first-calls-of-the-blocks-of-trsm)).

### Method of the blocks of `trsm!`

`trsm_blocks_times.jl` times the cases of its groups with `Fast()`, with
`Fast(gemm_profile(T, :avx512))` and with MKL in one process, with one
caller and with 8 pinned callers (`time_rounds` of the harness: the least
over the rounds of the time of the slowest caller), and records a digest
of the output and the workspace query of each cell. Two processes per tree,
label and type time the variants of a cell in opposite orders. A ratio is
that of the least times over the two processes; "largest of a process" is
the largest ratio between the processes of the same number. The groups
`right`, `thin`, `square`, `guard`, `potrs` and `getrs` have the labels
`before` and `after`, the group `between` (orders 576, 640, 704 and 896)
`between` and `after-between`, and the group `far` (orders 1536 and 2048)
`far` and `after-far`.

In the tree before, the groups ran with `+candidates`: variants that state
a rule as an explicit algorithm, the `trsm` of the profile with `kc = 128`
in the right packed solve or `kc = 64` in the left one, the packed
algorithm with `kc = 64`, and the blocks of `TRSM_FAST_BLOCK` over the
default algorithm and over the algorithms of the profile. A rule holds a
range where every measured case inside takes at most 0.98 of the time of
its base variant with 8 callers in both processes, and at most 1.02 with
one caller (1.05 where the case takes at most 0.90 with 8 callers); a
range ends at a measured order. `trsm_blocks_fit_summary.txt` holds every
candidate cell with its ratios and the outcome.

### Fit of the ranges

- Right solves with `kc = 128`: a `B` of 64 rows fails for three types, so
  the rule starts at 448 rows. With `op(A) = A` it ends at as many rows as
  the order: the candidates of the tree before were squares and a `B` of
  480 by 512 and of 512 by 480, and a `B` of 2048 by 512 and of 1500 by 640
  does not meet the bounds for Float64 and the complex types
  ([a `B` of more rows than the order](#a-b-of-more-rows-than-the-order)).
  With `op(A)` transposed the complex squares
  pass at orders 448 to 896; orders 960 and 1000 fail, and order 1024,
  where the columns of `A` are a multiple of 4 KiB apart, takes 0.79 to
  0.93 and is outside the fitted range. With `op(A) = A` the complex
  squares pass at orders 448 to 640 (ComplexF64 fails at 704) and the real
  ones at 512 to 640 (orders 448 and 500 fail with one caller, Float64
  fails at 704). The real solves with `op(A)` transposed take the blocks
  of `TRSM_FAST_BLOCK` and have no candidate.
- Left solves of a thin complex `B` with `kc = 64`: pass at orders 448 to
  1536 with fewer than 32 columns; at order 2048 a ComplexF32 `B` of 16
  columns takes 0.97 to 0.98. The explicit packed algorithm with `kc = 64`
  takes 0.98 to 1.29 of the time of the algorithm of the profile with
  `kc = 64` where both pack, so the rule keeps the packing thresholds.
- Float32 left squares with the blocks: orders 449 to 896 pass with
  `Fast()` and with the profile; orders 960 to 1024 fail (an upper
  transposed solve of order 960 takes 0.99 to 1.01 with the profile).
- Float64 thin left solves with the blocks: the transposed solves of 24
  and 31 columns pass at orders 448 to 1024 for both algorithms; order
  1536 fails with `Fast()` (1.00 to 1.04), 16 columns fail, and with
  `op(A) = A` the blocks take 1.04 to 1.05 of the time with `Fast()` at
  order 512.
- `potrs!` and `getrs!` with `kc = 64` in the packed left solves: pass
  where the solves pack, at orders 480 to 1536 for ComplexF64 and 512 to
  1536 for ComplexF32; `potrs!` of a ComplexF32 `B` of 16 columns at order
  2048 fails.

### Times of the rules

The cells that a rule of the first tree with the rules reaches, by rule,
type and range: the time after over the time before with 8 callers and
with one, and the time over that of MKL with 8 callers before and after.
The right solves with `op(A) = A` of the table have at most as many rows
as the order, except those of 512 by 480, which `c2cfbac7` leaves to the
`kc` of the profile. The ranges of the left
diagonal blocks at orders 448 to 512 include the solves that the profile
runs unpacked (8 columns, ComplexF32 below order 512, `op(A)` transposed),
whose code is the same in both trees.

| Rule | Type | Cells | Variant | Count | After / before, 8 callers | Largest of a process | After / before, one caller | Largest of a process | To MKL before, 8 callers | To MKL after |
|:--|:--|:--|:--|--:|:--|--:|:--|--:|:--|:--|
| right diagonal blocks, op(A) = A | ComplexF32 | orders 448 to 640 | profile | 14 | 0.87 to 0.94 | 0.94 | 0.91 to 0.99 | 1.01 | 1.13 to 1.23 | 1.04 to 1.14 |
| right diagonal blocks, op(A) transposed | ComplexF32 | orders 448 to 896 | profile | 20 | 0.77 to 0.97 | 0.97 | 0.81 to 0.99 | 1.00 | 1.09 to 1.36 | 1.04 to 1.14 |
| left diagonal blocks | ComplexF32 | 8 columns, orders 448 to 512 | profile | 8 | 0.98 to 1.02 | 1.02 | 0.95 to 1.12 | 1.24 | 1.35 to 1.65 | 1.38 to 1.64 |
| left diagonal blocks | ComplexF32 | 12 to 31 columns, orders 448 to 512 | profile | 32 | 0.52 to 1.06 | 1.06 | 0.58 to 1.21 | 1.22 | 1.69 to 2.71 | 1.29 to 2.58 |
| left diagonal blocks | ComplexF32 | 8 columns, orders 960 to 1536 | profile | 8 | 0.74 to 0.87 | 0.88 | 0.65 to 0.78 | 0.80 | 1.22 to 1.62 | 1.06 to 1.20 |
| left diagonal blocks | ComplexF32 | 12 to 31 columns, orders 960 to 1536 | profile | 28 | 0.75 to 0.90 | 0.90 | 0.69 to 0.90 | 0.90 | 1.19 to 1.57 | 1.03 to 1.21 |
| potrs! diagonal blocks | ComplexF32 | 8 columns, orders 448 to 512 | profile | 2 | 0.99 to 1.01 | 1.01 | 0.87 to 0.94 | 1.04 | 1.21 to 1.27 | 1.23 to 1.27 |
| potrs! diagonal blocks | ComplexF32 | 12 to 31 columns, orders 448 to 512 | profile | 5 | 0.68 to 0.99 | 1.01 | 0.78 to 1.05 | 1.14 | 1.66 to 2.34 | 1.41 to 2.01 |
| potrs! diagonal blocks | ComplexF32 | 8 columns, orders 960 to 1536 | profile | 2 | 0.79 to 0.80 | 0.82 | 0.83 to 0.84 | 0.85 | 1.42 to 1.44 | 1.14 to 1.14 |
| potrs! diagonal blocks | ComplexF32 | 12 to 31 columns, orders 960 to 1536 | profile | 5 | 0.83 to 0.90 | 0.95 | 0.89 to 0.93 | 0.95 | 1.52 to 2.17 | 1.35 to 1.90 |
| getrs! diagonal blocks | ComplexF32 | 8 columns, orders 448 to 512 | profile | 2 | 0.96 to 0.98 | 1.01 | 1.01 to 1.07 | 1.08 | 1.79 to 1.90 | 1.75 to 1.91 |
| getrs! diagonal blocks | ComplexF32 | 12 to 31 columns, orders 448 to 512 | profile | 4 | 0.58 to 1.00 | 1.00 | 0.69 to 1.05 | 1.05 | 1.93 to 2.57 | 1.31 to 2.53 |
| getrs! diagonal blocks | ComplexF32 | 8 columns, orders 960 to 1536 | profile | 2 | 0.81 to 0.84 | 0.84 | 0.68 to 0.70 | 0.71 | 1.35 to 1.41 | 1.09 to 1.17 |
| getrs! diagonal blocks | ComplexF32 | 12 to 31 columns, orders 960 to 1536 | profile | 5 | 0.83 to 0.87 | 0.88 | 0.76 to 0.97 | 0.97 | 1.18 to 1.39 | 1.04 to 1.17 |
| right diagonal blocks, op(A) = A | ComplexF64 | orders 448 to 640 | profile | 14 | 0.89 to 0.97 | 0.98 | 0.95 to 0.99 | 1.01 | 1.08 to 1.22 | 1.03 to 1.09 |
| right diagonal blocks, op(A) transposed | ComplexF64 | orders 448 to 896 | profile | 20 | 0.73 to 0.97 | 0.97 | 0.79 to 1.01 | 1.03 | 1.10 to 1.41 | 1.01 to 1.08 |
| left diagonal blocks | ComplexF64 | 8 columns, orders 448 to 512 | profile | 8 | 0.95 to 1.06 | 1.06 | 1.00 to 1.14 | 1.16 | 1.58 to 2.14 | 1.66 to 2.13 |
| left diagonal blocks | ComplexF64 | 12 to 31 columns, orders 448 to 512 | profile | 32 | 0.48 to 0.64 | 0.65 | 0.63 to 0.82 | 0.82 | 1.79 to 2.56 | 1.17 to 1.29 |
| left diagonal blocks | ComplexF64 | 8 columns, orders 960 to 1536 | profile | 8 | 0.78 to 0.86 | 0.86 | 0.69 to 0.94 | 0.96 | 1.14 to 1.34 | 0.98 to 1.06 |
| left diagonal blocks | ComplexF64 | 12 to 31 columns, orders 960 to 1536 | profile | 28 | 0.78 to 0.85 | 0.85 | 0.71 to 0.94 | 0.96 | 1.15 to 1.38 | 0.99 to 1.09 |
| potrs! diagonal blocks | ComplexF64 | 8 columns, orders 448 to 512 | profile | 2 | 1.01 to 1.02 | 1.05 | 1.05 to 1.08 | 1.08 | 1.39 to 1.48 | 1.40 to 1.52 |
| potrs! diagonal blocks | ComplexF64 | 12 to 31 columns, orders 448 to 512 | profile | 5 | 0.58 to 0.70 | 0.71 | 0.78 to 0.88 | 0.88 | 2.31 to 2.63 | 1.36 to 1.83 |
| potrs! diagonal blocks | ComplexF64 | 8 columns, orders 960 to 1536 | profile | 2 | 0.81 to 0.83 | 0.83 | 0.80 to 0.85 | 0.88 | 1.24 to 1.27 | 1.03 to 1.04 |
| potrs! diagonal blocks | ComplexF64 | 12 to 31 columns, orders 960 to 1536 | profile | 5 | 0.82 to 0.88 | 0.89 | 0.84 to 0.93 | 0.95 | 1.42 to 2.01 | 1.26 to 1.73 |
| getrs! diagonal blocks | ComplexF64 | 8 columns, orders 448 to 512 | profile | 2 | 1.00 to 1.04 | 1.04 | 0.92 to 0.93 | 1.02 | 2.23 to 2.59 | 2.33 to 2.62 |
| getrs! diagonal blocks | ComplexF64 | 12 to 31 columns, orders 448 to 512 | profile | 4 | 0.62 to 0.66 | 0.66 | 0.73 to 0.79 | 0.79 | 1.74 to 1.89 | 1.13 to 1.16 |
| getrs! diagonal blocks | ComplexF64 | 8 columns, orders 960 to 1536 | profile | 2 | 0.78 to 0.78 | 0.79 | 0.87 to 0.92 | 0.93 | 1.32 to 1.34 | 1.02 to 1.06 |
| getrs! diagonal blocks | ComplexF64 | 12 to 31 columns, orders 960 to 1536 | profile | 5 | 0.79 to 0.82 | 0.82 | 0.85 to 0.92 | 0.92 | 1.21 to 1.35 | 0.99 to 1.07 |
| right diagonal blocks, op(A) = A | Float32 | orders 512 to 640 | profile | 7 | 0.84 to 0.92 | 0.93 | 0.91 to 1.00 | 1.01 | 1.22 to 1.41 | 1.09 to 1.24 |
| Float32 blocks | Float32 | orders 449 to 511 | Fast() | 41 | 0.56 to 0.86 | 0.86 | 0.56 to 0.90 | 0.92 | 1.67 to 2.67 | 1.28 to 1.60 |
| Float32 blocks | Float32 | orders 449 to 511 | profile | 41 | 0.59 to 0.88 | 0.88 | 0.56 to 0.90 | 0.98 | 1.39 to 2.06 | 1.07 to 1.41 |
| Float32 blocks | Float32 | orders 512 to 896 | Fast() | 36 | 0.72 to 0.92 | 0.92 | 0.73 to 0.91 | 0.91 | 1.42 to 1.99 | 1.22 to 1.42 |
| Float32 blocks | Float32 | orders 512 to 896 | profile | 36 | 0.64 to 0.95 | 0.95 | 0.67 to 0.93 | 0.93 | 1.27 to 1.73 | 1.03 to 1.23 |
| right diagonal blocks, op(A) = A | Float64 | orders 512 to 640 | profile | 7 | 0.83 to 0.93 | 0.93 | 0.94 to 1.02 | 1.02 | 1.13 to 1.37 | 1.02 to 1.15 |
| Float64 blocks | Float64 | 24 and 31 columns | Fast() | 32 | 0.54 to 0.92 | 0.92 | 0.64 to 0.83 | 0.84 | 1.58 to 2.70 | 1.33 to 1.51 |
| Float64 blocks | Float64 | 24 and 31 columns | profile | 32 | 0.71 to 0.88 | 0.90 | 0.71 to 0.92 | 0.93 | 1.32 to 1.69 | 1.10 to 1.35 |

### Cells outside the rules of `trsm!`

The cells of the same files that no rule reaches, by type, variant and
caller count: the geometric mean and the largest ratio of the time after to
the time before, the cells above 1.03, and the cells whose digest or
workspace query differs. The workspace query of 14 Float64 cells with
`Fast()` and 4 with the profile grows: those with `op(A) = A` and 24 to 31
columns, because the query does not take the flag. No digest differs.
`trsm_blocks_rules_summary.txt` lists the cells above 1.03.

| Type | Variant | Callers | Cells | Geometric mean | Largest | Above 1.03 | Digests | Workspaces |
|:--|:--|--:|--:|--:|--:|--:|:--|:--|
| ComplexF32 | Fast() | 1 | 223 | 0.989 | 1.138 | 37 | 0 differ | 0 differ |
| ComplexF32 | Fast() | 8 | 223 | 0.995 | 1.052 | 4 | 0 differ | 0 differ |
| ComplexF32 | profile | 1 | 86 | 0.991 | 1.088 | 9 | 0 differ | 0 differ |
| ComplexF32 | profile | 8 | 86 | 0.997 | 1.023 | 0 | 0 differ | 0 differ |
| ComplexF64 | Fast() | 1 | 223 | 0.992 | 1.120 | 36 | 0 differ | 0 differ |
| ComplexF64 | Fast() | 8 | 223 | 0.998 | 1.090 | 5 | 0 differ | 0 differ |
| ComplexF64 | profile | 1 | 86 | 1.007 | 1.182 | 19 | 0 differ | 0 differ |
| ComplexF64 | profile | 8 | 86 | 0.999 | 1.079 | 1 | 0 differ | 0 differ |
| Float32 | Fast() | 1 | 83 | 1.039 | 1.173 | 38 | 0 differ | 0 differ |
| Float32 | profile | 1 | 76 | 1.007 | 1.173 | 17 | 0 differ | 0 differ |
| Float32 | Fast() | 8 | 83 | 1.031 | 1.111 | 36 | 0 differ | 0 differ |
| Float32 | profile | 8 | 76 | 1.011 | 1.147 | 8 | 0 differ | 0 differ |
| Float64 | Fast() | 1 | 261 | 0.975 | 1.108 | 16 | 0 differ | 14 differ |
| Float64 | profile | 1 | 254 | 0.983 | 1.118 | 28 | 0 differ | 4 differ |
| Float64 | Fast() | 8 | 261 | 0.996 | 1.131 | 14 | 0 differ | 14 differ |
| Float64 | profile | 8 | 254 | 1.000 | 1.063 | 10 | 0 differ | 4 differ |

Of the 36 Float32 cells with `Fast()` above 1.03 with 8 callers, 28 are
right solves with `op(A) = A` at orders 240 to 1024 (up to 1.11) and 8 are
solves of orders 240 to 512 with other flags (up to 1.11); the right
squares of Float64 with `op(A) = A` take 0.91 to 0.98. `trsm_blocks_entry.jl` times five of these shapes with one
caller in both images through the entry of `Fast()` and with the explicit
default algorithm, which reaches the same kernels without that entry (the
least of two processes, microseconds per solve with the copy of `B`):

| Type | Flags | Shape | `Fast()` before | `Fast()` after | Ratio | Default before | Default after | Ratio |
|:--|:--|:--|--:|--:|--:|--:|--:|--:|
| Float32 | RLN | 704x704 | 3356.4 | 3705.7 | 1.104 | 3369.6 | 3709.8 | 1.101 |
| Float32 | RLN | 240x240 | 107.2 | 120.3 | 1.123 | 107.0 | 119.9 | 1.121 |
| Float32 | LLT | 256x256 | 143.7 | 162.7 | 1.132 | 143.3 | 160.1 | 1.118 |
| Float32 | LLN | 512x16 | 57.6 | 60.3 | 1.046 | 57.5 | 60.2 | 1.047 |
| Float32 | LLN | 256x256 | 161.0 | 164.6 | 1.022 | 161.1 | 166.1 | 1.031 |
| Float64 | RLN | 704x704 | 7695.5 | 6833.1 | 0.888 | 7694.8 | 6825.1 | 0.887 |
| Float64 | RLN | 240x240 | 286.7 | 254.3 | 0.887 | 286.5 | 255.6 | 0.892 |
| Float64 | LLT | 256x256 | 442.6 | 443.6 | 1.002 | 442.9 | 443.7 | 1.002 |
| Float64 | LLN | 512x16 | 117.5 | 118.8 | 1.011 | 117.6 | 118.5 | 1.008 |
| Float64 | LLN | 256x256 | 405.3 | 395.6 | 0.976 | 405.5 | 395.2 | 0.975 |

The ratios of the two columns agree within 1.4%, so the entry does not
cause the difference: the kernels of these solves, whose source is the
same in both trees, take another time in the image of the tree after.

### Image, load and first calls of the blocks of `trsm!`

The least of the two processes of a tree, type and kind of operands, in
seconds. The first left solve is `trsm!` of a 520 by 40 `B` with
`op(A) = A`, `Fast()` and a workspace, the first call of its process; the
columns `Fast()` and Profile hold the total of the 14 first calls of
`trsm_blocks_first_call.jl` with that variant. The operands of `trsm!` are
views of larger arrays or, with the argument `matrices`, copies of them.
The trees are `0a7a71dc` (before), the first tree with the rules, which
was timed on views only, and the source of `c2cfbac7` (corrected). The
first call with the profile compiles its tiles in every tree.

| Type | Operands | Load before | Load corrected | First left solve, `Fast()`, before | first tree | corrected | `Fast()` before | first tree | corrected | Profile before | first tree | corrected |
|:--|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Float64 | views | 0.948 | 0.940 | 0.190 | 0.389 | 0.195 | 0.32 | 0.57 | 0.32 | 42.6 | 43.2 | 43.2 |
| Float64 | matrices | 1.010 | 0.945 | 0.006 | — | 0.007 | 0.13 | — | 0.13 | 42.7 | — | 42.7 |
| Float32 | views | 0.947 | 0.941 | 0.246 | 0.447 | 0.250 | 0.42 | 0.89 | 0.40 | 113.7 | 114.0 | 114.6 |
| Float32 | matrices | 1.007 | 0.954 | 0.058 | — | 0.064 | 0.16 | — | 0.17 | 112.5 | — | 114.5 |
| ComplexF32 | views | 0.937 | 0.943 | 0.371 | 0.666 | 0.371 | 0.61 | 1.17 | 0.57 | 113.3 | 115.6 | 113.6 |
| ComplexF32 | matrices | 1.005 | 0.949 | 0.080 | — | 0.084 | 0.24 | — | 0.25 | 113.5 | — | 114.1 |
| ComplexF64 | views | 0.942 | 0.940 | 0.286 | 0.581 | 0.284 | 0.60 | 0.99 | 0.50 | 41.3 | 42.0 | 42.1 |
| ComplexF64 | matrices | 1.012 | 0.951 | 0.008 | — | 0.009 | 0.21 | — | 0.23 | 41.1 | — | 42.1 |

- On views the first left solve of the first tree with the rules took 0.2
  to 0.3 s longer than before: its entry called the out-of-line solve
  (`trsm_fast_side!`) for every algorithm, and that call compiled for the
  views. The corrected tree makes the call only for an algorithm whose
  packed solve of either side has the first tile of the `:avx512` profile,
  and for `Fast(Tuned())`, on x86-64. Its first left solve with `Fast()`
  takes 0.20 to 0.37 s on views (0.19 to 0.37 s before) and 0.007 to
  0.084 s on matrices (0.006 to 0.080 s before); the 14 first calls take
  0.32 to 0.57 s on views (0.32 to 0.61 s before) and 0.13 to 0.25 s on
  matrices (0.13 to 0.24 s before).
- With the profile the 14 first calls take 41 to 116 s in every tree. The
  corrected tree takes 0.3 to 0.9 s longer than the tree before on views
  and 0.0 to 2.0 s longer on matrices.
- The image of `0a7a71dc` has 678,864,304 bytes and that of the first tree
  with the rules 679,505,912 at paths of one length (641,608 more). At
  paths of another length the second builds of these trees have
  679,118,952 and 679,756,960 bytes (638,008 more) and the corrected tree
  679,423,184: 304,232 bytes more than `0a7a71dc`.

### Second builds and the corrected tree of `trsm!`

The sections above compare one build of `0a7a71dc` with one build of the
first tree with the rules. A separate verification of this section built
both trees a second time, in other directories, and the tree of the first
commit of the section in the form of the first tree with the rules (the
source of `dda9558c` without the row bound and with the out-of-line call
for every algorithm). Its processes wrote
`trsm_blocks_builds.csv` and the files with the labels `vb`, `gb` and
`ga`. The files with the labels `fixed` and `fixed-more`,
`trsm_blocks_thin.csv`, `trsm_blocks_builds_fixed.csv` and the first calls
with the labels `fixed`, `fixed-matrices` and `before-matrices` are of one
build of the source of `c2cfbac7`, the corrected tree, and of the builds of
`0a7a71dc`. Every table of this subsection states its number of processes.

#### Builds of one source

`trsm_blocks_builds.jl` times cells outside the rules with `Fast()` and
with the explicit default algorithm in the image it is started in, with
one caller and with 8. The table holds the least of four processes per
image with `Fast()` and one caller, in microseconds per solve with the
copy of `B`, for two builds of `0a7a71dc` (labels `tb` and `b2`), two
builds of the first tree with the rules (`ta` and `a2`) and the build of
the first commit (`s1`); `tb` and `ta` are the images of the sections
above. `trsm_blocks_builds_summary.txt` holds every cell, variant and
process.

| Type | Cell | Before, build 1 | Before, build 2 | Rules, build 1 | Rules, build 2 | First commit | Before 2 / 1 | Rules 2 / 1 | Rules 1 / before 1 | Rules 2 / before 2 |
|:--|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Float32 | 256x256 LLT | 144.3 | 158.0 | 155.8 | 137.2 | 177.3 | 1.095 | 0.881 | 1.080 | 0.868 |
| Float32 | 1024x1024 RLN | 9601.2 | 8934.5 | 10829.7 | 9987.8 | 9783.4 | 0.931 | 0.922 | 1.128 | 1.118 |
| Float32 | 240x240 RLN | 100.5 | 115.1 | 114.9 | 100.4 | 130.3 | 1.145 | 0.874 | 1.143 | 0.872 |
| Float32 | 480x480 RLN | 1035.8 | 999.7 | 1133.9 | 1031.5 | 1048.8 | 0.965 | 0.910 | 1.095 | 1.032 |
| Float32 | 512x512 RLN | 1266.5 | 1224.8 | 1379.2 | 1265.2 | 1285.3 | 0.967 | 0.917 | 1.089 | 1.033 |
| Float32 | 704x704 RLN | 3149.8 | 2944.8 | 3507.1 | 3137.6 | 3063.6 | 0.935 | 0.895 | 1.113 | 1.065 |
| Float64 | 256x256 LLT | 415.5 | 414.8 | 415.6 | 422.3 | 414.4 | 0.998 | 1.016 | 1.000 | 1.018 |
| Float64 | 1024x1024 RLN | 22758.4 | 20301.7 | 20318.8 | 19419.6 | 19537.6 | 0.892 | 0.956 | 0.893 | 0.957 |
| Float64 | 240x240 RLN | 263.9 | 231.5 | 231.0 | 207.3 | 207.4 | 0.877 | 0.897 | 0.875 | 0.895 |
| Float64 | 480x480 RLN | 2387.6 | 2114.3 | 2123.8 | 1956.1 | 1956.2 | 0.886 | 0.921 | 0.890 | 0.925 |
| Float64 | 512x512 RLN | 2972.2 | 2661.0 | 2668.1 | 2521.0 | 2532.6 | 0.895 | 0.945 | 0.898 | 0.947 |
| Float64 | 704x704 RLN | 7268.8 | 6414.7 | 6373.7 | 5871.4 | 5869.2 | 0.882 | 0.921 | 0.877 | 0.915 |

- Two builds of one source differ as much as the two trees do: by 0.87 to
  1.15 for the Float32 cells and by 0.88 to 1.02 for the Float64 cells.
  For the Float32 cells of orders 240 and 256 the ratio of the trees is
  1.08 to 1.14 in the first builds and 0.87 in the second. With 8 callers
  the Float32 solve of 240 by 240 takes 107.8, 120.8, 120.4, 107.2 and
  135.8 microseconds in the order of the columns.
- The hot loops of the cells of orders 240 and 256 have the same bytes in
  the five images and other addresses. The images in which the fused
  compare and branch of the loop lies inside one 32-byte block are the
  fastest of each cell (`tb` and `a2` for Float32, `a2` and `s1` for
  Float64); in the other images it crosses a 32-byte boundary, the case
  of the Skylake erratum on jumps that `bench/placement.jl` describes.
  The verification named the fast and the slow images from the addresses
  before it timed them.
- The ratios of the cells outside the rules above are therefore those of
  one pair of builds. The Float64 cells of order 448 that take more than
  1.03 with 8 callers in that pair take, in the second builds (labels
  `gb` and `ga`, the least of four processes,
  `trsm_blocks_compare_gb_ga_summary.txt`): 448 by 12 upper transposed
  with a unit diagonal 0.991 (1.090 in the first pair), 448 by 16 upper
  transposed with a unit diagonal 1.004 (1.096), and 448 by 16 lower
  transposed 0.975 (1.053).
- The Float32 right solve of order 1024 with `op(A) = A` and one caller is
  slower in both builds of the first tree with the rules than in both
  builds of `0a7a71dc` (1.128 and 1.118 by the least times), while the
  builds of one source differ by 0.92 to 0.93 and the build of the first
  commit lies between; with 8 callers the second builds give 1.024.
  [The limits](#limits-of-the-blocks-of-trsm) hold the times of this cell
  in the corrected tree.

#### A `B` of more rows than the order

The candidates of the right rule in the tree before were squares and a `B`
of 480 by 512 and of 512 by 480. The verification timed the candidate
`kc = 128` against the algorithm of the profile for other shapes in the
second build of `0a7a71dc` (label `vb`, group `extra` of
`trsm_blocks_times.jl` with `+candidates`; `trsm_blocks_fit_vb_summary.txt`):
the time with `kc = 128` over the time with the `kc` of the profile, per
process.

| Type | Shape and flags | `kc = 128` over the profile, 8 callers, per process | One caller, per process |
|:--|:--|:--|:--|
| ComplexF32 | 2048x512 RLTN | 0.893 0.908 0.901 0.915 | 0.836 0.896 0.874 0.850 |
| ComplexF32 | 1500x640 RLTN | 0.967 0.962 0.974 0.989 | 0.963 0.978 0.946 0.936 |
| ComplexF32 | 448x896 RLTN | 0.928 0.946 | 1.014 1.009 |
| ComplexF32 | 1500x640 RLNN | 0.974 0.975 0.990 0.987 | 0.936 0.961 0.985 1.015 |
| ComplexF32 | 2048x512 RUNN | 0.984 0.988 0.995 1.002 | 0.936 0.991 0.971 0.992 |
| ComplexF32 | 2048x512 RUCU | 0.930 0.883 | 0.861 0.927 |
| ComplexF32 | 1500x640 RUCU | 0.954 0.943 | 0.998 0.948 |
| ComplexF64 | 2048x512 RLTN | 0.863 0.815 0.823 0.809 | 0.840 0.775 0.818 0.846 |
| ComplexF64 | 1500x640 RLTN | 0.945 0.942 0.970 0.981 | 0.891 0.914 0.951 0.910 |
| ComplexF64 | 448x896 RLTN | 0.948 0.936 | 0.954 0.935 |
| ComplexF64 | 1500x640 RLNN | 0.968 0.959 0.965 0.979 | 0.960 0.937 0.976 0.948 |
| ComplexF64 | 2048x512 RUNN | 1.000 0.966 0.961 0.962 | 0.949 0.924 0.947 0.982 |
| ComplexF64 | 2048x512 RUCU | 0.792 0.828 | 0.749 0.790 |
| ComplexF64 | 1500x640 RUCU | 0.908 0.938 | 0.942 0.877 |
| Float32 | 2048x512 RLNN | 0.963 0.953 | 0.966 0.985 |
| Float32 | 1500x640 RLNN | 0.946 0.946 | 0.980 0.976 |
| Float32 | 448x576 RLNN | 0.891 0.900 | 0.961 0.959 |
| Float64 | 2048x512 RLNN | 1.010 1.033 1.022 1.063 | 1.041 0.927 0.995 0.937 |
| Float64 | 1500x640 RLNN | 0.996 1.002 1.008 0.994 | 1.050 0.995 0.999 0.980 |
| Float64 | 448x576 RLNN | 0.873 0.886 0.904 0.895 | 1.034 0.939 0.954 0.987 |
| Float64 | 2048x512 RUNN | 1.039 1.055 | 0.965 0.944 |
| Float64 | 1500x640 RUNN | 1.037 1.009 | 1.066 1.037 |
| Float64 | 448x576 RUNN | 0.876 0.877 | 1.033 0.974 |

- With `op(A) = A` a Float64 `B` of 2048 by 512 and of 1500 by 640 takes
  0.99 to 1.06 of its time with 8 callers, and the complex types 0.96 to
  1.00: these shapes do not meet the bound of 0.98 in both processes. The
  Float32 shapes take 0.95 to 0.96 and would pass.
- With `op(A)` transposed or conjugated the complex shapes take 0.79 to
  0.99. A `B` of 1500 by 640 with a lower transposed `A` takes 0.94 to
  0.99 and does not meet the bound in every process; the other shapes do.
  The transposed rule keeps its form, without a bound on the rows.
- A `B` of fewer rows than the order passes: 448 by 576 for the real
  types and 448 by 896 with a transposed `A` for the complex types.

The right rule for `op(A) = A` therefore applies to a `B` of at most as
many rows as the order. `trsm_blocks_times.jl` with the group `rows` times,
in the corrected tree, `Fast` with the profile, the explicit algorithm of
the profile (`favx-kc256`) and the one with `kc = 128` (`favx-kc128`) for
shapes on both sides of that bound; the table holds the ratios to
`favx-kc256` in the processes 1 and 2 and the least time of `Fast` with the
profile over that of MKL (labels `fixed`; `trsm_blocks_rows_summary.txt`
also holds the processes 3 and 4 of four real cells, label `fixed-more`).
In the column Rule, yes marks a shape that takes `kc = 128` in the
corrected tree.

| Type | Shape and flags | Rule | `Fast` with the profile, 8 callers | One caller | `kc = 128`, 8 callers | One caller | `Fast` with the profile to MKL, 8 callers |
|:--|:--|:--|:--|:--|:--|:--|--:|
| ComplexF32 | 448x448 RLNN | yes | 0.943 0.937 | 0.995 1.012 | 0.937 0.946 | 1.015 1.017 | 1.13 |
| ComplexF32 | 448x448 RUNN | yes | 0.885 0.903 | 0.960 0.995 | 0.899 0.879 | 0.955 0.997 | 1.05 |
| ComplexF32 | 512x512 RLNN | yes | 0.891 0.888 | 0.922 0.968 | 0.889 0.897 | 0.920 0.959 | 1.09 |
| ComplexF32 | 512x512 RUNN | yes | 0.888 0.867 | 0.914 0.979 | 0.889 0.856 | 0.929 0.978 | 1.07 |
| ComplexF32 | 640x640 RLNN | yes | 0.933 0.923 | 0.948 0.994 | 0.934 0.926 | 0.968 0.999 | 1.07 |
| ComplexF32 | 640x640 RUNN | yes | 0.927 0.940 | 0.955 1.005 | 0.933 0.937 | 0.974 1.006 | 1.05 |
| ComplexF32 | 480x512 RLNN | yes | 0.911 0.904 | 0.942 0.930 | 0.902 0.905 | 0.942 0.937 | 1.11 |
| ComplexF32 | 480x512 RUNN | yes | 0.873 0.881 | 0.973 0.985 | 0.891 0.882 | 0.953 0.985 | 1.06 |
| ComplexF32 | 512x480 RLNN | no | 1.025 1.000 | 1.040 1.043 | 0.929 0.913 | 0.989 0.989 | 1.18 |
| ComplexF32 | 512x480 RUNN | no | 0.999 0.995 | 1.003 0.998 | 0.887 0.901 | 0.944 0.951 | 1.17 |
| ComplexF32 | 1500x640 RLNN | no | 1.001 1.001 | 0.963 0.992 | 0.974 0.980 | 0.958 0.957 | 1.07 |
| ComplexF32 | 1500x640 RUNN | no | 0.981 1.013 | 0.997 1.001 | 0.973 0.986 | 0.965 0.965 | 1.06 |
| ComplexF32 | 1500x640 RLCN | yes | 0.956 0.958 | 0.951 0.978 | 0.964 0.960 | 0.952 0.967 | 1.06 |
| ComplexF64 | 448x448 RLNN | yes | 0.944 0.943 | 0.954 0.940 | 0.944 0.934 | 0.952 0.960 | 1.07 |
| ComplexF64 | 448x448 RUNN | yes | 0.923 0.925 | 0.943 0.967 | 0.917 0.914 | 0.954 0.959 | 1.04 |
| ComplexF64 | 512x512 RLNN | yes | 0.908 0.920 | 0.951 0.922 | 0.903 0.926 | 0.948 0.926 | 1.07 |
| ComplexF64 | 512x512 RUNN | yes | 0.909 0.908 | 0.948 0.902 | 0.915 0.922 | 0.951 0.911 | 1.04 |
| ComplexF64 | 640x640 RLNN | yes | 0.942 0.943 | 0.983 0.977 | 0.952 0.939 | 0.961 0.972 | 1.05 |
| ComplexF64 | 640x640 RUNN | yes | 0.946 0.960 | 0.968 0.978 | 0.950 0.962 | 0.973 0.976 | 1.04 |
| ComplexF64 | 480x512 RLNN | yes | 0.902 0.894 | 0.874 0.920 | 0.910 0.901 | 0.898 0.937 | 1.08 |
| ComplexF64 | 480x512 RUNN | yes | 0.902 0.916 | 0.889 0.975 | 0.898 0.914 | 0.887 0.949 | 1.07 |
| ComplexF64 | 512x480 RLNN | no | 1.020 1.009 | 0.942 1.006 | 0.947 0.946 | 0.910 0.922 | 1.15 |
| ComplexF64 | 512x480 RUNN | no | 1.002 1.011 | 0.999 1.036 | 0.929 0.944 | 0.936 1.002 | 1.11 |
| ComplexF64 | 1500x640 RLNN | no | 0.995 1.006 | 1.004 1.001 | 0.955 0.955 | 0.940 0.939 | 1.08 |
| ComplexF64 | 1500x640 RUNN | no | 1.005 1.011 | 1.029 0.949 | 0.969 0.976 | 0.969 0.938 | 1.06 |
| ComplexF64 | 1500x640 RLCN | yes | 0.937 0.951 | 0.936 0.860 | 0.932 0.952 | 0.943 0.908 | 1.03 |
| Float32 | 512x512 RLNN | yes | 0.883 0.891 | 0.937 0.955 | 0.880 0.887 | 0.899 0.912 | 1.21 |
| Float32 | 512x512 RUNN | yes | 0.851 0.862 | 0.931 0.946 | 0.849 0.853 | 0.931 0.933 | 1.18 |
| Float32 | 640x640 RLNN | yes | 0.916 0.917 | 0.961 0.966 | 0.919 0.922 | 0.960 0.970 | 1.12 |
| Float32 | 640x640 RUNN | yes | 0.892 0.880 | 0.932 0.967 | 0.890 0.901 | 0.967 0.973 | 1.06 |
| Float32 | 576x640 RLNN | yes | 0.924 0.915 | 1.015 1.021 | 0.919 0.917 | 1.016 1.016 | 1.13 |
| Float32 | 576x640 RUNN | yes | 0.874 0.868 | 0.942 1.020 | 0.860 0.867 | 0.976 0.984 | 1.11 |
| Float32 | 640x576 RLNN | no | 1.019 0.993 | 1.002 1.059 | 0.919 0.921 | 0.964 1.010 | 1.24 |
| Float32 | 640x576 RUNN | no | 1.005 0.994 | 0.999 1.004 | 0.860 0.848 | 0.949 0.969 | 1.27 |
| Float32 | 1500x640 RLNN | no | 0.982 0.995 | 1.049 1.002 | 0.940 0.950 | 0.985 0.973 | 1.12 |
| Float32 | 1500x640 RUNN | no | 0.999 0.986 | 0.936 0.937 | 0.970 0.969 | 0.940 0.988 | 1.10 |
| Float64 | 512x512 RLNN | yes | 0.842 0.843 | 0.904 0.889 | 0.837 0.832 | 0.935 0.931 | 1.09 |
| Float64 | 512x512 RUNN | yes | 0.830 0.820 | 0.985 0.972 | 0.829 0.841 | 0.931 1.004 | 1.01 |
| Float64 | 640x640 RLNN | yes | 0.925 0.928 | 0.979 0.993 | 0.920 0.922 | 0.944 1.037 | 1.10 |
| Float64 | 640x640 RUNN | yes | 0.937 0.940 | 1.050 0.975 | 0.935 0.938 | 1.043 0.998 | 1.05 |
| Float64 | 576x640 RLNN | yes | 0.904 0.934 | 0.930 1.041 | 0.905 0.916 | 0.973 1.032 | 1.10 |
| Float64 | 576x640 RUNN | yes | 0.901 0.923 | 1.004 1.010 | 0.915 0.923 | 1.002 1.037 | 1.06 |
| Float64 | 640x576 RLNN | no | 0.993 1.016 | 1.003 0.973 | 0.900 0.926 | 0.977 0.979 | 1.26 |
| Float64 | 640x576 RUNN | no | 1.013 0.994 | 0.929 0.997 | 0.903 0.901 | 0.941 0.993 | 1.16 |
| Float64 | 1500x640 RLNN | no | 0.993 0.998 | 1.002 1.035 | 0.999 0.992 | 0.974 0.970 | 1.03 |
| Float64 | 1500x640 RUNN | no | 0.997 1.011 | 1.002 0.991 | 1.027 1.027 | 0.981 0.979 | 1.00 |

- Inside the rule, `Fast` with the profile takes 0.82 to 0.96 of the time
  of the explicit profile with 8 callers for the four types in both
  processes, and 1.01 to 1.21 of the time of MKL. With one caller the
  complex shapes take 0.86 to 1.01 per process. The real shapes of 640
  columns take 0.93 to 1.05 per process with one caller and, by the least
  times of four processes, 0.98 to 1.02: a Float64 `B` of 640 by 640 with
  an upper `A` takes 1.024 (1.050, 0.975, 1.012 and 1.026 per process) and
  a Float32 `B` of 576 by 640 with a lower `A` 1.016 (1.013 to 1.021).
  These two cells are at the bound of 1.02 of the fit with one caller.
- Outside the rule `Fast` with the profile runs the algorithm of the
  profile (0.98 to 1.03 with 8 callers).
- `kc = 128` would gain where the rule does not apply: 0.85 to 0.95 with 8
  callers for a `B` of 512 by 480 or 640 by 576, 1.07 to 1.11 times as
  many rows as the order, for every type, and 0.94 to 0.99 for a `B` of
  1500 by 640 of every type but Float64 (0.99 to 1.03). The rows between
  1.11 and 2.3 times the order were not measured, and the bound stays at
  the order.

#### Workspace of a thin Float64 solve with `op(A) = A`

The workspace query of `trsm!` takes no flag, so the query of the shapes of
`TRSM_FAST_THIN` holds the blocks of the transposed solve. The first tree
with the rules required that size of a solve with `op(A) = A` too, which
takes no blocks; the corrected tree requires of it the workspace of the
solve without blocks. `trsm_blocks_thin.jl` times `Fast()`, the explicit
default algorithm and `Fast` with the profile with a workspace of the
query and, for `op(A) = A` with fewer than 32 columns, with the workspace
of the solve without blocks (`fast-own`, `favx-own`), in the second build
of `0a7a71dc` (label `before2`) and in the corrected tree (`fixed`), four
processes per image. The table holds the query of `Fast()` in bytes, the
least time of four processes with `Fast()` and 8 callers in microseconds,
the range of the four processes, and the ratios of the least times of the
corrected tree to the tree before: `Fast()` with the workspace without
blocks against `Fast()` before, the explicit default algorithm and `Fast`
with the profile (`trsm_blocks_thin_summary.txt`).

| Flags and shape | Query of `Fast()` before | Corrected | `Fast()` before | Corrected | Ratio | Per process before | Per process corrected | Own workspace | Default | Profile |
|:--|--:|--:|--:|--:|--:|:--|:--|--:|--:|--:|
| LUNN 448x24 | 0 | 110718 | 160.2 | 165.0 | 1.030 | 160.2 to 177.0 | 165.0 to 177.5 | 1.021 | 0.992 | 0.975 |
| LLNN 448x24 | 0 | 110718 | 159.3 | 162.8 | 1.022 | 159.3 to 165.0 | 162.8 to 172.5 | 1.037 | 0.987 | 1.007 |
| LUNN 448x31 | 0 | 116862 | 219.1 | 225.4 | 1.029 | 219.1 to 233.1 | 225.4 to 230.5 | 1.037 | 1.011 | 1.007 |
| LUNN 512x24 | 0 | 110718 | 188.7 | 184.5 | 0.978 | 188.7 to 193.4 | 184.5 to 190.3 | 1.011 | 1.011 | 1.007 |
| LLNN 512x31 | 1007805 | 1007805 | 236.8 | 237.6 | 1.004 | 236.8 to 245.6 | 237.6 to 244.3 | 0.999 | 1.009 | 1.007 |
| LUNN 1000x24 | 983229 | 983229 | 1217.1 | 1210.9 | 0.995 | 1217.1 to 1226.3 | 1210.9 to 1224.1 | 0.996 | 1.003 | 1.017 |
| LLNN 1024x31 | 1007805 | 1007805 | 1478.4 | 1487.9 | 1.006 | 1478.4 to 1499.0 | 1487.9 to 1498.2 | 1.003 | 0.994 | 1.016 |
| LUNN 448x16 | 0 | 0 | 106.4 | 99.1 | 0.932 | 106.4 to 117.1 | 99.1 to 115.1 | 1.077 | 0.996 | 0.953 |
| LUNN 448x32 | 116862 | 116862 | 178.1 | 177.6 | 0.997 | 178.1 to 180.2 | 177.6 to 179.0 | — | 1.010 | 1.014 |
| LLTN 448x24 | 0 | 110718 | 167.4 | 128.5 | 0.768 | 167.4 to 170.6 | 128.5 to 130.3 | — | 1.012 | 0.800 |
| LUTU 448x31 | 0 | 116862 | 218.8 | 165.8 | 0.758 | 218.8 to 234.3 | 165.8 to 168.2 | — | 1.015 | 0.841 |
| LLTN 512x24 | 0 | 110718 | 304.4 | 187.5 | 0.616 | 304.4 to 322.8 | 187.5 to 190.2 | — | 1.002 | 0.730 |
| LUTU 1000x31 | 1007805 | 1007805 | 1230.2 | 1142.5 | 0.929 | 1230.2 to 1248.7 | 1142.5 to 1153.1 | — | 1.028 | 0.898 |
| LLTN 1024x24 | 983229 | 983229 | 1672.3 | 1123.0 | 0.672 | 1672.3 to 1749.8 | 1123.0 to 1134.7 | — | 1.006 | 0.808 |

- A solve with `op(A) = A` and fewer than 32 columns passes in the
  corrected tree with the workspace of the solve without blocks, 0 bytes
  with `Fast()` at orders 448 and 512, and gives the digest of the solve
  with the workspace of the query in both trees.
- These solves write the same count of bytes of their workspace in both
  trees and with both lengths: none at orders 448 and 512 with `Fast()`,
  where they run unpacked. Their route does not depend on the length of
  the workspace.
- With `Fast()` and 8 callers they take 0.98 to 1.03 of their time before
  at orders 448 and 512 with 24 and 31 columns and 0.99 to 1.01 at orders
  1000 and 1024; the explicit default algorithm, which does not pass the
  entry of `Fast`, takes 0.99 to 1.01. The processes of one image differ
  by up to 11% in the cells of order 448 (160.2 to 177.0 microseconds for
  the upper solve of 448 by 24 before); the solve of 448 by 16, whose
  query is 0 in both trees, takes 0.93 with `Fast()` and 1.00 with the
  default algorithm. The 1.13 of that cell in the first pair of builds
  is not found.
- The transposed solves of 24 and 31 columns take the blocks: 0.62 to 0.93
  of their time before with `Fast()` and 0.73 to 0.90 with the profile.

### Limits of the blocks of `trsm!`

- The times of the rules and of the cells outside them compare one build
  of each tree. Builds of one source differ by up to 15% in these cells,
  with one caller and with 8, through the addresses of loops of equal
  bytes ([second builds](#second-builds-and-the-corrected-tree-of-trsm)):
  a ratio of two trees inside that range does not separate the change from
  the placement of the code. No build with padding (`bench/placement.jl`)
  was measured.
- The times of the rules are those of the first tree with the rules. The
  corrected tree was timed for the right solves on both sides of the row
  bound, for the thin Float64 solves and for the Float32 squares below,
  not for every cell.
- The row bound of the right rule with `op(A) = A` is the order. The
  candidate was not measured for rows between 1.11 and 2.3 times the
  order, where it gains for some types. With `op(A)` transposed a complex
  `B` of 1500 by 640 is at the bound of the fit (0.94 to 0.99 with 8
  callers).
- The ranges are fitted to the Xeon W-2145 with 8 callers and one; 16
  callers and other x86-64 machines were not measured. The rules do not
  apply on other architectures.
- The times after of the rules of the profile compare `Fast` with the
  profile in two trees; the candidates compare an explicit algorithm with
  `Fast` in one tree.
- The first calls were timed in two processes per tree, type and kind of
  operands; the time to build the image was not measured.

The Float32 right solves of orders 704 and 1024 with `op(A) = A`, lower,
which no rule reaches, in the first build and the second build of
`0a7a71dc` (labels `before` and `before2` of
`trsm_blocks_builds_fixed.csv`) and in the corrected tree (`fixed`): the
least of four processes per image in microseconds, with `Fast()` and with
the explicit default algorithm (`trsm_blocks_builds_fixed_summary.txt`
holds the other Float32 cells of `trsm_blocks_builds.jl`).

| Order | Variant | Callers | `0a7a71dc`, build 1 | `0a7a71dc`, build 2 | Corrected tree | Corrected / build 1 | Corrected / build 2 |
|--:|:--|--:|--:|--:|--:|--:|--:|
| 1024 | `Fast()` | 1 | 9742.1 | 9102.8 | 8908.3 | 0.914 | 0.979 |
| 1024 | default | 1 | 10055.4 | 9617.4 | 9585.6 | 0.953 | 0.997 |
| 1024 | `Fast()` | 8 | 12880.7 | 12509.5 | 12563.8 | 0.975 | 1.004 |
| 1024 | default | 8 | 12879.3 | 12754.5 | 12603.0 | 0.979 | 0.988 |
| 704 | `Fast()` | 1 | 3154.8 | 2949.9 | 2900.4 | 0.919 | 0.983 |
| 704 | default | 1 | 3138.8 | 3154.0 | 2895.0 | 0.922 | 0.918 |
| 704 | `Fast()` | 8 | 4191.0 | 4123.2 | 4067.4 | 0.971 | 0.986 |
| 704 | default | 8 | 4203.4 | 4091.4 | 4043.4 | 0.962 | 0.988 |

The corrected tree takes 0.91 to 0.98 of the time of the two builds of
`0a7a71dc` with `Fast()` and one caller at order 1024 and 0.98 to 1.00
with 8 callers. The 1.12 to 1.13 of the two builds of the first tree with
the rules at that order are not found in the build of the corrected tree;
the placement of the loops of that solve was not examined.

### Reproduction of the blocks of `trsm!`

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_run.sh OUT TREE LABEL PROCESS TYPE GROUPS
julia -t 1 --project=bench bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_first_call.jl LABEL TYPE >> OUT/trsm_blocks_first_call_LABEL.csv
julia -t 1 --project=bench bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_entry.jl LABEL >> OUT/trsm_blocks_entry.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT fit before,between,far
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT rules before,between,far after,after-between,after-far
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT compare before after
JULIA_EXCLUSIVE=1 julia -t 8 --project=TREE/bench bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_builds.jl TREE LABEL PROCESS OUT/trsm_blocks_builds.csv
JULIA_EXCLUSIVE=1 julia -t 8 --project=TREE/bench bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_thin.jl TREE LABEL PROCESS OUT/trsm_blocks_thin.csv
julia -t 1 --project=bench bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_first_call.jl LABEL TYPE matrices >> OUT/trsm_blocks_first_call_LABEL.csv
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT fit vb
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT compare gb ga
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT rows fixed,fixed-more
python3 bench/results/2026-12-24_xeon_caller_remedies/trsm_blocks_summarize.py OUT/trsm_blocks_builds.csv images
```

TREE is a checkout of `0a7a71dc` that holds the scripts of this section,
or of a tree with the rules, with the bench environment instantiated and
its image built; the processes 1 and 2 ran for each label and type. The groups were
`right,thin,guard,potrs,getrs` for the complex types, `right,thin,guard`
for Float64 and `right,thin,square,guard` for Float32, `between` for every
type and `far` for every type but Float32, each with `+candidates` in the
tree before. The data files of this section are
`trsm_blocks_<label>_<type>_p<process>.csv`, `trsm_blocks.log`,
`trsm_blocks_first_call_<tree>.csv`, `trsm_blocks_entry.csv` and the
outputs of the summary commands: `trsm_blocks_fit_summary.txt`,
`trsm_blocks_rules_summary.txt`, `trsm_blocks_compare_summary.txt` and,
for the label pairs `between after-between` and `far after-far`,
`trsm_blocks_compare_between_summary.txt` and
`trsm_blocks_compare_far_summary.txt`.

The files of the second builds and of the corrected tree: the label `vb`
ran the group `extra+candidates` in the second build of `0a7a71dc`, four
processes for Float64 and the complex types and two for Float32
(`trsm_blocks_vb.log`, `trsm_blocks_fit_vb_summary.txt`); the labels `gb`
and `ga` ran Float64 cells of order 448 in the second builds of both
trees, four processes (`trsm_blocks_compare_gb_ga_summary.txt`); the label
`fixed` ran the group `rows+candidates` in the corrected tree, processes 1
and 2 of every type, and `fixed-more` the processes 3 and 4 of the real
types for the shapes of 640 columns inside the rule
(`trsm_blocks_rows_summary.txt`). `trsm_blocks_builds.csv` holds four
processes in each of five images, `trsm_blocks_builds_fixed.csv` four
processes of the Float32 cells in three images and `trsm_blocks_thin.csv`
four processes in two images, each with its summary of the mode `images`
(`trsm_blocks_builds_summary.txt`, `trsm_blocks_builds_fixed_summary.txt`,
`trsm_blocks_thin_summary.txt`). The first calls have the labels `before`,
`after` (the first tree with the rules) and `fixed` on views and
`before-matrices` and `fixed-matrices` on matrices. The processes of the
images of one table ran alternately with equal environments, 8 pinned
callers and one exclusive use of the machine per table.

## `trsm!` row form

On x86-64 a left solve of `trsm!` on the rows of `B` runs the first
`:avx512` tile where the algorithm states it: a Float32 solve in the row
form of `TRSM_LEFT_ROWS`, from order 48 and from order 16 with at least 48
columns (`d5185b5c`), a Float64 solve at the shapes of `TRSM_PROFILE_ROWS`
(`87837426`), and a complex solve with `Fast` and a workspace at the orders
of `TRSM_FAST_ROWS`, where `Fast()` runs the default right tile
(`7ea9c85d`). The bits do not change. This section holds the times of the
tree before, `9f7889c9`, with the candidates from which the ranges are
fitted, the times of the trees with the commits in their first form, the
times of the Float32 blocks of `TRSM_FAST_SINGLE` on the tree with the
first commit, the image size, the load time and the first calls, and the
times of [a verification](#verification-of-the-row-form) with a second
build of the tree before, from which the committed form of the rules
follows. The trees with the commits in earlier forms (`after`, `final` and
`hd` in the table below) are named in words: the repository holds them
neither as commits nor as patches of this directory, so their times cannot
be rebuilt from it. The commands of the verification time the committed
form, the tree of the commits of this section (`fixa`), against the tree
before for Float32 alone.

### Trees, variants and files

The commits of the triangle route (`f993c03d`, `aca5552a`) that the history
holds below `9f7889c9` were in no timed tree: where this section names
`9f7889c9` or a commit of the section as a tree, it means the source of that
commit without the changes of those two commits.

The trees are plain copies of the revisions at paths of equal length, each
with a bench image built with one image thread. `trsm_rows_run.sh` runs
`trsm_rows_times.jl` in one process per element type with 1 and 8 pinned
callers (`THREADS=16`: 1 and 16). A time is that of `time_rounds`: the
least over the rounds of the slowest caller. The variants of every tree
are `fast` (`Fast()` with a workspace), `favx`
(`Fast(gemm_profile(T, :avx512))` with a workspace) and `mkl` (MKL in the
same process). A group that ends in `+candidates` adds variants that call
the internal kernels, so that a tree without a rule times it:
`rows-avx512`, `rows-whole` and `rows-default` (the row form with the tile
of the profile, the same with chunks of whole tiles, and with the default
right tile), `avx-plain` and `default-plain` (the `trsm` of the profile
and the default one as explicit algorithms, which take no blocks).

In the archived runs the placement number selected offsets for both
operands during the output check. The timing harness copied `B` into fresh
storage, so only the offset of `A` was controlled in the timed calls. The
ratios below do not establish a gain for the specified offsets of `B`.
The current script gives each timed copy its own store at the requested
offset. Remeasure both trees with this script to compare both offsets.

The archived `columns` group also visited 768 × 192 twice per flag with
different inputs. The original summary kept the last timing and pooled
the digests of both visits. The scripts in `1d701a4f` reproduce that
summary. The current reader distinguishes visits in file order within
each group and compares archived digests within each process. New runs
visit each shape and flag once per group and record `input_index`. Use
the same group order in both trees so that the input indices match.

| Label | Tree | Types and processes |
| --- | --- | --- |
| `before`, `before-low`, `tune`, `before-blocks` | `9f7889c9` | every type; two processes, for Float64 three, one per placement of `A` (0, 1 and 2) |
| `after` of Float32, `after-blocks` | the first commit in its first form: the tile of the profile at every shape of the row form | Float32, two processes |
| `after` of the other types, `after16` | the three commits with the ranges before their narrowing: `transposed=64:320` in `TRSM_PROFILE_ROWS` and `transposed=24:448` for ComplexF64 with the tile of the profile | Float64 as before; the complex types two processes |
| `final` | the three commits in their first form: the tile of the profile at every shape of the Float32 row form, and `plain=96:192` in `TRSM_PROFILE_ROWS` | one process per type (Float32: process 1 in the tree of the row above, process 2 in this tree); the group `columns` two processes |
| `before16`, `after16` | as `before` and `after` | Float64 and the complex types, one process of 16 callers |
| `repeat-before`, `repeat-after` | as `before` and `after` | Float64, a further process at placement 0 |
| `tb`, `b2` | `9f7889c9`: the image of `before`, and a second build in another directory | Float32, four processes each; `b2` also Float64 and the complex types, four processes and two more with the repeated cells |
| `ta`, `tf` | the images of `after` of Float32 and of `final` | Float32, four processes |
| `hd` | the three commits with the committed ranges of `TRSM_PROFILE_ROWS` and `TRSM_FAST_ROWS` and the tile of the profile at every shape of the Float32 row form | as `b2` |
| `A` | the image of `hd` | Float32, two processes of the group `va` |
| `fixb`, `fixa` | the image of `b2`, and the tree of the commits of this section | Float32, two processes, and two more with the cells of orders 9 to 64 |

A ratio below is the time of the first variant over the time of the second
in the process of the same number, and "least over least" the ratio of the
least times over the processes. The classes are those of the committed
rules: the left solves of at least 32 columns inside the rule of the
variant, by the flag of `op(A)`, and outside it. The commands, from this
directory with the data files in `DATA`:

```
python3 trsm_rows_summarize.py DATA rules after:favx before,before-low:favx TYPE
python3 trsm_rows_summarize.py DATA rules after:fast before,before-low:fast TYPE
python3 trsm_rows_summarize.py DATA rules before,before-low,tune:rows-avx512 before,before-low,tune:favx TYPE
python3 trsm_rows_summarize.py DATA rules after-blocks:favx after-blocks:avx-plain Float32
python3 trsm_rows_summarize.py DATA ratio final:fast before:fast Float32 rows
python3 trsm_rows_summarize.py DATA digests after
```

Their outputs are in `trsm_rows_summary.txt`, the process logs in
`trsm_rows.log`, the first calls in `trsm_rows_first_call_before.csv` and
`trsm_rows_first_call_after.csv`. The tree before does not hold the
driver: its processes run a copy that loads the harness of the tree named
by an added first argument. The commands of the verification, whose
outputs are in `trsm_rows_verification_summary.txt` and whose process logs
are `trsm_rows_verification.log` and `trsm_rows_fix.log`:

```
python3 trsm_rows_summarize.py DATA ratio LABEL:fast tb:fast Float32 rows
python3 trsm_rows_summarize.py DATA ratio A:blocks A:default-plain Float32 va
python3 trsm_rows_summarize.py DATA ratio A:fast A:default-plain Float32 va
python3 trsm_rows_summarize.py DATA ratio A:blocks-avx512 A:avx-plain Float32 va
python3 trsm_rows_summarize.py DATA ratio hd:favx b2:favx TYPE
python3 trsm_rows_summarize.py DATA ratio hd:fast b2:fast TYPE
python3 trsm_rows_summarize.py DATA rules hd:favx b2:favx TYPE
python3 trsm_rows_summarize.py DATA rules hd:fast b2:fast TYPE
python3 trsm_rows_summarize.py DATA ratio fixa:favx fixb:favx Float32
python3 trsm_rows_summarize.py DATA ratio fixa:fast fixb:fast Float32
python3 trsm_rows_summarize.py DATA digests LABEL
```

### Float32: the tile of the profile in the row form

In its first form the commit runs the tile of the profile, 4 vectors of
16 right-hand sides by 6 columns, on chunks of whole tiles (64 right-hand
sides), at every shape of the row form, orders 9 to 448. The table holds
that form; the committed rule leaves the default right tile at
[the shapes without a gain](#shapes-of-the-tile-of-the-profile-for-float32).
Time in the tree with the commit over the time in the tree before:

| Variant | Class | Callers | Cases | Least over least | Largest of one process |
| --- | --- | --- | --- | --- | --- |
| `favx` | getrs | 1 | 1 | 0.641 to 0.641 (256x256 N) | 0.690 (256x256 N) |
| `favx` | getrs | 8 | 1 | 0.697 to 0.697 (256x256 N) | 0.698 (256x256 N) |
| `favx` | inside, op(A) = A | 1 | 35 | 0.584 to 1.027 (9x32 LLNN) | 1.042 (48x32 LLNN) |
| `favx` | inside, op(A) = A | 8 | 35 | 0.645 to 0.988 (16x32 LLNN) | 0.991 (16x32 LLNN) |
| `favx` | inside, transposed | 1 | 34 | 0.555 to 1.018 (9x32 LUTU) | 1.025 (9x32 LUTU) |
| `favx` | inside, transposed | 8 | 34 | 0.587 to 1.004 (9x32 LUTU) | 1.067 (9x48 LUTU) |
| `favx` | outside, op(A) = A | 1 | 4 | 0.972 to 1.057 (512x16 LLNN) | 1.071 (512x16 LLNN) |
| `favx` | outside, op(A) = A | 8 | 4 | 0.998 to 1.006 (128x16 LLNN) | 1.041 (64x24 LLNN) |
| `favx` | outside, transposed | 1 | 3 | 0.984 to 1.007 (128x16 LLTN) | 1.007 (128x16 LLTN) |
| `favx` | outside, transposed | 8 | 3 | 0.975 to 1.002 (256x31 LLTN) | 1.002 (256x31 LLTN) |
| `favx` | potrs | 1 | 4 | 0.623 to 0.668 (256x256 L) | 0.672 (128x128 L) |
| `favx` | potrs | 8 | 4 | 0.663 to 0.669 (256x256 L) | 0.670 (256x256 L) |
| `favx` | right | 1 | 4 | 0.838 to 1.046 (128x128 RLTN) | 1.046 (128x128 RLTN) |
| `favx` | right | 8 | 4 | 0.987 to 1.009 (128x128 RLNN) | 1.012 (128x128 RLNN) |
| `fast` | getrs | 1 | 1 | 0.974 to 0.974 (256x256 N) | 0.982 (256x256 N) |
| `fast` | getrs | 8 | 1 | 0.975 to 0.975 (256x256 N) | 0.978 (256x256 N) |
| `fast` | inside, op(A) = A | 1 | 35 | 0.948 to 1.011 (64x2048 LLNN) | 1.030 (64x2048 LLNN) |
| `fast` | inside, op(A) = A | 8 | 35 | 0.962 to 1.006 (48x32 LLNN) | 1.058 (48x32 LLNN) |
| `fast` | inside, transposed | 1 | 34 | 0.999 to 1.080 (16x512 LUTU) | 1.111 (16x512 LUTU) |
| `fast` | inside, transposed | 8 | 34 | 1.001 to 1.101 (16x512 LUTU) | 1.213 (48x32 LUTU) |
| `fast` | outside, op(A) = A | 1 | 4 | 0.986 to 1.084 (512x16 LLNN) | 1.084 (512x16 LLNN) |
| `fast` | outside, op(A) = A | 8 | 4 | 0.999 to 1.102 (512x16 LLNN) | 1.122 (512x16 LLNN) |
| `fast` | outside, transposed | 1 | 3 | 1.003 to 1.058 (256x31 LLTN) | 1.059 (256x31 LLTN) |
| `fast` | outside, transposed | 8 | 3 | 1.002 to 1.025 (256x31 LLTN) | 1.025 (256x31 LLTN) |
| `fast` | potrs | 1 | 4 | 0.991 to 1.002 (128x128 U) | 1.009 (256x256 L) |
| `fast` | potrs | 8 | 4 | 0.995 to 1.002 (128x128 U) | 1.002 (128x128 U) |
| `fast` | right | 1 | 4 | 0.979 to 1.012 (128x128 RLTN) | 1.012 (128x128 RLTN) |
| `fast` | right | 8 | 4 | 0.999 to 1.029 (256x256 RLTN) | 1.030 (256x256 RLTN) |
| `mkl` | getrs | 1 | 1 | 1.003 to 1.003 (256x256 N) | 1.020 (256x256 N) |
| `mkl` | getrs | 8 | 1 | 0.999 to 0.999 (256x256 N) | 1.000 (256x256 N) |
| `mkl` | inside, op(A) = A | 1 | 35 | 0.992 to 1.017 (192x192 LUNN) | 1.025 (240x240 LUNN) |
| `mkl` | inside, op(A) = A | 8 | 35 | 0.949 to 1.051 (9x64 LLNN) | 1.182 (16x48 LLNN) |
| `mkl` | inside, transposed | 1 | 34 | 0.985 to 1.011 (448x448 LLTN) | 1.020 (320x320 LLTN) |
| `mkl` | inside, transposed | 8 | 34 | 0.933 to 1.024 (48x64 LUTU) | 1.173 (16x48 LUTU) |
| `mkl` | outside, op(A) = A | 1 | 4 | 0.973 to 1.002 (128x16 LLNN) | 1.032 (128x16 LLNN) |
| `mkl` | outside, op(A) = A | 8 | 4 | 0.977 to 1.018 (128x16 LLNN) | 1.018 (128x16 LLNN) |
| `mkl` | outside, transposed | 1 | 3 | 1.000 to 1.002 (256x31 LLTN) | 1.049 (256x31 LLTN) |
| `mkl` | outside, transposed | 8 | 3 | 0.977 to 1.001 (64x24 LLTN) | 1.014 (64x24 LLTN) |
| `mkl` | potrs | 1 | 4 | 0.987 to 0.999 (128x128 L) | 1.015 (256x256 L) |
| `mkl` | potrs | 8 | 4 | 0.992 to 1.002 (256x256 L) | 1.007 (128x128 L) |
| `mkl` | right | 1 | 4 | 0.980 to 1.004 (128x128 RLNN) | 1.027 (256x256 RLNN) |
| `mkl` | right | 8 | 4 | 0.998 to 1.007 (256x256 RLTN) | 1.014 (256x256 RLNN) |

With the profile the squares of orders 120 to 256 take
0.57 to 0.71 of the time before with one caller and
0.60 to 0.71 with 8, the solves of 16 × 512
0.84 to 0.88 and 0.84 to 0.86, and the orders 9
to 48 with 32 to 64 columns 0.83 to 1.03 and
0.81 to 1.00. The solves of `potrs!` at orders 128 and 256 are the
class `potrs`. The geometric mean of the time over the time of MKL in the
group `rows` goes from 1.096 to 0.812 with one caller and from
1.114 to 0.836 with 8.

`Fast()` runs the default right tile, whose kernel does not change: only
the type of the tile argument of its buffer method does. Its cells with
an upper transposed unit `op(A)` take 1.00 to 1.08 of the time before
with one caller and 1.00 to 1.10 with 8 in the image of the first
commit, and the other flags 0.95 to 1.04 and 0.96 to 1.06. A cell that no
commit reaches, 512 × 16 with `op(A) = A`, takes 0.96 to 1.11 of its time
before in the images of this section. These ratios are those of one pair
of builds: [two builds of the tree before](#builds-of-one-source-of-the-row-form)
differ by as much in these cells, whose hot loop has the same bytes in
every image.

### Float64: the shapes of `TRSM_PROFILE_ROWS`

The row form with the tile of the profile, 4 vectors of 8 right-hand sides
by 6 columns, for at least 32 columns: orders 96 to 320 with `op(A)`
transposed, orders 96 to 128 with `op(A) = A` and at most as many columns
as rows. The trees of the labels `after`, `repeat-after` and `final` held
the orders 96 to 192 with `op(A) = A`, so the solves of orders 160 and 192
with `op(A) = A` and at most as many columns as rows, which the tables
count outside the rule, ran on the rows of `B` in them. The candidates in
the tree before, over `favx` of the same process, and the trees after over
the tree before:

| Variant | Class | Callers | Cases | Least over least | Largest of one process |
| --- | --- | --- | --- | --- | --- |
| `rows-avx512` over `favx`, tree before | inside, op(A) = A | 1 | 12 | 0.710 to 0.899 (96x96 LUNN) | 0.935 (96x96 LUNN) |
| `rows-avx512` over `favx`, tree before | inside, op(A) = A | 8 | 12 | 0.719 to 0.902 (96x96 LUNN) | 0.906 (96x96 LUNN) |
| `rows-avx512` over `favx`, tree before | inside, transposed | 1 | 47 | 0.558 to 0.941 (96x512 LLTN) | 0.949 (96x512 LLTN) |
| `rows-avx512` over `favx`, tree before | inside, transposed | 8 | 47 | 0.585 to 0.915 (96x512 LLTN) | 1.325 (96x96 LLTN) |
| `rows-avx512` over `favx`, tree before | outside, op(A) = A | 1 | 57 | 0.746 to 1.271 (8x512 LLNN) | 1.303 (16x64 LLNN) |
| `rows-avx512` over `favx`, tree before | outside, op(A) = A | 8 | 57 | 0.770 to 1.257 (8x512 LLNN) | 1.274 (8x512 LLNN) |
| `rows-avx512` over `favx`, tree before | outside, transposed | 1 | 32 | 0.653 to 1.279 (8x512 LLTN) | 1.285 (8x512 LLTN) |
| `rows-avx512` over `favx`, tree before | outside, transposed | 8 | 32 | 0.240 to 1.232 (8x512 LLTN) | 1.232 (8x512 LLTN) |
| `favx`, after over before | getrs | 1 | 1 | 1.008 to 1.008 (256x256 N) | 1.010 (256x256 N) |
| `favx`, after over before | getrs | 8 | 1 | 1.005 to 1.005 (256x256 N) | 1.005 (256x256 N) |
| `favx`, after over before | inside, op(A) = A | 1 | 12 | 0.740 to 0.874 (96x32 LLNN) | 0.890 (128x128 LLNN) |
| `favx`, after over before | inside, op(A) = A | 8 | 12 | 0.737 to 0.886 (96x32 LLNN) | 0.890 (96x32 LLNN) |
| `favx`, after over before | inside, transposed | 1 | 47 | 0.587 to 0.928 (96x512 LLTN) | 0.942 (160x512 LLTN) |
| `favx`, after over before | inside, transposed | 8 | 47 | 0.612 to 0.898 (96x512 LLTN) | 1.192 (160x80 LLTN) |
| `favx`, after over before | outside, op(A) = A | 1 | 62 | 0.810 to 1.100 (256x256 LLNN) | 1.118 (320x640 LLNN) |
| `favx`, after over before | outside, op(A) = A | 8 | 62 | 0.798 to 1.022 (320x640 LLNN) | 1.270 (160x160 LLNN) |
| `favx`, after over before | outside, transposed | 1 | 35 | 0.786 to 1.031 (24x32 LLTN) | 1.141 (24x32 LLTN) |
| `favx`, after over before | outside, transposed | 8 | 35 | 0.212 to 1.051 (24x32 LUTU) | 1.399 (16x32 LUTU) |
| `favx`, after over before | potrs | 1 | 4 | 0.743 to 0.978 (256x256 U) | 1.018 (256x256 U) |
| `favx`, after over before | potrs | 8 | 4 | 0.771 to 0.897 (256x256 U) | 0.897 (256x256 U) |
| `favx`, after over before | right | 1 | 4 | 0.928 to 1.030 (128x128 RLNN) | 1.119 (256x256 RLNN) |
| `favx`, after over before | right | 8 | 4 | 0.997 to 1.023 (256x256 RLTN) | 1.378 (256x256 RLTN) |
| `favx`, `repeat-after` over before | getrs | 1 | 1 | 1.023 to 1.023 (256x256 N) | 1.023 (256x256 N) |
| `favx`, `repeat-after` over before | getrs | 8 | 1 | 1.005 to 1.005 (256x256 N) | 1.005 (256x256 N) |
| `favx`, `repeat-after` over before | inside, op(A) = A | 1 | 12 | 0.721 to 0.879 (96x32 LLNN) | 0.879 (96x32 LLNN) |
| `favx`, `repeat-after` over before | inside, op(A) = A | 8 | 12 | 0.736 to 0.918 (96x32 LLNN) | 0.918 (96x32 LLNN) |
| `favx`, `repeat-after` over before | inside, transposed | 1 | 47 | 0.589 to 0.932 (96x512 LLTN) | 0.932 (96x512 LLTN) |
| `favx`, `repeat-after` over before | inside, transposed | 8 | 47 | 0.616 to 1.098 (240x480 LLTN) | 1.098 (240x480 LLTN) |
| `favx`, `repeat-after` over before | outside, op(A) = A | 1 | 52 | 0.822 to 1.120 (320x640 LLNN) | 1.120 (320x640 LLNN) |
| `favx`, `repeat-after` over before | outside, op(A) = A | 8 | 52 | 0.807 to 1.385 (240x512 LLNN) | 1.385 (240x512 LLNN) |
| `favx`, `repeat-after` over before | outside, transposed | 1 | 15 | 0.792 to 1.015 (64x24 LLTN) | 1.015 (64x24 LLTN) |
| `favx`, `repeat-after` over before | outside, transposed | 8 | 15 | 0.805 to 1.717 (128x16 LLTN) | 1.717 (128x16 LLTN) |
| `favx`, `repeat-after` over before | potrs | 1 | 4 | 0.774 to 0.956 (256x256 U) | 0.956 (256x256 U) |
| `favx`, `repeat-after` over before | potrs | 8 | 4 | 0.771 to 0.899 (256x256 L) | 0.899 (256x256 L) |
| `favx`, `repeat-after` over before | right | 1 | 4 | 0.968 to 1.144 (256x256 RLNN) | 1.144 (256x256 RLNN) |
| `favx`, `repeat-after` over before | right | 8 | 4 | 0.992 to 1.018 (256x256 RLTN) | 1.018 (256x256 RLTN) |
| `favx`, `final` over before | getrs | 1 | 1 | 1.072 to 1.072 (256x256 N) | 1.072 (256x256 N) |
| `favx`, `final` over before | getrs | 8 | 1 | 1.000 to 1.000 (256x256 N) | 1.000 (256x256 N) |
| `favx`, `final` over before | inside, op(A) = A | 1 | 12 | 0.745 to 0.901 (128x128 LUNN) | 0.901 (128x128 LUNN) |
| `favx`, `final` over before | inside, op(A) = A | 8 | 12 | 0.743 to 0.895 (96x32 LLNN) | 0.895 (96x32 LLNN) |
| `favx`, `final` over before | inside, transposed | 1 | 47 | 0.592 to 0.940 (160x512 LLTN) | 0.940 (160x512 LLTN) |
| `favx`, `final` over before | inside, transposed | 8 | 47 | 0.624 to 0.900 (96x512 LLTN) | 0.900 (96x512 LLTN) |
| `favx`, `final` over before | outside, op(A) = A | 1 | 52 | 0.864 to 1.113 (320x640 LLNN) | 1.113 (320x640 LLNN) |
| `favx`, `final` over before | outside, op(A) = A | 8 | 52 | 0.799 to 1.145 (160x160 LLNN) | 1.145 (160x160 LLNN) |
| `favx`, `final` over before | outside, transposed | 1 | 15 | 0.979 to 1.076 (256x31 LLTN) | 1.076 (256x31 LLTN) |
| `favx`, `final` over before | outside, transposed | 8 | 15 | 0.986 to 1.031 (64x32 LLTN) | 1.031 (64x32 LLTN) |
| `favx`, `final` over before | potrs | 1 | 4 | 0.745 to 1.016 (256x256 U) | 1.016 (256x256 U) |
| `favx`, `final` over before | potrs | 8 | 4 | 0.771 to 0.900 (256x256 U) | 0.900 (256x256 U) |
| `favx`, `final` over before | right | 1 | 4 | 0.940 to 1.135 (256x256 RLNN) | 1.135 (256x256 RLNN) |
| `favx`, `final` over before | right | 8 | 4 | 0.992 to 1.000 (256x256 RLNN) | 1.000 (256x256 RLNN) |
| `fast`, after over before | getrs | 1 | 1 | 1.002 to 1.002 (256x256 N) | 1.002 (256x256 N) |
| `fast`, after over before | getrs | 8 | 1 | 0.998 to 0.998 (256x256 N) | 0.998 (256x256 N) |
| `fast`, after over before | outside, op(A) = A | 1 | 74 | 0.966 to 1.040 (512x16 LLNN) | 1.215 (320x320 LUNN) |
| `fast`, after over before | outside, op(A) = A | 8 | 74 | 0.951 to 1.008 (192x32 LLNN) | 1.783 (160x160 LLNN) |
| `fast`, after over before | outside, transposed | 1 | 82 | 0.953 to 1.032 (240x32 LLTN) | 1.050 (240x32 LLTN) |
| `fast`, after over before | outside, transposed | 8 | 82 | 0.982 to 1.024 (160x32 LLTN) | 1.633 (160x80 LLTN) |
| `fast`, after over before | potrs | 1 | 4 | 0.986 to 0.994 (128x128 U) | 1.018 (256x256 U) |
| `fast`, after over before | potrs | 8 | 4 | 0.988 to 1.001 (128x128 L) | 1.006 (256x256 U) |
| `fast`, after over before | right | 1 | 4 | 1.005 to 1.104 (128x128 RLNN) | 1.122 (128x128 RLNN) |
| `fast`, after over before | right | 8 | 4 | 1.000 to 1.085 (128x128 RLNN) | 1.266 (256x256 RLTN) |
| `mkl`, after over before | getrs | 1 | 1 | 1.002 to 1.002 (256x256 N) | 1.018 (256x256 N) |
| `mkl`, after over before | getrs | 8 | 1 | 1.006 to 1.006 (256x256 N) | 1.009 (256x256 N) |
| `mkl`, after over before | outside, op(A) = A | 1 | 74 | 0.973 to 1.043 (16x64 LLNN) | 1.079 (16x64 LLNN) |
| `mkl`, after over before | outside, op(A) = A | 8 | 74 | 0.933 to 1.030 (8x32 LLNN) | 1.524 (160x32 LLNN) |
| `mkl`, after over before | outside, transposed | 1 | 82 | 0.971 to 1.033 (16x64 LLTN) | 1.069 (240x120 LLTN) |
| `mkl`, after over before | outside, transposed | 8 | 82 | 0.923 to 1.061 (320x32 LLTN) | 1.516 (160x80 LLTN) |
| `mkl`, after over before | potrs | 1 | 4 | 0.995 to 1.007 (256x256 U) | 1.025 (128x128 L) |
| `mkl`, after over before | potrs | 8 | 4 | 0.996 to 1.009 (128x128 U) | 1.014 (128x128 U) |
| `mkl`, after over before | right | 1 | 4 | 0.990 to 1.008 (256x256 RLNN) | 1.008 (256x256 RLNN) |
| `mkl`, after over before | right | 8 | 4 | 0.975 to 1.001 (128x128 RLNN) | 1.376 (256x256 RLTN) |

The rule requires 0.93 or less in every placement of `A` with both
counts of callers. Process 1 of the label `after` was disturbed with 8
callers at order 160 (its `fast` and `mkl` take 1.4 to 1.8 times their
time before in the same cells); the label `repeat-after` repeats its
placement and is compared with process 1 of the tree before, because the
process of `repeat-before` ran disturbed (its MKL times are 1.2 to 2.1
times those of process 1). A solve of 160 × 160 with `op(A) = A`
has a slow mode on the rows of `B` with 8 callers that the controls do not
share, so the fourth commit ends the orders with `op(A) = A` at 128:

| Case, variant | `before` 1 | `before` 2 | `before` 3 | `after` 1 | `after` 2 | `after` 3 | `repeat-after` 1 | `final` 1 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 160x160 LLNN, `favx` | 86.2 | 86.3 | 86.4 | 109.4 | 76.5 | 76.3 | 76.3 | 98.7 |
| 160x160 LLNN, `fast` | 104.8 | 104.9 | 104.6 | 186.9 | 104.6 | 104.5 | 104.8 | 104.3 |
| 160x160 LLNN, `mkl` | 53.9 | 55.0 | 54.7 | 76.5 | 52.7 | 54.7 | 54.7 | 53.1 |
| 160x160 LUNN, `favx` | 84.4 | 84.7 | 84.3 | 76.5 | 76.0 | 76.2 | 100.1 | 76.1 |
| 160x160 LUNN, `fast` | 109.9 | 110.0 | 109.9 | 109.8 | 109.9 | 109.8 | 109.8 | 109.7 |
| 160x160 LUNN, `mkl` | 55.9 | 56.3 | 56.1 | 55.5 | 55.1 | 55.7 | 57.3 | 55.5 |
| 192x192 LLNN, `favx` | 145.2 | 143.2 | 144.7 | 125.7 | 128.5 | 127.4 | 126.1 | 127.0 |
| 192x192 LLNN, `fast` | 173.3 | 175.0 | 174.7 | 174.6 | 174.1 | 174.7 | 174.0 | 173.5 |
| 192x192 LLNN, `mkl` | 91.4 | 91.6 | 90.8 | 92.7 | 90.6 | 90.5 | 93.4 | 90.3 |

The times are microseconds, the least over the rounds of the slowest of 8
callers. Process 1 of `after` is the disturbed one.

The timed tree held the transposed orders from 64: at orders 64 and 80 with 32
to 64 columns the solves took 0.80 to 1.00 of the time before with
one caller and 0.81 to 1.00 with 8, and the committed range starts at order
96. Left out by the candidates of the tree before: the solves of 16 × 512
(1.12 to 1.17 of the time of `favx` with one caller, 1.12 to 1.17 with 8), the
solves with `op(A) = A` and more columns than rows at orders 96 to 192
(0.88 to 1.04 and 0.86 to 1.01), and the squares with `op(A) = A` at orders 240 to 320
(0.89 to 1.04 and 0.84 to 1.00). A candidate calls the kernel without the entry of
`trsm!`, so its ratios of small cells are lower than those of the trees.

### Complex types: the orders of `TRSM_FAST_ROWS` with `Fast`

With a workspace and at least 32 columns. `favx` runs the first `:avx512`
tile, 2 vectors by 6 columns, and `fast` the default right tile. Trees
after over the tree before:

| Variant | Class | Callers | Cases | Least over least | Largest of one process |
| --- | --- | --- | --- | --- | --- |
| `favx`, after over before | ComplexF32 getrs | 1 | 1 | 1.059 to 1.059 (256x256 N) | 1.084 (256x256 N) |
| `favx`, after over before | ComplexF32 getrs | 8 | 1 | 0.998 to 0.998 (256x256 N) | 1.003 (256x256 N) |
| `favx`, after over before | ComplexF32 inside, op(A) = A | 1 | 62 | 0.472 to 0.843 (320x32 LUNN) | 0.892 (320x32 LUNN) |
| `favx`, after over before | ComplexF32 inside, op(A) = A | 8 | 62 | 0.480 to 0.880 (24x32 LLNN) | 1.063 (64x32 LLNN) |
| `favx`, after over before | ComplexF32 inside, transposed | 1 | 109 | 0.400 to 0.822 (448x512 LUCU) | 0.856 (448x512 LUCU) |
| `favx`, after over before | ComplexF32 inside, transposed | 8 | 109 | 0.402 to 0.859 (24x32 LLTN) | 1.099 (64x32 LLCN) |
| `favx`, after over before | ComplexF32 outside, op(A) = A | 1 | 13 | 0.846 to 1.057 (448x448 LLNN) | 1.086 (448x512 LUNN) |
| `favx`, after over before | ComplexF32 outside, op(A) = A | 8 | 13 | 0.990 to 1.027 (448x32 LLNN) | 1.052 (448x32 LLNN) |
| `favx`, after over before | ComplexF32 outside, transposed | 1 | 7 | 0.963 to 1.012 (512x64 LUCU) | 1.051 (512x512 LUCU) |
| `favx`, after over before | ComplexF32 outside, transposed | 8 | 7 | 0.960 to 1.006 (512x512 LUCU) | 1.019 (512x512 LUCU) |
| `favx`, after over before | ComplexF32 potrs | 1 | 4 | 1.001 to 1.103 (256x256 U) | 1.103 (256x256 U) |
| `favx`, after over before | ComplexF32 potrs | 8 | 4 | 0.999 to 1.004 (256x256 L) | 1.006 (256x256 L) |
| `favx`, after over before | ComplexF32 right | 1 | 4 | 0.943 to 1.060 (128x128 RLCN) | 1.062 (128x128 RLCN) |
| `favx`, after over before | ComplexF32 right | 8 | 4 | 0.971 to 1.001 (128x128 RLNN) | 1.005 (128x128 RLCN) |
| `fast`, after over before | ComplexF32 getrs | 1 | 1 | 0.999 to 0.999 (256x256 N) | 0.999 (256x256 N) |
| `fast`, after over before | ComplexF32 getrs | 8 | 1 | 0.998 to 0.998 (256x256 N) | 1.000 (256x256 N) |
| `fast`, after over before | ComplexF32 inside, op(A) = A | 1 | 60 | 0.503 to 0.982 (256x32 LLNN) | 1.027 (256x32 LLNN) |
| `fast`, after over before | ComplexF32 inside, op(A) = A | 8 | 60 | 0.498 to 0.952 (320x320 LUNN) | 0.966 (320x320 LUNN) |
| `fast`, after over before | ComplexF32 inside, transposed | 1 | 96 | 0.505 to 0.931 (320x32 LLCN) | 0.943 (320x32 LLCN) |
| `fast`, after over before | ComplexF32 inside, transposed | 8 | 96 | 0.507 to 0.906 (320x32 LLCN) | 0.917 (16x64 LUCU) |
| `fast`, after over before | ComplexF32 outside, op(A) = A | 1 | 15 | 0.867 to 1.015 (448x512 LUNN) | 1.077 (512x64 LLNN) |
| `fast`, after over before | ComplexF32 outside, op(A) = A | 8 | 15 | 0.974 to 1.009 (448x448 LUNN) | 1.010 (512x16 LLNN) |
| `fast`, after over before | ComplexF32 outside, transposed | 1 | 20 | 0.925 to 1.041 (448x32 LLCN) | 1.061 (448x32 LUCU) |
| `fast`, after over before | ComplexF32 outside, transposed | 8 | 20 | 0.977 to 1.012 (448x32 LLTN) | 1.012 (448x32 LLTN) |
| `fast`, after over before | ComplexF32 potrs | 1 | 4 | 0.989 to 1.000 (128x128 L) | 1.007 (256x256 L) |
| `fast`, after over before | ComplexF32 potrs | 8 | 4 | 0.993 to 1.010 (128x128 L) | 1.010 (128x128 L) |
| `fast`, after over before | ComplexF32 right | 1 | 4 | 0.991 to 1.101 (128x128 RLCN) | 1.122 (256x256 RLNN) |
| `fast`, after over before | ComplexF32 right | 8 | 4 | 0.987 to 1.000 (256x256 RLCN) | 1.106 (256x256 RLNN) |
| `mkl`, after over before | ComplexF32 getrs | 1 | 1 | 1.004 to 1.004 (256x256 N) | 1.005 (256x256 N) |
| `mkl`, after over before | ComplexF32 getrs | 8 | 1 | 1.008 to 1.008 (256x256 N) | 1.008 (256x256 N) |
| `mkl`, after over before | ComplexF32 inside, op(A) = A | 1 | 60 | 0.975 to 1.034 (240x32 LUNN) | 1.034 (240x32 LUNN) |
| `mkl`, after over before | ComplexF32 inside, op(A) = A | 8 | 60 | 0.967 to 1.056 (24x32 LLNN) | 1.075 (16x64 LLNN) |
| `mkl`, after over before | ComplexF32 inside, transposed | 1 | 96 | 0.967 to 1.030 (240x32 LLCN) | 1.031 (240x32 LLCN) |
| `mkl`, after over before | ComplexF32 inside, transposed | 8 | 96 | 0.968 to 1.018 (16x64 LUCU) | 1.056 (16x64 LLTN) |
| `mkl`, after over before | ComplexF32 outside, op(A) = A | 1 | 15 | 0.991 to 1.057 (8x32 LLNN) | 1.057 (8x32 LLNN) |
| `mkl`, after over before | ComplexF32 outside, op(A) = A | 8 | 15 | 0.989 to 1.014 (512x512 LLNN) | 1.089 (8x32 LLNN) |
| `mkl`, after over before | ComplexF32 outside, transposed | 1 | 20 | 0.989 to 1.026 (8x32 LUCU) | 1.026 (8x32 LUCU) |
| `mkl`, after over before | ComplexF32 outside, transposed | 8 | 20 | 0.989 to 1.127 (8x32 LUCU) | 1.181 (8x32 LUCU) |
| `mkl`, after over before | ComplexF32 potrs | 1 | 4 | 0.992 to 1.007 (128x128 U) | 1.008 (256x256 L) |
| `mkl`, after over before | ComplexF32 potrs | 8 | 4 | 0.993 to 1.002 (128x128 U) | 1.003 (256x256 U) |
| `mkl`, after over before | ComplexF32 right | 1 | 4 | 0.996 to 1.008 (128x128 RLCN) | 1.008 (128x128 RLCN) |
| `mkl`, after over before | ComplexF32 right | 8 | 4 | 0.992 to 1.003 (256x256 RLNN) | 1.003 (256x256 RLNN) |
| `favx`, `final` over before | ComplexF32 inside, op(A) = A | 1 | 62 | 0.479 to 0.895 (320x32 LUNN) | 0.895 (320x32 LUNN) |
| `favx`, `final` over before | ComplexF32 inside, op(A) = A | 8 | 62 | 0.480 to 1.347 (64x32 LLNN) | 1.347 (64x32 LLNN) |
| `favx`, `final` over before | ComplexF32 inside, transposed | 1 | 109 | 0.402 to 0.856 (448x512 LUCU) | 0.856 (448x512 LUCU) |
| `favx`, `final` over before | ComplexF32 inside, transposed | 8 | 109 | 0.401 to 0.973 (64x32 LLCN) | 0.973 (64x32 LLCN) |
| `fast`, `final` over before | ComplexF32 inside, op(A) = A | 1 | 60 | 0.556 to 1.022 (256x32 LLNN) | 1.022 (256x32 LLNN) |
| `fast`, `final` over before | ComplexF32 inside, op(A) = A | 8 | 60 | 0.550 to 0.934 (320x512 LUNN) | 0.934 (320x512 LUNN) |
| `fast`, `final` over before | ComplexF32 inside, transposed | 1 | 96 | 0.555 to 0.914 (24x32 LUCU) | 0.914 (24x32 LUCU) |
| `fast`, `final` over before | ComplexF32 inside, transposed | 8 | 96 | 0.557 to 1.130 (16x64 LUCU) | 1.130 (16x64 LUCU) |
| `favx`, after over before | ComplexF64 getrs | 1 | 1 | 0.832 to 0.832 (256x256 N) | 0.857 (256x256 N) |
| `favx`, after over before | ComplexF64 getrs | 8 | 1 | 1.009 to 1.009 (256x256 N) | 1.028 (256x256 N) |
| `favx`, after over before | ComplexF64 inside, op(A) = A | 1 | 24 | 0.777 to 0.966 (192x32 LLNN) | 1.002 (192x32 LLNN) |
| `favx`, after over before | ComplexF64 inside, op(A) = A | 8 | 24 | 0.859 to 0.930 (128x128 LUNN) | 0.931 (128x128 LUNN) |
| `favx`, after over before | ComplexF64 inside, transposed | 1 | 87 | 0.578 to 0.901 (448x448 LUCU) | 0.901 (448x448 LUCU) |
| `favx`, after over before | ComplexF64 inside, transposed | 8 | 87 | 0.527 to 0.915 (448x512 LLCN) | 0.920 (448x448 LLCN) |
| `favx`, after over before | ComplexF64 outside, op(A) = A | 1 | 51 | 0.802 to 1.096 (128x16 LLNN) | 1.120 (8x32 LLNN) |
| `favx`, after over before | ComplexF64 outside, op(A) = A | 8 | 51 | 0.946 to 1.061 (320x320 LUNN) | 1.070 (256x256 LUNN) |
| `favx`, after over before | ComplexF64 outside, transposed | 1 | 29 | 0.853 to 1.146 (512x512 LUCU) | 1.198 (512x512 LUCU) |
| `favx`, after over before | ComplexF64 outside, transposed | 8 | 29 | 0.851 to 1.046 (8x32 LLTN) | 1.047 (16x32 LUCU) |
| `favx`, after over before | ComplexF64 potrs | 1 | 4 | 0.973 to 1.094 (256x256 L) | 1.117 (256x256 L) |
| `favx`, after over before | ComplexF64 potrs | 8 | 4 | 0.995 to 1.013 (256x256 U) | 1.013 (256x256 U) |
| `favx`, after over before | ComplexF64 right | 1 | 4 | 0.979 to 1.073 (256x256 RLNN) | 1.077 (256x256 RLNN) |
| `favx`, after over before | ComplexF64 right | 8 | 4 | 0.974 to 0.995 (128x128 RLNN) | 1.000 (128x128 RLNN) |
| `fast`, after over before | ComplexF64 getrs | 1 | 1 | 1.035 to 1.035 (256x256 N) | 1.035 (256x256 N) |
| `fast`, after over before | ComplexF64 getrs | 8 | 1 | 0.883 to 0.883 (256x256 N) | 0.992 (256x256 N) |
| `fast`, after over before | ComplexF64 inside, transposed | 1 | 63 | 0.709 to 0.911 (96x32 LUCU) | 0.950 (96x512 LUCU) |
| `fast`, after over before | ComplexF64 inside, transposed | 8 | 63 | 0.771 to 0.950 (96x512 LUCU) | 0.950 (96x512 LUCU) |
| `fast`, after over before | ComplexF64 outside, op(A) = A | 1 | 75 | 0.815 to 1.157 (320x320 LUNN) | 1.194 (320x320 LUNN) |
| `fast`, after over before | ComplexF64 outside, op(A) = A | 8 | 75 | 0.974 to 1.105 (256x32 LUNN) | 1.136 (256x32 LUNN) |
| `fast`, after over before | ComplexF64 outside, transposed | 1 | 53 | 0.929 to 1.083 (512x64 LUCU) | 1.145 (448x512 LLCN) |
| `fast`, after over before | ComplexF64 outside, transposed | 8 | 53 | 0.983 to 1.025 (448x32 LUCU) | 1.036 (448x448 LUCU) |
| `fast`, after over before | ComplexF64 potrs | 1 | 4 | 0.952 to 1.018 (256x256 L) | 1.073 (128x128 U) |
| `fast`, after over before | ComplexF64 potrs | 8 | 4 | 0.986 to 1.068 (256x256 L) | 1.070 (256x256 L) |
| `fast`, after over before | ComplexF64 right | 1 | 4 | 0.834 to 1.105 (128x128 RLNN) | 1.109 (128x128 RLNN) |
| `fast`, after over before | ComplexF64 right | 8 | 4 | 0.993 to 1.031 (128x128 RLNN) | 1.031 (128x128 RLNN) |
| `mkl`, after over before | ComplexF64 getrs | 1 | 1 | 1.022 to 1.022 (256x256 N) | 1.024 (256x256 N) |
| `mkl`, after over before | ComplexF64 getrs | 8 | 1 | 1.014 to 1.014 (256x256 N) | 1.014 (256x256 N) |
| `mkl`, after over before | ComplexF64 inside, transposed | 1 | 63 | 0.975 to 1.019 (192x32 LLTN) | 1.050 (320x32 LLCN) |
| `mkl`, after over before | ComplexF64 inside, transposed | 8 | 63 | 0.941 to 1.028 (192x32 LUCU) | 1.045 (320x32 LLTN) |
| `mkl`, after over before | ComplexF64 outside, op(A) = A | 1 | 75 | 0.977 to 1.020 (512x512 LLNN) | 1.058 (320x32 LUNN) |
| `mkl`, after over before | ComplexF64 outside, op(A) = A | 8 | 75 | 0.962 to 1.017 (8x32 LLNN) | 1.049 (320x32 LUNN) |
| `mkl`, after over before | ComplexF64 outside, transposed | 1 | 53 | 0.976 to 1.026 (64x32 LLCN) | 1.028 (448x32 LLCN) |
| `mkl`, after over before | ComplexF64 outside, transposed | 8 | 53 | 0.962 to 1.107 (8x32 LLTN) | 1.175 (8x32 LLTN) |
| `mkl`, after over before | ComplexF64 potrs | 1 | 4 | 0.989 to 1.004 (128x128 L) | 1.020 (128x128 L) |
| `mkl`, after over before | ComplexF64 potrs | 8 | 4 | 0.986 to 1.004 (256x256 L) | 1.004 (256x256 L) |
| `mkl`, after over before | ComplexF64 right | 1 | 4 | 0.995 to 1.008 (256x256 RLNN) | 1.028 (256x256 RLNN) |
| `mkl`, after over before | ComplexF64 right | 8 | 4 | 0.991 to 1.009 (256x256 RLNN) | 1.021 (256x256 RLNN) |
| `favx`, `final` over before | ComplexF64 inside, op(A) = A | 1 | 24 | 0.797 to 0.981 (120x120 LLNN) | 0.981 (120x120 LLNN) |
| `favx`, `final` over before | ComplexF64 inside, op(A) = A | 8 | 24 | 0.868 to 0.925 (96x32 LUNN) | 0.925 (96x32 LUNN) |
| `favx`, `final` over before | ComplexF64 inside, transposed | 1 | 87 | 0.598 to 0.901 (448x512 LLCN) | 0.901 (448x512 LLCN) |
| `favx`, `final` over before | ComplexF64 inside, transposed | 8 | 87 | 0.538 to 0.925 (448x448 LLCN) | 0.925 (448x448 LLCN) |
| `fast`, `final` over before | ComplexF64 inside, transposed | 1 | 63 | 0.718 to 0.915 (96x32 LUCU) | 0.915 (96x32 LUCU) |
| `fast`, `final` over before | ComplexF64 inside, transposed | 8 | 63 | 0.769 to 0.952 (96x512 LUCU) | 0.952 (96x512 LUCU) |

The timed tree held the transposed orders of ComplexF64 with the tile of
the profile from 24: at orders 24 and 32 the solves took
0.85 to 1.01 of the time before with one caller and
0.85 to 0.99 with 8, and the committed range starts at order 48. Left out
by the candidates of the tree before, with 8 callers: ComplexF64 with
`op(A) = A` and the tile of the profile at orders 24 to 64
(0.86 to 0.95 of the time of `favx`) and with the default right tile at
orders 96 to 320 (0.91 to 1.33 of the time of `fast`). The
committed form takes the factor order of the reference and the conjugate
of `A` for `op(A) = A'`. In the labels `before`, `after` and `final` the
variants of InnerBLAS write one output per case, except where `Fast` takes
its blocks, whose bits differ from those of the solve without blocks by
its contract: the cases of 512 × 64 and, in the group `columns`, of orders
704 to 896 that `digests` lists. The square of order 512 is in two groups
with different operands. No variant allocated.

### 16 callers

One process of 16 callers, two on each core, per type whose rule moves the
chunks of `B` to the buffer on the stack, in the tree before and in the
timed tree after. With one process per tree the ratio of the least times
is that of the process:

| Variant | Class | Callers | Cases | Least over least | Largest of one process |
| --- | --- | --- | --- | --- | --- |
| `favx` | Float64 inside, op(A) = A | 16 | 12 | 0.381 to 0.841 (96x32 LLNN) | 0.841 (96x32 LLNN) |
| `favx` | Float64 inside, transposed | 16 | 47 | 0.313 to 0.886 (160x320 LLTN) | 0.886 (160x320 LLTN) |
| `favx` | Float64 outside, op(A) = A | 16 | 47 | 0.367 to 1.075 (320x512 LLNN) | 1.075 (320x512 LLNN) |
| `favx` | Float64 outside, transposed | 16 | 12 | 0.313 to 1.026 (16x512 LLTN) | 1.026 (16x512 LLTN) |
| `favx` | ComplexF32 inside, op(A) = A | 16 | 52 | 0.314 to 1.011 (256x256 LUNN) | 1.011 (256x256 LUNN) |
| `favx` | ComplexF32 inside, transposed | 16 | 89 | 0.415 to 0.799 (448x512 LLTN) | 0.799 (448x512 LLTN) |
| `favx` | ComplexF32 outside, op(A) = A | 16 | 8 | 0.988 to 1.032 (448x512 LLNN) | 1.032 (448x512 LLNN) |
| `favx` | ComplexF32 outside, transposed | 16 | 4 | 1.003 to 1.026 (512x512 LUCU) | 1.026 (512x512 LUCU) |
| `fast` | ComplexF32 inside, op(A) = A | 16 | 52 | 0.609 to 1.057 (320x320 LUNN) | 1.057 (320x320 LUNN) |
| `fast` | ComplexF32 inside, transposed | 16 | 80 | 0.604 to 0.890 (320x512 LLCN) | 0.890 (320x512 LLCN) |
| `fast` | ComplexF32 outside, op(A) = A | 16 | 8 | 0.997 to 1.018 (448x448 LUNN) | 1.018 (448x448 LUNN) |
| `fast` | ComplexF32 outside, transposed | 16 | 13 | 0.993 to 1.062 (448x32 LLCN) | 1.062 (448x32 LLCN) |
| `favx` | ComplexF64 inside, op(A) = A | 16 | 24 | 0.857 to 1.152 (192x192 LUNN) | 1.152 (192x192 LUNN) |
| `favx` | ComplexF64 inside, transposed | 16 | 83 | 0.519 to 1.336 (64x32 LLTN) | 1.336 (64x32 LLTN) |
| `favx` | ComplexF64 outside, op(A) = A | 16 | 36 | 0.872 to 1.037 (16x512 LLNN) | 1.037 (16x512 LLNN) |
| `favx` | ComplexF64 outside, transposed | 16 | 10 | 0.769 to 1.021 (16x512 LUCU) | 1.021 (16x512 LUCU) |
| `fast` | ComplexF64 inside, transposed | 16 | 63 | 0.833 to 1.059 (96x512 LUCU) | 1.059 (96x512 LUCU) |
| `fast` | ComplexF64 outside, op(A) = A | 16 | 60 | 0.945 to 1.069 (192x32 LLNN) | 1.069 (192x32 LLNN) |
| `fast` | ComplexF64 outside, transposed | 16 | 30 | 0.978 to 1.012 (448x32 LLCN) | 1.012 (448x32 LLCN) |

The cells inside the rules above 1.03 with 16 callers, and for `mkl` the cells of the rule of the profile: Float64 `favx` 0 of 59; ComplexF32 `favx` 0 of 141; ComplexF32 `fast` 2 of 132; ComplexF64 `favx` 4 of 107; ComplexF64 `fast` 3 of 63; Float64 `mkl` 16 of 59; ComplexF32 `mkl` 1 of 141; ComplexF64 `mkl` 4 of 107.

### Blocks of Float32 on the tree with the first commit

The solves of 64 rows inside the blocks of `TRSM_FAST_SINGLE` (orders 449
to 896, 32 columns up to the order) run in the row form, so the first
commit changes the blocks with the profile. The blocks over the solve
without blocks in the same process (`favx` over `avx-plain`, `fast` over
`default-plain`), in the tree before and in the tree with the first commit:

| Variant | Class | Callers | Cases | Least over least | Largest of one process |
| --- | --- | --- | --- | --- | --- |
| `favx` over `avx-plain`, before | inside, op(A) = A | 1 | 40 | 0.628 to 0.920 (449x224 LLNN) | 0.928 (449x224 LLNN) |
| `favx` over `avx-plain`, before | inside, op(A) = A | 8 | 40 | 0.589 to 0.937 (896x896 LUNN) | 0.941 (896x896 LUNN) |
| `favx` over `avx-plain`, before | inside, transposed | 1 | 40 | 0.621 to 0.877 (896x896 LUTU) | 0.880 (896x896 LUTU) |
| `favx` over `avx-plain`, before | inside, transposed | 8 | 40 | 0.661 to 0.943 (896x896 LUTU) | 0.946 (896x896 LUTU) |
| `favx` over `avx-plain`, before | outside, op(A) = A | 1 | 12 | 0.631 to 1.038 (1000x1000 LUNN) | 1.053 (1000x1000 LUNN) |
| `favx` over `avx-plain`, before | outside, op(A) = A | 8 | 12 | 0.734 to 1.010 (1024x1024 LLNN) | 1.013 (1024x1024 LLNN) |
| `favx` over `avx-plain`, before | outside, transposed | 1 | 12 | 0.580 to 1.035 (960x480 LUTU) | 1.050 (1000x1000 LUTU) |
| `favx` over `avx-plain`, before | outside, transposed | 8 | 12 | 0.671 to 1.005 (1000x500 LUTU) | 1.010 (960x480 LUTU) |
| `favx` over `avx-plain`, after | inside, op(A) = A | 1 | 40 | 0.511 to 0.893 (896x896 LLNN) | 0.899 (896x896 LLNN) |
| `favx` over `avx-plain`, after | inside, op(A) = A | 8 | 40 | 0.569 to 0.923 (896x896 LLNN) | 1.167 (464x32 LLNN) |
| `favx` over `avx-plain`, after | inside, transposed | 1 | 40 | 0.628 to 0.849 (896x896 LUTU) | 0.859 (896x896 LUTU) |
| `favx` over `avx-plain`, after | inside, transposed | 8 | 40 | 0.630 to 0.932 (896x896 LUTU) | 0.935 (896x896 LUTU) |
| `favx` over `avx-plain`, after | outside, op(A) = A | 1 | 12 | 0.671 to 1.043 (1024x1024 LLNN) | 1.043 (1024x1024 LLNN) |
| `favx` over `avx-plain`, after | outside, op(A) = A | 8 | 12 | 0.752 to 1.008 (960x960 LUNN) | 1.024 (960x480 LLNN) |
| `favx` over `avx-plain`, after | outside, transposed | 1 | 12 | 0.558 to 1.042 (1000x500 LUTU) | 1.053 (1000x500 LUTU) |
| `favx` over `avx-plain`, after | outside, transposed | 8 | 12 | 0.667 to 1.004 (960x960 LUTU) | 1.012 (960x960 LUTU) |
| `fast` over `default-plain`, before | inside, op(A) = A | 1 | 40 | 0.668 to 0.951 (768x32 LLNN) | 0.960 (768x32 LLNN) |
| `fast` over `default-plain`, before | inside, op(A) = A | 8 | 40 | 0.650 to 1.180 (896x32 LLNN) | 1.180 (896x32 LLNN) |
| `fast` over `default-plain`, before | inside, transposed | 1 | 40 | 0.543 to 0.936 (449x449 LLTN) | 0.942 (449x449 LLTN) |
| `fast` over `default-plain`, before | inside, transposed | 8 | 40 | 0.507 to 0.939 (896x896 LUTU) | 0.940 (896x896 LUTU) |
| `fast` over `default-plain`, before | outside, op(A) = A | 1 | 12 | 0.916 to 1.010 (1000x32 LLNN) | 1.028 (960x32 LLNN) |
| `fast` over `default-plain`, before | outside, op(A) = A | 8 | 12 | 0.884 to 1.053 (1000x32 LLNN) | 1.075 (1000x32 LLNN) |
| `fast` over `default-plain`, before | outside, transposed | 1 | 12 | 0.687 to 1.026 (1024x512 LUTU) | 1.033 (1024x512 LUTU) |
| `fast` over `default-plain`, before | outside, transposed | 8 | 12 | 0.745 to 1.010 (960x480 LUTU) | 1.018 (960x480 LUTU) |
| `fast` over `default-plain`, after | inside, op(A) = A | 1 | 40 | 0.673 to 1.133 (896x32 LLNN) | 1.145 (896x32 LLNN) |
| `fast` over `default-plain`, after | inside, op(A) = A | 8 | 40 | 0.665 to 1.187 (896x32 LLNN) | 1.187 (896x32 LLNN) |
| `fast` over `default-plain`, after | inside, transposed | 1 | 40 | 0.493 to 0.905 (896x896 LLTN) | 0.910 (500x500 LLTN) |
| `fast` over `default-plain`, after | inside, transposed | 8 | 40 | 0.478 to 0.926 (896x896 LUTU) | 0.926 (896x896 LUTU) |
| `fast` over `default-plain`, after | outside, op(A) = A | 1 | 12 | 0.910 to 1.028 (960x960 LUNN) | 1.046 (1000x32 LLNN) |
| `fast` over `default-plain`, after | outside, op(A) = A | 8 | 12 | 0.967 to 1.073 (1000x32 LLNN) | 1.073 (1000x32 LLNN) |
| `fast` over `default-plain`, after | outside, transposed | 1 | 12 | 0.678 to 1.007 (1024x512 LUTU) | 1.032 (1024x512 LUTU) |
| `fast` over `default-plain`, after | outside, transposed | 8 | 12 | 0.740 to 1.001 (960x960 LUTU) | 1.016 (1000x1000 LLTN) |

With the profile the range holds after the commit. With `Fast()` the solves
of 32 columns with `op(A) = A` at orders 768 and 896 take
1.05 to 1.18 of the time without blocks with 8 callers in the tree
before and 1.07 to 1.19 in the tree with the commit
(0.87 to 0.95 and 0.99 to 1.13 with one caller): the commit does not
change them, and the range keeps its ends. The group `columns` times the
columns between 32 and three eighths of the order at orders 704 to 896 in
the tree of the three commits, blocks over the solve without blocks, with
8 callers:

| Order, flag | Variant | 32 columns | 48 columns | 64 columns | 96 columns | 128 columns | k/4 columns | 3k/8 columns |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 704 LLNN | `fast` over `default-plain` | 0.66 | 0.66 | 0.78 | 0.76 | 0.73 | 0.74 | 0.78 |
| 704 LLNN | `favx` over `avx-plain` | 0.59 | 0.58 | 0.60 | 0.63 | 0.65 | 0.68 | 0.72 |
| 704 LUNN | `fast` over `default-plain` | 0.68 | 0.65 | 0.81 | 0.79 | 0.76 | 0.76 | 0.80 |
| 704 LUNN | `favx` over `avx-plain` | 0.62 | 0.60 | 0.62 | 0.64 | 0.66 | 0.69 | 0.73 |
| 704 LLTN | `fast` over `default-plain` | 0.49 | 0.64 | 0.64 | 0.69 | 0.72 | 0.75 | 0.79 |
| 704 LLTN | `favx` over `avx-plain` | 0.68 | 0.55 | 0.59 | 0.64 | 0.67 | 0.69 | 0.72 |
| 768 LLNN | `fast` over `default-plain` | 1.05 | 1.05 | 0.76 | 0.75 | 0.73 | 0.76 | 0.78 |
| 768 LLNN | `favx` over `avx-plain` | 0.56 | 0.59 | 0.62 | 0.64 | 0.65 | 0.70 | 0.74 |
| 768 LUNN | `fast` over `default-plain` | 1.08 | 1.10 | 0.82 | 0.78 | 0.76 | 0.78 | 0.79 |
| 768 LUNN | `favx` over `avx-plain` | 0.58 | 0.61 | 0.63 | 0.67 | 0.67 | 0.73 | 0.72 |
| 768 LLTN | `fast` over `default-plain` | 0.55 | 0.61 | 0.63 | 0.70 | 0.74 | 0.77 | 0.79 |
| 768 LLTN | `favx` over `avx-plain` | 0.65 | 0.51 | 0.54 | 0.60 | 0.65 | 0.69 | 0.70 |
| 832 LLNN | `fast` over `default-plain` | 1.19 | 1.16 | 0.83 | 0.79 | 0.77 | 0.82 | 0.82 |
| 832 LLNN | `favx` over `avx-plain` | 0.60 | 0.65 | 0.67 | 0.71 | 0.71 | 0.76 | 0.77 |
| 832 LUNN | `fast` over `default-plain` | 1.18 | 1.13 | 0.84 | 0.82 | 0.79 | 0.82 | 0.81 |
| 832 LUNN | `favx` over `avx-plain` | 0.62 | 0.66 | 0.68 | 0.73 | 0.73 | 0.77 | 0.77 |
| 832 LLTN | `fast` over `default-plain` | 0.58 | 0.62 | 0.66 | 0.72 | 0.74 | 0.79 | 0.81 |
| 832 LLTN | `favx` over `avx-plain` | 0.69 | 0.53 | 0.63 | 0.69 | 0.70 | 0.74 | 0.76 |
| 896 LLNN | `fast` over `default-plain` | 1.23 | 1.08 | 0.82 | 0.80 | 0.79 | 0.82 | 0.82 |
| 896 LLNN | `favx` over `avx-plain` | 0.70 | 0.73 | 0.74 | 0.76 | 0.78 | 0.80 | 0.78 |
| 896 LUNN | `fast` over `default-plain` | 1.21 | 1.09 | 0.84 | 0.83 | 0.81 | 0.83 | 0.83 |
| 896 LUNN | `favx` over `avx-plain` | 0.70 | 0.74 | 0.75 | 0.79 | 0.80 | 0.81 | 0.80 |
| 896 LLTN | `fast` over `default-plain` | 0.61 | 0.66 | 0.68 | 0.74 | 0.77 | 0.81 | 0.81 |
| 896 LLTN | `favx` over `avx-plain` | 0.67 | 0.53 | 0.64 | 0.68 | 0.70 | 0.75 | 0.78 |

With `Fast()` and `op(A) = A` the blocks lose at orders 768 to 896 with 32
and 48 columns and gain from 64 columns; at order 704, with `op(A)`
transposed and with the profile they gain at every count. No commit of
this section changes the rules of the blocks.
[The verification](#blocks-against-the-solve-without-blocks) repeats the
grid in the last image with orders up to 1280 and gives the extent of the
loss, its cause and the remedies.

### Image size, load time and first calls

`trsm_rows_first_call.jl` loads the package in a fresh process of one
thread and calls the left solves that the row form reaches, `potrs!` and
`getrs!`, first with `Fast()` and then with the `:avx512` profile, whose
tiles the first calls compile. Two processes per type and tree; the least
of the two, in seconds. The tree after is the timed tree of the three
commits.

| Type | Quantity | Before | After |
| --- | --- | --- | --- |
| Float32 | load | 0.938 | 0.950 |
| Float32 | fast total | 0.391 | 0.391 |
| Float32 | fast left L N 128x128 | 0.097 | 0.098 |
| Float32 | fast left L N 128x128 on views | 0.250 | 0.249 |
| Float32 | fast avx512 total | 114.919 | 115.896 |
| Float32 | fast avx512 left L N 128x128 | 113.978 | 114.965 |
| Float32 | fast avx512 left L N 16x512 | 0.000 | 0.000 |
| Float32 | fast avx512 potrs L 128x128 | 0.109 | 0.108 |
| Float64 | load | 0.946 | 0.952 |
| Float64 | fast total | 0.364 | 0.364 |
| Float64 | fast left L N 128x128 | 0.013 | 0.013 |
| Float64 | fast left L N 128x128 on views | 0.304 | 0.306 |
| Float64 | fast avx512 total | 44.047 | 43.855 |
| Float64 | fast avx512 left L N 128x128 | 43.159 | 42.937 |
| Float64 | fast avx512 left L N 16x512 | 0.000 | 0.000 |
| Float64 | fast avx512 potrs L 128x128 | 0.105 | 0.106 |
| ComplexF32 | load | 0.942 | 0.946 |
| ComplexF32 | fast total | 0.543 | 0.593 |
| ComplexF32 | fast left L N 128x128 | 0.117 | 0.138 |
| ComplexF32 | fast left L N 128x128 on views | 0.373 | 0.400 |
| ComplexF32 | fast avx512 total | 114.720 | 117.230 |
| ComplexF32 | fast avx512 left L N 128x128 | 113.365 | 115.856 |
| ComplexF32 | fast avx512 left L N 16x512 | 0.000 | 0.000 |
| ComplexF32 | fast avx512 potrs L 128x128 | 0.135 | 0.134 |
| ComplexF64 | load | 0.940 | 0.956 |
| ComplexF64 | fast total | 0.389 | 0.413 |
| ComplexF64 | fast left L N 128x128 | 0.040 | 0.041 |
| ComplexF64 | fast left L N 128x128 on views | 0.285 | 0.308 |
| ComplexF64 | fast avx512 total | 42.860 | 44.388 |
| ComplexF64 | fast avx512 left L N 128x128 | 41.361 | 43.077 |
| ComplexF64 | fast avx512 left L N 16x512 | 0.000 | 0.000 |
| ComplexF64 | fast avx512 potrs L 128x128 | 0.131 | 0.133 |

The package image of the bench environment has 679,724,184 bytes in the tree
before, 679,783,656 with the first commit, 683,787,912 in the timed tree of the three
commits and 683,771,656 in the tree of `final`. The images of the
verification, in other directories, have 679,959,848 bytes for the second
build of the tree before and 684,026,632 for `hd`, and the image of the
committed tree, `fixa`, has 684,031,008 bytes. The first call of a type with the
profile compiles its tiles: 1.0 s more for Float32, 2.5 s for ComplexF32
and 1.7 s for ComplexF64 than before, and 0.2 s less for Float64.

### Verification of the row form

The sections above compare one build of `9f7889c9` with one build of each
tree in its first form. A separate verification built `9f7889c9` a second
time in another directory (label `b2`; `tb` is the image of `before`) and
the tree of the three commits with the committed ranges of
`TRSM_PROFILE_ROWS` and `TRSM_FAST_ROWS` (label `hd`), and timed them with
the images of `after` of Float32 (`ta`) and of `final` (`tf`). The
processes of every image have the same environment, working directory and
length of the command line. The groups `va`, `vc` and `vx` of
`trsm_rows_times.jl` hold the cells that the verification added. Every
table of this subsection states its number of processes.

#### Builds of one source of the row form

`Fast()` with Float32, the group `rows`: the least of four processes per
image, in microseconds for `tb` and as the ratio to `tb` for the other
images.

| Cell | Callers | `tb`, µs | `b2` | `ta` | `tf` | `hd` | `hd` over `b2` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 9 × 64 LUTU | 1 | 0.45 | 1.007 | 0.981 | 1.080 | 0.992 | 0.984 |
| 9 × 64 LUTU | 8 | 0.48 | 0.994 | 0.973 | 1.051 | 0.983 | 0.989 |
| 16 × 512 LUTU | 1 | 4.86 | 1.012 | 1.001 | 1.081 | 1.012 | 1.000 |
| 16 × 512 LUTU | 8 | 5.11 | 0.993 | 0.988 | 1.090 | 1.000 | 1.007 |
| 48 × 32 LUTU | 1 | 1.69 | 0.928 | 0.954 | 0.917 | 0.870 | 0.937 |
| 48 × 32 LUTU | 8 | 1.72 | 0.988 | 0.984 | 0.976 | 0.924 | 0.935 |
| 64 × 2048 LUTU | 1 | 122.33 | 0.940 | 1.000 | 0.926 | 0.879 | 0.935 |
| 64 × 2048 LUTU | 8 | 126.94 | 0.943 | 0.995 | 0.953 | 0.911 | 0.966 |
| 128 × 128 LUTU | 1 | 25.14 | 0.900 | 0.992 | 0.863 | 0.838 | 0.931 |
| 128 × 128 LUTU | 8 | 25.95 | 0.905 | 0.992 | 0.869 | 0.838 | 0.926 |
| 256 × 256 LUTU | 1 | 169.78 | 0.864 | 0.994 | 0.789 | 0.760 | 0.880 |
| 256 × 256 LUTU | 8 | 175.23 | 0.872 | 0.996 | 0.786 | 0.776 | 0.890 |
| 448 × 448 LUTU | 1 | 873.04 | 0.871 | 1.006 | 0.798 | 0.796 | 0.914 |
| 448 × 448 LUTU | 8 | 936.92 | 0.901 | 1.004 | 0.866 | 0.880 | 0.976 |
| 512 × 16 LLNN | 1 | 58.78 | 0.942 | 1.025 | 1.067 | 1.006 | 1.068 |
| 512 × 16 LLNN | 8 | 66.51 | 0.981 | 1.006 | 1.028 | 0.985 | 1.004 |

- Two builds of one source, `b2` over `tb`, differ by 0.86 to 1.01 with one
  caller and by 0.87 to 1.04 with 8 over the 25 cells with an upper
  transposed unit `op(A)`. MKL in the same processes differs by 0.99 to
  1.01 with one caller and by 0.99 to 1.06 with 8.
- Over the same cells the image of the first commit lies at 0.95 to 1.01
  of `tb`, the image of `final` at 0.78 to 1.09 and the image of `hd` at
  0.76 to 1.01. `final` and `hd` hold the same code of the row form for
  `Fast()` with Float32: the cells of 16 × 512 and 9 × 64 that take 1.05 to
  1.09 in `final` take 0.98 to 1.01 in `hd`.
- The hot loop of the transposed cells, 83 bytes, has the same bytes in the
  five images (`trsm_rows_loops.txt`). Its compare and branch crosses a
  32-byte boundary in `tb`, `b2` and `ta` and lies inside one 32-byte block
  in `tf` and `hd`, the case of the Skylake erratum on jumps that
  `bench/placement.jl` describes; `tf` and `hd` are the fastest images for
  the cells from order 96.
- The ratios of `Fast()` in
  [the section on Float32](#float32-the-tile-of-the-profile-in-the-row-form)
  are therefore those of one pair of builds. No commit of this section
  changes the code that these cells run.

#### Blocks against the solve without blocks

The group `va` times, in the image of `hd`, Float32 left solves with the
blocks of `Fast` and without them in one process: `blocks` (the blocks with
the default tiles, called directly, so that the shapes that no rule takes
are timed too) and `fast` over `default-plain`, and `blocks-avx512` over
`avx-plain`. Two processes with 8 callers; each entry holds the ratio of
both. "Lower" and "upper" are the triangles of `A` with `op(A) = A`; the
upper triangle is timed for 32, 48 and 64 columns up to order 896.

| Shape | `blocks`, lower | `blocks`, upper | `fast`, lower | `fast`, upper | `blocks`, lower transposed | `blocks-avx512`, lower |
| --- | --- | --- | --- | --- | --- | --- |
| 704 × 16 | 0.837 0.864 | – | 0.974 0.992 | – | 0.661 0.668 | 0.797 0.811 |
| 704 × 24 | 0.772 0.778 | – | 1.010 0.983 | – | 0.594 0.591 | 0.648 0.643 |
| 704 × 32 | 0.676 0.657 | 0.666 0.649 | 0.663 0.683 | 0.668 0.655 | 0.488 0.503 | 0.589 0.599 |
| 704 × 48 | 0.631 0.639 | 0.631 0.634 | 0.630 0.658 | 0.632 0.638 | 0.623 0.623 | 0.564 0.561 |
| 704 × 64 | 0.753 0.751 | 0.798 0.796 | 0.746 0.765 | 0.791 0.801 | 0.643 0.638 | 0.574 0.580 |
| 704 × 96 | 0.747 0.740 | – | 0.748 0.739 | – | 0.693 0.687 | 0.606 0.627 |
| 768 × 16 | 1.140 1.121 | – | 1.014 0.988 | – | 0.573 0.562 | 0.765 0.768 |
| 768 × 24 | 1.157 1.130 | – | 1.010 1.000 | – | 0.518 0.510 | 0.745 0.742 |
| 768 × 32 | 1.070 1.060 | 1.049 1.047 | 1.063 1.042 | 1.043 1.054 | 0.553 0.543 | 0.547 0.550 |
| 768 × 48 | 1.034 1.023 | 1.080 1.052 | 1.032 1.025 | 1.055 1.032 | 0.611 0.599 | 0.582 0.585 |
| 768 × 64 | 0.742 0.720 | 0.804 0.808 | 0.738 0.740 | 0.795 0.804 | 0.631 0.623 | 0.592 0.594 |
| 768 × 96 | 0.732 0.729 | – | 0.728 0.730 | – | 0.707 0.697 | 0.614 0.637 |
| 832 × 16 | 1.149 1.220 | – | 0.986 1.012 | – | 0.568 0.569 | 0.784 0.752 |
| 832 × 24 | 1.149 1.189 | – | 0.967 1.035 | – | 0.497 0.486 | 0.599 0.600 |
| 832 × 32 | 1.168 1.163 | 1.170 1.147 | 1.177 1.180 | 1.154 1.145 | 0.558 0.553 | 0.593 0.601 |
| 832 × 48 | 1.148 1.136 | 1.115 1.120 | 1.149 1.131 | 1.116 1.102 | 0.621 0.624 | 0.634 0.639 |
| 832 × 64 | 0.792 0.813 | 0.836 0.840 | 0.807 0.811 | 0.836 0.832 | 0.653 0.653 | 0.644 0.664 |
| 832 × 96 | 0.785 0.786 | – | 0.792 0.786 | – | 0.714 0.723 | 0.683 0.701 |
| 896 × 16 | 1.130 1.163 | – | 0.979 1.013 | – | 0.574 0.559 | 0.750 0.781 |
| 896 × 24 | 1.113 1.143 | – | 0.964 1.006 | – | 0.500 0.510 | 0.687 0.699 |
| 896 × 32 | 1.207 1.173 | 1.206 1.204 | 1.193 1.167 | 1.181 1.207 | 0.593 0.590 | 0.668 0.694 |
| 896 × 48 | 1.042 1.084 | 1.068 1.079 | 1.055 1.070 | 1.065 1.069 | 0.639 0.659 | 0.719 0.720 |
| 896 × 64 | 0.807 0.805 | 0.837 0.849 | 0.803 0.811 | 0.845 0.844 | 0.681 0.676 | 0.733 0.730 |
| 896 × 96 | 0.786 0.794 | – | 0.790 0.784 | – | 0.734 0.735 | 0.753 0.769 |
| 960 × 32 | 1.046 1.036 | – | 1.037 1.020 | – | – | 0.731 0.736 |
| 960 × 48 | 0.913 0.914 | – | 0.906 0.902 | – | – | 0.781 0.774 |
| 960 × 64 | 0.818 0.820 | – | 0.810 0.816 | – | – | 0.783 0.771 |
| 960 × 96 | 0.831 0.831 | – | 0.823 0.813 | – | – | 0.802 0.801 |
| 1024 × 32 | 0.982 0.959 | – | 0.960 0.947 | – | – | 0.748 0.745 |
| 1024 × 48 | 0.839 0.836 | – | 0.833 0.840 | – | – | 0.779 0.751 |
| 1024 × 64 | 0.773 0.780 | – | 0.791 0.782 | – | – | 0.789 0.756 |
| 1024 × 96 | 0.825 0.815 | – | 0.799 0.800 | – | – | 0.805 0.774 |
| 1280 × 32 | 0.961 0.960 | – | 0.961 0.970 | – | – | 0.828 0.841 |
| 1280 × 48 | 0.875 0.893 | – | 0.892 0.888 | – | – | 0.881 0.866 |
| 1280 × 64 | 0.851 0.839 | – | 0.852 0.853 | – | – | 0.867 0.864 |
| 1280 × 96 | 0.866 0.875 | – | 0.875 0.869 | – | – | 0.895 0.901 |

- With the default tiles and `op(A) = A` the blocks take 1.02 to 1.21 of
  the time of the solve without blocks at orders 768 to 896 with 32 and 48
  columns, and 1.02 to 1.05 at 960 × 32. They take 0.90 to 0.91 at
  960 × 48, 0.95 to 0.98 at orders 1024 and 1280 with 32 columns, and 0.72
  to 0.88 with 64 and 96 columns at every order. With one caller the cells
  that lose with 8 take 0.87 to 1.09.
- At order 704 the blocks take 0.63 to 0.80 from 32 columns, and with
  `op(A)` transposed 0.49 to 0.74 at every measured order and count. With the tiles
  of the profile they take 0.55 to 0.90 in every cell from 32 columns, and
  0.55 to 0.75 in the cells that lose with the default tiles.
- `trsm_rows_routes.txt` lists the route of the solve without blocks in the
  same image. With the default tiles and `op(A) = A`, a `B` of 32 or 48
  columns takes the block solve in place of the unpacked driver from order
  768, the first order of `TRSM_BLOCK_ORDERS` for the left side of
  Float32, and packs from 1024 × 48; below order 768 it takes the unpacked
  tiles over the whole order. The cells that lose are those of the block
  solve in place. With the tiles of the profile the solve without blocks
  packs from 736 × 32.
- Both rules of `trsm_blocks` take these shapes: `TRSM_FAST_SINGLE` (orders
  449 to 896), and the rule of every architecture from `TRSM_FAST_ORDER`
  for 32 columns up to a quarter of the order, which is older than this
  record and alone takes 960 × 32. A smaller upper end of
  `TRSM_FAST_SINGLE` does not remove the cells.
- With 16 and 24 columns, which no rule takes, the blocks with the default
  tiles take 1.11 to 1.22 of the solve without blocks from order 768 with
  `op(A) = A`, and 0.49 to 0.57 with `op(A)` transposed.
- No commit of this record changes these rules. Two remedies are open.
  (a) A rule without the tile, in the manner of `trsm_thin_blocks`: Float32
  left solves with `op(A) = A` of orders 768 to 960 and fewer than 64
  columns take no blocks. A profile takes the blocks where `Fast()` does,
  so the `:avx512` profile then loses its 0.55 to 0.75 at these shapes.
  (b) A rule that also tests the tile (`first_avx512_tile`): the profile
  keeps its blocks. The blocks change the bits, so `Fast()` and the profile
  then differ in bits at these shapes, where the tests of `Fast` hold
  today that a profile gives the bits of `Fast()`.

#### The head against a second build of the tree before

`hd` over `b2` with the `:avx512` profile for Float64 (the groups `vc` and
`guard`): the ratio of the least times over four processes, and the ratio
of each process with 8 callers. A cell with six ratios was repeated in two
more processes per image. "Left the rule" marks the cells with `op(A) = A`
of orders 160 and 192, which the first form of `TRSM_PROFILE_ROWS` held.

| Cell | Rule | 1 caller | 8 callers | Each process, 8 callers |
| --- | --- | --- | --- | --- |
| 96 × 32 LLNN | inside | 0.870 | 0.878 | 0.879 0.868 0.878 0.894 |
| 96 × 32 LUNN | inside | 0.856 | 0.879 | 1.067 0.934 0.739 0.888 0.903 0.506 |
| 96 × 96 LLNN | inside | 0.853 | 0.840 | 0.843 0.848 0.836 0.840 |
| 120 × 120 LLNN | inside | 0.803 | 0.840 | 0.841 0.837 0.838 0.836 |
| 128 × 32 LLNN | inside | 0.836 | 0.839 | 0.837 0.841 0.834 0.839 |
| 128 × 128 LLNN | inside | 0.853 | 0.873 | 0.944 0.873 0.806 0.875 0.884 0.808 |
| 128 × 128 LUNN | inside | 0.856 | 0.864 | 0.865 0.867 0.862 0.865 |
| 96 × 32 LLTN | inside | 0.869 | 0.864 | 0.837 0.867 0.833 0.836 |
| 96 × 512 LLTN | inside | 0.906 | 0.908 | 0.909 0.894 0.902 0.906 |
| 192 × 512 LLTN | inside | 0.917 | 0.850 | 0.851 0.851 0.848 0.846 |
| 320 × 320 LLTN | inside | 0.771 | 0.721 | 0.726 0.722 0.721 0.718 |
| 320 × 512 LLTN | inside | 0.788 | 0.682 | 0.677 0.695 0.701 0.698 |
| 160 × 32 LLNN | left the rule | 1.000 | 1.000 | 1.007 1.005 1.002 0.998 |
| 160 × 160 LLNN | left the rule | 1.007 | 1.004 | 1.006 1.008 0.995 1.008 1.009 0.994 |
| 160 × 160 LUNN | left the rule | 1.009 | 1.001 | 1.002 1.005 1.003 0.999 0.970 1.000 |
| 192 × 32 LLNN | left the rule | 1.001 | 0.999 | 0.999 0.994 1.003 1.002 |
| 192 × 192 LLNN | left the rule | 1.013 | 1.026 | 1.012 1.029 1.001 1.009 1.004 1.009 |
| 192 × 192 LUNN | left the rule | 0.989 | 1.029 | 1.010 1.035 1.001 1.010 1.003 0.994 |
| 80 × 80 LLTN | outside | 1.022 | 1.003 | 1.006 0.766 1.015 1.001 |
| 96 × 31 LLTN | outside | 0.970 | 0.962 | 1.008 1.010 1.006 0.962 |
| 128 × 256 LLNN | outside | 1.001 | 1.000 | 0.999 1.014 1.006 1.401 1.005 1.000 |
| 256 × 31 LLNN | outside | 0.990 | 1.008 | 1.011 1.004 0.969 0.967 |
| 384 × 384 LLTN | outside | 0.993 | 1.001 | 1.005 0.995 0.998 0.993 |
| 512 × 16 LLNN | outside | 0.987 | 1.035 | 1.044 1.011 1.029 1.047 0.955 0.925 |
| 512 × 512 LLNN | outside | 1.002 | 1.003 | 1.009 0.986 0.986 1.007 |
| 128 × 128 RLNN | outside | 0.981 | 0.996 | 0.997 0.994 0.998 1.000 |
| `potrs!` 128 × 128 L | inside | 0.792 | 0.786 | 0.786 0.781 0.787 0.785 |
| `potrs!` 256 × 256 L | inside | 0.893 | 0.883 | 0.889 0.878 0.881 0.887 |
| `getrs!` 256 × 256 N | outside | 1.000 | 1.033 | 1.011 0.993 0.978 1.046 |

- Every cell inside the committed rule takes at most 0.93 of the time in
  `b2` by the least times, with one caller and with 8. The upper solve of
  96 × 32 with `op(A) = A` takes 0.51 to 1.07 of that time in its six
  processes with 8 callers, and 0.879 by the least times.
- The cells of orders 160 and 192 with `op(A) = A` run the route of the
  tree before: 0.99 to 1.03 by the least times, and 0.97 to 1.04 in single
  processes with 8 callers.
- Outside the rule, the cells above 1.03 by the least times are, with 8
  callers, `getrs!` of 256 × 256 (1.033) and 512 × 16 with `op(A) = A`
  (1.035, 0.93 to 1.05 by process), and with one caller 128 × 16
  transposed (1.034) and the right solve of 256 × 256 transposed (1.214).
  With `Fast()` they are 240 × 32 transposed with 8 callers (1.052) and
  512 × 16 with `op(A) = A` with one (1.051). No commit changes the code of
  these cells, and one build per tree does not separate them from the
  difference of two builds of one source.

The complex types, `hd` over `b2`, by the classes of the committed orders of
`TRSM_FAST_ROWS` (the groups `vx` and `guard`): four processes, of which
the last two hold the repeated cells.

| Type | Variant | Class | Callers | Cases | Least over least | Largest of one process |
| --- | --- | --- | --- | --- | --- | --- |
| ComplexF32 | `favx` | inside, op(A) = A | 1 | 12 | 0.517 to 0.821 (320x512 LLNN) | 0.848 (320x32 LLNN) |
| ComplexF32 | `favx` | inside, op(A) = A | 8 | 12 | 0.399 to 0.814 (320x320 LUNN) | 1.264 (8x32 LLNN) |
| ComplexF32 | `favx` | inside, transposed | 1 | 26 | 0.514 to 0.781 (448x512 LLTN) | 0.810 (448x512 LLTN) |
| ComplexF32 | `favx` | inside, transposed | 8 | 26 | 0.514 to 0.686 (448x512 LLTN) | 0.705 (448x512 LLTN) |
| ComplexF32 | `favx` | outside, op(A) = A | 1 | 11 | 0.969 to 1.099 (448x32 LLNN) | 1.139 (448x32 LLNN) |
| ComplexF32 | `favx` | outside, op(A) = A | 8 | 11 | 0.972 to 1.010 (512x32 LLNN) | 1.031 (448x32 LLNN) |
| ComplexF32 | `favx` | outside, transposed | 1 | 9 | 0.975 to 1.018 (128x16 LLCN) | 1.050 (512x512 LLCN) |
| ComplexF32 | `favx` | outside, transposed | 8 | 9 | 0.980 to 1.009 (128x16 LLCN) | 1.012 (512x32 LLTN) |
| ComplexF32 | `fast` | inside, op(A) = A | 1 | 10 | 0.500 to 0.936 (320x320 LUNN) | 0.972 (320x320 LUNN) |
| ComplexF32 | `fast` | inside, op(A) = A | 8 | 10 | 0.503 to 0.918 (320x320 LUNN) | 0.969 (320x320 LUNN) |
| ComplexF32 | `fast` | inside, transposed | 1 | 18 | 0.506 to 0.889 (320x320 LUCU) | 0.923 (320x320 LUCU) |
| ComplexF32 | `fast` | inside, transposed | 8 | 18 | 0.505 to 0.903 (320x32 LLCN) | 0.911 (320x32 LLCN) |
| ComplexF32 | `fast` | outside, op(A) = A | 1 | 13 | 0.990 to 1.099 (128x31 LLNN) | 1.099 (128x31 LLNN) |
| ComplexF32 | `fast` | outside, op(A) = A | 8 | 13 | 0.977 to 1.058 (128x31 LLNN) | 1.144 (128x31 LLNN) |
| ComplexF32 | `fast` | outside, transposed | 1 | 17 | 0.998 to 1.026 (8x32 LLTN) | 1.070 (512x32 LLTN) |
| ComplexF32 | `fast` | outside, transposed | 8 | 17 | 0.980 to 1.015 (512x32 LLCN) | 1.026 (512x32 LLCN) |
| ComplexF64 | `favx` | inside, op(A) = A | 1 | 7 | 0.868 to 0.960 (96x32 LLNN) | 0.990 (128x128 LUNN) |
| ComplexF64 | `favx` | inside, op(A) = A | 8 | 7 | 0.875 to 0.916 (128x128 LUNN) | 0.927 (128x128 LUNN) |
| ComplexF64 | `favx` | inside, transposed | 1 | 34 | 0.584 to 0.888 (64x32 LLCN) | 0.900 (64x32 LLTN) |
| ComplexF64 | `favx` | inside, transposed | 8 | 34 | 0.544 to 0.911 (448x512 LLCN) | 1.241 (64x32 LLCN) |
| ComplexF64 | `favx` | outside, op(A) = A | 1 | 22 | 0.878 to 1.030 (64x32 LLNN) | 1.134 (240x32 LLNN) |
| ComplexF64 | `favx` | outside, op(A) = A | 8 | 22 | 0.965 to 1.015 (320x512 LLNN) | 1.938 (32x32 LLNN) |
| ComplexF64 | `favx` | outside, transposed | 1 | 13 | 0.982 to 1.183 (512x512 LLCN) | 1.224 (512x512 LLCN) |
| ComplexF64 | `favx` | outside, transposed | 8 | 13 | 0.970 to 1.054 (512x512 LLTN) | 1.066 (512x512 LLTN) |
| ComplexF64 | `fast` | inside, transposed | 1 | 22 | 0.761 to 0.876 (96x32 LLTN) | 0.917 (128x128 LUCU) |
| ComplexF64 | `fast` | inside, transposed | 8 | 22 | 0.806 to 0.907 (96x512 LLCN) | 0.982 (192x32 LLTN) |
| ComplexF64 | `fast` | outside, op(A) = A | 1 | 29 | 0.886 to 1.061 (240x32 LLNN) | 1.167 (256x31 LLNN) |
| ComplexF64 | `fast` | outside, op(A) = A | 8 | 29 | 0.958 to 1.099 (320x320 LUNN) | 1.132 (320x320 LUNN) |
| ComplexF64 | `fast` | outside, transposed | 1 | 25 | 0.987 to 1.061 (448x512 LLCN) | 1.139 (448x512 LLCN) |
| ComplexF64 | `fast` | outside, transposed | 8 | 25 | 0.957 to 1.029 (128x31 LLCN) | 1.482 (64x32 LLCN) |

- Inside the orders the solves take 0.40 to 0.96 of the time in `b2` by the
  least times. The ends of the ranges: ComplexF32 with `Fast()` at
  320 × 320 upper with `op(A) = A` 0.936 with one caller and 0.918 with 8
  (0.972 and 0.969 in the slowest process); ComplexF64 with the profile at
  96 × 32 with `op(A) = A` 0.960 with one caller.
- The largest ratios of one process inside the orders with 8 callers, 1.26
  (ComplexF32, 8 × 32) and 1.24 (ComplexF64, 64 × 32), are of one process
  each and do not repeat in the other processes.
- Outside the orders, the cells above 1.03 by the least times with 8
  callers: ComplexF32 with `Fast()` 128 × 31 with `op(A) = A` (1.058);
  ComplexF64 with the profile 512 × 512 transposed (1.054; the conjugated
  solve on the same route 0.96 to 1.00); ComplexF64 with `Fast()`
  256 × 31 with `op(A) = A` (1.033), the right solve of 256 × 256
  conjugated (1.043), `potrs!` of 256 × 256 lower (1.033), 320 × 320 upper
  with `op(A) = A` (1.099) and 512 × 512 with `op(A) = A` (1.042). With one
  caller: ComplexF32 with the profile 128 × 31 (1.050), 448 × 32 (1.099)
  and 512 × 32 (1.039) with `op(A) = A`, and with `Fast()` 128 × 31
  (1.099); ComplexF64 with the profile `getrs!` of 256 × 256 (1.094),
  `potrs!` of 256 × 256 upper (1.051), 64 × 32 with `op(A) = A` (1.030),
  128 × 24 conjugated (1.039) and 512 × 512 conjugated (1.183); ComplexF64 with `Fast()` `getrs!` (1.069),
  the right solve of 256 × 256 conjugated (1.298), `potrs!` of 256 × 256
  (1.090 lower, 1.049 upper), the solves with `op(A) = A` of 64 × 32
  (1.042), 96 × 32 (1.058) and 240 × 32 (1.061), 448 × 512 conjugated
  (1.061) and 512 × 512 (1.048 conjugated, 1.043 transposed). No commit
  changes the code of these cells; they are of one build per tree, which
  does not separate a cell from the difference of two builds of one
  source.
- The variants `fast` and `favx` write the same output in `tb`, `b2`, `ta`,
  `tf` and `hd` in each of the 294 cells of the four types.

#### Shapes of the tile of the profile for Float32

The Float32 solves of orders 9 to 48 with the profile, where the first
form of the commit runs the tile of the profile: `hd` over `b2` (four
processes) and `after` over `before` (two), the ratio of the least times
and the ratio of each process with 8 callers.

| Cell | Tile in the committed rule | `hd` over `b2`, 1 caller | 8 callers | Each process, 8 callers | `after` over `before`, 1 caller | 8 callers | Each process, 8 callers |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 9 × 32 LLNN | default | 1.014 | 1.027 | 1.005 1.016 1.038 1.031 | 1.027 | 0.985 | 0.976 0.985 |
| 9 × 32 LUTU | default | 1.012 | 1.028 | 1.014 1.010 1.038 1.068 | 1.018 | 1.004 | 1.026 0.979 |
| 9 × 48 LLNN | default | 0.932 | 0.944 | 0.953 0.931 0.944 0.958 | 0.937 | 0.908 | 0.924 0.908 |
| 9 × 48 LUTU | default | 0.905 | 0.918 | 0.900 0.908 0.907 0.944 | 0.909 | 0.912 | 0.912 1.067 |
| 9 × 64 LLNN | default | 0.967 | 1.006 | 0.975 1.007 1.007 0.995 | 0.968 | 0.959 | 0.963 0.959 |
| 9 × 64 LUTU | default | 0.917 | 0.928 | 0.902 0.934 0.942 0.946 | 0.908 | 0.888 | 0.888 0.872 |
| 16 × 32 LLNN | default | 0.990 | 0.981 | 0.981 1.010 1.011 0.992 | 1.017 | 0.988 | 0.988 0.991 |
| 16 × 32 LUTU | default | 0.979 | 0.988 | 0.965 0.997 0.973 1.029 | 0.968 | 0.944 | 0.943 0.975 |
| 16 × 48 LLNN | profile | 0.841 | 0.893 | 0.893 0.877 0.878 0.885 | 0.847 | 0.844 | 0.838 0.867 |
| 16 × 48 LUTU | profile | 0.825 | 0.837 | 0.867 0.887 0.826 0.891 | 0.826 | 0.815 | 0.815 0.802 |
| 16 × 64 LLNN | profile | 0.896 | 0.908 | 0.914 0.918 0.895 0.894 | 0.881 | 0.898 | 0.908 0.851 |
| 16 × 64 LUTU | profile | 0.860 | 0.872 | 0.884 0.901 0.862 0.923 | 0.840 | 0.822 | 0.802 0.822 |
| 16 × 512 LLNN | profile | 0.890 | 0.878 | 0.876 0.887 0.873 0.860 | 0.882 | 0.864 | 0.906 0.858 |
| 16 × 512 LUTU | profile | 0.856 | 0.854 | 0.864 0.860 0.844 0.843 | 0.844 | 0.837 | 0.841 0.829 |
| 32 × 32 LLNN | default | 0.961 | 0.982 | 0.964 0.999 0.995 0.972 | 0.966 | 0.974 | 0.984 0.915 |
| 32 × 32 LUTU | default | 0.938 | 0.957 | 0.950 1.036 0.939 1.005 | 0.893 | 0.875 | 0.917 0.847 |
| 32 × 48 LLNN | profile | 0.855 | 0.865 | 0.924 0.919 0.854 0.931 | 0.860 | 0.865 | 0.865 0.822 |
| 32 × 48 LUTU | profile | 0.831 | 0.863 | 0.863 0.899 0.824 0.890 | 0.854 | 0.855 | 0.878 0.813 |
| 32 × 64 LLNN | profile | 0.876 | 0.887 | 0.921 0.937 0.885 0.887 | 0.883 | 0.847 | 0.834 0.862 |
| 32 × 64 LUTU | profile | 0.841 | 0.848 | 0.926 0.860 0.805 0.969 | 0.838 | 0.832 | 0.841 0.818 |
| 48 × 32 LLNN | profile | 0.962 | 0.912 | 0.911 0.953 0.863 0.882 | 1.004 | 0.814 | 0.862 0.814 |
| 48 × 32 LUTU | profile | 1.004 | 0.918 | 0.918 0.916 0.886 0.965 | 0.897 | 0.926 | 0.936 0.886 |
| 48 × 48 LLNN | profile | 0.837 | 0.846 | 0.790 0.878 0.837 0.845 | 0.843 | 0.833 | 0.853 0.820 |
| 48 × 48 LUTU | profile | 0.866 | 0.859 | 0.859 0.872 0.871 0.889 | 0.838 | 0.830 | 0.827 0.841 |
| 48 × 64 LLNN | profile | 0.900 | 0.928 | 0.947 0.911 0.917 0.928 | 0.902 | 0.857 | 0.866 0.857 |
| 48 × 64 LUTU | profile | 0.877 | 0.933 | 0.898 0.881 0.940 0.940 | 0.848 | 0.806 | 0.830 0.806 |

- With 32 columns the orders 9, 16 and 32 do not take 0.98 of the time
  with the default right tile or less in every process with 8 callers, and
  neither does 9 × 64 with `op(A) = A` in the four processes of `hd`. Order
  9 with 48 columns, in all processes but one of twelve, and the upper
  transposed cell of 9 × 64 take 0.96 or less.
- The committed rule (`TRSM_LEFT_ROWS.tile`) runs the tile of the profile
  from order 48, and from order 16 with at least 48 columns: its ends are
  measured orders and counts, and the measured cells of orders 16 to 48
  inside it take 0.81 to 0.94 of the time with the default right tile with
  8 callers by the least times and 0.83 to 1.01 with one. A rule by the
  order cannot select the flag, so order 9 keeps the default right tile at
  every count.
- The image of the committed tree (`fixa`) against the image of `b2` timed
  again (`fixb`), with the profile: the ratio of the least times and the
  ratio of each process, four processes per image.

| Cell | Tile in the committed rule | 1 caller | 8 callers | Each process, 1 caller | Each process, 8 callers | Digest |
| --- | --- | --- | --- | --- | --- | --- |
| 9 × 32 LLNN | default | 0.982 | 0.980 | 1.017 0.948 0.986 0.983 | 1.004 0.992 1.034 0.980 | equal |
| 9 × 32 LUTU | default | 0.988 | 0.972 | 0.982 0.988 0.987 0.995 | 1.570 0.961 1.006 0.969 | equal |
| 9 × 48 LLNN | default | 0.991 | 0.984 | 0.997 0.988 0.991 0.984 | 1.072 0.981 1.024 1.004 | equal |
| 9 × 48 LUTU | default | 0.982 | 0.969 | 1.016 0.973 0.994 1.019 | 0.999 0.981 0.969 0.617 | equal |
| 9 × 64 LLNN | default | 1.006 | 0.985 | 1.035 0.996 1.009 0.990 | 0.992 1.008 0.979 0.985 | equal |
| 9 × 64 LUTU | default | 0.973 | 0.979 | 0.990 0.973 0.964 0.990 | 0.993 0.962 0.986 0.980 | equal |
| 16 × 32 LLNN | default | 0.977 | 1.000 | 0.990 0.993 0.952 0.972 | 1.003 1.007 1.014 0.890 | equal |
| 16 × 32 LUTU | default | 0.991 | 1.018 | 1.006 1.000 0.969 0.987 | 0.998 1.002 1.045 0.971 | equal |
| 16 × 48 LLNN | profile | 0.851 | 0.851 | 0.862 0.897 0.840 0.839 | 0.876 0.866 0.874 0.807 | equal |
| 16 × 48 LUTU | profile | 0.826 | 0.837 | 0.837 0.865 0.815 0.816 | 0.858 0.825 0.857 0.836 | equal |
| 16 × 64 LLNN | profile | 0.902 | 0.929 | 0.903 0.896 0.917 0.896 | 1.231 0.950 0.912 0.942 | equal |
| 16 × 64 LUTU | profile | 0.863 | 0.861 | 0.858 0.865 0.835 0.888 | 0.955 0.861 0.876 0.877 | equal |
| 16 × 512 LLNN | profile | 0.879 | 0.885 | 0.851 0.876 0.882 0.880 | 0.904 0.866 0.907 0.895 | equal |
| 16 × 512 LUTU | profile | 0.842 | 0.854 | 0.858 0.836 0.841 0.842 | 0.853 0.830 1.540 0.868 | equal |
| 32 × 32 LLNN | default | 1.002 | 1.012 | 0.990 0.996 1.015 0.982 | 1.003 1.086 1.005 0.937 | equal |
| 32 × 32 LUTU | default | 1.035 | 1.037 | 1.041 1.015 0.989 1.010 | 1.122 1.037 1.040 1.037 | equal |
| 32 × 48 LLNN | profile | 0.842 | 0.891 | 0.830 0.879 0.853 0.865 | 0.889 0.907 0.930 0.891 | equal |
| 32 × 48 LUTU | profile | 0.854 | 0.861 | 0.854 0.873 0.841 0.806 | 0.919 0.886 0.841 0.826 | equal |
| 32 × 64 LLNN | profile | 0.907 | 0.902 | 0.907 0.847 0.885 0.929 | 0.943 0.856 0.889 0.843 | equal |
| 32 × 64 LUTU | profile | 0.861 | 0.871 | 0.890 0.865 0.772 0.840 | 0.852 0.853 0.840 0.895 | equal |
| 48 × 32 LLNN | profile | 0.968 | 0.928 | 0.957 0.984 0.978 1.026 | 0.986 0.849 0.932 0.948 | equal |
| 48 × 32 LUTU | profile | 0.992 | 1.025 | 0.944 0.828 1.042 0.990 | 0.974 1.023 0.318 3.162 | equal |
| 48 × 48 LLNN | profile | 0.860 | 0.839 | 0.851 0.841 0.857 0.866 | 0.822 0.855 0.838 2.454 | equal |
| 48 × 48 LUTU | profile | 0.828 | 0.873 | 0.840 0.834 0.828 0.838 | 0.911 0.855 0.856 0.854 | equal |
| 48 × 64 LLNN | profile | 0.884 | 0.887 | 0.898 0.915 0.870 0.885 | 0.898 0.851 0.942 0.861 | equal |
| 48 × 64 LUTU | profile | 0.883 | 0.895 | 0.876 0.931 0.883 0.895 | 0.870 0.878 0.868 0.920 | equal |
| 64 × 64 LLNN | profile | 0.813 | 0.826 | 0.808 0.841 0.803 0.791 | 0.821 0.826 0.665 1.097 | equal |
| 64 × 64 LLTN | profile | 0.795 | 0.822 | 0.798 0.787 0.799 0.793 | 0.822 0.848 0.784 0.810 | equal |
| 64 × 64 LUNN | profile | 0.790 | 0.828 | 0.780 0.790 0.797 0.815 | 1.860 1.622 1.570 0.788 | equal |
| 64 × 64 LUTU | profile | 0.781 | 0.799 | 0.749 0.788 0.772 0.767 | 1.953 1.661 1.867 0.799 | equal |

- The cells that left the tile of the profile run the default right tile,
  as in the tree before, and take 0.97 to 1.04 of the time in `fixb` by the
  least times. The variants `fast` and `favx` write the same output in both
  images in each of the 85 cells of the groups `rows` and `guard`.
- 32 × 32 upper transposed takes 1.035 of the time in `fixb` with one
  caller and 1.037 with 8, and 0.991 and 0.977 of the time in `tb`. `fixa` is
  a third build of the loop of the default right tile: the loop has the
  same 83 bytes and starts at byte 48 of a 64-byte line in `fixa`
  (`trsm_rows_fix_loops.txt`), as in `tb`, and at byte 16 in `b2`. With
  `Fast()`, 37 cells of `fixa` take 1.03 to 1.15 of the time in `fixb` with
  one caller and 33 cells 1.03 to 1.16 with 8, among them the solves on the
  rows of `B` from order 96, `potrs!`, `getrs!` and the right solves of
  orders 128 and 256; the same cells take 0.94 to 1.03 of the time in `tb`,
  and every cell with `Fast()` 0.90 to 1.07 with one caller and 0.90 to
  1.03 with 8.
- Inside the rule the cells of orders 16 to 64 take 0.78 to 0.97 of the
  time in `fixb` with one caller and 0.80 to 0.93 with 8 by the least
  times, except 48 × 32 upper transposed, which takes 0.992 and 1.025: 2.39
  to 2.45 µs in three processes of `fixa` against 2.33 to 2.51 µs in three
  of `fixb` with 8 callers, and 7.4 and 7.5 µs in the fourth process of
  each. The same cell takes 0.918 in `hd` over `b2` and 0.926 in `after`
  over `before`; this pair of images does not resolve its gain.
- The cells of 64 × 64 with an upper triangle take 8.2 to 10.2 µs with 8
  callers in three of the four processes of `fixa` and 3.9 to 4.4 µs in the
  fourth, against 4.9 to 5.5 µs in `fixb`. Two of the four processes of
  `b2` hold the same slow mode, 10.5 µs, for the upper solve with
  `op(A) = A`, and one of `hd` for the lower solves. One process with 8
  callers also takes 1.5 to 3.2 times the time of the other image at
  9 × 32, 16 × 512, 48 × 32 and 48 × 48, in one image or the other.

#### A call without a workspace

`trsm_rows_no_workspace.txt` holds, for the image of `hd` and one thread,
complex left solves with `Fast()` with and without a workspace argument
and with the default algorithm. A call without the argument that borrows
the workspace of the task (256 × 256, 128 × 64 and 64 × 64) takes the row
form: its time is 0.96 to 1.01 of the time with the argument. The solve of
64 × 32 borrows none and keeps the tiles on the columns of `B`: 14.38 µs
against 9.68 µs with a workspace for ComplexF32 with `op(A)` transposed.

## Thin and small `gemm!` routes

Three changes of `gemm!` under the `:avx512` profile were measured: a
schedule of 8 columns for outputs of few rows in the unpacked driver, a
bound on the inner steps for the threshold `a_rows` of Float32 and
ComplexF32, and entries of the copy threshold `a_copy`. One is in the
package: the unpacked driver of the first real `:avx512` tile runs an
output of exactly 8 columns and at most one vector of rows with
`op(A) = A` and `op(B) = B` in one pass of a tile of 1 vector by 8 columns
(`3df88ddc`). The bits do not change, and such a product takes 0.67 to 0.87
of its time. The rule was measured in three forms of the driver; the
committed one is the third, and the first two are the patches
`thin_gemm_pass_after.patch` and `thin_gemm_pass_after2.patch` of this
directory. For Float32 a cost of at most about 1 ns per call of the
driver outside the rule is neither shown nor excluded
([Verification of the pass](#verification-of-the-pass)). The thresholds
are unchanged: no bound on the inner steps and no copy threshold of lower
bounds holds its gains without losses beyond the bounds of this record,
and the sections below give the shapes.

### Method of the thin routes

The trees are plain copies of the sources at paths of equal length, each
with a bench image built with one image thread: `before` is `3752d909`,
and `after` and `after2` are that revision with one patch of this
directory each. In `after` (`thin_gemm_pass_after.patch`) the driver takes
the pass for up to 3 vectors of rows with a tile of 3 vectors by 8
columns, and in `after2` (`thin_gemm_pass_after2.patch`) for at most one
vector of rows with a tile of 1 vector by 8 columns, in both inside its
loops over the blocks of steps. `after3` is the committed form, `3df88ddc`,
in which the driver tests the shape in front of its loops; this tree is
timed in "Verification of the pass" alone.
`thin_gemm_run.sh` runs `thin_gemm_times.jl` in one process with 1 and 8
pinned callers and MKL in the same process. A time is that of
`time_rounds`, the least over 20 rounds of the slowest caller; a case is
timed on four sets of operands with one caller and on two with 8 callers,
and a ratio is that of the least times over the sets and the two processes
of a label, printed times 100 as "one caller/8 callers". The modes of the
driver:

- `columns`: the unpacked algorithm of the profile (`profile`) against the
  schedule `eight`, both as explicit algorithms: the tile of 3 vectors by 8
  columns on the leading groups of 8 columns while the columns left are at
  least 8 and no multiple of 6, and the tile of the profile on the rest in
  a second call.
- `eight` and `check`: the selections of the tree, the `BySize` of the
  profile with a workspace (`profile`), `Fast` with the profile
  (`fast-profile`), `Fast` with the measured profile of the process
  (`tuned`) and `Fast()` (`fast`), on outputs of 8 columns by rows and
  inner steps, and on the guard rows: `gemm!` on squares of 64, 128 and
  512 with three pairs of flags, the rank-k family at orders 128 and 512,
  and `potrf!` of order 1024.
- `rows`: `transpose(A)*B` with the `BySize` of the profile (`table`), with
  `a_rows` that no product reaches (`unpacked`) and with `a_copy` that
  every product reaches (`copy`), under `Fast`; for Float32 also with row
  blocks of 4 steps (`table KB=4`, `unpacked KB=4`), the blocks that
  `measure_gemm_profile` selects on this machine.
- `copy`: the same three variants on squares and rectangles.

The variants of the modes `columns`, `rows` and `copy` give equal bits for
every case, which the driver checks before it times them.

The commands, from this directory with the data files in `DATA`; their
outputs are in `thin_gemm_summary.txt`, the process logs in `thin_gemm.log`
and the first calls in `thin_gemm_first_call_before.csv` and
`thin_gemm_first_call_after2.csv`:

```
python3 thin_gemm_summarize.py columns DATA/thin_gemm_columns_before_*.csv
python3 thin_gemm_summarize.py eight after2 before VARIANT DATA/thin_gemm_eight_before_*.csv DATA/thin_gemm_eight_after2_*.csv
python3 thin_gemm_summarize.py eight after before VARIANT DATA/thin_gemm_eight_before_*.csv DATA/thin_gemm_eight_after_*.csv
python3 thin_gemm_summarize.py pair after2 before VARIANT DATA/thin_gemm_check_before_*.csv DATA/thin_gemm_check_after2_*.csv
python3 thin_gemm_summarize.py grid unpacked table DATA/thin_gemm_rows_before_TYPE_*.csv
python3 thin_gemm_summarize.py grid copy table DATA/thin_gemm_rows_before_TYPE_*.csv
python3 thin_gemm_summarize.py list table DATA/thin_gemm_copy_before_TYPE_*.csv
python3 thin_gemm_summarize.py first DATA/thin_gemm_first_call_before.csv DATA/thin_gemm_first_call_after2.csv
```

### Columns of outputs of few rows

The first real `:avx512` tile has 4 vectors by 6 columns with 2 steps. An
output of 8 columns takes a group of 6 columns and a group of 2, each in a
pass over `A`, and with up to 3 vectors of rows part of the accumulators of
the tile hold no rows. The schedule `eight` against the tile of the
profile, both as explicit algorithms on the tree before (the ratio of the
times, least to greatest over the rows of the class and the steps, with 1
and 8 callers):

```
type     columns rows                 8 steps     64 to 4096
Float32        8 1 vector        0.84 to 0.88   0.69 to 0.75
Float32        8 2, 3 vectors    0.87 to 0.92   0.76 to 0.94
Float32        8 4 vectors       1.07 to 1.09   0.83 to 1.08
Float32       13 1 vector        1.20 to 1.22   0.79 to 0.90
Float32       13 2, 3 vectors    1.15 to 1.22   0.80 to 0.98
Float32       13 4 vectors       1.28 to 1.32   0.98 to 1.05
Float32       14 1 vector        1.19 to 1.23   0.81 to 0.91
Float32       14 2, 3 vectors    1.16 to 1.21   0.86 to 1.04
Float32       14 4 vectors       1.28 to 1.28   0.93 to 1.10
Float32       16 1 vector        0.92 to 0.95   0.81 to 0.96
Float32       16 2, 3 vectors    0.90 to 0.98   0.91 to 1.10
Float32       16 4 vectors       1.13 to 1.14   1.07 to 1.16
Float32       20 1 vector        1.13 to 1.19   0.85 to 0.94
Float32       20 2, 3 vectors    1.11 to 1.16   0.88 to 1.02
Float32       20 4 vectors       1.20 to 1.21   0.97 to 1.07
Float64        8 1 vector        0.83 to 0.84   0.69 to 0.76
Float64        8 2, 3 vectors    0.84 to 0.90   0.76 to 0.93
Float64        8 4 vectors       1.09 to 1.09   0.85 to 1.08
Float64       13 1 vector        1.20 to 1.22   0.81 to 0.89
Float64       13 2, 3 vectors    1.13 to 1.24   0.85 to 0.98
Float64       13 4 vectors       1.30 to 1.32   1.00 to 1.07
Float64       14 1 vector        1.18 to 1.21   0.82 to 0.92
Float64       14 2, 3 vectors    1.13 to 1.22   0.90 to 1.02
Float64       14 4 vectors       1.31 to 1.33   0.99 to 1.12
Float64       16 1 vector        0.92 to 0.94   0.84 to 0.96
Float64       16 2, 3 vectors    0.92 to 0.97   0.92 to 1.09
Float64       16 4 vectors       1.13 to 1.14   1.13 to 1.23
Float64       20 1 vector        1.14 to 1.18   0.85 to 0.93
Float64       20 2, 3 vectors    1.09 to 1.19   0.90 to 1.01
Float64       20 4 vectors       1.24 to 1.28   1.00 to 1.08
```

For 9 to 11, 15 and 17 columns the leading group of 8 columns takes 0.97
to 1.49 of the time, and for 26 and 32 columns 0.75 to 1.20. Only 8 columns
gain more than 5% in every class of at most 3 vectors of rows; 13, 14 and
20 columns gain from 64 steps with one vector of rows and lose with 8
steps, where the second call of the schedule counts, and 16 columns gain
less than 5% in part of the shapes.

### Outputs of 8 columns on the routes of the trees

The tree `after` takes the pass for at most 3 vectors of rows. On the
routes of the profile it gains for one vector of rows and for 2 and 3
whole vectors, and not for one and a half vectors from 256 steps (12 rows
of Float64, 24 of Float32), where the explicit algorithms gained:

```
Float32, fast-profile: after/before by rows (lines) and inner steps
               8        64       256      1000      4096
     8    87/ 88    80/ 77    74/ 73    75/ 76    80/ 76
    16    92/ 91    79/ 79    76/ 77    77/ 76    80/ 76
    24    89/ 88    87/ 86    97/ 99   100/ 98   102/ 98
    32    93/ 91    84/ 86    88/ 91    78/ 87    90/ 93
    48    93/ 92    93/ 92    90/ 87    87/ 88    77/ 89
    64   102/103   102/102   101/100   102/101   107/103
Float64, fast-profile: after/before by rows (lines) and inner steps
               8        64       256      1000      4096
     4    87/ 87    79/ 78    76/ 77    80/ 75    81/ 77
     8    89/ 90    79/ 78    79/ 80    77/ 76    82/ 78
    12    90/ 89    84/ 85   102/ 98   105/ 96   100/ 97
    16    91/ 90    87/ 85    88/ 93    90/ 87    79/ 84
    24    91/ 90    94/ 91    86/ 87    90/ 87    94/ 87
    32   102/102   103/103   102/ 98   100/106   104/ 98
```

The other variants with the profile agree. Single cells of 2 and 3 vectors
stay within 1% of the time before in one process (Float64, 16 rows and
4,096 steps, `tuned`), so the committed rule, the tree `after2`, takes the
pass for at most one vector of rows, with one vector of the tile:

```
Float32, profile: after2/before by rows (lines) and inner steps
               8        64       256      1000      4096
     8    80/ 77    75/ 75    76/ 76    74/ 78    71/ 76
    16    87/ 88    77/ 75    83/ 74    79/ 78    73/ 72
    24    97/100   101/ 97    96/ 95   104/100    92/101
    32   102/101    99/101   100/ 96   100/ 99   100/ 95
    48   103/ 95    99/ 84   100/100    99/ 99    98/ 96
    64   102/100    98/ 96    99/105   100/102   104/ 99
Float64, profile: after2/before by rows (lines) and inner steps
               8        64       256      1000      4096
     4    86/ 82    75/ 76    82/ 77    74/ 77    83/ 78
     8    86/ 89    75/ 75    82/ 82    78/ 78    81/ 78
    12   104/102   101/100   103/ 99   109/101   100/ 98
    16   103/107   101/100   100/107   101/105   111/102
    24   102/ 99   103/117    99/ 96   106/100   106/ 92
    32   104/101   103/102    99/ 99    99/100    98/ 96
```
```
Float32, fast-profile: after2/before by rows (lines) and inner steps
               8        64       256      1000      4096
     8    86/ 87    79/ 77    73/ 75    76/ 74    74/ 74
    16    91/ 90    79/ 79    79/ 78    78/ 76    73/ 77
    24   101/100   100/100    99/100   101/100    97/103
    32   103/103    99/101    97/101    96/100    98/108
    48   101/100   101/101   103/100    98/103    98/104
    64   100/101   102/101   100/ 97   100/100   109/102
Float64, fast-profile: after2/before by rows (lines) and inner steps
               8        64       256      1000      4096
     4    86/ 85    78/ 78    76/ 77    74/ 76    81/ 76
     8    88/ 89    78/ 78    74/ 79    77/ 75    73/ 78
    12   102/100    99/100   105/102   109/100   100/ 99
    16   101/100   101/ 99    97/103   104/ 98   102/101
    24   100/101   103/101   106/ 98   105/100   105/102
    32   100/101   103/101   102/100   100/103   102/ 98
```

For at most one vector of rows the pass takes 0.69 to 0.91 of the time
with `profile`, `fast-profile` and `tuned`, with 1 and 8 callers, and 0.66
to 0.93 in each of the two processes, one cell of 8 callers at 0.98
excepted (Float32, 16 rows and 256 steps, `profile`). `Fast()` does not
change for these rows: its wide tile is not selected for them
(`plain_wide_shape`). From 64 steps MKL takes 0.94 to 1.56 of the time of
`fast-profile` of the tree `after2` for these outputs; it took 0.71 to
1.22 of the time of the tree before.

The cells above 1.02 outside the rule are operand sets and not the trees:
the least time of a cell of the tree before comes from one or two of its
sets, and the other sets are at the level of the tree `after2`. Float64 of
12 rows with 1,000 steps and `fast-profile` takes 3.41 to 3.50 µs in three
sets of one process before and 3.70 to 3.75 µs in the other five, and
3.71 to 3.77 µs in the eight sets of `after2`.

### Guard rows of the thin routes

`after2` against `before`, the cells of the guard rows above 1.02 with one
or 8 callers by the least times; every other guard row of the four types
is within 1.02 (Float64 `gemm!` at orders 64 and 128 with four processes
per tree, the other rows with two):

```
variant       class      case                                        before us     ratio
profile       guard      Float64 gemm! 64x64x64 NT                               5.9   100/103
profile       guard      Float64 gemm! 128x128x128 NT                           41.7   104/104
profile       guard      Float32 gemm! 64x64x64 NT                               2.9    99/103
profile       guard      Float32 gemm! 128x128x128 NT                           21.1   104/ 98
profile       guard      Float64 syrk! 128x128 LN                               26.0   100/103
fast-profile  guard      Float64 gemm! 64x64x64 NT                               5.3   107/100
fast-profile  guard      Float64 gemm! 128x128x128 TN                           47.4    99/103
fast-profile  guard      Float32 gemm! 128x128x128 NT                           20.6   104/ 97
tuned         guard      Float64 gemm! 128x128x128 NN                           38.4   105/102
tuned         guard      Float32 gemm! 128x128x128 NN                           19.8    97/103
tuned         guard      Float32 gemm! 128x128x128 NT                           20.4   107/ 99
tuned         guard      Float64 gemmt! 128x128 LNN                             23.4   109/102
tuned         guard      Float64 potrf! 1024 L                                5370.6   103/100
tuned         guard      ComplexF64 gemm! 64x64x64 NT                           23.3    98/103
fast          guard      Float64 gemm! 64x64x64 TN                               6.9   100/103
fast          guard      Float64 gemm! 128x128x128 NN                           38.2   105/102
fast          guard      Float32 gemm! 128x128x128 NT                           20.7   104/ 95
```

These cells follow the sets of operands and the builds and not the rule.
The products of order 128 with a transposed `B`, which do not reach the
rule, have two levels by the set of operands: Float64 with `fast-profile`
takes 42.3 to 44.5 µs in 4 of the 16 sets of the tree before and 46.9 to
48.0 µs in the others; the tree `after` takes 46.4 to 48.1 µs in its 16
sets, and `after2` 43.1 µs in one set and 46.7 to 48.1 µs in the others.
The variant `tuned` runs the profile that its process measures, whose
block of rows for Float64 differs between processes. By the median over
the sets the guard rows of `profile`, `fast-profile` and `fast` are at
0.92 to 1.06 of the tree before, and the cells above 1.02 include complex
products with `Fast()` (`herk!` of order 512 at 1.03, `potrf!` at 1.04),
whose code the rule does not reach. Further builds of the trees, timed at
fixed operand addresses, separate the builds from the rule in the next
section.

### Verification of the pass

Builds of one source differ in the times of small products, so the pass is
checked on several builds of each tree at fixed operand addresses. A build
is a copy of a tree at a path of its own, of one length for all builds,
with its own bench image: `b1`, `b2` and `b3` of the tree before, `a1` and
`a2` of the tree `after2`, and `c1`, `c2` and `c3` of the tree `after3`.
`thin_gemm_fixed.jl` times one caller on operands in one slab at fixed
addresses, with address-space randomization off and on one CPU, in three
processes per build; the time of a build is the least over its processes.
The builds `a1` and `a2` were timed in one session with `b1` and `b2`
(`DATA/verify/`), in which one process per build also times the rank-k
family, `gemmt!` and `potrf!`, and the builds `c1` to `c3` in another with
`b1` to `b3` (`DATA/verify/after3/`; a run of that session with `b1`,
`b2`, `c1` and `c2` alone is in `DATA/verify/after3/two_builds/`). The
digests of the outputs are equal in all files of a session (450 and 414
cases). The builds `c1` to `c3` hold the source of `3df88ddc` up to
comments and one sentence of a docstring. `thin_gemm_verify.py` prints the
tables:

```
python3 thin_gemm_verify.py small DATA/verify b1,b2 a1,a2
python3 thin_gemm_verify.py small DATA/verify/after3 b1,b2,b3 c1,c2,c3
python3 thin_gemm_verify.py guard DIR BEFORE AFTER
python3 thin_gemm_verify.py levels DIR VARIANT REGEX
python3 thin_gemm_verify.py callers DIR TYPE CALLERS VARIANT a|c
python3 thin_gemm_verify.py first DIR/first_fast.csv BUILD...
```

#### The test inside the loops of the driver

In the tree `after2` the driver tests the shape and calls the pass inside
its loops over the blocks of steps. The driver holds its tiles inline, and
with that call the compiled driver reloads 487 values from its stack frame
where the driver before reloads 451, 6 after a call of a tile where the
driver before reloads 3. A product that the driver runs outside the rule
takes 1 to 2 ns longer. The least times in ns of the builds, for the
squares of orders 2 to 8 and 32 × 8 × 8; `ABOVE` marks a cell in which
every build after is above every build before by more than 2% of the least
before, `RATIO` a ratio of the least times above 1.03, and `rule` a cell
that takes the pass:

```
type       variant      case                          b1        b2 |        a1        a2  ratio
Float64    profile      32x8x8 NN                   89.2      90.8 |      92.4      92.0  1.031  RATIO
Float64    profile      2x2x2 NN                    33.9      33.8 |      35.5      34.2  1.012
Float64    profile      3x3x3 NN                    36.4      36.3 |      37.7      38.1  1.038  ABOVE RATIO
Float64    profile      4x4x4 NN                    36.9      38.4 |      38.1      38.0  1.029
Float64    profile      5x5x5 NN                    39.5      40.8 |      41.2      41.1  1.041  RATIO
Float64    profile      6x6x6 NN                    42.0      43.4 |      43.6      43.6  1.040  RATIO
Float64    profile      7x7x7 NN                    55.0      55.6 |      57.4      56.5  1.028
Float64    profile      8x8x8 NN                    58.7      58.5 |      47.7      48.3  0.815  rule
Float32    profile      32x8x8 NN                   66.3      67.7 |      69.1      70.9  1.042  ABOVE RATIO
Float32    profile      2x2x2 NN                    34.1      33.9 |      34.8      36.7  1.027  ABOVE
Float32    profile      3x3x3 NN                    35.5      36.1 |      36.2      38.2  1.021
Float32    profile      4x4x4 NN                    38.2      36.1 |      37.4      39.2  1.036  RATIO
Float32    profile      5x5x5 NN                    41.1      40.0 |      41.3      42.5  1.034  RATIO
Float32    profile      6x6x6 NN                    43.9      42.4 |      45.0      45.0  1.061  ABOVE RATIO
Float32    profile      7x7x7 NN                    60.0      57.1 |      60.2      59.4  1.041  RATIO
Float32    profile      8x8x8 NN                    59.9      58.8 |      47.9      47.9  0.813  rule
Float64    fast-profile 32x8x8 NN                   97.3      98.5 |      97.9     100.2  1.006
Float64    fast-profile 2x2x2 NN                    40.0      38.1 |      40.1      39.8  1.045  RATIO
Float64    fast-profile 3x3x3 NN                    42.0      40.9 |      42.6      42.9  1.042  RATIO
Float64    fast-profile 4x4x4 NN                    42.0      42.7 |      43.4      43.2  1.029
Float64    fast-profile 5x5x5 NN                    45.5      45.4 |      46.8      46.4  1.023  ABOVE
Float64    fast-profile 6x6x6 NN                    47.4      47.2 |      49.0      48.3  1.023
Float64    fast-profile 7x7x7 NN                    60.9      60.8 |      63.1      62.4  1.025  ABOVE
Float64    fast-profile 8x8x8 NN                    63.9      63.6 |      50.5      50.6  0.795  rule
Float32    fast-profile 32x8x8 NN                   73.5      73.7 |      73.0      76.4  0.993
Float32    fast-profile 2x2x2 NN                    38.6      39.1 |      38.9      41.4  1.006
Float32    fast-profile 3x3x3 NN                    40.3      41.3 |      41.0      44.1  1.016
Float32    fast-profile 4x4x4 NN                    43.5      41.7 |      42.5      45.0  1.018
Float32    fast-profile 5x5x5 NN                    46.0      45.1 |      46.8      47.6  1.036  RATIO
Float32    fast-profile 6x6x6 NN                    48.5      47.5 |      49.1      50.8  1.034  RATIO
Float32    fast-profile 7x7x7 NN                    62.5      61.3 |      63.3      65.2  1.032  RATIO
Float32    fast-profile 8x8x8 NN                    64.8      63.7 |      53.1      53.8  0.834  rule
```

Over the 22 or 23 cells outside the rule of the squares of orders 2 to 16
and the shapes next to the rule, the geometric mean of the ratios is
1.012 for Float64 and 1.016 for Float32 with `profile`, 1.016 and 1.017 with
`fast-profile`, and 0.993 and 0.996 with `fast`, whose tile has no rule. From
64 inner steps no difference is measured.

#### The test in front of the loops

In the tree `after3` the driver tests the shape once per call in front of
its loops, and the pass is a function of its own that receives the arrays
of the call. The compiled driver of Float32 and of
Float64 in the package image reloads 448 values and spills 36; the driver
before reloads 451 and spills 36. The same cells with three builds per
tree:

```
type       variant      case                          b1        b2        b3 |        c1        c2        c3  ratio
Float64    profile      32x8x8 NN                   89.6      91.0      89.5 |      88.3      92.8      90.3  0.986
Float64    profile      2x2x2 NN                    34.2      33.7      34.1 |      32.8      35.1      33.8  0.972
Float64    profile      3x3x3 NN                    35.9      36.0      36.0 |      34.6      38.1      35.9  0.962
Float64    profile      4x4x4 NN                    36.4      37.9      36.1 |      37.2      37.2      38.1  1.029
Float64    profile      5x5x5 NN                    39.5      41.0      39.6 |      39.9      41.1      41.0  1.010
Float64    profile      6x6x6 NN                    41.6      43.0      41.6 |      41.9      42.6      43.5  1.007
Float64    profile      7x7x7 NN                    55.2      55.3      54.5 |      55.2      56.1      56.4  1.013
Float64    profile      8x8x8 NN                    58.3      58.4      58.9 |      44.2      45.8      45.4  0.759  rule
Float32    profile      32x8x8 NN                   66.8      69.1      69.4 |      68.4      68.7      67.9  1.017
Float32    profile      2x2x2 NN                    34.9      34.1      36.3 |      35.3      35.9      35.0  1.027
Float32    profile      3x3x3 NN                    36.4      36.4      38.3 |      36.8      37.6      37.1  1.012
Float32    profile      4x4x4 NN                    39.2      37.0      38.5 |      38.8      37.7      38.9  1.019
Float32    profile      5x5x5 NN                    41.8      42.3      41.4 |      41.5      40.9      41.9  0.989
Float32    profile      6x6x6 NN                    44.1      42.5      43.5 |      44.0      42.8      43.8  1.007
Float32    profile      7x7x7 NN                    59.8      58.8      60.4 |      61.0      59.1      60.0  1.006
Float32    profile      8x8x8 NN                    60.4      59.7      60.4 |      44.9      43.0      45.4  0.720  rule
Float64    fast-profile 32x8x8 NN                   95.6      97.5      95.2 |      96.2      99.5      97.5  1.010
Float64    fast-profile 2x2x2 NN                    40.0      38.2      39.2 |      37.9      39.8      39.2  0.992
Float64    fast-profile 3x3x3 NN                    41.9      41.4      41.9 |      39.9      43.3      41.6  0.964
Float64    fast-profile 4x4x4 NN                    41.9      42.8      42.2 |      42.3      43.0      43.6  1.010
Float64    fast-profile 5x5x5 NN                    45.5      45.5      45.4 |      46.2      46.8      46.7  1.019
Float64    fast-profile 6x6x6 NN                    47.3      47.3      47.0 |      46.9      47.6      48.6  0.999
Float64    fast-profile 7x7x7 NN                    60.9      60.9      60.4 |      60.5      61.3      61.8  1.002
Float64    fast-profile 8x8x8 NN                    64.2      63.7      63.5 |      48.8      48.6      49.1  0.766  rule
Float32    fast-profile 32x8x8 NN                   75.2      74.1      76.6 |      75.5      75.8      75.4  1.018
Float32    fast-profile 2x2x2 NN                    39.2      39.6      42.0 |      40.3      40.4      39.8  1.016
Float32    fast-profile 3x3x3 NN                    40.7      41.2      54.6 |      42.5      42.4      42.3  1.039  RATIO
Float32    fast-profile 4x4x4 NN                    43.7      41.5      44.3 |      44.6      42.9      44.2  1.032  RATIO
Float32    fast-profile 5x5x5 NN                    46.5      45.1      53.2 |      47.6      46.4      47.0  1.028
Float32    fast-profile 6x6x6 NN                    48.5      47.5      49.5 |      49.8      48.4      50.2  1.019
Float32    fast-profile 7x7x7 NN                    62.8      61.2      63.8 |      63.8      62.9      63.7  1.028
Float32    fast-profile 8x8x8 NN                    65.5      68.4      66.2 |      52.4      51.0      51.9  0.778  rule
```

The geometric mean of the ratios outside the rule is 1.001 for Float64 and
1.006 for Float32 with `profile`, 1.005 and 1.010 with `fast-profile`, and
0.996 and 0.997 with `fast`. No cell of Float64 of orders 2 to 8 or of
32 × 8 × 8 is marked. Of Float32, 3 × 3 × 3 (1.039) and 4 × 4 × 4 (1.032)
with `fast-profile` are above 1.03 by the least over the builds, and no
cell has every build after above every build before. Among the other
squares up to order 16 and the shapes next to the rule, the marked cells
are those of `python3 thin_gemm_verify.py small DATA/verify/after3
b1,b2,b3 c1,c2,c3`, each by its ratio alone.

With two builds per tree, the cells of Float32 in the run of `b1`, `b2`,
`c1` and `c2` alone:

```
type       variant      case                          b1        b2 |        c1        c2  ratio
Float32    profile      32x8x8 NN                   66.9      67.7 |      67.9      67.2  1.004
Float32    profile      2x2x2 NN                    34.7      33.6 |      35.6      35.4  1.053  ABOVE RATIO
Float32    profile      3x3x3 NN                    35.8      35.6 |      36.9      37.2  1.037  ABOVE RATIO
Float32    profile      4x4x4 NN                    38.6      36.2 |      38.9      37.7  1.042  RATIO
Float32    profile      5x5x5 NN                    41.4      40.0 |      41.7      40.8  1.021
Float32    profile      6x6x6 NN                    44.4      41.9 |      44.0      42.7  1.018
Float32    profile      7x7x7 NN                    58.9      56.8 |      57.8      57.3  1.010
Float32    profile      8x8x8 NN                    60.9      59.7 |      43.9      44.5  0.735  rule
Float32    fast-profile 32x8x8 NN                   74.3      73.9 |      74.3      74.8  1.005
Float32    fast-profile 2x2x2 NN                    38.6      38.9 |      40.2      40.6  1.041  ABOVE RATIO
Float32    fast-profile 3x3x3 NN                    40.5      41.1 |      42.2      42.4  1.042  ABOVE RATIO
Float32    fast-profile 4x4x4 NN                    43.8      41.6 |      44.4      42.7  1.028
Float32    fast-profile 5x5x5 NN                    46.0      44.9 |      47.3      46.5  1.036  RATIO
Float32    fast-profile 6x6x6 NN                    48.5      47.5 |      49.9      48.1  1.013
Float32    fast-profile 7x7x7 NN                    62.8      61.3 |      63.4      63.7  1.035  RATIO
Float32    fast-profile 8x8x8 NN                    64.8      64.6 |      53.6      52.8  0.817  rule
```

Both builds after are above both builds before by more than 2% for
2 × 2 × 2 and 3 × 3 × 3 with both variants, and three more cells are above
1.03 by the ratio. These cells move with a rebuild of one source. The
times in ns of the three processes of each build of the run of three
builds with `fast-profile`, and with `fast`, whose driver holds no code of
the rule:

```
fast-profile
Float32 2x2x2 NN       | b1 39.4 39.5 39.2 | b2 39.6 39.7 39.6 | b3 42.5 42.5 42.0 | c1 40.3 40.7 40.4 | c2 40.6 40.5 40.4 | c3 39.8 39.9 40.0
Float32 3x3x3 NN       | b1 41.3 40.9 40.7 | b2 41.2 41.4 41.2 | b3 55.2 54.8 54.6 | c1 42.5 42.5 42.5 | c2 42.8 42.5 42.4 | c3 42.3 42.3 42.4
Float32 4x4x4 NN       | b1 44.5 43.9 43.7 | b2 41.5 41.6 41.5 | b3 44.4 44.4 44.3 | c1 44.8 44.6 44.7 | c2 42.9 42.9 43.0 | c3 44.4 44.2 44.3
Float32 5x5x5 NN       | b1 46.5 46.6 46.5 | b2 45.1 45.2 45.1 | b3 53.5 53.5 53.2 | c1 47.9 47.6 47.8 | c2 46.4 46.5 46.6 | c3 47.0 47.0 47.2
fast
Float32 2x2x2 NN       | b1 39.1 39.0 39.0 | b2 41.2 41.5 41.4 | b3 40.6 40.8 40.6 | c1 39.5 39.4 39.5 | c2 39.3 39.6 39.2 | c3 38.5 38.5 38.7
Float32 3x3x3 NN       | b1 39.9 39.9 39.5 | b2 43.5 43.2 43.2 | b3 44.1 44.2 44.1 | c1 41.8 41.7 41.6 | c2 40.1 39.9 40.4 | c3 40.0 40.5 40.7
Float32 4x4x4 NN       | b1 43.4 43.7 43.5 | b2 46.8 46.8 46.7 | b3 46.4 46.5 46.5 | c1 44.0 43.7 44.1 | c2 45.7 45.6 45.3 | c3 43.7 43.3 43.2
Float32 5x5x5 NN       | b1 45.6 45.6 45.7 | b2 47.1 47.1 46.9 | b3 45.2 45.3 45.4 | c1 46.0 46.0 46.1 | c2 45.5 45.5 45.5 | c3 44.8 44.8 45.1
```

The third build of the tree before takes 42.0, 54.6 and 53.2 ns for
orders 2, 3 and 5 with `fast-profile`, where its first two builds take
39.2 to 46.5 ns, and with `fast` the builds before are 2.2 to 4.3 ns apart
for orders 2 to 4. The differences between the builds of one source exceed
the differences between the trees, so for Float32 a cost of the test of
the driver below about 1 ns per call is neither shown nor excluded; for
Float64, whose builds agree within 5%, no cell shows one.

#### Guard cells at fixed addresses

A guard cell of `gemm!` has two levels by the process at fixed addresses,
in both trees. The times in ns of the three processes of each build of the
first session with `profile`:

```
Float64 64x64x64 NT    | a1 5611.9 5602.3 5305.9 | a2 5615.5 5603.1 5319.7 | b1 5296.1 5595.9 5595.3 | b2 5611.2 5318.2 5619.2
Float64 100x100x100 NN | a1 24519.4 22921.4 23914.8 | a2 24668.4 22930.6 24502.5 | b1 24251.5 24681.5 24297.9 | b2 24703.9 24720.9 24710.0
Float64 128x128x128 NN | a1 40394.1 40406.2 40292.6 | a2 40388.3 40396.4 40421.2 | b1 39797.8 39826.9 38278.7 | b2 40649.6 40631.1 38308.4
Float64 128x128x128 NT | a1 45764.7 42025.2 45692.7 | a2 45702.0 45785.1 42019.2 | b1 44845.5 44836.2 44843.1 | b2 45680.1 42031.8 45640.9
Float32 100x100x100 NT | a1 14712.6 14622.5 14617.0 | a2 14706.8 14697.7 14714.3 | b1 14475.6 14784.6 14697.4 | b2 14777.4 14781.4 14796.7
Float32 128x128x128 NT | a1 20398.5 20510.1 21729.4 | a2 21738.9 20425.2 21722.0 | b1 20472.5 21719.6 21645.2 | b2 21740.0 21716.1 21747.9
```

With `fast-profile`, which runs the same driver, the processes of `a1` and
`a2` reach the lower level of Float64 128 × 128 × 128 NN in 3 of 6
processes (38.3 to 38.7 µs), those of `b1` and `b2` in 2 of 6. The
geometric mean of the ratios of the least times over the guard rows of the
four types is 0.9965 for `profile` (42 cells) and 1.0007 for
`fast-profile` (78 cells) for `after2`, and 1.0028 and 1.0012 for `after3`
over the 42 cells of `gemm!` with three builds per tree (0.9939 and 0.9880
in the run of two builds). For `after3` the cells above 1.03 by the least
over the three builds are Float64 64 × 64 × 64 NT (1.053 with `profile`,
1.054 with `fast-profile`), Float64 100 × 100 × 100 NN (1.058) and
128 × 128 × 128 NT (1.083) with `fast-profile`, and Float32
100 × 100 × 100 NT (1.087) with `profile`; the run of two builds has none.
Each is a cell of two levels, whose lower level one to three of the nine
processes before reached and none of the nine after:

```
Float64 64x64x64 NT    | b1 5579.5 5586.8 5309.1 | b2 5606.1 5611.6 5634.1 | b3 5620.1 5638.5 5328.8 | c1 5631.7 5606.8 5654.6 | c2 5591.9 5612.1 5618.0 | c3 5652.8 5609.5 5609.0
Float32 100x100x100 NT | b1 13461.3 14661.8 13474.2 | b2 13393.4 14663.5 14674.5 | b3 14661.9 14648.9 14754.0 | c1 14559.4 14680.7 14761.8 | c2 14568.2 14689.1 14774.5 | c3 14656.5 14693.5 14764.5
Float64 64x64x64 NT    | b1 5608.8 5606.2 5307.0 | b2 5605.1 5629.6 5652.6 | b3 5629.3 5650.7 5326.7 | c1 5595.3 5628.0 5628.9 | c2 5599.4 5628.3 5648.9 | c3 5638.2 5628.6 5629.6
Float64 100x100x100 NN | b1 24536.8 24524.5 24700.2 | b2 23005.5 24559.2 24726.8 | b3 24567.9 24526.5 24690.8 | c1 24524.5 24518.7 24703.2 | c2 24341.4 24518.7 24672.7 | c3 24532.3 24554.2 24715.8
Float64 128x128x128 NT | b1 45498.5 45420.4 45763.4 | b2 41916.7 45470.6 45688.2 | b3 45431.3 45433.4 45767.3 | c1 45396.5 45478.7 45791.3 | c2 45469.3 45468.9 45811.8 | c3 45515.7 45441.8 45458.2
```

The builds of `after3` reach the lower levels in other processes: Float64
64 × 64 × 64 NT at 5.32 and 5.34 µs with `fast-profile` in the run of two
builds, 100 × 100 × 100 NN at 22.9 to 23.0 µs in each build with `profile`,
128 × 128 × 128 NT at 42.0 µs in `c3` with `profile`, and Float32
100 × 100 × 100 NT at 13.4 to 13.5 µs in `c1` and `c2` with
`fast-profile`. The products with a transposed `B` run a driver without
code of the rule. The guard cells of the earlier sections above 1.03 are
therefore levels of the processes and not the trees.

With 1 and 8 callers (`thin_gemm_run.sh`, mode `check`, the guard rows of
Float64 and Float32, one process for each of `b1`, `b2` and `a1`;
`DATA/verify/thin_gemm_check_*_all_g_t8_p1.csv`) the digests are equal in
142 cells, and the geometric means of the ratios per variant are 1.002 to
1.009 with 8 callers and 1.002 to 1.015 with one caller, the greatest
(Float64, `profile`) from the cells of two levels in the one process
after.

#### The gain of the pass by builds

`thin_gemm_run.sh` in the mode `eight` with one process per build, 1 and 8
callers, for outputs of 8 columns with at most one vector of rows (rule
cells, 10 per line: 4 and 8 rows of Float64, 8 and 16 of Float32, at 8 to
4,096 steps) and with more rows (20 per line). A ratio is that of the
least times over the two builds of each tree, and `worst` the greatest
ratio of a build after to the least before. The tree `after2` (`b1`, `b2`,
`a1`, `a2`; `DATA/verify/`):

```
type     callers variant       rule cells       worst    outside the rule  worst
Float64        1 profile       0.710 to 0.853   0.860    0.941 to 1.062    1.098
Float64        1 fast-profile  0.698 to 0.892   0.907    0.931 to 1.084    1.144
Float64        1 tuned         0.700 to 0.887   0.889    0.838 to 1.071    1.088
Float64        8 profile       0.731 to 0.857   1.004    0.916 to 1.106    1.131
Float64        8 fast-profile  0.754 to 0.884   0.893    0.936 to 1.057    1.063
Float64        8 tuned         0.747 to 0.888   0.892    0.971 to 1.048    1.081
Float32        1 profile       0.704 to 0.860   0.870    0.958 to 1.106    1.200
Float32        1 fast-profile  0.697 to 0.883   0.894    0.953 to 1.064    1.124
Float32        1 tuned         0.691 to 0.907   0.913    0.963 to 1.051    1.083
Float32        8 profile       0.721 to 0.938   0.957    0.963 to 1.244    1.512
Float32        8 fast-profile  0.741 to 0.908   0.911    0.961 to 1.036    1.084
Float32        8 tuned         0.741 to 0.914   0.921    0.970 to 1.032    1.058
```

The tree `after3` (`b1`, `b2`, `c1`, `c2`; `DATA/verify/after3/`):

```
type     callers variant       rule cells       worst    outside the rule  worst
Float64        1 profile       0.699 to 0.797   0.833    0.928 to 1.054    1.070
Float64        1 fast-profile  0.683 to 0.862   0.906    0.935 to 1.068    1.124
Float64        1 tuned         0.686 to 0.860   0.906    0.967 to 1.055    1.070
Float64        8 profile       0.710 to 0.791   0.850    0.855 to 1.059    1.086
Float64        8 fast-profile  0.745 to 0.864   0.911    0.930 to 1.036    1.063
Float64        8 tuned         0.734 to 0.865   0.910    0.971 to 1.096    1.162
Float32        1 profile       0.688 to 0.798   0.825    0.944 to 1.049    1.126
Float32        1 fast-profile  0.685 to 0.867   0.868    0.949 to 1.071    1.352
Float32        1 tuned         0.674 to 0.843   1.104    0.941 to 1.039    1.123
Float32        8 profile       0.715 to 0.843   0.945    0.902 to 1.154    1.228
Float32        8 fast-profile  0.736 to 0.863   0.925    0.945 to 1.028    1.357
Float32        8 tuned         0.742 to 0.861   1.129    0.921 to 1.037    1.089
```

The form `after3` takes 0.67 to 0.87 of the time before in every rule
cell, with 1 and 8 callers. Every build after is at least 5% below the
least before with `profile` and `fast-profile`. The variant `tuned` runs
the profile that its process measures, and the variant `profile` with 8
callers at 256 steps differs between processes by more than the other
cells (Float32, 8 rows: 0.869 and 1.149 µs in `c1` and `c2`, 1.230 and
1.216 µs before; for `after2` Float64 with 4 rows: 0.956 and 1.121 µs
after, 1.238 and 1.116 µs before, a worst pairing of 1.004), so a gain of
at least 2% in every pairing of processes holds for `fast-profile` and not
strictly for `profile`. With 8 callers at 8 × 8 × 4,096 the tree `after3`
takes 1.05 to 1.08 times the time of MKL for the two types and variants,
and the tree before 1.36 to 1.43 times.

#### First calls with `Fast()` by builds

`thin_gemm_first_call.jl` with the argument `fast` in six fresh processes
per build and type, the builds alternating. The totals of the first calls
in seconds, sorted, in the session of `after2` (`DATA/verify/first_fast.csv`):

```
Float64  b1  0.317 0.318 0.318 0.356 0.356 0.357
Float64  b2  0.316 0.316 0.317 0.317 0.356 0.357
Float64  a1  0.316 0.318 0.319 0.319 0.356 0.358
Float64  a2  0.316 0.317 0.317 0.317 0.354 0.357
Float32  b1  0.553 0.553 0.554 0.555 0.569 0.572
Float32  b2  0.552 0.554 0.555 0.556 0.570 0.571
Float32  a1  0.555 0.555 0.569 0.569 0.569 0.574
Float32  a2  0.568 0.570 0.572 0.574 0.574 0.575
```

and in the session of `after3` (`DATA/verify/after3/first_fast.csv`):

```
Float64  b1  0.316 0.318 0.318 0.319 0.357 0.360
Float64  b2  0.316 0.317 0.317 0.320 0.321 0.358
Float64  c1  0.317 0.318 0.359 0.360 0.361 0.361
Float64  c2  0.316 0.317 0.319 0.356 0.358 0.358
Float32  b1  0.556 0.557 0.558 0.559 0.573 0.574
Float32  b2  0.555 0.556 0.571 0.574 0.574 0.579
Float32  c1  0.554 0.556 0.562 0.576 0.577 0.582
Float32  c2  0.554 0.556 0.572 0.572 0.575 0.577
```

The total of a process has two levels in every build of every tree, 0.316
to 0.321 s and 0.354 to 0.361 s for Float64 and 0.552 to 0.562 s and 0.568
to 0.582 s for Float32, and the least total is equal in the trees: the pass
adds no measurable first call with `Fast()`.

#### The bound and the outcome

The form `after3` is entered by the guard rule of this record: equal
digests, and a geometric mean of the ratios outside the rule within 0.99
to 1.01 for every variant. With three builds per tree the means are
1.001 and 1.005 for Float64 and 1.006 and 1.010 for Float32 with `profile`
and `fast-profile`, and 0.996 and 0.997 for the control `fast`; in the run of
two builds 1.000 and 0.992 for Float64, 1.006 and 1.007 for Float32, and
0.991 and 0.999 for `fast`. The digests are equal in both. The form
`after2` is outside the rule (1.012 to 1.017).

A comparison by cells with two builds per tree does not resolve the form.
Its bound: no cell of the squares of orders 2 to 7 and of 32 × 8 × 8 with
both builds after above both builds before by more than 2% of the least
time, and no ratio of the least times above 1.03. The form `after3` is
within it for Float64 and above it for Float32 in the cells of the table
of two builds. With three builds per tree no cell has every build after
above every build before, and two cells of Float32 stay above 1.03 by
0.009 and 0.002. For Float32 that bound is below the differences between
the builds of one source: with `fast`, whose code is equal in the trees,
the builds `b2` and `b3` are above every pair of builds after by more than
2% in 3 or 4 of the 7 cells of Float32, and with `fast-profile` the build
`b3` is 13 ns above `b1` and `b2` at order 3. The compiled driver spills
and reloads as before and runs one more test per call outside the rule. A
cost of at most about 1 ns per call for Float32 calls of this driver
outside the rule is neither shown nor excluded;
`doc/implementation_plan.md` holds the question.

### Inner-step bound of `a_rows`

Under the profile a product with `op(A)` transposed and `op(B) = B` packs
from the threshold `a_rows`, which has no bound on the inner steps for
Float32 and ComplexF32. The packed driver is slow where the steps do not
fill a block of rows of the tile (16 steps for Float32, 8 for ComplexF32).
The unpacked driver against the selection of the table, ComplexF32:

```
ComplexF32 TN, 1024 rows: unpacked/table by columns (lines) and inner steps
               4         8        12        16        24        64
     8    50/ 52    50/ 53    49/ 52   116/114    80/ 80   118/119
    12    66/ 65    65/ 65    64/ 64   140/138    91/ 96   139/141
    16    66/ 70    74/ 75    75/ 76   141/140   102/110   147/150
    32    97/ 99   104/105   101/106   153/161   130/136   158/164
    64   116/119   130/134   131/137   166/170   149/155   176/177
   256   135/110   155/129   160/141   175/146   170/151   188/170
  1024     -/  -   148/101     -/  -   173/108     -/  -     -/  -
ComplexF32 TN, 4096 rows: unpacked/table by columns (lines) and inner steps
               4         8        12        16        24        64
     8    50/ 52    50/ 54    50/ 55   104/111    75/ 79   114/106
    12    63/ 66    65/ 68    66/ 69   134/131    91/ 93   133/119
    16    70/ 71    76/ 80    79/ 83   134/134   100/103   140/129
    32    99/100   109/110   110/112   149/141   126/119   156/146
    64   107/ 93   125/109   129/118   158/133   145/124   176/158
   256   114/100   142/ 98   149/105   161/106   166/121   187/175
  1024     -/  -   139/100     -/  -     -/  -     -/  -     -/  -
  4096     -/  -   135/100     -/  -     -/  -     -/  -     -/  -
```

The unpacked driver gains for 8 to 16 columns with 4 to 12 steps, loses at
16 steps, and loses with one caller from 64 columns at every step count. A
bound on the inner steps alone sends the wide outputs to the unpacked
driver, so it needs a bound on the columns from above, which a
`PackThreshold` does not hold. For Float32 the unpacked driver with the
blocks of 16 steps of the table is slower at every shape, and with blocks
of 4 steps it has the pattern of ComplexF32:

```
Float32 TN, 4096 rows: unpacked/table by columns (lines) and inner steps
               4         8        12        16        24        64
     8   131/131   145/147   153/154   132/132   141/137   132/121
    12   141/140   148/149   153/154   178/176   167/166   163/143
    16   139/140   162/159   170/173   168/171   179/179   169/157
    32   200/196   232/231   248/249   201/191   228/224   214/189
    64   186/167   231/213   264/240   217/185   259/225   250/204
   256   174/102   250/113   303/131   227/112   301/151   288/199
  1024     -/  -   176/101     -/  -     -/  -     -/  -     -/  -
  4096     -/  -   179/101     -/  -     -/  -     -/  -     -/  -
```
```
Float32 TN, 4096 rows: unpacked KB=4/table by columns (lines) and inner steps
               4         8        12        16        24        64
     8    66/ 68    65/ 66    65/ 70   124/124    90/ 94   120/113
    12    87/ 89    84/ 87    83/ 91   157/158   115/117   142/133
    16    85/ 87    90/ 90    91/ 92   155/151   124/123   154/147
    32   116/120   128/129   128/128   175/177   156/160   190/173
    64   125/117   146/132   150/141   190/168   181/163   218/186
   256   126/100   160/102   180/104   201/107   211/121   253/183
  1024     -/  -   130/ 97     -/  -     -/  -     -/  -     -/  -
  4096     -/  -   127/101     -/  -     -/  -     -/  -     -/  -
```

The copy of `op(A)` on the same shapes gains for 4 to 12 steps and loses
at 16 steps, where the packed driver runs whole blocks:

```
ComplexF32 TN, 128 rows: copy/table by columns (lines) and inner steps
               4         8        12        16        24        64
     8   112/109    95/ 97    93/ 95    86/ 88    85/ 86    99/ 98
    12   103/105    94/ 93    94/ 95    89/ 90    81/ 82   119/120
    16    95/ 94    82/ 80    79/ 81    95/ 95    76/ 76   104/104
    32    80/ 81    67/ 67    68/ 68    98/ 97    84/ 85   103/103
    64    82/ 81    76/ 79    79/ 79   101/101    92/ 92   106/106
   256    92/ 94    93/ 93    92/ 93   106/104    97/100   100/100
ComplexF32 TN, 1024 rows: copy/table by columns (lines) and inner steps
               4         8        12        16        24        64
     8    55/ 56    46/ 47    51/ 52   107/107   100/100   101/ 98
    12    68/ 68    58/ 58    61/ 63   131/132   100/100   100/ 99
    16    61/ 63    58/ 58    62/ 63   110/111   100/100   102/ 99
    32    76/ 76    72/ 72    74/ 75   109/112   100/100   101/100
    64    85/ 88    86/ 90    89/ 96   100/100   101/100    99/100
   256   100/101   102/103    99/100   100/ 99    99/100    99/ 99
  1024     -/  -   107/ 99     -/  -   101/101     -/  -     -/  -
```

### Copy threshold `a_copy`

The copy of `op(A)` against the selection of the table on squares and
rectangles; the column `route` is the driver of the selection (`packed`,
`unpacked`, or `copy` where the rule of the wide outputs already copies).
ComplexF32:

```
case                                             table us     route      unpacked          copy           mkl
ComplexF32 gemm! 8x8x8 TN                             0.2  unpacked        97/ 96        97/ 98       160/155
ComplexF32 gemm! 8x8x8 CN                             0.2  unpacked       100/100       100/103       162/159
ComplexF32 gemm! 12x12x12 TN                          0.4  unpacked        98/ 99        98/ 99       135/151
ComplexF32 gemm! 12x12x12 CN                          0.4  unpacked       102/100       100/100       138/156
ComplexF32 gemm! 16x16x16 TN                          0.5  unpacked       105/100        80/ 77       104/103
ComplexF32 gemm! 16x16x16 CN                          0.5  unpacked       100/100        80/ 79       103/103
ComplexF32 gemm! 20x20x20 TN                          1.1  unpacked       100/100        90/ 85        90/ 95
ComplexF32 gemm! 20x20x20 CN                          1.2  unpacked        98/100        86/ 86        86/ 96
ComplexF32 gemm! 24x24x24 TN                          1.4  unpacked       100/101        82/ 81        69/ 68
ComplexF32 gemm! 24x24x24 CN                          1.4  unpacked       100/100        83/ 81        69/ 69
ComplexF32 gemm! 28x28x28 TN                          3.0  unpacked        98/101        57/ 57        61/ 63
ComplexF32 gemm! 28x28x28 CN                          2.9  unpacked       100/100        60/ 58        63/ 61
ComplexF32 gemm! 30x30x30 TN                          3.6  unpacked       100/100        55/ 54        71/ 72
ComplexF32 gemm! 30x30x30 CN                          3.8  unpacked       100/101        54/ 55        69/ 74
ComplexF32 gemm! 32x32x32 TN                          2.5    packed       118/122        78/ 81        84/ 87
ComplexF32 gemm! 32x32x32 CN                          2.4    packed       120/122        80/ 82        86/ 89
ComplexF32 gemm! 40x40x40 TN                          5.6    packed       105/106        74/ 76        59/ 60
ComplexF32 gemm! 40x40x40 CN                          5.6    packed       105/107        75/ 77        59/ 60
ComplexF32 gemm! 48x48x48 TN                          6.9    packed       138/138        83/ 86        76/ 78
ComplexF32 gemm! 48x48x48 CN                          6.9    packed       133/137        83/ 85        77/ 77
ComplexF32 gemm! 60x60x60 TN                         13.5    packed       148/152        87/ 89        84/ 84
ComplexF32 gemm! 60x60x60 CN                         13.7    packed       152/152        89/ 90        84/ 85
ComplexF32 gemm! 64x64x64 TN                         13.6    packed       163/163        96/ 97        85/ 85
ComplexF32 gemm! 64x64x64 CN                         13.4    packed       159/164        94/ 96        86/ 86
ComplexF32 gemm! 72x72x72 TN                         21.6    packed       144/146        93/ 97        73/ 73
ComplexF32 gemm! 72x72x72 CN                         21.3    packed       139/147        94/ 97        74/ 74
ComplexF32 gemm! 80x80x80 TN                         27.1    packed       165/165        94/ 94        82/ 81
ComplexF32 gemm! 80x80x80 CN                         26.5    packed       156/164        96/ 94        83/ 82
ComplexF32 gemm! 90x90x90 TN                         38.6    packed       167/172       102/107        86/ 86
ComplexF32 gemm! 90x90x90 CN                         38.7    packed       167/172       102/107        86/ 86
ComplexF32 gemm! 95x95x95 TN                         45.0    packed       205/205       104/105        99/100
ComplexF32 gemm! 95x95x95 CN                         44.5    packed       200/206        99/105       101/101
ComplexF32 gemm! 16x64x32 TN                          3.2  unpacked        91/100        58/ 59        63/ 66
ComplexF32 gemm! 32x16x64 TN                          2.8    packed       109/108        79/ 79        79/ 82
ComplexF32 gemm! 64x32x16 TN                          2.4    packed       135/135        91/ 92        90/ 92
ComplexF32 gemm! 32x64x32 TN                          4.2    packed       132/134        81/ 82        86/ 87
ComplexF32 gemm! 64x64x32 TN                          7.2    packed       152/155        92/ 95        89/ 89
ComplexF32 gemm! 32x32x64 TN                          4.6    packed       125/125        79/ 80        80/ 82
ComplexF32 gemm! 64x16x64 TN                          4.7    packed       131/131        91/ 92        78/ 80
ComplexF32 gemm! 16x16x64 TN                          1.6  unpacked       100/ 99        69/ 69        76/ 81
ComplexF32 gemm! 48x24x24 TN                          2.4  unpacked       100/100        74/ 72        72/ 70
ComplexF32 gemm! 24x48x24 TN                          2.8  unpacked       101/100        77/ 75        61/ 62
ComplexF32 gemm! 24x24x48 TN                          2.6  unpacked       100/100        81/ 79        66/ 67
ComplexF32 gemm! 48x96x48 TN                         12.1    packed       144/152        86/ 88        82/ 81
ComplexF32 gemm! 1024x16x16 TN                       18.7    packed       141/139       111/111        90/ 90
ComplexF32 gemm! 4096x8x8 TN                         62.9    packed        49/ 54       100/100        42/ 44
```

The copy takes 0.54 to 0.97 of the time for squares of orders 16 to 80 and
for the rectangles of 16 to 64 rows, and 0.99 to 1.07 at orders 90 and 95
and 1.11 for 1024 rows with 16 columns and steps, which a threshold of
lower bounds admits: the threshold `a_columns` of the profile ends the
copies only from 96 rows with a work of `96^3`. Float64:

```
case                                             table us     route      unpacked          copy           mkl
Float64 gemm! 64x64x64 TN                             6.9    packed       169/167        90/ 94       131/129
Float64 gemm! 80x80x80 TN                            13.7    packed       163/163        85/ 93       120/119
Float64 gemm! 96x96x96 TN                            19.9    packed       189/179        96/ 96       126/118
Float64 gemm! 100x100x100 TN                         26.0    packed       188/181       109/105       118/112
Float64 gemm! 104x104x104 TN                         27.9    packed       175/170        89/ 93       115/111
Float64 gemm! 112x112x112 TN                         33.5    packed       178/171        93/ 93       113/109
Float64 gemm! 120x120x120 TN                         39.2    packed       186/177        96/ 94       115/108
Float64 gemm! 126x126x126 TN                         46.7    packed       225/214       123/119       117/111
Float64 gemm! 128x128x128 TN                         47.5    packed       198/196        99/ 98       116/111
Float64 gemm! 64x256x64 TN                           21.2      copy       100/ 97       100/ 98       111/105
Float64 gemm! 128x64x64 TN                           13.0    packed       183/178       104/104       103/100
Float64 gemm! 64x64x128 TN                           13.9    packed       169/170        89/ 92       129/126
Float64 gemm! 128x256x32 TN                          25.0    packed       192/193       100/ 99       103/ 99
Float64 gemm! 32x128x128 TN                          10.9      copy       100/103       100/100       137/127
Float64 gemm! 256x256x32 TN                          52.7    packed       190/172       102/ 93       105/ 95
Float64 gemm! 128x128x64 TN                          23.9    packed       196/185       101/101       116/109
Float64 gemm! 64x128x256 TN                          50.4    packed       187/179        87/ 85       109/101
Float64 gemm! 96x48x96 TN                            10.9    packed       176/181       103/106       105/105
Float64 gemm! 96x192x96 TN                           38.1    packed       199/190        96/ 96       107/102
Float64 gemm! 120x120x60 TN                          19.9    packed       214/198        94/ 96       115/105
Float64 gemm! 112x64x128 TN                          24.3    packed       168/170        91/ 96       127/127
```

The copy takes 0.85 to 0.99 of the time for the squares whose rows are a
multiple of a vector, 1.05 to 1.23 at the orders 100 and 126, 1.03 to
1.06 for 128 × 64 and 96 × 48 and 0.85 to 1.02 for the other rectangles
that the wide rule does not copy. For Float32 it takes 0.73 to 0.98
for most shapes and 1.08 with 8 callers at order 126 and 1.01 at order
136; for ComplexF64 0.82 to 0.92 at orders 28 to 40, 1.04 to 1.21 at
orders 8 to 16 and 1.16 at order 90. No type has a range of lower bounds
in which every measured shape gains, so no entry is made, and a table of
copy thresholds per register file is not added. The shapes were not timed
with 16 callers, and the compositions that size an inner `gemm!` were not
timed, because no entry is proposed.

### Image, load and first calls of the thin routes

`thin_gemm_first_call.jl` loads the package in a fresh process of one
thread and calls `gemm!` with its pairs of flags on squares, outputs of
few rows, thin outputs and views, the products on a triangle, `symm!` or
`hemm!`, `trsm!` and `potrf!`, first with `Fast()` and then with the
`:avx512` profile, whose tiles the first calls compile. Two processes per
type and tree, `before` and `after2`; the least of the two, in seconds,
and the bytes of the package image of the bench environment:

| Type | Quantity | Before | After |
| --- | --- | --- | --- |
| Float64 | image bytes | 683890048 | 684282952 |
| Float64 | load | 0.937 | 0.944 |
| Float64 | fast gemm N N 100x100x100 | 0.017 | 0.017 |
| Float64 | fast gemm N N 8x8x256 | 0.000 | 0.000 |
| Float64 | fast potrf L 200 | 0.010 | 0.011 |
| Float64 | fast total | 0.313 | 0.359 |
| Float64 | fast avx512 gemm N N 100x100x100 | 0.017 | 0.017 |
| Float64 | fast avx512 gemm N N 8x8x256 | 0.000 | 0.000 |
| Float64 | fast avx512 potrf L 200 | 0.730 | 0.748 |
| Float64 | fast avx512 total | 93.000 | 93.473 |
| Float32 | image bytes | 683890048 | 684282952 |
| Float32 | load | 0.944 | 0.929 |
| Float32 | fast gemm N N 100x100x100 | 0.033 | 0.033 |
| Float32 | fast gemm N N 8x8x256 | 0.000 | 0.000 |
| Float32 | fast potrf L 200 | 0.011 | 0.011 |
| Float32 | fast total | 0.545 | 0.546 |
| Float32 | fast avx512 gemm N N 100x100x100 | 0.081 | 0.082 |
| Float32 | fast avx512 gemm N N 8x8x256 | 0.000 | 0.000 |
| Float32 | fast avx512 potrf L 200 | 0.750 | 0.736 |
| Float32 | fast avx512 total | 201.352 | 199.621 |
| ComplexF32 | image bytes | 683890048 | 684282952 |
| ComplexF32 | load | 0.939 | 0.937 |
| ComplexF32 | fast gemm N N 100x100x100 | 0.030 | 0.030 |
| ComplexF32 | fast gemm N N 8x8x256 | 0.000 | 0.000 |
| ComplexF32 | fast potrf L 200 | 0.011 | 0.011 |
| ComplexF32 | fast total | 0.991 | 0.993 |
| ComplexF32 | fast avx512 gemm N N 100x100x100 | 0.126 | 0.127 |
| ComplexF32 | fast avx512 gemm N N 8x8x256 | 0.000 | 0.000 |
| ComplexF32 | fast avx512 potrf L 200 | 0.747 | 0.744 |
| ComplexF32 | fast avx512 total | 181.553 | 180.530 |
| ComplexF64 | image bytes | 683890048 | 684282952 |
| ComplexF64 | load | 0.939 | 0.937 |
| ComplexF64 | fast gemm N N 100x100x100 | 0.017 | 0.017 |
| ComplexF64 | fast gemm N N 8x8x256 | 0.000 | 0.000 |
| ComplexF64 | fast potrf L 200 | 0.011 | 0.011 |
| ComplexF64 | fast total | 0.575 | 0.573 |
| ComplexF64 | fast avx512 gemm N N 100x100x100 | 0.020 | 0.056 |
| ComplexF64 | fast avx512 gemm N N 8x8x256 | 0.000 | 0.000 |
| ComplexF64 | fast avx512 potrf L 200 | 0.735 | 0.738 |
| ComplexF64 | fast avx512 total | 82.207 | 83.133 |

The image of `after2` grows by 392,904 bytes with the 2 tiles, 2 edges and
4 stores of the pass, which the forms of the wide tile of `gemm!` in the
image hold for Float32 and Float64 (1,453,864 bytes in the tree `after`,
whose pass held three tiles). At the paths of the builds of "Verification
of the pass", which are longer, the images of the tree before have
684,143,928 and 684,148,224 bytes, that of `a2` 684,521,864 and those of
`c1` to `c3` 684,567,152 to 684,587,936: the committed form adds 0.42 to
0.44 MB. The first calls with the profile change by at most 1.2% of
their total for `after2`. For `after3` one process each was timed for
Float64 (93.6 s), Float32 (201.2 s) and ComplexF32 (181.0 s), and
ComplexF64 was not timed. The total of Float64 with `Fast()` has two
levels by the process in every build, 0.316 to 0.321 s and 0.354 to
0.361 s; the processes of this table are 0.313 and 0.357 s before and
0.363 and 0.359 s after, and the six processes per build of "First calls
with `Fast()` by builds" show no difference between the trees.

### Limits of the thin routes

- One machine, with AVX-512 code. The pass is not timed with AVX2 code, on
  Zen or on AArch64, where the profile can be named.
- The schedule `eight` of the mode `columns` runs other column counts than
  8 as two calls of the driver, which costs at 8 inner steps.
- The explicit algorithms of the mode `columns` gained for one and a half
  vectors of rows (0.82 to 0.92) and the routes of the tree `after` did not
  from 256 steps. The cause is not found.
- The least over the sets of operands follows single fast sets, as the
  cells of 12 rows and of order 128 show, and a guard cell has two levels
  by the process at fixed addresses.
- Builds of one source differ by 2 to 4 ns for Float32 products of orders
  2 to 7 at fixed addresses, and one build of the tree before by 13 ns at
  order 3. A bound of 2% between two builds of each tree is below these
  differences, so a cost of the test of the pass of at most about 1 ns
  per call for Float32 calls of the driver outside the rule is neither
  shown nor excluded. More builds per tree, or instruction and cycle
  counts of the driver, would decide it.
- The first calls of ComplexF64 with the profile are not timed for the
  committed form.

### Reproduction of the thin routes

With a checkout of each tree at paths of equal length, the bench
environment of each precompiled with `JULIA_IMAGE_THREADS=1`, and
`JULIA_DEPOT_PATH` naming the depots of the trees:

```
sh thin_gemm_run.sh DATA TREE columns before PROCESS TYPE
sh thin_gemm_run.sh DATA TREE rows before PROCESS TYPE
sh thin_gemm_run.sh DATA TREE copy before PROCESS TYPE
sh thin_gemm_run.sh DATA TREE eight LABEL PROCESS TYPE
sh thin_gemm_run.sh DATA TREE check LABEL PROCESS all 'columns|guard' cg
sh thin_gemm_run.sh DATA TREE check LABEL PROCESS Float64 'Float64.gemm!.(100x|128x|64x64)' g2
julia -t 1 --project=TREE/bench thin_gemm_first_call.jl LABEL TYPE >> DATA/thin_gemm_first_call_LABEL.csv
```

`PROCESS` is 1 and 2 (3 and 4 for the last `check`), `TYPE` an element
type (Float64 and Float32 for `columns` and `eight`, Float32 and
ComplexF32 for `rows`). The tree `3752d909` does not hold the scripts:
copy them into this directory of each tree. The trees `after` and
`after2` are checkouts of `3752d909` with `git apply` of the patch, and
`after3` is `3df88ddc`.

For "Verification of the pass", with one copy of a tree per build (`b1`
to `b3`, `a1` and `a2`, `c1` to `c3`), `PROCESS` 1 to 3 and one string of
`JULIA_DEPOT_PATH` for all builds of a session:

```
setarch x86_64 -R taskset -c 7 julia -t 1 --project=TREE/bench thin_gemm_fixed.jl TREE DATA/verify/fixed_BUILD_pPROCESS.csv BUILD PROCESS all|gemm
sh thin_gemm_run.sh DATA/verify TREE eight BUILD 1 TYPE '' v
julia -t 1 --project=TREE/bench thin_gemm_first_call.jl BUILD TYPE fast >> DATA/verify/first_fast.csv
```

## Packed blocks of the triangle and symmetric products

`043ca3db` enters block rules for the products on a triangle (`syrk!`,
`herk!`, `gemmt!`, `syr2k!` and `her2k!`) and the symmetric products
(`symm!` and `hemm!`) in the table `PACKED_BLOCKS` for `:avx512`. They
change no bit of a result and no workspace query.

| Type | `triangle` | `symmetric` |
|:--|:--|:--|
| Float32 | `PackedBlocks(131072, 0, 1, 256:768)` | `PackedBlocks(131072, 0, 1, 384:512)` |
| Float64 | `PackedBlocks(131072, 258, 2, 288:480)` | `PackedBlocks(131072, 0, 1, 192:320)` |
| ComplexF32 | `PackedBlocks(131072, 0, 1, 192:512)` | `PackedBlocks()` |
| ComplexF64 | `PackedBlocks(131072, 258, 2, 192:288)` | `PackedBlocks()` |

Where the `BySize` of the profile runs its packed driver for a product
whose dimensions lie in the orders of the entry, the driver takes blocks of
`op(A)` of 128 KiB in place of 384 KiB: 128 rows in place of 384 for
Float32, 64 in place of 192 for Float64 and ComplexF32, and 32 in place of
96 for ComplexF64, with `kc = 256`. The entries of Float64 and ComplexF64
on a triangle also state equal blocks of at most 258 columns, at least
two: an order in their ranges takes two blocks of columns, rounded up to
whole tiles of 6, in place of one. The orders bound the order of a product
on a triangle from both sides and its inner dimension from below, and
both dimensions of the output of a symmetric product. A measured profile
holds the two entries only with the first tile of `:avx512`
(`measured_blocks`); `:default`, `:avx2` and `:neon` hold no rule.

This section holds the fit of the entries on the tree `c0aa37e9`, in
which a `BySize` built by keyword names any rule, the times, the package
image and the first calls of the trees before and after, and a
verification of the entries on the tree after. The tree before is
`c0aa37e9`, and the tree after is that source with the changes of
`043ca3db`. The commits of `trsm!` (`dda9558c` to `7ea9c85d`) and of the
thin `gemm!` routes (`3df88ddc`) that the history holds between `c0aa37e9`
and `043ca3db` were in no timed tree of this section.

Results:

- Inside the ranges every product of the fit that reads the rule meets the
  bounds of the method on the tree before: 92 products of Float32, 48 of
  Float64, 106 of ComplexF32 and 50 of ComplexF64 on a triangle, and 20
  symmetric products of Float32 and 22 of Float64.

  | Entry | Products | 8 callers | Median | 16 callers | 1 caller |
  |:--|--:|:--|--:|:--|:--|
  | Float32 `triangle` | 92 | 0.882 to 0.976 | 0.927 | 0.813 to 0.959 | 0.948 to 1.009 |
  | Float64 `triangle` | 48 | 0.708 to 0.924 | 0.840 | 0.696 to 0.862 | 0.929 to 1.008 |
  | ComplexF32 `triangle` | 106 | 0.895 to 0.980 | 0.938 | 0.823 to 0.976 | 0.951 to 1.009 |
  | ComplexF64 `triangle` | 50 | 0.761 to 0.919 | 0.858 | 0.690 to 0.928 | 0.947 to 1.035 |
  | Float32 `symmetric` | 20 | 0.921 to 0.976 | 0.946 | 0.841 to 0.902 | 0.989 to 1.012 |
  | Float64 `symmetric` | 22 | 0.875 to 0.971 | 0.926 | 0.787 to 0.964 | 0.926 to 1.006 |

  The ratios with 8 callers are those of each process, the others those
  of the least times over the processes.
- The blocks of columns enter for Float64 and ComplexF64 only. For
  Float32 and ComplexF32 they gain more with 8 callers at some orders
  (Float32 at 288 to 500: 0.837 to 0.970, median 0.891, against 0.882 to
  0.955, median 0.922) and take 1.02 to 1.08 times the time with one
  caller at others.
- Each range ends where a measured product leaves a bound
  ([ends](#ends-of-the-ranges-of-the-packed-blocks)). The ranges of
  Float64 and ComplexF64 on a triangle end by the bound of one caller, at
  orders at which 8 callers still gain 3 to 23%.
- `hemm!` of ComplexF32 and of ComplexF64 has no entry: at the orders at
  which every product gains 2% with 8 callers (192 to 288 and 192 to 256)
  the median gain is 4.6%, below the bound of 5%.
- On the tree after, the `BySize` of the profile as the table gives it
  meets the bounds against the same `BySize` without the two rules in
  the 308 products of the fit inside the ranges, one of them in seven of
  eight processes: `her2k!` of ComplexF64 on the lower triangle with
  `op(A) = A` at order 256 takes 1.117 times the time with 8 callers in
  one process, in which one caller is slow, and 0.872 to 0.892 in the
  seven others.
- At order 272 of ComplexF64, between two orders of the fit, the entry
  is above the bound of one caller
  ([verification](#verification-of-the-entries)): `gemmt!` with a
  conjugated second factor and `her2k!` with `op(A) = A` take 1.020 to
  1.024 times the time with one caller, by the least times of six
  processes, for 0.879 to 0.909 with 8 callers. The entry keeps its range:
  the excess is at most 0.0044, and products of equal code differ by up to
  0.005 by the least times of six processes. The other 356 products of
  the verification inside the ranges, at orders between those of the fit
  and with the forms of `gemmt!`, `syr2k!` and `her2k!` that the fit did
  not time, meet the bounds, one of them in five of six processes. The
  orders 258 to 287 of ComplexF64 other than 272 were not timed.
- The guard rows keep their times: the digests and the workspace sizes
  are equal in the 176 cells, and the geometric means of the cells that
  read no rule are 0.995 to 1.003. One cell is at 1.030 with one build per
  tree, a left `trmm!` whose two variants are one algorithm; with two
  builds per tree and six processes per build it is at 1.000.
- Of the compositions, the congruences read an entry, and `potrf!`,
  `potri!`, `trtri!`, `getrf!`, `geqrf!`, `sygst!` and `hegst!` read none;
  with the profile `potrf!` and `potri!` take 0.972 to 1.024 of the time
  without the two rules with one caller and 0.976 to 1.019 with 8.
- The package image has 904 bytes more (678,031,792 and 678,032,696), it
  loads in 0.94 s before and after, and the first calls of `Fast` with the
  profile take 208.4 to 208.5 s before and 207.1 to 207.5 s after over the
  four types.

### Method of the packed blocks

`packed_blocks_fit.jl` times each case with explicit algorithms in one
process, each with the workspace of its query: `base`, the `BySize` of the
`:avx512` profile without the rules `triangle_blocks` and
`symmetric_blocks`; variants of that `BySize` with a rule at every order;
for Float64 and ComplexF64 `literal`, the packed algorithm of the profile
with a third of its rows and blocks of 126 columns to order 384 and 252
above; and MKL at one thread. The variants of a product on a triangle:

| Variant | Types | Rule |
|:--|:--|:--|
| `rule` | Float64, ComplexF64 | `PackedBlocks(196608, 258, 2, orders)` |
| `mc-only` | Float64, ComplexF64 | `PackedBlocks(196608, 0, 1, orders)` |
| `a128` | Float64, ComplexF64 | `PackedBlocks(131072, 258, 2, orders)` |
| `a128 mc-only` | Float64, ComplexF64 | `PackedBlocks(131072, 0, 1, orders)` |
| `rule` | Float32, ComplexF32 | `PackedBlocks(131072, 0, 1, orders)` |
| `columns` | Float32, ComplexF32 | `PackedBlocks(131072, 258, 2, orders)` |

and of a symmetric product `rule`, `PackedBlocks(131072, 0, 1, orders)`,
and `a192`, `PackedBlocks(196608, 0, 1, orders)`. The output of every
variant is compared with that of `base` by `isequal` (column `equal`), and
no call allocates.

The mode `orders` times the orders 192, 240, 256, 288, 320, 384, 480, 500,
512, 768, 960, 1000 and 1024: `syrk!` or `herk!` with both triangles and
both flags, `gemmt!` with three pairs of flags (lower and upper with a
transposed second factor, lower with a transposed first factor), `syr2k!`
or `her2k!` with three forms and `symm!` or `hemm!` with both sides and
both triangles, each with the inner dimension of the order; `syrk!` or
`herk!` on the lower triangle with three times as many steps as the order
at 192, 256, 384 and 512 and with 192 steps at 512 and 1000; and symmetric
products of 256 × 512 and 512 × 256. A complex type takes the orders 960
and 1024 with three forms and not the order 1000. The mode `shapes` times,
per type, three products `syrk!` or `herk!` with an inner dimension below
or above the order and four to six symmetric products with a rectangular
output. The mode `confirm` times the cases of `orders` on the tree after
with `base`, MKL and `profile`, the `BySize` of the profile as the table
gives it.

A case has `alpha = 1` and `beta = 0.5`. A process runs Julia with 8
threads and 1 and 8 callers, or with 16 threads and 16 callers, pinned
(`JULIA_EXCLUSIVE=1`), with operands and a workspace of each caller. A
time is that of `time_rounds`: the least over the rounds of the slowest
caller, 60 rounds below order 256 and 20 from it, in two passes over the
variants, the second in reverse order; the time of a variant in a process
is the least of the two passes. No other measurement ran at the same
time.

The processes of the fit on the tree before: for the mode `orders`, four
with 8 threads (1 to 4; the first with every order, the others with the
orders 192 to 768, for Float32 240 to 960) and one with 16 threads (5) per
type, at the orders of the processes 2 to 4,
and two more with 8 threads for Float64 at the orders 480, 500 and 512 on
a triangle and 384 and 480 for `symm!` (6 and 7); for the mode `shapes`,
two with 8 threads and one with 16 per type, and two more with 8 threads
for the symmetric shapes of Float32 and Float64.

The bounds of an entry, over the measured products that read the rule and
whose dimensions lie in its orders:

1. with 8 callers at most 0.98 of the time of `base` in every process, and
   a median gain of the entry of at least 5%;
2. with one caller at most 1.02 times the time of `base` by the least
   times over the processes, or 1.05 where 8 callers gain 10% in every
   process;
3. with 16 callers at most 1.03 times the time of `base`;
4. at least three measured orders, with both ends measured;
5. the range of a product on a triangle starts above the triangle orders
   of the type (`TRIANGLE_ORDERS`), in which the products with `op(A) = A`
   run the unpacked driver and read no rule.

A product reads no rule where it does not run the packed driver of the
`BySize`: `symm!` and `hemm!` with a workspace at an order to 256 for
Float32, 128 for Float64 and ComplexF32 and 64 for ComplexF64 copy `A` to
a dense matrix, and the products on a triangle with `op(A) = A` at the
triangle orders run the unpacked driver.

### Orders of the packed blocks

One row per order of the output: the products at that order (with the
shapes of the mode `shapes`), the largest number of processes of a
product, the ranges of the ratios to `base`, of each process with 8
callers and of the least times over the processes with 1 and 16, and the
number of products outside the bounds 1 to 3
(`packed_blocks_summarize.py orders OUT TYPE FAMILY VARIANT orders+shapes`).

Float32 `triangle`, variant `rule` (entry at the orders 256 to 768):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 12 | 1 | 0.988 to 1.009 | 0.992 to 1.076 |  | 12 |
| 240 | 10 | 4 | 0.917 to 1.008 | 0.961 to 1.032 | 0.889 to 1.009 | 7 |
| 256 | 12 | 4 | 0.905 to 0.976 | 0.951 to 0.989 | 0.828 to 0.959 | 0 |
| 288 | 10 | 4 | 0.897 to 0.938 | 0.948 to 0.975 | 0.823 to 0.874 | 0 |
| 320 | 10 | 4 | 0.899 to 0.944 | 0.959 to 0.982 | 0.842 to 0.905 | 0 |
| 384 | 12 | 4 | 0.882 to 0.955 | 0.961 to 0.989 | 0.830 to 0.874 | 0 |
| 480 | 10 | 4 | 0.909 to 0.952 | 0.967 to 0.992 | 0.840 to 0.887 | 0 |
| 500 | 10 | 4 | 0.908 to 0.953 | 0.973 to 0.993 | 0.861 to 0.902 | 0 |
| 512 | 16 | 4 | 0.896 to 0.960 | 0.976 to 0.995 | 0.813 to 0.914 | 0 |
| 768 | 14 | 4 | 0.918 to 0.966 | 0.981 to 1.009 | 0.865 to 0.919 | 0 |
| 960 | 10 | 4 | 0.965 to 0.994 | 0.985 to 1.015 | 0.926 to 0.955 | 8 |
| 1000 | 12 | 1 | 0.971 to 0.994 | 0.976 to 1.031 |  | 10 |
| 1024 | 10 | 1 | 0.983 to 1.000 | 0.969 to 1.028 |  | 10 |

Float64 `triangle`, variant `a128` (entry at the orders 288 to 480):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 12 | 4 | 0.768 to 1.016 | 0.872 to 1.006 | 0.648 to 1.012 | 7 |
| 240 | 10 | 4 | 0.778 to 1.023 | 0.894 to 1.014 | 0.607 to 1.029 | 6 |
| 256 | 12 | 4 | 0.800 to 1.042 | 0.938 to 1.044 | 0.629 to 1.065 | 7 |
| 288 | 10 | 4 | 0.785 to 0.870 | 0.937 to 0.980 | 0.696 to 0.793 | 0 |
| 320 | 12 | 4 | 0.763 to 0.885 | 0.929 to 0.999 | 0.745 to 0.861 | 0 |
| 384 | 14 | 4 | 0.708 to 0.903 | 0.936 to 1.004 | 0.761 to 0.823 | 0 |
| 480 | 12 | 6 | 0.788 to 0.924 | 0.970 to 1.008 | 0.833 to 0.862 | 0 |
| 500 | 10 | 6 | 0.771 to 0.919 | 0.968 to 1.023 | 0.814 to 0.862 | 1 |
| 512 | 14 | 6 | 0.769 to 0.958 | 0.991 to 1.022 | 0.828 to 0.882 | 1 |
| 768 | 10 | 4 | 0.850 to 0.961 | 0.984 to 1.045 | 0.851 to 0.913 | 4 |
| 960 | 10 | 1 | 0.870 to 0.954 | 0.958 to 1.094 |  | 3 |
| 1000 | 12 | 1 | 0.835 to 0.948 | 0.990 to 1.094 |  | 5 |
| 1024 | 10 | 1 | 0.895 to 0.974 | 1.019 to 1.126 |  | 8 |

ComplexF32 `triangle`, variant `rule` (entry at the orders 192 to 512):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 12 | 4 | 0.897 to 0.941 | 0.951 to 0.971 | 0.831 to 0.880 | 0 |
| 240 | 10 | 4 | 0.907 to 0.948 | 0.966 to 0.980 | 0.823 to 0.867 | 0 |
| 256 | 12 | 4 | 0.908 to 0.949 | 0.962 to 0.981 | 0.850 to 0.883 | 0 |
| 288 | 10 | 4 | 0.911 to 0.941 | 0.972 to 0.993 | 0.878 to 0.922 | 0 |
| 320 | 12 | 4 | 0.923 to 0.960 | 0.983 to 0.995 | 0.899 to 0.941 | 0 |
| 384 | 14 | 4 | 0.895 to 0.967 | 0.976 to 1.009 | 0.889 to 0.953 | 0 |
| 480 | 10 | 4 | 0.942 to 0.980 | 0.985 to 1.000 | 0.928 to 0.945 | 0 |
| 500 | 10 | 4 | 0.949 to 0.974 | 0.990 to 0.999 | 0.927 to 0.958 | 0 |
| 512 | 16 | 4 | 0.935 to 0.976 | 0.987 to 1.002 | 0.932 to 0.976 | 0 |
| 768 | 10 | 4 | 0.964 to 0.994 | 0.988 to 1.008 | 0.970 to 0.986 | 10 |
| 960 | 2 | 1 | 1.006 to 1.009 | 1.000 to 1.002 |  | 2 |
| 1024 | 2 | 1 | 1.001 to 1.014 | 1.003 to 1.006 |  | 2 |

ComplexF64 `triangle`, variant `a128` (entry at the orders 192 to 288):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 12 | 4 | 0.786 to 0.889 | 0.947 to 0.978 | 0.690 to 0.825 | 0 |
| 240 | 12 | 4 | 0.771 to 0.908 | 0.970 to 1.006 | 0.809 to 0.874 | 0 |
| 256 | 14 | 4 | 0.770 to 0.902 | 0.984 to 1.035 | 0.795 to 0.886 | 0 |
| 288 | 12 | 4 | 0.761 to 0.919 | 0.983 to 1.022 | 0.823 to 0.928 | 0 |
| 320 | 10 | 4 | 0.849 to 0.951 | 1.007 to 1.030 | 0.896 to 0.938 | 3 |
| 384 | 12 | 4 | 0.871 to 0.940 | 0.995 to 1.028 | 0.893 to 0.957 | 2 |
| 480 | 10 | 4 | 0.904 to 0.955 | 0.996 to 1.020 | 0.940 to 0.990 | 1 |
| 500 | 10 | 4 | 0.895 to 0.951 | 0.996 to 1.028 | 0.926 to 0.990 | 2 |
| 512 | 14 | 4 | 0.896 to 0.950 | 1.005 to 1.039 | 0.907 to 1.002 | 7 |
| 768 | 10 | 4 | 0.937 to 0.975 | 1.013 to 1.063 | 0.983 to 1.021 | 9 |
| 960 | 2 | 1 | 0.954 to 0.960 | 1.010 to 1.049 |  | 1 |
| 1024 | 2 | 1 | 0.964 to 0.983 | 1.012 to 1.051 |  | 1 |

Float32 `symmetric`, variant `rule` (entry at the orders 384 to 512):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 4 | 1 | 0.997 to 1.048 | 0.992 to 1.047 |  | 4 |
| 240 | 4 | 4 | 0.995 to 1.022 | 0.996 to 1.010 | 0.987 to 1.009 | 4 |
| 256 | 6 | 4 | 0.918 to 1.021 | 0.977 to 1.012 | 0.815 to 0.998 | 5 |
| 288 | 6 | 4 | 0.925 to 0.952 | 0.969 to 0.983 | 0.796 to 0.884 | 0 |
| 320 | 4 | 4 | 0.932 to 0.956 | 0.979 to 0.994 | 0.847 to 0.884 | 0 |
| 384 | 6 | 4 | 0.928 to 0.971 | 0.989 to 1.000 | 0.846 to 0.882 | 0 |
| 480 | 6 | 4 | 0.921 to 0.983 | 0.997 to 1.008 | 0.863 to 0.963 | 2 |
| 500 | 4 | 4 | 0.926 to 0.974 | 1.003 to 1.008 | 0.870 to 0.892 | 0 |
| 512 | 12 | 4 | 0.924 to 1.004 | 0.999 to 1.016 | 0.841 to 1.011 | 4 |
| 768 | 4 | 4 | 0.956 to 0.986 | 1.001 to 1.008 | 0.884 to 0.912 | 1 |
| 960 | 4 | 4 | 0.980 to 1.002 | 1.004 to 1.012 | 0.863 to 0.890 | 4 |
| 1000 | 4 | 1 | 1.002 to 1.010 | 0.972 to 1.013 |  | 4 |
| 1024 | 4 | 1 | 0.978 to 1.001 | 0.997 to 1.020 |  | 3 |

Float64 `symmetric`, variant `rule` (entry at the orders 192 to 320):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 6 | 4 | 0.875 to 0.921 | 0.926 to 0.984 | 0.797 to 0.873 | 0 |
| 240 | 4 | 4 | 0.894 to 0.937 | 0.976 to 0.985 | 0.787 to 0.853 | 0 |
| 256 | 8 | 4 | 0.897 to 0.957 | 0.985 to 1.008 | 0.776 to 0.875 | 0 |
| 288 | 4 | 4 | 0.913 to 0.942 | 0.987 to 0.994 | 0.865 to 0.876 | 0 |
| 320 | 6 | 4 | 0.913 to 0.971 | 0.992 to 1.006 | 0.845 to 0.964 | 0 |
| 384 | 10 | 6 | 0.914 to 0.980 | 1.005 to 1.021 | 0.861 to 0.938 | 1 |
| 480 | 4 | 6 | 0.953 to 0.981 | 1.007 to 1.018 | 0.927 to 0.968 | 1 |
| 500 | 4 | 4 | 0.964 to 0.988 | 1.012 to 1.019 | 0.963 to 0.999 | 4 |
| 512 | 6 | 4 | 0.946 to 0.998 | 0.987 to 1.018 | 0.892 to 0.956 | 3 |
| 768 | 4 | 4 | 1.019 to 1.049 | 1.004 to 1.050 | 0.908 to 1.028 | 4 |
| 960 | 4 | 1 | 1.075 to 1.099 | 1.032 to 1.065 |  | 4 |
| 1000 | 4 | 1 | 1.078 to 1.098 | 1.020 to 1.063 |  | 4 |
| 1024 | 4 | 1 | 1.074 to 1.091 | 1.019 to 1.063 |  | 4 |

ComplexF32 `symmetric`, variant `rule` (no entry):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 6 | 4 | 0.935 to 0.968 | 0.978 to 0.992 | 0.885 to 0.928 | 0 |
| 240 | 6 | 4 | 0.936 to 0.969 | 0.990 to 0.996 | 0.873 to 0.923 | 0 |
| 256 | 6 | 4 | 0.942 to 0.974 | 0.988 to 0.998 | 0.868 to 0.928 | 0 |
| 288 | 8 | 4 | 0.945 to 0.973 | 0.994 to 1.013 | 0.871 to 0.936 | 0 |
| 320 | 4 | 4 | 0.951 to 0.981 | 0.992 to 1.008 | 0.944 to 0.952 | 1 |
| 384 | 4 | 4 | 0.960 to 0.985 | 1.007 to 1.016 | 0.924 to 0.948 | 3 |
| 480 | 4 | 4 | 0.971 to 0.989 | 1.005 to 1.008 | 0.967 to 0.974 | 3 |
| 500 | 4 | 4 | 0.974 to 0.998 | 1.000 to 1.008 | 0.971 to 0.982 | 4 |
| 512 | 6 | 4 | 0.951 to 0.991 | 0.989 to 1.010 | 0.942 to 0.974 | 5 |
| 768 | 4 | 4 | 1.000 to 1.031 | 0.997 to 1.010 | 0.979 to 0.988 | 4 |
| 960 | 1 | 1 | 1.057 to 1.057 | 1.008 to 1.008 |  | 1 |
| 1024 | 1 | 1 | 1.033 to 1.033 | 1.012 to 1.012 |  | 1 |

ComplexF64 `symmetric`, variant `rule` (no entry):

| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |
|--:|--:|--:|:--|:--|:--|--:|
| 192 | 6 | 4 | 0.944 to 0.977 | 0.986 to 1.011 | 0.913 to 0.956 | 0 |
| 240 | 6 | 4 | 0.939 to 0.964 | 0.995 to 1.001 | 0.952 to 0.973 | 0 |
| 256 | 10 | 4 | 0.910 to 0.992 | 0.992 to 1.003 | 0.938 to 1.002 | 2 |
| 288 | 4 | 4 | 0.970 to 1.009 | 0.993 to 1.004 | 0.976 to 0.986 | 4 |
| 320 | 4 | 4 | 0.978 to 1.004 | 1.003 to 1.007 | 0.977 to 0.984 | 4 |
| 384 | 4 | 4 | 0.995 to 1.023 | 1.007 to 1.020 | 0.968 to 0.989 | 4 |
| 480 | 4 | 4 | 1.044 to 1.064 | 0.994 to 1.003 | 1.012 to 1.030 | 4 |
| 500 | 4 | 4 | 1.041 to 1.070 | 0.992 to 1.011 | 1.001 to 1.011 | 4 |
| 512 | 6 | 4 | 1.033 to 1.072 | 0.995 to 1.008 | 0.994 to 1.017 | 6 |
| 768 | 4 | 4 | 1.119 to 1.141 | 1.011 to 1.016 | 1.030 to 1.054 | 4 |
| 960 | 1 | 1 | 1.159 to 1.159 | 1.006 to 1.006 |  | 1 |
| 1024 | 1 | 1 | 1.165 to 1.165 | 1.016 to 1.016 |  | 1 |

### Ends of the ranges of the packed blocks

The products that end each range, with the ratio of each process with 8
callers and the ratio of the least times with one caller
(`packed_blocks_summarize.py bounds OUT TYPE FAMILY VARIANT LO HI orders+shapes`).

- Float64 `triangle`, `a128`, 288 to 480. At 500 `syr2k!` on the upper
  triangle with `op(A) = A` takes 1.023 times the time with one caller, by
  the least of six processes (1.024, 1.020, 1.026, 1.016, 1.016 and 1.023
  by process), for 0.901 to 0.919 with 8 callers. At 512 `syrk!` on the
  lower triangle with 1536 steps takes 1.020 (1.015 to 1.046 by process)
  for 0.883 to 0.909. At 768 four of ten products take 1.034 to 1.045
  with one caller for 0.889 to 0.961 with 8, and at 960 to 1024 up to
  1.126. The range starts at 288, the first measured order above the
  triangle orders `120:264`. At the orders 192 to 256 the products with
  `op(A) = A` run the unpacked driver and take 0.855 to 1.042 times the
  time of `base` with 8 callers, and the transposed products, which read
  the rule, take 0.768 to 0.828.
- Float64 `triangle`, other variants. `rule`, with blocks of `op(A)` of
  192 KiB, takes up to 1.068 times the time of `literal` with 8 callers at
  order 320 (`syrk!` on the upper triangle, transposed); `a128` takes at
  most 1.016 times the time of `literal` at the orders 288 to 480 and
  1.020 at 500. `a128 mc-only` meets the bounds at 288 to 500 with 0.860
  to 0.975 with 8 callers (median 0.918) and gains nothing from 768.
- ComplexF64 `triangle`, `a128`, 192 to 288. At 320 `gemmt!` with a
  conjugated first factor and `her2k!` with `op(A) = A` and conjugated
  take 1.020 to 1.030 with one caller, by the least of four processes,
  for 0.884 to 0.946 with 8 callers; at 384 to 512 one to seven products
  per order take 1.020 to 1.039 for 0.880 to 0.937; at 768 nine of ten.
  Inside the range the ratio with one caller is above 1.02 for products
  that gain 10% with 8 callers in every process, at most 1.035.
  `a128 mc-only` meets the bounds at 192 to 256 with 0.889 to 0.960 with 8
  callers and gains less than 2% for three products at 288.
- Float32 `triangle`, `rule`, 256 to 768. At 960 eight of ten products gain
  less than 2% with 8 callers in a process; the ten products take 0.965
  to 0.994. At 240, in the triangle orders, the transposed products take
  0.917 to 0.988. `columns` meets the bounds at 288 to 500 only: at 256
  the transposed `syrk!` takes up to 1.039 times the time with 8 callers
  and up to 1.074 with one, at 512 transposed `syr2k!` takes 1.030 with
  one caller, and at 768 three products gain less than 2% with 8.
- ComplexF32 `triangle`, `rule`, 192 to 512. At 768 every product gains
  less than 2% with 8 callers in a process; the ten products take
  0.964 to 0.994. `columns` takes 1.021 to 1.034 with one caller for three
  or four products at each of the orders 240, 256, 320 and 512.
- Float64 `symmetric`, `rule`, 192 to 320. The left product of 192 × 384
  takes 0.980, 0.972, 0.965 and 0.979 of the time with 8 callers and 1.021
  times the time with one caller, by the least of four processes, so the
  range ends below 384, whose squares take 0.936 to 0.967; the corner of
  the range, 192 × 320, takes 0.964 on the left and 0.922 on the right by
  the least times. At 480 the right product on the upper triangle gains
  1.9% in one of six processes, at 500 every square and at 512 the left
  squares gain less than 2% in a process, and from 768 the products take
  1.019 to 1.099 times the time with 8 callers.
- Float32 `symmetric`, `rule`, 384 to 512. The squares of the orders 288
  and 320 take 0.932 to 0.956, but the left products of 288 × 480 (0.983
  in one of four processes) and 288 × 512 (0.981) and the right products
  of 288 × 480 (0.982) and 320 × 512 (0.982) gain less than 2% in one
  process each, so the range starts at 384, whose corner 384 × 512 takes
  0.959 on the left and 0.948 on the right by the least times. At 768
  the left product on the upper triangle gains 1.4% in one process, and
  from 960 the products take 0.978 to 1.010. At the orders 192 to 256 the
  products copy `A` and read no rule.
- ComplexF32 `symmetric`. At the orders 192 to 288 the 24 products take
  0.935 to 0.973 with 8 callers, median 0.954, 0.978 to 1.013 with one
  caller and 0.868 to 0.936 with 16; from 320 a product gains less than
  2%, and from 768 the products take 1.000 to 1.057 times the time.
  Every sub-range has a median gain below 5% (192 to 256: 0.953; 240 to
  288: 0.955).
- ComplexF64 `symmetric`. At the orders 192 to 256 the 20 products take
  0.910 to 0.977 with 8 callers, median 0.954, 0.986 to 1.011 with one
  caller and 0.913 to 1.002 with 16; at 288 to 384 the squares take 0.970
  to 1.023, and from 480 1.041 to 1.165. `a192` gains less than `rule` at
  192 and 240.

### Shapes of the packed blocks

The products of the mode `shapes` with the variant of the entry of their
type and family (`rule` for the symmetric products of the complex types,
which have no entry): the ratio to `base` of each process with 8 callers,
and of the least times over the processes with 1 and 16 callers.

| Type | Product | Output | Inner dimension | Processes | 8 callers | 1 caller | 16 callers |
|:--|:--|:--|--:|--:|:--|--:|--:|
| Float32 | `syrk!` LN | 512 × 512 | 320 | 2 | 0.931 0.930 | 0.993 | 0.899 |
| Float32 | `syrk!` LT | 512 × 512 | 320 | 2 | 0.925 0.927 | 0.993 | 0.907 |
| Float32 | `syrk!` LN | 768 × 768 | 256 | 2 | 0.930 0.918 | 0.997 | 0.890 |
| Float32 | `syrk!` LT | 768 × 768 | 256 | 2 | 0.952 0.944 | 0.994 | 0.877 |
| Float32 | `syrk!` LN | 768 × 768 | 1536 | 2 | 0.957 0.962 | 1.009 | 0.875 |
| Float32 | `syrk!` LT | 768 × 768 | 1536 | 2 | 0.955 0.951 | 0.994 | 0.913 |
| Float32 | `symm!` LL | 288 × 512 | 288 | 4 | 0.981 0.974 0.974 0.970 | 1.014 | 0.971 |
| Float32 | `symm!` RU | 288 × 512 | 512 | 4 | 0.975 0.978 0.976 0.976 | 1.016 | 0.912 |
| Float32 | `symm!` LL | 512 × 288 | 512 | 4 | 0.952 0.929 0.936 0.948 | 0.983 | 0.808 |
| Float32 | `symm!` RU | 512 × 288 | 288 | 4 | 0.928 0.925 0.925 0.933 | 0.974 | 0.796 |
| Float32 | `symm!` LL | 384 × 512 | 384 | 4 | 0.976 0.974 0.959 0.945 | 1.012 | 0.902 |
| Float32 | `symm!` RU | 384 × 512 | 512 | 4 | 0.947 0.941 0.961 0.947 | 1.003 | 0.841 |
| Float32 | `symm!` LL | 512 × 384 | 512 | 4 | 0.949 0.950 0.941 0.943 | 0.994 | 0.846 |
| Float32 | `symm!` RU | 512 × 384 | 384 | 4 | 0.951 0.945 0.959 0.952 | 1.000 | 0.872 |
| Float32 | `symm!` LL | 288 × 480 | 288 | 4 | 0.973 0.983 0.973 0.974 | 1.007 | 0.953 |
| Float32 | `symm!` RU | 288 × 480 | 480 | 4 | 0.976 0.975 0.982 0.964 | 1.008 | 0.963 |
| Float32 | `symm!` LL | 320 × 512 | 320 | 4 | 0.965 0.973 0.953 0.973 | 1.009 | 0.937 |
| Float32 | `symm!` RU | 320 × 512 | 512 | 4 | 0.959 0.961 0.982 0.974 | 1.016 | 0.900 |
| Float64 | `syrk!` LN | 384 × 384 | 288 | 2 | 0.752 0.731 | 0.974 | 0.794 |
| Float64 | `syrk!` LT | 384 × 384 | 288 | 2 | 0.716 0.708 | 0.961 | 0.781 |
| Float64 | `syrk!` LN | 480 × 480 | 288 | 2 | 0.816 0.823 | 0.990 | 0.837 |
| Float64 | `syrk!` LT | 480 × 480 | 288 | 2 | 0.788 0.790 | 0.990 | 0.854 |
| Float64 | `syrk!` LN | 320 × 320 | 960 | 2 | 0.880 0.871 | 0.947 | 0.786 |
| Float64 | `syrk!` LT | 320 × 320 | 960 | 2 | 0.807 0.808 | 0.929 | 0.745 |
| Float64 | `symm!` LL | 192 × 384 | 192 | 4 | 0.980 0.972 0.965 0.979 | 1.021 | 0.938 |
| Float64 | `symm!` RU | 192 × 384 | 384 | 4 | 0.943 0.945 0.952 0.955 | 1.005 | 0.864 |
| Float64 | `symm!` LL | 384 × 192 | 384 | 4 | 0.921 0.916 0.910 0.920 | 0.984 | 0.797 |
| Float64 | `symm!` RU | 384 × 192 | 192 | 4 | 0.913 0.914 0.904 0.906 | 0.966 | 0.869 |
| Float64 | `symm!` LL | 256 × 384 | 256 | 4 | 0.914 0.952 0.918 0.947 | 1.011 | 0.892 |
| Float64 | `symm!` RU | 256 × 384 | 384 | 4 | 0.941 0.939 0.926 0.933 | 1.008 | 0.887 |
| Float64 | `symm!` LL | 384 × 256 | 384 | 4 | 0.955 0.931 0.943 0.957 | 0.998 | 0.856 |
| Float64 | `symm!` RU | 384 × 256 | 256 | 4 | 0.914 0.897 0.923 0.919 | 0.988 | 0.776 |
| Float64 | `symm!` LL | 192 × 320 | 192 | 4 | 0.962 0.958 0.971 0.955 | 1.004 | 0.904 |
| Float64 | `symm!` RU | 192 × 320 | 320 | 4 | 0.922 0.925 0.927 0.919 | 0.992 | 0.845 |
| Float64 | `symm!` LL | 240 × 384 | 240 | 4 | 0.948 0.949 0.972 0.953 | 1.012 | 0.861 |
| Float64 | `symm!` RU | 240 × 384 | 384 | 4 | 0.944 0.956 0.949 0.957 | 1.005 | 0.866 |
| ComplexF32 | `herk!` LN | 384 × 384 | 192 | 2 | 0.925 0.895 | 1.009 | 0.953 |
| ComplexF32 | `herk!` LC | 384 × 384 | 192 | 2 | 0.940 0.929 | 0.995 | 0.896 |
| ComplexF32 | `herk!` LN | 512 × 512 | 256 | 2 | 0.961 0.951 | 0.989 | 0.953 |
| ComplexF32 | `herk!` LC | 512 × 512 | 256 | 2 | 0.951 0.954 | 0.992 | 0.938 |
| ComplexF32 | `herk!` LN | 320 × 320 | 960 | 2 | 0.960 0.957 | 0.990 | 0.910 |
| ComplexF32 | `herk!` LC | 320 × 320 | 960 | 2 | 0.944 0.948 | 0.983 | 0.904 |
| ComplexF32 | `hemm!` LL | 192 × 288 | 192 | 2 | 0.971 0.966 | 1.013 | 0.896 |
| ComplexF32 | `hemm!` RU | 192 × 288 | 288 | 2 | 0.951 0.945 | 1.001 | 0.871 |
| ComplexF32 | `hemm!` LL | 288 × 192 | 288 | 2 | 0.956 0.961 | 0.992 | 0.885 |
| ComplexF32 | `hemm!` RU | 288 × 192 | 192 | 2 | 0.946 0.956 | 0.985 | 0.912 |
| ComplexF32 | `hemm!` LL | 240 × 288 | 240 | 2 | 0.966 0.973 | 0.996 | 0.921 |
| ComplexF32 | `hemm!` RU | 240 × 288 | 288 | 2 | 0.952 0.953 | 0.994 | 0.920 |
| ComplexF32 | `hemm!` LL | 288 × 240 | 288 | 2 | 0.956 0.963 | 0.996 | 0.923 |
| ComplexF32 | `hemm!` RU | 288 × 240 | 240 | 2 | 0.949 0.955 | 0.995 | 0.899 |
| ComplexF64 | `herk!` LN | 256 × 256 | 192 | 2 | 0.845 0.817 | 1.009 | 0.843 |
| ComplexF64 | `herk!` LC | 256 × 256 | 192 | 2 | 0.829 0.826 | 1.008 | 0.795 |
| ComplexF64 | `herk!` LN | 288 × 288 | 192 | 2 | 0.783 0.780 | 0.983 | 0.863 |
| ComplexF64 | `herk!` LC | 288 × 288 | 192 | 2 | 0.772 0.761 | 0.983 | 0.823 |
| ComplexF64 | `herk!` LN | 240 × 240 | 720 | 2 | 0.875 0.874 | 0.982 | 0.852 |
| ComplexF64 | `herk!` LC | 240 × 240 | 720 | 2 | 0.824 0.819 | 0.975 | 0.812 |
| ComplexF64 | `hemm!` LL | 192 × 256 | 192 | 2 | 0.943 0.954 | 0.992 | 1.002 |
| ComplexF64 | `hemm!` RU | 192 × 256 | 256 | 2 | 0.910 0.918 | 0.993 | 0.938 |
| ComplexF64 | `hemm!` LL | 256 × 192 | 256 | 2 | 0.957 0.954 | 0.997 | 0.913 |
| ComplexF64 | `hemm!` RU | 256 × 192 | 192 | 2 | 0.963 0.960 | 1.011 | 0.952 |
| ComplexF64 | `hemm!` LL | 240 × 256 | 240 | 2 | 0.954 0.931 | 1.000 | 0.979 |
| ComplexF64 | `hemm!` RU | 240 × 256 | 256 | 2 | 0.937 0.948 | 0.998 | 0.959 |
| ComplexF64 | `hemm!` LL | 256 × 240 | 256 | 2 | 0.951 0.939 | 0.998 | 0.952 |
| ComplexF64 | `hemm!` RU | 256 × 240 | 240 | 2 | 0.949 0.947 | 0.998 | 0.973 |

### Tree after of the packed blocks

The mode `confirm` on the tree after, in the image of 678,032,696 bytes:
`profile`, the `BySize` of `gemm_profile(T, :avx512)`, against `base`, the
same `BySize` without the two rules, and MKL, at the orders of the mode
`orders` from 192 to 512 for Float64, 240 to 960 for Float32, 192 to 320
for ComplexF64 and 192 to 768 for ComplexF32. Two processes with 8 threads
(1 and 2) and one with 16 (5) per type, and two more with 8 threads (3 and
4) for the products on a triangle of ComplexF64 at order 256 and the
squares of `symm!` of Float32 at order 512. The products inside the ranges
(`packed_blocks_summarize.py bounds OUT TYPE FAMILY profile LO HI confirm`):

| Entry | Products | Outside the bounds | 8 callers | Median | 16 callers | 1 caller |
|:--|--:|--:|:--|--:|:--|:--|
| Float32 `triangle` | 86 | 0 | 0.742 to 0.969 | 0.926 | 0.823 to 0.931 | 0.947 to 1.010 |
| Float64 `triangle` | 42 | 0 | 0.764 to 0.921 | 0.839 | 0.701 to 0.861 | 0.936 to 1.010 |
| ComplexF32 `triangle` | 100 | 0 | 0.899 to 0.975 | 0.935 | 0.823 to 0.975 | 0.941 to 1.013 |
| ComplexF64 `triangle` | 44 | 1 | 0.767 to 1.117 | 0.854 | 0.727 to 0.918 | 0.943 to 1.033 |
| Float32 `symmetric` | 16 | 0 | 0.915 to 0.978 | 0.944 | 0.832 to 0.897 | 0.984 to 1.019 |
| Float64 `symmetric` | 20 | 0 | 0.870 to 0.961 | 0.926 | 0.775 to 0.936 | 0.948 to 1.007 |

The product outside the bounds is `her2k!` of ComplexF64 on the lower
triangle with `op(A) = A` at order 256: 1.117, 0.892, 0.891 and 0.891 of
the time of `base` with 8 callers in the processes 1 to 4. In process 1
the slowest caller of `profile` takes 3.107 and 3.093 ms in the two passes
and the fastest 2.255 and 2.399 ms; `base` takes 2.768 and 3.372 ms. In
the processes 2 and 3 `profile` takes 2.431 to 2.445 ms and `base` 2.728 to
2.783 ms. In the four processes of the fit the product takes 0.881 to
0.899 of the time, and in four processes of the
[verification](#rank-2k-products-of-complexf64-at-order-256) 0.872 to
0.892. The least ratio of Float32, 0.742, is `gemmt!` of order
384 in process 2, in which `base` takes 724.3 µs against 588.9 µs in
process 1 and `profile` 537.2 against 539.2 µs. With one caller the left
`symm!` of Float32 on the upper triangle at order 512 takes 1.020 times
the time in the processes 1 and 2 and 1.019 by the least of four; in the
two processes of the verification it takes 1.019 and 0.999, 0.999 by the
least times.

The ratios to MKL at one thread in the same processes, by the least times
over the processes, for the products inside the ranges:

| Entry | Products | Callers | `base` against MKL | Profile against MKL |
|:--|--:|--:|:--|:--|
| Float32 `triangle` | 86 | 1 | 1.08 to 1.31, median 1.16 | 1.06 to 1.24, median 1.12 |
| Float32 `triangle` | 86 | 8 | 1.02 to 1.38, median 1.20 | 0.98 to 1.25, median 1.11 |
| Float32 `triangle` | 86 | 16 | 0.99 to 1.51, median 1.15 | 0.87 to 1.25, median 1.00 |
| Float64 `triangle` | 42 | 1 | 1.08 to 1.22, median 1.14 | 1.06 to 1.18, median 1.11 |
| Float64 `triangle` | 42 | 8 | 1.00 to 1.27, median 1.15 | 0.81 to 1.11, median 0.97 |
| Float64 `triangle` | 42 | 16 | 0.84 to 1.19, median 1.03 | 0.67 to 0.91, median 0.83 |
| ComplexF32 `triangle` | 100 | 1 | 1.07 to 1.26, median 1.14 | 1.06 to 1.18, median 1.13 |
| ComplexF32 `triangle` | 100 | 8 | 1.00 to 1.30, median 1.16 | 0.94 to 1.18, median 1.10 |
| ComplexF32 `triangle` | 100 | 16 | 0.91 to 1.32, median 1.10 | 0.85 to 1.13, median 1.00 |
| ComplexF64 `triangle` | 44 | 1 | 1.08 to 1.20, median 1.13 | 1.07 to 1.20, median 1.13 |
| ComplexF64 `triangle` | 44 | 8 | 1.04 to 1.35, median 1.18 | 0.89 to 1.15, median 1.00 |
| ComplexF64 `triangle` | 44 | 16 | 0.90 to 1.20, median 1.03 | 0.73 to 0.92, median 0.87 |
| Float32 `symmetric` | 16 | 1 | 1.07 to 1.16, median 1.11 | 1.07 to 1.14, median 1.11 |
| Float32 `symmetric` | 16 | 8 | 1.09 to 1.22, median 1.14 | 1.03 to 1.15, median 1.08 |
| Float32 `symmetric` | 16 | 16 | 1.03 to 1.11, median 1.06 | 0.88 to 0.98, median 0.92 |
| Float64 `symmetric` | 20 | 1 | 1.06 to 1.14, median 1.10 | 1.05 to 1.13, median 1.09 |
| Float64 `symmetric` | 20 | 8 | 1.12 to 1.24, median 1.17 | 1.04 to 1.12, median 1.08 |
| Float64 `symmetric` | 20 | 16 | 0.92 to 1.23, median 1.03 | 0.78 to 1.00, median 0.85 |

The rows of the record of December 22 that the entries reach, with 8
callers: `symm!` of Float64 at order 256 takes 1.04 to 1.08 times the time
of MKL in place of 1.12 to 1.16, and `herk!` of ComplexF64 at order 256
0.89 to 0.99 in place of 1.13 to 1.29. `syr2k!` of Float64 and `her2k!` of
ComplexF64 at order 512 are outside the ranges.

### Guard rows of the packed blocks

`packed_blocks_guard.jl` times 44 cases with 1 and 8 callers and 25
rounds in two variants, `Fast` with the `:avx512` profile and `Fast` with
the same profile without the rules `triangle_blocks` and
`symmetric_blocks` (`fast avx512, no blocks`). 28 cases read no rule of
the two families in either tree: for the four types `gemm!` of order 512,
`potrf!` of order 1024, `syrk!` or `herk!` of order 1000 with 100 steps
with both flags, and `syrk!` or `herk!` with `op(A) = A` on both triangles
at an order of the triangle orders (180 for Float32, 198 for Float64, 36
for ComplexF32 and 48 for ComplexF64); and the left `trmm!` of Float64 at
768 and 1000 with two pairs of flags. 16 cases are products of order 512
that a rule can reach: `syrk!` or `herk!` on the lower triangle with
`op(A) = A` and on the upper transposed, `syr2k!` or `her2k!`, and `symm!`
or `hemm!` on the left. Four processes per tree; the time of a cell is the
least over the processes (`packed_blocks_summarize.py guard OUT before after`).

The digests and the workspace sizes are equal in the 176 cells.

| Cases | Variant | Callers | Cells | Geometric mean | Least | Largest |
|:--|:--|--:|--:|--:|--:|--:|
| No rule | `fast avx512` | 1 | 28 | 0.9980 | 0.977 | 1.016 |
| No rule | `fast avx512` | 8 | 28 | 0.9953 | 0.886 | 1.021 |
| No rule | `fast avx512, no blocks` | 1 | 28 | 0.9959 | 0.895 | 1.030 |
| No rule | `fast avx512, no blocks` | 8 | 28 | 1.0027 | 0.989 | 1.017 |
| Order 512 | `fast avx512` | 1 | 16 | 0.9909 | 0.968 | 1.009 |
| Order 512 | `fast avx512` | 8 | 16 | 0.9740 | 0.912 | 1.012 |
| Order 512 | `fast avx512, no blocks` | 1 | 16 | 0.9933 | 0.976 | 1.004 |
| Order 512 | `fast avx512, no blocks` | 8 | 16 | 1.0000 | 0.982 | 1.014 |

Of the products of order 512, those inside a range take, with the profile
and 8 callers, 0.947 (`syrk!` lower), 0.912 (`syrk!` upper, transposed),
0.930 (`syr2k!`) and 0.967 (`symm!`) of the time before for Float32 and
0.952, 0.953 and 0.972 (`herk!` lower, `herk!` upper, `her2k!`) for
ComplexF32; the nine outside take 0.984 to 1.012.

With four processes per tree two cells were above 1.03, and both ran in
six more processes of the tree after (5 to 10), with the one build of the
tree before.

- `syrk!` of Float32 of order 180 on the upper triangle with one caller:
  44.2, 48.0, 48.0 and 48.0 µs before with the profile and 45.0, 47.9, 47.9
  and 48.0 µs without the rules; after, 48.2 to 48.7 µs in the first four
  processes, 1.091 and 1.073 times the least time before. In the six
  further processes the cell takes 43.5 to 48.5 µs with the profile and
  43.9 to 48.4 µs without the rules: the level of 44 µs appears in three
  of them with the profile and in two without, and the least times of the
  ten processes are 0.985 and 0.975 of the least times before.
- Left `trmm!` of Float64 of order 768 with `op(A) = A` on the lower
  triangle, without the rules, with one caller: 5826.2, 6173.1, 6252.4 and
  6193.8 µs before, and 6003.7 to 6180.2 µs in ten processes after, 1.030
  times the least time before. The two variants are one algorithm for
  this cell, since the rule `left_blocks` is in both, and in process 1 of
  the tree before they take 6197.2 µs (`fast avx512`) and 5826.2 µs
  (`fast avx512, no blocks`): the least time before is one level of one
  process. With the profile the cell is within 1.03. With
  [two builds of each tree](#left-trmm-in-two-builds-of-each-tree) and six
  processes per build the cell takes 1.000 times the time before.

Two cells are below 0.97, `syrk!` of Float64 of order 198 on the lower
triangle with 8 callers and the profile (0.886: 134.1 to 134.8 µs before,
118.8 µs in one of four processes after and 133.6 to 134.6 µs in the
others) and with one caller without the rules (0.895: 114.1 to 128.7 µs
before, 102.1 to 129.2 µs after).

### Image, load and first calls of the packed blocks

`packed_blocks_first_call.jl` times, in a fresh process per element type
and twice per tree, the load of the package and the first calls at order
512 of `syrk!` or `herk!` (lower with `op(A) = A`, upper with both flags),
`syr2k!` or `her2k!`, `gemmt!` with two pairs of flags and `symm!` or
`hemm!` on the left and on the right, with `Fast()` and with `Fast` with
the `:avx512` profile.

| | Before | After |
|:--|--:|--:|
| Package image, bytes | 678,031,792 | 678,032,696 |
| Load, s | 0.94 to 0.95 | 0.94 to 0.98 |
| First calls with `Fast()`, s, four types | 0.56 | 0.56 |
| First calls with the profile, Float32, s | 80.5 | 80.1 |
| First calls with the profile, Float64, s | 47.7 to 47.9 | 47.4 to 47.5 |
| First calls with the profile, ComplexF32, s | 45.5 to 45.6 | 45.1 to 45.4 |
| First calls with the profile, ComplexF64, s | 34.5 to 34.7 | 34.5 |

The change adds no method to a kernel: the table holds other values, and
`measure_gemm_profile` tests the tile of the measured profile.

### Verification of the entries

A second measurement on the tree after timed what the fit left out: orders
between those of the fit, the forms of `gemmt!`, `syr2k!` and `her2k!`
that the fit did not time, the rank-2k products of ComplexF64 at order 256
in other processes, the left `trmm!` of the guard rows in two builds of
each tree, and the compositions. The modes `verify` and `forms` of
`packed_blocks_fit.jl` time `base`, `profile` and MKL, as the mode
`confirm` does. Per type and mode two processes ran with 8 threads (1 and
2) and one with 16 (3). Four more with 8 threads (6 to 9) timed the cases
that two processes left near a bound and two cases of equal code next to
them: for Float64 `syr2k!` on the lower triangle with `op(A) = A` and
`gemmt!` with a transposed first factor at order 416, the right `symm!` of
192 × 320 on the upper triangle, `syrk!` of order 481 and `symm!` of order
191; every form of ComplexF64 at order 272; and `herk!` on the lower
triangle of ComplexF32 at order 255. Two more (4 and 5) timed the rank-2k
products of ComplexF64 at order 256. The data files are in the
subdirectory `verify` of the data. The head lines of a log were written
when its process started in the processes 6 to 9, and before the process
waited for the machine in the others, those of the builds and of the
compositions included; no other measurement ran while a process timed. In
every file the outputs of `profile` equal those of `base` and no call
allocates.

#### Orders between those of the fit

The mode `verify` times, per type: at orders inside each entry, every
product of the mode `orders` with the inner dimension of the order; at the
ends of the entry, five products on a triangle and the four symmetric
squares; at one order, `syrk!` or `herk!` on the lower triangle with three
times as many steps as the order, with as many steps as the first order of
the entry and with one step less; at the orders one below and one above the
entry, two products of each family; and symmetric products with a
rectangular output of the two ends of the entry and with one row less. The
products inside the entries, with every process of a product
(`packed_blocks_summarize.py bounds DATA/verify TYPE FAMILY profile LO HI verify`):

| Entry | Orders | Products | Outside the bounds | 8 callers | Median | 16 callers | 1 caller |
|:--|:--|--:|--:|:--|--:|:--|:--|
| Float32 `triangle` | 256, 257, 511, 513, 600, 640, 704, 768 | 74 | 0 | 0.889 to 0.967 | 0.932 | 0.831 to 0.939 | 0.940 to 1.019 |
| Float64 `triangle` | 288, 352, 400, 416, 448, 480 | 54 | 0 | 0.730 to 0.945 | 0.869 | 0.725 to 0.885 | 0.934 to 1.015 |
| ComplexF32 `triangle` | 192, 255, 257, 416, 448, 511, 512 | 64 | 1 | 0.904 to 1.152 | 0.950 | 0.840 to 0.962 | 0.950 to 1.013 |
| ComplexF64 `triangle` | 192, 208, 224, 255, 256, 257, 272, 288 | 67 | 3 | 0.761 to 0.918 | 0.856 | 0.733 to 0.937 | 0.937 to 1.032 |
| Float32 `symmetric` | 384, 416, 448, 511, 512 | 24 | 0 | 0.924 to 0.971 | 0.948 | 0.819 to 0.891 | 0.989 to 1.016 |
| Float64 `symmetric` | 192, 208, 224, 255, 257, 272, 304, 320 | 36 | 0 | 0.879 to 0.970 | 0.924 | 0.779 to 0.926 | 0.935 to 1.005 |

- Float64. With the six processes `syr2k!` on the lower triangle with
  `op(A) = A` at order 416 takes 1.008 times the time with one caller
  (1.020, 1.008, 0.993, 1.023, 1.019 and 1.015 by process) for 0.936 to
  0.945 with 8, `gemmt!` with a transposed first factor at order 416 1.008
  (1.005, 1.032, 0.992, 1.029, 0.994 and 1.026) for 0.872 to 0.892, and the
  right `symm!` of 192 × 320 on the upper triangle 0.996 (1.023, 1.027,
  1.028, 0.994, 1.025 and 0.995) for 0.918 to 0.935.
- ComplexF32. The product outside the bounds is `herk!` on the lower
  triangle with `op(A)` conjugated at order 255: 1.152 of the time of
  `base` with 8 callers in process 1 and 0.937, 0.944, 0.936, 0.946 and
  0.942 in the processes 2 and 6 to 9. In process 1 the slowest caller of
  `base` takes 559.6 µs in the first pass, and from the next timing on the
  slowest caller of every variant takes 644.4 to 653.7 µs, that of MKL
  too, while the fastest takes 491.7 to 513.3 µs.
- ComplexF64. The three products outside the bounds are at
  [order 272](#order-272-of-complexf64).
- Equal code. The 36 products next to the entries run the same blocks in
  both variants. They take 0.980 to 1.021 of the time of `base` with 8
  callers by process, 0.972 to 1.030 with 16 callers, and 0.992 to 1.016
  with one caller by the least times of their processes, 0.976 to 1.041
  by process. The two of them with six processes, `syrk!` of Float64 of
  order 481 on the upper triangle and the right `symm!` of order 191, take
  1.005 and 0.998 with one caller by the least times and 0.997 to 1.031
  and 0.998 to 1.034 by process.

#### Order 272 of ComplexF64

The fit timed the orders 256 and 288 of the range of ComplexF64 on a
triangle. At order 272 every form of the products with the inner dimension
of the order, in the processes 1, 2 and 6 to 9 with 8 threads and 3 with
16; the flags of `gemmt!` are the triangle and the flags of the two
factors
(`packed_blocks_summarize.py cases DATA/verify ComplexF64 triangle profile 272 272 verify+forms`):

| Product | 1 caller, least times | 1 caller by process | 8 callers by process | 16 callers |
|:--|--:|:--|:--|--:|
| `gemmt!` LCC | 1.033 | 1.033 1.033 1.025 1.046 1.049 1.010 | 0.865 0.849 0.842 0.858 0.848 0.849 | 0.891 |
| `gemmt!` LCN | 1.032 | 1.032 1.022 1.027 1.028 1.025 1.029 | 0.832 0.835 0.842 0.840 0.842 0.835 | 0.899 |
| `gemmt!` LNC | 1.024 | 1.024 1.019 1.021 1.022 1.045 1.044 | 0.879 0.909 0.890 0.885 0.886 0.892 | 0.937 |
| `gemmt!` LNN | 1.028 | 1.027 1.037 1.019 1.020 1.042 1.030 | 0.880 0.877 0.881 0.883 0.878 0.884 | 0.934 |
| `gemmt!` UCN | 1.023 | 1.029 1.016 1.025 1.033 1.022 1.024 | 0.850 0.850 0.851 0.848 0.848 0.855 | 0.881 |
| `gemmt!` UNC | 1.019 | 1.019 1.028 1.016 1.011 1.019 1.018 | 0.886 0.886 0.883 0.882 0.887 0.889 | 0.912 |
| `gemmt!` UNN | 1.021 | 1.007 1.034 1.007 1.013 1.017 1.033 | 0.881 0.879 0.877 0.879 0.884 0.886 | 0.904 |
| `her2k!` LC | 1.023 | 1.020 1.021 1.014 1.018 1.022 1.027 | 0.852 0.860 0.849 0.860 0.849 0.849 | 0.862 |
| `her2k!` LN | 1.024 | 1.007 1.020 1.036 1.038 1.003 1.024 | 0.905 0.903 0.909 0.906 0.900 0.903 | 0.915 |
| `her2k!` UC | 1.020 | 1.024 1.018 1.024 1.015 1.041 1.009 | 0.859 0.859 0.849 0.844 0.848 0.848 | 0.855 |
| `her2k!` UN | 1.020 | 1.015 1.027 1.024 1.019 1.022 1.020 | 0.896 0.890 0.886 0.894 0.901 0.901 | 0.883 |
| `herk!` LC | 1.015 | 1.020 1.016 0.997 1.011 1.017 1.008 | 0.792 0.790 0.793 0.788 0.788 0.796 | 0.869 |
| `herk!` LN | 1.017 | 0.999 1.038 1.017 0.996 1.035 1.010 | 0.818 0.810 0.805 0.825 0.819 0.831 | 0.917 |
| `herk!` UC | 1.020 | 1.032 1.024 1.023 1.019 1.025 1.014 | 0.818 0.818 0.822 0.821 0.819 0.821 | 0.878 |
| `herk!` UN | 1.018 | 1.029 1.019 0.991 1.017 1.022 1.036 | 0.830 0.831 0.829 0.831 0.831 0.839 | 0.909 |

Three products are outside the bound of one caller: `gemmt!` on the lower
triangle with a conjugated second factor (1.0240), `her2k!` on the lower
triangle with `op(A) = A` (1.0244) and `her2k!` on the upper triangle with
`op(A) = A` (1.0202). They take 0.879 to 0.909 of the time with 8 callers,
a gain below 10% in at least one process, so their bound is 1.02. The
other twelve products gain 10% with 8 callers in every process and take
1.015 to 1.033 times the time with one caller, inside their bound of 1.05.
The entry keeps the range 192 to 288. The excess is at most 0.0044, and
the products of equal code above differ by up to 0.016 by the
least times of two processes and by up to 0.005 by those of six. The 32
products of the verification at the orders 257, 272 and 288 take 0.761 to
0.909 of the time with 8 callers. The orders 258 to 287 other than 272
were not timed.

#### Forms that the fit did not time

The mode `orders` times `gemmt!` with three pairs of flags and the rank-2k
products with three forms. The mode `forms` times the others at two
orders inside each entry: `gemmt!` with both factors plain on both
triangles, with both factors transposed on the lower triangle and with a
transposed first factor on the upper triangle, and the transposed rank-2k
product on the upper triangle
(`packed_blocks_summarize.py bounds DATA/verify TYPE triangle profile LO HI forms`):

| Type | Orders | Products | Outside the bounds | 8 callers | 16 callers | 1 caller |
|:--|:--|--:|--:|:--|:--|:--|
| Float32 | 384, 640 | 10 | 0 | 0.895 to 0.952 | 0.834 to 0.913 | 0.963 to 1.001 |
| Float64 | 320, 448 | 10 | 0 | 0.811 to 0.926 | 0.765 to 0.871 | 0.979 to 0.999 |
| ComplexF32 | 256, 448 | 10 | 0 | 0.919 to 0.966 | 0.837 to 0.938 | 0.968 to 0.995 |
| ComplexF64 | 208, 272 | 10 | 0 | 0.842 to 0.911 | 0.791 to 0.934 | 0.985 to 1.033 |

The products of ComplexF64 above 1.02 with one caller are those of order
272 in the table of that order, which gain 10% with 8 callers in every
process.

#### Rank-2k products of ComplexF64 at order 256

The ratios of `profile` to `base` in the processes 1, 2, 4 and 5 of the
mode `verify`:

| Product | 8 callers by process | 1 caller, least times | 16 callers |
|:--|:--|--:|--:|
| `her2k!` on the lower triangle, `op(A) = A` | 0.892 0.872 0.884 0.888 | 1.018 | 0.874 |
| `her2k!` on the lower triangle, conjugated | 0.863 0.866 0.855 0.851 | 1.021 | 0.801 |
| `her2k!` on the upper triangle, `op(A) = A` | 0.865 0.855 0.864 0.875 | 1.015 | 0.864 |

The 1.117 of the first product in process 1 of the mode `confirm` does not
recur: in the four processes of the fit, the three other processes of
`confirm` and these four the product takes 0.872 to 0.899 of the time.

#### Left `trmm!` in two builds of each tree

In the guard rows the left `trmm!` of Float64 of order 768 without the
rules is at 1.030 with one build per tree. Each tree was copied twice to
a path of its own with a bench image of its own: `tb1` and `tb2` of
`c0aa37e9`, `ta1` and `ta2` of the tree after. `packed_blocks_guard.jl`
timed the four cases of `trmm!` in six processes per build, in the order
`tb1`, `ta1`, `tb2`, `ta2` six times. The cell with one caller, in µs
(`packed_blocks_summarize.py builds DATA/verify '^trmm Float64 768 LLNN' tb1 tb2 ta1 ta2`):

| Variant | Build | Times of the six processes | Least |
|:--|:--|:--|--:|
| `fast avx512, no blocks` | `tb1` | 6103.3 6031.5 6043.5 6227.1 6061.4 6116.5 | 6031.5 |
| `fast avx512, no blocks` | `tb2` | 6174.2 5971.1 6099.9 5981.7 6155.5 6050.6 | 5971.1 |
| `fast avx512, no blocks` | `ta1` | 6114.6 5986.7 6230.2 6085.8 5977.5 6182.9 | 5977.5 |
| `fast avx512, no blocks` | `ta2` | 6074.2 6016.9 5971.1 6201.4 6049.7 6104.8 | 5971.1 |
| `fast avx512` | `tb1` | 5973.7 6045.7 6060.9 5955.1 5919.7 6149.0 | 5919.7 |
| `fast avx512` | `tb2` | 6178.4 6097.6 6098.3 6010.2 6174.3 6125.6 | 6010.2 |
| `fast avx512` | `ta1` | 6161.2 6078.3 6208.1 5942.7 6163.6 6165.0 | 5942.7 |
| `fast avx512` | `ta2` | 6169.2 5972.8 6037.5 6134.7 5960.8 6128.2 | 5960.8 |

By the least times of the twelve processes of each tree the cell takes
1.000 times the time before without the rules and 1.004 with the profile.
The two builds of the tree before differ by 0.990 and 1.015 in the two
variants, which are one algorithm for this cell. Over the 16 cells of the
four cases, with 1 and 8 callers and both variants, the tree after takes
0.991 to 1.010 times the time before, and the digests and workspace sizes
are equal in the four builds. No process of the four builds repeats the
5826.2 µs of the one process of the tree before that gave the 1.030: the
least of the 48 times of the cell is 5919.7 µs. The images of the four
builds have 679,885,128 and 679,890,056 bytes before and 679,894,064 and
679,893,672 bytes after, at other paths than the images of the table
above.

#### Compositions around the packed blocks

`packed_blocks_compositions.jl` runs the compositions with the two
variants of the guard rows and writes, per case and variant, the digest of
the output and the bytes of the workspace that one call wrote: a rule that
an inner product reads gives its packed driver smaller blocks, so equal
written bytes show that a case reads no rule. Its mode `route` runs 64
cases, 16 per type. The digests are equal in every case. The written
bytes are equal for `potrf!` and `potri!` of the orders 512, 768 and 1024,
`trtri!`, `getrf!`, `geqrf!` and `sygst!` or `hegst!` with both types of
the problem at order 512: they read no rule. `potrf!` runs blocks of 64,
so its `syrk!` or `herk!` has 64 steps, below the first order of every
entry. The congruences read a rule at the orders 256, 320, 384 and 480 for
Float32, Float64 and ComplexF32, at order 384 with both flags, and at
order 256 only for ComplexF64.

Its mode `time` times 20 cases with 1 and 8 callers in two processes. The
ratios of the time with the profile to the time without the two rules, by
the least times of the two processes
(`packed_blocks_summarize.py compositions DATA/verify`):

| Cases | Reads a rule | 1 caller | 8 callers |
|:--|:--|:--|:--|
| `potrf!` and `potri!` of the orders 512 and 1024, four types | no | 0.972 to 1.024 | 0.976 to 1.019 |
| Congruence of Float32 of order 384 | yes | 0.981 | 0.925 |
| Congruence of Float64 of order 384 | yes | 1.008 | 0.969 |
| Congruence of ComplexF32 of order 384 | yes | 0.982 | 0.995 |
| Congruence of ComplexF64 of order 384 | no | 1.012 | 0.999 |

The geometric means over the 20 cases are 0.998 with one caller and 0.992
with 8. The 1.024 is `potrf!` of Float64 of order 512, 0.950 and 1.042 in
the two processes; the congruence of ComplexF64 takes 1.032 and 1.001 in
them.

### Limits of the packed blocks

- The entries are measurements of one CPU, a Xeon W-2145 with 1 MiB of L2
  per core and 11 MiB of shared L3, with the first tiles of `:avx512`.
  They apply wherever a caller names `:avx512`, also on AArch64, where
  they were not measured.
- The cause of the gain was not measured: no hardware counter was read.
- A rule has one range and one form of blocks. The products that set the
  one-caller limits of Float64 and ComplexF64 (`syr2k!`, `her2k!`,
  `gemmt!`, `herk!` with more steps than the order) share their entry
  with the products that gain 10 to 23% with 8 callers at the same orders.
- `syr2k!` of Float64 and `her2k!` of ComplexF64 at order 512 keep the
  blocks of the packed algorithm.
- The ranges on a triangle start above the triangle orders. The transposed
  products of Float64 at the orders 192 to 256, which take 0.768 to 0.864
  of the time with the blocks of the entry with 8 callers, keep the blocks
  of the packed algorithm.
- At order 272 the entry of ComplexF64 on a triangle is above the bound
  of one caller for three products, by at most 0.0044. Between the orders
  of the fit only the orders of the verification were timed; of the
  orders 258 to 287 of ComplexF64 that is the order 272.
- Not measured: order 2048; products on a triangle with an inner dimension
  below the first order of a range, 64 to 128 steps as in the updates of a
  factorization, which read no rule; operands with strides; 4 callers;
  measured profiles with another tile, which take no rule of the two
  families.
- With one caller the time of a cell has levels several percent apart by
  process ([levels](#levels-of-a-cell-by-process)); the bound of one
  caller is taken by the least times of two to six processes.
- The mode `shapes` has two processes with 8 threads for the products on a
  triangle and for the symmetric products of the complex types.
- The time to build the image was not measured.

### Reproduction of the packed blocks

```sh
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT fit orders 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT fit orders 5 Float64 16 '^(symm|hemm) \S+ (192|240|256|288|320|384|480|500|512|768)x'
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT fit shapes 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT fit confirm 1 Float64 8 ' (192|240|256|288|320|384|480|500|512)x'
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT guard before 1
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT guard after 5 '^(syrk Float32 180x180 UN|trmm Float64 768 LLNN)'
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT first after
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py fit OUT Float64
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py bounds OUT Float64 triangle a128 288 480 orders+shapes
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py bounds OUT Float64 triangle profile 288 480 confirm
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py orders OUT Float64 triangle a128 orders+shapes
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py guard OUT before after
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT/verify fit verify 1 Float64
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT/verify fit forms 3 Float64 16
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT/verify fit verify 6 ComplexF64 8 '(gemmt|herk|her2k) .* 272x272x272'
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT/verify guard tb1 1 trmm
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT/verify compositions head route
sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT/verify compositions head 1
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py bounds OUT/verify Float64 triangle profile 288 480 verify
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py cases OUT/verify ComplexF64 triangle profile 272 272 verify+forms
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py builds OUT/verify '^trmm' tb1 tb2 ta1 ta2
python3 bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_summarize.py compositions OUT/verify
```

`packed_blocks_run.sh` runs one process in the root of the tree that is
checked out, with the bench environment precompiled. The data files are
`packed_blocks_<mode>_<type>_t<threads>_p<process>.csv` with a log of the
same name: the modes `orders` and `shapes` on `c0aa37e9` and the mode
`confirm` on the tree after. The guard files are
`packed_blocks_guard_<label>_p<process>.csv`, the processes 1 to 4 of
each tree and the processes 5 to 10 of the two repeated cells of the tree
after. The first calls are `packed_blocks_first_call_before.csv` and
`packed_blocks_first_call_after.csv`. `packed_blocks_summarize.py` prints
the times of every variant (`fit`), the products of a range outside the
bounds with the ranges and the median of the ratios (`bounds`), the
tables by order of this section (`orders`), the squares of a family by
product (`table`) and the comparison of the guard grid of two trees
(`guard`).

The files of the verification are in the subdirectory `verify` of the
data: `packed_blocks_verify_<type>_t<threads>_p<process>.csv` and
`packed_blocks_forms_<type>_t<threads>_p<process>.csv` of the modes
`verify` and `forms` on the tree after, whose column `mode` holds `verify`
in both; `packed_blocks_guard_<build>_p<process>.csv` of the builds `tb1`,
`tb2`, `ta1` and `ta2`, a build being a copy of a tree with its own bench
image in which `packed_blocks_run.sh` runs; and
`packed_blocks_compositions_route.csv.route` and
`packed_blocks_compositions_p<process>.csv`, each with a file of that
name with `.route` appended, of `packed_blocks_compositions.jl` on the
tree after. Their logs hold the head lines and the output of the process.
`packed_blocks_summarize.py` prints from them the products of an order
with the ratios of every process (`cases`), the times of a cell by build
(`builds`) and the routes and the ratios of the compositions
(`compositions`).
