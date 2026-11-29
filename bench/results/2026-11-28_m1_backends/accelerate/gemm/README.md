# Single-caller GEMM on Apple Accelerate, OpenBLAS and InnerBLAS

Each session compared the three public products on identical seeded inputs.
The Julia probe called the native ILP64 Accelerate GEMM symbol for each
element type. Julia's reference BLAS continued to use one OpenBLAS thread.
The table gives the median of per-shape and flag time ratios across cases
in each qualified session. A ratio below one means the backend took less
time than InnerBLAS Fast. Each case has equal weight. An empty ratio marks
a session that exceeded the 5% calibration limit.

| Type | Layout | Drift | Cases | Accelerate/Fast | OpenBLAS/Fast |
|---|---|---:|---:|---:|---:|
| Float32 | dense | 7.66% | 10 | — | — |
| Float32 | padded | 4.68% | 10 | 0.209 | 0.967 |
| Float64 | dense | 3.89% | 10 | 0.271 | 0.917 |
| Float64 | padded | 1.90% | 10 | 0.256 | 0.903 |
| ComplexF32 | dense | 0.95% | 15 | 0.659 | 1.090 |
| ComplexF32 | padded | 0.88% | 15 | 0.582 | 1.086 |
| ComplexF64 | dense | 2.46% | 15 | 0.587 | 1.154 |
| ComplexF64 | padded | 12.91% | 15 | — | — |

The five shapes were 31×31×31, 64×64×64, 129×33×79, 255×17×129 and
128×128×128. Each ran with NN and TN, plus CC for complex storage. Padded
operands have a nonzero row offset and three extra rows in their underlying
leading dimension. For each case, the published ratio is the geometric mean
of three matched median-time ratios. Every run retained the results from
all three passes and the allocation and numerical checks.

## CPU participation

The process started with `VECLIB_MAXIMUM_THREADS=1`. Before timing the
grid, each session separately exercised every measured flag pair at square
orders 512 and 1024. It compared the result with one-thread OpenBLAS,
verified a warmed Accelerate call allocated zero bytes, and recorded
process and caller CPU clocks for three half-second windows per case.
Every window met the predeclared limit of 1% extra process CPU time.
This checks CPU work in those windows. The clocks do not measure work by
an accelerator, and OpenBLAS and Accelerate can use different hardware
on the same host. [Isolated C symbol and CPU measurements](../README.md)

## Reproduction

Use native Julia 1.13.0 and the benchmark environment from the revision
recorded in `sessions.json`. From the repository root, create a diagnostics
directory and run one session at a time. Substitute `padded` or one of
the other three BLAS element types to reproduce the other sessions.

```sh
mkdir -p /private/tmp/innerblas-accelerate-checks
VECLIB_MAXIMUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
INNERBLAS_ACCELERATE_DIAGNOSTICS=/private/tmp/innerblas-accelerate-checks \
julia --startup-file=no --compiled-modules=existing --project=bench -t1 \
    bench/results/2026-11-28_m1_backends/accelerate/gemm/accelerate_gemm.jl 1 dense Float64
```

Run `python3 verify.py` here to check the raw hashes, calibration, large-product
CPU-clock checks, fixed source, case coverage and every published timing ratio.
