# ComplexF64 dotc on Apple M1

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


## Decision

Keep the machine-independent default `Vectorized{8,1}`. Increasing U to 2
regresses the M1 by about 12–14% at 512–20,000 elements, and by 16–30% at
8–100 elements. A second run with alternating configuration order confirms
the regression. This does not satisfy the plan's requirement that a global
revision lose little on other machines.

The AVX-512 measurements in the sibling record support explicit
`Vectorized{8,2}()` there. A future tuned profile can expose that choice.
No kernel, default parameter, or result association was changed here.

## Method and limitations

Source commit: `f4b7052`. Apple M1, 8 GiB, Julia 1.12.7, native code target,
one Julia thread and one BLAS thread. The original committed `sweep.jl`
was run unchanged in `innerblas` mode. All 252 rows are in `innerblas.csv`.
The script takes the minimum over five rounds and compares outputs against
its reference outside timing. It completed without an error.

The machine was on AC power with Low Power Mode enabled. CPU affinity was
not set. The desktop was active: an observed Chrome renderer used about
30% CPU and WindowServer about 26%; the benchmark Julia process used about
99%. Observed load averages were 2.85, 2.25 and 2.32. Only one Julia
measurement process ran at a time. These conditions differ from the pinned,
idle Skylake run, so absolute times should not be compared across machines.

`repeat.jl` is a focused adaptation of the sweep with W=8 and U=1/2/4.
It retains six rounds separately and reverses configuration order on even
rounds. Its 324 rows are in `repeat.csv`. Ratios below pair U=2 with U=1 in
the same round; the reported repeat ratio is their median. The large aligned
case is noisy, so it is not the basis of the default decision. The smaller
cases show a persistent regression despite changing measurement order.

These are focused measurements, not the full calibrated level 1/2 profile
evaluation specified in section 3.10. Tests were not run, as requested.

## U=2 versus U=1, both W=8

Time ratios greater than 1 mean U=2 is slower. Aligned means a 64-byte
boundary; offset means 16 bytes after that boundary. Sizes are element
counts. Working-set size is 32n bytes for the two input vectors.

| n | Sweep aligned | Sweep offset | Repeat aligned | Repeat offset |
| ---: | ---: | ---: | ---: | ---: |
| 8 | 1.301 | 1.301 | 1.300 | 1.302 |
| 32 | 1.207 | 1.207 | 1.210 | 1.209 |
| 100 | 1.163 | 1.163 | 1.163 | 1.163 |
| 512 | 1.141 | 1.141 | 1.121 | 1.121 |
| 1000 | 1.129 | 1.129 | 1.129 | 1.129 |
| 8192 | 1.133 | 1.133 | 1.129 | 1.129 |
| 20000 | 1.133 | 1.133 | 1.130 | 1.133 |
| 131072 | 1.116 | 1.122 | 1.120 | 1.119 |
| 2097152 | 1.289 | 1.119 | 1.220 | 1.120 |

The full grid and the repeat's ratio ranges are in `tables.md`, generated
by `summarize.jl` using only the standard library. Unlike the original
Skylake summary, this version reads only the M1 record and does not require
OpenBLAS, MKL or Haswell timing files.

## Generated code confirms spills

`loops.jl` adapts the supplied loop inspector to AArch64 shuffle mnemonics
and saves the assembly and LLVM IR in `assembly/`. It selects the innermost
loop with the most vector FMAs, as the original inspector does. Counts are
static instructions per loop iteration, not dynamic hardware counters.

| W | U | Instructions | Vector FMAs | Direct stack accesses |
| ---: | ---: | ---: | ---: | ---: |
| 8 | 1 | 40 | 16 | 0 |
| 8 | 2 | 105 | 32 | 6 |
| 8 | 4 | 184 | 64 | 39 |
| 8 | 6 | 314 | 96 | 86 |
| 4 | 2 | 40 | 16 | 0 |
| 4 | 4 | 72 | 32 | 0 |

For W=8/U=2, the main loop contains two `ldp` instructions reloading
vectors from the stack and four `str` instructions spilling vectors back.
It also has an `st1`/`ld1` spill/reload pair through registers copied from
`sp`; the inspector's direct-address pattern misses these two accesses.
Thus this loop has eight stack memory instructions in total, six counted
by the heuristic. Other configurations' counts are also heuristic.
This is inside the repeated body, not just register saves in the function
prologue. The source comment about M1 spills with two complex accumulators
is confirmed for this compiler and code target. There are no separately
counted shuffle instructions in these main loops; deinterleaving loads
perform that work. The shuffle count therefore does not imply that layout
conversion is free.

Narrower widths can help on this M1: the original sweep's best configuration
at 512 elements is W=4/U=2, and at 1,000–20,000 it is W=4/U=4. The supplied
Skylake record shows the opposite width preference. Neither finding supports
a narrower global default. An interleaved dot prototype remains separate
future work because it changes the accumulation structure and error depth.

## Reproduce

Run from the repository root, one process at a time:

```sh
julia --startup-file=no --project=bench -t 1 doc/measurements/zdot_tuning_skylake-avx512_20261001/sweep.jl innerblas > doc/measurements/zdot_tuning_m1_20261001/innerblas.csv
julia --startup-file=no --project=bench -t 1 doc/measurements/zdot_tuning_m1_20261001/repeat.jl innerblas > doc/measurements/zdot_tuning_m1_20261001/repeat.csv
julia --startup-file=no --project=bench -t 1 doc/measurements/zdot_tuning_m1_20261001/loops.jl > doc/measurements/zdot_tuning_m1_20261001/loops.csv
julia --startup-file=no doc/measurements/zdot_tuning_m1_20261001/summarize.jl > doc/measurements/zdot_tuning_m1_20261001/tables.md
```

`sweep_metadata.toml` records the environment and commands. `metadata.jl`
captures software versions; its manually recorded power and load fields
describe this run and must be updated for a new measurement session.
