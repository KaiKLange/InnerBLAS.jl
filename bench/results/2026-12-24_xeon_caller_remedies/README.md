# Remedies for Level 3 with 8 and 16 callers on a Xeon W-2145

The [record of December 22](../2026-12-22_xeon_callers/README.md) compared
the Level 3 kernels with 8 and 16 concurrent callers against OpenBLAS and
MKL. This record holds the measurements of the changes that follow from it,
one section per change, with the scripts of each section.

| Section | Change |
|:--|:--|
| [Busy period of the timed rounds](#busy-period-of-the-timed-rounds) | `time_rounds` keeps every caller busy for 30 ms before its first timed round; the timing modes of small cases after idle, of callers that are not pinned, and of 512-bit work at a lower clock frequency |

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
