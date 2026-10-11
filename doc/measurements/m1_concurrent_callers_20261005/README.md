# Concurrent callers of dot and axpy!, Apple M1 (script)

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


`concurrent.jl` measures whether Accelerate's lead over InnerBLAS for
in-cache Float32 `dot` and real `axpy!` on an M1
(`doc/measurements/m1_dot_axpy_20261004`) holds when 2 and 4 threads call at
once. Shared compute units, caches, memory bandwidth, and macOS scheduling
can all change the ratio.

Each caller has its own vectors on its own Julia thread. In every round each
variant restores its output, passes a barrier, and times a batch of calls on
every caller at once. `summarize.py` reports the median mean worker time and
the median wall span from the first worker's start to the last one's finish.
It uses the wall span for aggregate useful-byte throughput and checks that
each input has every expected round and no reported Julia allocation.

Run from the repository root on the M1, twice, then summarize both runs:

```sh
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_a.csv
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_b.csv
python3 doc/measurements/m1_concurrent_callers_20261005/summarize.py run_a.csv run_b.csv
```

macOS does not pin threads to cores. Each caller requests user-interactive
scheduling QoS (`pthread_set_qos_class_self_np`) before timing. The request
changes scheduling priority and may affect core placement; `qos=` in the run
metadata records the requested class. The [QoS M1 run](../m1_concurrent_callers_qos_20261005/REPORT.md)
compares it with a current one-thread baseline. The report of a run should
state the power mode and whether other work was running. On another system
the script compares with OpenBLAS through `LinearAlgebra.BLAS`, which checks
the script but not the question.

The [M1 report](REPORT.md) records two four-thread runs, a separate one-thread
check, the power state, and the limits of the comparison. Raw results and the
combined summary are beside this script.
