# Concurrent callers of dot and axpy!, Apple M1 (script)

`concurrent.jl` measures whether Accelerate's lead over InnerBLAS for
in-cache Float32 `dot` and real `axpy!` on an M1
(`doc/measurements/m1_dot_axpy_20261004`) holds when 2 and 4 threads call at
once, as the threaded callers of InnerBLAS do. If the lead comes from a unit
that the cores of a cluster share, it would shrink as callers are added.

Each caller has its own vectors on its own Julia thread. In every round each
variant restores its output, passes a barrier, and times a batch of calls on
every caller at once. `summarize.py` reports the median time per call, the
useful-byte rate per caller and for all callers, InnerBLAS time over
Accelerate time, and each variant's time relative to one caller.

Run from the repository root on the M1, twice, then summarize both runs:

```sh
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_a.csv
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
    doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run_b.csv
python3 doc/measurements/m1_concurrent_callers_20261005/summarize.py run_a.csv run_b.csv
```

macOS does not pin threads to cores, so with 4 callers a thread can run on an
efficiency core; the report of a run should state the power mode and whether
other work was running. On another system the script compares with OpenBLAS
through `LinearAlgebra.BLAS`, which checks the script but not the question.

Status: no M1 run yet.
