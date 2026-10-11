# Concurrent `dot` and `axpy!` calls on Apple M1

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Two independent runs of [concurrent.jl](concurrent.jl) used four Julia threads
on an Apple M1 with macOS 14.4.1 and Julia 1.12.7. The Mac was plugged in,
the battery was charged, and Low Power Mode was off. Accelerate's internal
thread limit and Julia's OpenBLAS thread count were both one. Each caller had
its own vectors. The benchmark alternated the variants within 15 rounds per
case and checked their results and one-caller Julia allocations before timing.
Both runs passed those checks. The raw data are [run A](run_a.csv) and
[run B](run_b.csv); [summary.csv](summary.csv) pools their rounds.

The table gives the range across the two runs of **InnerBLAS wall time divided
by Accelerate wall time**. Above one, Accelerate is faster. Wall time is the
span from the first worker's start to the last worker's finish, divided by
the batch's call count. It includes scheduling skew and the slowest caller.

| Operation, bytes per vector | 1 caller | 2 callers | 4 callers |
| --- | ---: | ---: | ---: |
| Float32 `dot`, 512 KiB | 3.29–3.63× | 2.55–3.59× | 1.78–1.80× |
| Float32 `dot`, 1 MiB | 3.62–3.88× | 2.92–3.79× | 0.97–1.02× |
| Float32 `axpy!`, 512 KiB | 2.19–2.38× | 2.61–2.64× | 1.22–1.23× |
| Float32 `axpy!`, 1 MiB | 2.38–2.39× | 2.33–3.25× | 0.78–0.99× |
| Float64 `axpy!`, 512 KiB | 2.23–2.37× | 2.55–2.60× | 1.25–1.31× |
| Float64 `axpy!`, 1 MiB | 1.83–2.45× | 1.99–2.09× | 0.87–0.94× |

At 1 MiB per vector, four concurrent Float32 `dot` callers are nearly tied:
their measured aggregate useful-byte rates are 102–103 GB/s for InnerBLAS and
99–105 GB/s for Accelerate. Four Float32 `axpy!` callers reach 101–137 GB/s
and 100–106 GB/s, respectively. These rates count two vector reads for `dot`
and two reads plus one write for `axpy!`; they are nominal useful bytes, not
measured cache or memory traffic. At 256–512 KiB per vector, Accelerate still
leads with four callers. Float64 `dot` is close to parity for most tested sizes
and caller counts.

Absolute timings are less stable than these paired ratios. Across all 96
cases, the median difference in wall time between the two runs is about 13%
of their average, and 56 cases differ by more than 10%. Also, a single caller
in the four-thread process is much slower than the same operation in a
separate one-thread process. For example, at 32 KiB per vector, InnerBLAS
Float32 `dot` takes
758–852 ns in the four-thread processes, versus 466 ns in the
[one-thread check](single_check.csv); Accelerate takes 448–512 ns versus
296 ns. The one-thread check closely repeats the previous
[M1 single-caller measurements](../m1_dot_axpy_20261004/REPORT.md). macOS
does not pin the Julia workers to performance cores, and this benchmark does
not record their core placement or clock frequency. The results show a
shrinking Accelerate lead under these concurrent runs; they do not establish
that Accelerate uses AMX or that a shared matrix unit caused the change.

The benchmark initially estimated aggregate bandwidth from mean worker time,
which omits slow workers and start skew. The committed [summarizer](summarize.py)
instead uses each round's measured wall span. The script also chooses a batch
length from the faster variant to aim for a 2 ms batch. Both
corrected runs contain 96 cases × 15 rounds, with zero reported Julia
allocations. [Power readings](power_start.txt) at the start and
[end](power_end.txt) show AC power; [power settings](power_settings.txt) show
`lowpowermode 0`.

These runs predate the scheduling QoS request that the script makes on
each caller's thread. The [QoS M1 run](../m1_concurrent_callers_qos_20261005/REPORT.md)
records its effects. QoS can change scheduling priority and core placement,
so the ratios above describe only the original run conditions.

From a checkout at `0a51fbc`, run these commands at the repository root to
reproduce the recorded four-thread comparison:

```sh
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_a.csv
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_b.csv
python3 doc/measurements/m1_concurrent_callers_20261005/summarize.py \
    run_a.csv run_b.csv > summary.csv
```
