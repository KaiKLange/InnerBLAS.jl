# Composed workload scheduling on Apple M1

`probe.jl` compares the same workload with per-call task launches and with
workers reused across timed rounds. Run from the repository root:

```sh
julia --project=bench --check-bounds=auto -t 4 doc/measurements/composed_scheduling_apple-m1_20261013/probe.jl
```

The workload uses chunks of 256 rows, four columns, Float64 and ComplexF32,
and 1,024 or 16,384 rows. Each setting has 51 samples after warm-up. The
persistent-worker timing includes phase barriers and fixed-order reductions;
worker creation is outside it. Twelve cases check the final scalar results
and output vectors against a one-caller call, with identical bits.

Selected medians in microseconds from `results.toml` (Julia 1.13.0):

| Type | Rows | Callers | Per-call launches | Persistent workers |
|---|---:|---:|---:|---:|
| Float64 | 1,024 | 2 | 96.42 | 1.08 |
| Float64 | 1,024 | 4 | 107.12 | 1.12 |
| Float64 | 16,384 | 4 | 102.42 | 9.08 |
| ComplexF32 | 1,024 | 4 | 99.54 | 1.33 |
| ComplexF32 | 16,384 | 4 | 100.96 | 11.42 |

The one-caller medians differ by about 1–6% at 16,384 rows. The scheduling
change is aimed at the multi-caller overhead. A separate two-phase probe with
only disjoint integer updates exposes task-launch cost; its time is **not**
subtracted from workload timings. Allocated bytes in this diagnostic include
orchestration and result handling and are not kernel allocation guarantees.

This is a short scheduling experiment on a shared machine, not a backend
ranking or a sustained-throughput calibration. Runs are sequential, without
core affinity or thermal control. Load averages and source hashes are in the
record. Repeat with controlled placement before interpreting smaller timing
differences or inferring scaling to other CPUs. Full harness records identify
persistent timing as `composed-rounds` and keep it separate from per-call
launch timings.
