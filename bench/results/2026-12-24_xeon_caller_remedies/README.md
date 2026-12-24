# Remedies for Level 3 with 8 and 16 callers on a Xeon W-2145

The [record of December 22](../2026-12-22_xeon_callers/README.md) compared
the Level 3 kernels with 8 and 16 concurrent callers against OpenBLAS and
MKL. This record holds the measurements of the changes that follow from it,
one section per change, with the scripts of each section.

| Section | Change |
|:--|:--|
| [Busy period of the timed rounds](#busy-period-of-the-timed-rounds) | `time_rounds` keeps every caller busy for 30 ms before its first timed round; the timing modes of small cases after idle, of callers that are not pinned, and of 512-bit work at a lower clock frequency |
| [Columns without lanes in padded tiles](#columns-without-lanes-in-padded-tiles) | On x86-64 the store of a padded tile executes nothing at the addresses of its columns without lanes; the time of `gemm!` and of packed rank-k products by the state of the pages after the output, with present pages, and with the outputs that the harness allocates |
| [Block rules of BySize](#block-rules-of-bysize) | `BySize` holds one block rule per family of products for its packed driver (`PackedBlocks`), and every rule of the profiles applies to no product; the times of the products on a triangle, the symmetric products and `trmm!` with 1 and 8 callers, the package image, the load and the first calls of the trees before and after |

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
`block_packed`). Every rule of the table `PACKED_BLOCKS` is
`PackedBlocks()`, which applies to no product, so every call runs the
blocks of its packed algorithm. The trees are `a6774983` (before) and the
source of the two commits without four later corrections (after): the
bound of a block of columns without overflow, the constructor with the
tile parameters, the bound of the shapes of a left `trmm!` and the query of
the blocked `hegst!`. None of them changes the route of a measured cell.
The build `final` is the source of `76db78b9`, in two processes.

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
