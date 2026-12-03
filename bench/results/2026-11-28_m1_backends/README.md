# Apple M1 library validation and Cholesky panel checks

These measurements used InnerBLAS revision `3bf6f02`, Julia 1.13.0, the arm64 benchmark manifest, and one library thread.

## Float64 BLIS GEMM

With BLISBLAS 0.2.0 and blis_jll 2.0.0+2, six of the 48 quick GEMM cases failed their numerical checks. Each failure used a transposed left operand and a normal right operand. The harness verified library forwarding and thread count. Calibration drift was 6.39%. This run supplies no throughput comparison. [Harness record](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_backends/blis-gemm-smoke.toml.gz)

A separate Julia process called `LinearAlgebra.BLAS.gemm!` directly on small integer-valued Float64 inputs. A scalar integer loop supplied an exact result for every output entry. BLIS failed both beta values (0 and 1) for TN at 7×7×7, 64×64×64 and 256×4×4 (m×n×k). The other 34 cases agreed exactly, including TN at 96×96×96 and 32×32×256. OpenBLAS passed all 40 cases in its own process. Both input operands retained their original values. These observations localize the failure to the tested BLIS configuration. The responsible library implementation is unresolved. [BLIS results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_backends/exact-blis.csv) · [OpenBLAS results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_backends/exact-openblas.csv)

From the repository root, set `BLIS_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1` and `OMP_NUM_THREADS=1`. Run `julia --project=bench bench/results/2026-11-28_m1_backends/library-check.jl blis` and repeat with `openblas` in a new process. The final columns give the number of unequal entries, the first differing linear index, its two values and input preservation. Incorrect values can vary across processes. [Exact comparison](library-check.jl)

## BFloat16 and AOCL

The BFloat16s package loaded on the M1. A 2×2 widened Fast GEMM and symmetric product agreed with the Float64 result rounded to BFloat16. AOCL reported its Linux x86-64 platform restriction. Run the smoke script from the repository root with `julia --project=bench`. [Smoke checks](backend-smoke.jl)

## Dense Cholesky panel widths

Both sessions used one caller, matched the default factor bit for bit, and allocated zero bytes in every measured call. The table gives four-column panel time divided by default time. Each cell is the geometric mean of the ratios in three passes.

| Storage and triangle | Order 31 | Order 64 | Order 512 | Calibration drift |
|---|---:|---:|---:|---:|
| ComplexF32 upper | 0.840 | 0.840 | 0.997 | 4.39% |
| Float64 lower | 0.643 | 0.950 | 1.003 | 4.25% |

Reproduce with `julia -t1 --project=bench bench/cholesky_panels.jl ComplexF32 U full` and repeat with `Float64 L full`. At order 512 the observed times differed by less than 0.4%, well within the session drift. [ComplexF32 record](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_backends/cholesky-ComplexF32-U.toml.gz) · [Float64 record](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_backends/cholesky-Float64-L.toml.gz)
