# Dot and axpy! cache behavior on Apple M1

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


The source tree was `8fe82ca156ef848f87d18d1110aeb3ba97fbfbbc`, which
includes the masked GEMM edge change `15b6179`. This run addresses the
remaining in-cache `dot` and `axpy!` questions. The short result is that the
current InnerBLAS kernels nearly match the bandwidth measured by the harness's
SIMD stream loops in L2. Trying other vector widths and unrolls gives small
gains and does not approach Accelerate's Float32 dot or real axpy! speed.

## Machine and method

An Apple M1 ran Julia 1.12.7 with one Julia thread, one BLAS thread, and
`VECLIB_MAXIMUM_THREADS=1`. The machine was on [AC power](power_source.txt) with
[Low Power Mode off](power.txt). macOS reported a 128 KiB L1 data cache and a
12 MiB L2 shared by four cores. The full [calibration](calibration_apple-m1_20261004_none_c1_9aab2373.toml)
measured, for one caller, 148.6 GB/s for an L1 read stream and 198.0 GB/s for
an L1 update stream. The corresponding L2 rates were 86.9 and 105.2 GB/s.
The update stream reads two vectors and writes one, as `axpy!` does. The read
stream reads one vector; its useful-byte rate is a reference for the loads of
`dot`, not a physical bandwidth ceiling.

Two full [parameter](defaults_apple-m1_20261004_innerblas_c1_7b8450f7.toml)
[sweeps](defaults_apple-m1_20261004_innerblas_c1_c21adf42.toml) tested 16,
32, 64, and 128-byte vectors and unrolls 1, 2, 4, and 8. Each sweep timed 768
cases: Float32 and Float64 `dot` and `axpy!`, four short lengths, quarter-L1
and quarter-L2 lengths, and two alignment offsets. The harness marked both
runs disturbed because memory-stream calibration fell by 8.2% and 10.0%,
respectively. L1 and L2 read/update calibration changed by less than 3%, and
the in-cache candidate rankings were stable across the two runs. These sweeps
are evidence for relative in-cache choices, not clean full-system records.

The focused [script](exact.jl) compared public InnerBLAS defaults, two explicit
`Vectorized{W,U}` choices selected from the sweep, and direct Accelerate
ILP64 CBLAS calls. The variants of each case used the same contiguous arrays.
The deterministic normal inputs were checked for correctness before timing.
Each of two processes took nine passes in alternating variant order, with a
common repetition count targeting about 8 ms per batch. Inputs were warm;
`axpy!` reset its output outside each batch and then updated it repeatedly.
The pre-timing allocation probe reported zero Julia allocations for every
variant. [Run A](run_a.csv), [run B](run_b.csv), and the generated
[summary](summary.csv) give every pass and median. A size below is **per
vector**, so `dot` and `axpy!` operate on two vectors of that size.

## Results

The table is InnerBLAS default time divided by Accelerate time. Values above
one favor Accelerate. Each range contains the median of nine passes from each
of the two processes.

| Operation | 32 KiB | 1 MiB | 2 MiB | 4 MiB |
|---|---:|---:|---:|---:|
| Float32 `dot` | 1.56–1.60× | 3.43–3.47× | 3.54–3.56× | 1.60–2.34× |
| Float64 `dot` | 0.74× | 0.99× | 0.99× | 0.96–0.98× |
| Float32 `axpy!` | 1.17–1.18× | 2.23–2.25× | 2.24–2.29× | 1.64–1.93× |
| Float64 `axpy!` | 1.13–1.18× | 2.27–2.28× | 2.31× | 1.34–1.72× |

At 2 MiB per vector, the useful-byte rates in GB/s were:

| Operation | InnerBLAS | Accelerate |
|---|---:|---:|
| Float32 `dot` | 80.5–81.1 | 286.8–287.6 |
| Float64 `dot` | 80.8–81.9 | 79.7–80.8 |
| Float32 `axpy!` | 102.2–104.8 | 229.3–239.7 |
| Float64 `axpy!` | 103.3–103.8 | 238.2–240.0 |

For `dot`, useful bytes are the two input vectors. For `axpy!`, they are the
two reads and one write. InnerBLAS reaches about 93% of the calibrated L2
read-stream rate for either dot type and about 98–100% of the calibrated L2
update-stream rate for either axpy type. The calibration uses a particular
SIMD loop, so these fractions do not prove a hardware limit. They do show
that another width or unroll of the current loops is unlikely to account for
Accelerate's large gaps. The best explicit choice in the focused 1–2 MiB cases
saved at most about 2% over the default. The full sweeps likewise found about
2% at quarter-L1 and roughly 1% at quarter-L2. The package's default choices
must be machine independent; these M1-only gains do not justify changing them.

Native code inspection on this M1 found no scalar fallback or stack spills in
the ordinary Float32 loops. The default dot loop processes 64 elements with
16 paired vector loads and 16 vector FMAs. The default axpy! loop processes
32 elements with eight paired vector loads, eight vector FMAs, and four paired
vector stores. The benchmark's arrays were 64-byte aligned and took these
ordinary paths. This rules out an obvious missed vectorization in those loops.

At 4 MiB per vector, timings vary more. The source, output, and output-reset
copy of an `axpy!` case together occupy 12 MiB, the reported L2 capacity. The
1 and 2 MiB cases show the cache gap without that capacity boundary. Even at
4 MiB, changing the tested InnerBLAS parameters did not consistently close
the gap.

Accelerate may use a separate hardware path for these calls. A [published AMX
study](https://commit.csail.mit.edu/papers/2025/Jonathan_Zhou_SB_Thesis.pdf)
found AMX instructions in Accelerate's `vDSP_dotpr`, but this benchmark calls
CBLAS `sdot`, `saxpy`, and `daxpy`. It did not trace those entry points, so AMX
use here remains an inference. The measured rate above the harness's SIMD
calibration is evidence of a different implementation, not proof of which
instructions run. No GPU API was used by the benchmark.

## Reproduce

From the repository root, with Julia dependencies already instantiated:

```sh
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t1 \
    bench/calibrate.jl --out=doc/measurements/m1_dot_axpy_20261004
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t1 \
    bench/sweep_defaults.jl run '--kernels=dot,axpy!' \
    --eltypes=Float32,Float64 --out=doc/measurements/m1_dot_axpy_20261004
VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t1 \
    doc/measurements/m1_dot_axpy_20261004/exact.jl > run.csv
python3 doc/measurements/m1_dot_axpy_20261004/summarize.py > \
    doc/measurements/m1_dot_axpy_20261004/summary.csv
```

Run the focused command twice and put its output in `run_a.csv` and
`run_b.csv` in this directory before regenerating `summary.csv`. The
calibration and sweep require the normal macOS system queries for cache sizes
and power mode. Here, `JULIA_DEPOT_PATH` pointed to a temporary writable depot
followed by the installed depot to let Julia write precompile files.
