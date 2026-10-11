# Concurrent callers with user-interactive QoS on Apple M1

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


The [concurrent-caller benchmark](../m1_concurrent_callers_20261005/concurrent.jl)
ran twice at commit `bed8f5e` on an Apple M1, macOS 14.4.1, Julia 1.12.7,
with four Julia threads. On macOS each caller requested user-interactive QoS
on its own thread before timing; both complete runs passed that system call.
Accelerate's internal thread limit and Julia's OpenBLAS thread count were one.
The [start](power_start.txt) and [end](power_end.txt) readings show AC power
and a charged battery; the [AC power settings](power_settings.txt) show Low
Power Mode off. The raw results are [run A](run_a.csv) and [run B](run_b.csv);
[summary.csv](summary.csv) pools their rounds. The summarizer rejects mixing
these runs with the earlier ones because their `qos=` metadata differs. Both
runs contain 96 cases × 15 rounds, and every one-caller Julia allocation
probe reported zero bytes.

A fresh [one-thread check](single_check.csv) ran the existing
[`exact.jl`](../m1_dot_axpy_20261004/exact.jl) script after the two four-thread
passes. The table compares its median with the range of the two new
four-thread processes' **one-caller** medians, in nanoseconds per call:

| Kernel, bytes per vector | One-thread check | One caller in four-thread process |
| --- | ---: | ---: |
| InnerBLAS Float32 `dot`, 32 KiB | 468 | 469–539 |
| Accelerate Float32 `dot`, 32 KiB | 289 | 290–381 |
| InnerBLAS Float32 `axpy!`, 32 KiB | 507 | 507–516 |
| Accelerate Float32 `axpy!`, 32 KiB | 430 | 429–433 |
| InnerBLAS Float32 `dot`, 1 MiB | 25,946 | 25,613–25,621 |
| Accelerate Float32 `dot`, 1 MiB | 7,709 | 7,410–7,787 |
| InnerBLAS Float32 `axpy!`, 1 MiB | 30,122 | 30,245–30,924 |
| Accelerate Float32 `axpy!`, 1 MiB | 13,102 | 13,447–13,833 |

The 1 MiB single-caller times agree closely with the fresh one-thread
check. At 32 KiB, run B agrees closely for `dot`, while run A's `dot` is
slower. In the [earlier runs without the QoS request](../m1_concurrent_callers_20261005/REPORT.md),
one-caller Float32 `dot` in the four-thread process took 758–852 ns for
InnerBLAS and 448–512 ns for Accelerate at 32 KiB. The new runs show little
of that slowdown. QoS requests a scheduling class; it does not pin a
thread or record its core or clock frequency. These data establish that the
slowdown was sensitive to QoS, not which scheduling effect caused it.

The following ratios divide InnerBLAS's median wall time by Accelerate's.
Above one, Accelerate is faster. Each cell is the range across the two runs.
Wall time is measured from the first caller's start to the last caller's
finish, divided by the batch's call count.

| Kernel, 1 MiB per vector | 1 caller | 2 callers | 4 callers |
| --- | ---: | ---: | ---: |
| Float32 `dot` | 3.29–3.46× | 3.30–3.81× | 0.97–1.01× |
| Float32 `axpy!` | 2.24–2.25× | 2.28–2.59× | 0.85× |
| Float64 `axpy!` | 2.29× | 2.43–2.53× | 0.75–0.76× |
| Float64 `dot` | 0.95–1.01× | 0.95–0.98× | 1.01–1.04× |

At four callers and 1 MiB per vector, Float32 `dot` is again tied in both
runs: aggregate useful-byte rates are 89–90 GB/s for InnerBLAS and 87–90 GB/s
for Accelerate. InnerBLAS Float32 `axpy!` reaches 139–140 GB/s against
118–119 GB/s for Accelerate; Float64 `axpy!` reaches 162–169 GB/s against
121–128 GB/s. At 512 KiB per vector, Accelerate still leads with four callers:
1.53–1.99× for Float32 `dot`, 1.19–1.25× for Float32 `axpy!`, and 1.13–1.20×
for Float64 `axpy!`. These are nominal rates from two reads for `dot` and two
reads plus one write for `axpy!`, not measured cache or memory traffic.

Across all 96 cases, the median difference in wall time between the two
processes is 2.6% of their average; 14 cases differ by more than 10%. The
earlier runs had 13% median difference and 56 cases above 10%. The improved
stability and the recovered one-caller speed make this a stronger concurrency
comparison. The four-caller result still does not identify a shared matrix
unit: cache capacity, cache bandwidth, scheduling, frequency, and possible
Accelerate internals are not isolated by this benchmark.

From the repository root, reproduce the run with the current script:

```sh
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_a.csv
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_b.csv
python3 doc/measurements/m1_concurrent_callers_20261005/summarize.py \
    run_a.csv run_b.csv > summary.csv
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t1 \
    doc/measurements/m1_dot_axpy_20261004/exact.jl > single_check.csv
```
