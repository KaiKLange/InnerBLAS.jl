# Xeon kernel and caller measurements

## Scope

Source identifiers: cbcb1c3 and the source identities in the accompanying records. Measurements describe those sources and their
recorded settings, not the current branch. See the [measurement guide](../README.md)
and [implementation guide](../../implementation_plan.md) for current contracts
and the interpretation of these records.

This directory contains vector and matrix–vector timings, alignment experiments, concurrent callers, and mixed-size workloads. Current GEMV includes register-blocked and column-streaming paths; reduction realignment and IAMAX selection follow explicit kernel rules. The raw records specify which implementation each comparison measures. Use the current guide for API and algorithm status.

## Method and limits

Julia 1.13.0, package-image target skylake-avx512, source cbcb1c3. OpenBLAS and MKL run in separate processes at one BLAS thread, pinned to an idle core. Kernel times are minimum Chairmarks samples. Concurrent results use the slowest caller of the best of five rounds, reported as microseconds per call per caller and total useful bandwidth.

## Recorded tables

Consult the raw records for dimensions, scalar kinds, and individual rounds.

Level 1 time ratios, InnerBLAS/library. L1, L2, L3, and memory use 1,000, 50,000, 500,000, and 8 million Float64 elements, respectively, or half those counts for ComplexF64.

| kernel | type | L1 vs OpenBLAS | L1 vs MKL | L2 vs OpenBLAS | L2 vs MKL | L3 vs MKL | memory vs MKL |
|---|---|---|---|---|---|---|---|
| dot | Float64 | 0.82 | 0.81 | 0.95 | 1.38 | 1.00 | 1.01 |
| axpy! | Float64 | 1.02 | 1.01 | 0.97 | 1.23 | 1.01 | 1.01 |
| nrm2 | Float64 | 0.31 | 0.29 | 0.26 | 0.29 | 1.00 | 0.98 |
| asum | Float64 | 0.75 | 0.98 | 1.04 | 0.99 | 1.00 | 1.04 |
| iamax | Float64 | 0.47 | 1.00 | 0.34 | 1.27 | 1.00 | 1.04 |
| scal! | Float64 | 0.70 | 1.01 | 1.00 | 1.00 | 1.00 | 1.01 |
| copy! | Float64 | 0.33 | 0.97 | 0.84 | 1.22 | 1.01 | 0.70 |
| dotc | ComplexF64 | 1.15 | 1.80 | 0.74 | 1.16 | 1.00 | 1.02 |
| axpy! | ComplexF64 | 0.52 | 0.91 | 0.72 | 0.92 | 1.00 | 1.04 |
| nrm2 | ComplexF64 | 0.43 | 0.41 | 0.36 | 0.40 | 0.99 | 0.99 |
| asum | ComplexF64 | 1.00 | 1.03 | 0.96 | 0.97 | 0.99 | 1.12 |
| iamax | ComplexF64 | 0.36 | 0.68 | 0.23 | 1.35 | 0.99 | 1.17 |
| dot | Float32 | 0.80 | 0.80 | 0.95 | 0.96 | 1.00 | 1.00 |
| dotc | ComplexF32 | 0.93 | 1.37 | 0.83 | 1.39 | 1.01 | 1.05 |

GEMV reference and prototype, in microseconds per call; the last columns give reference/prototype ratios. The prototype uses R=8, C=4, U=2.

| m × n | ref N | OpenBLAS N | MKL N | proto N | ref T | OpenBLAS T | MKL T | proto T | ref/proto N | ref/proto T |
|---|---|---|---|---|---|---|---|---|---|---|
| 16 × 16 | 0.145 | 0.082 | 0.075 | 0.019 | 0.153 | 0.094 | 0.073 | 0.041 | 7.6 | 3.7 |
| 64 × 16 | 0.563 | 0.115 | | 0.029 | 0.715 | 0.144 | | 0.066 | 19 | 11 |
| 64 × 64 | 2.89 | 0.367 | 0.280 | 0.330 | 2.82 | 0.460 | 0.258 | 0.423 | 8.8 | 6.7 |
| 256 × 256 | 65.8 | 4.73 | 3.73 | 3.51 | 64.0 | 6.45 | 3.82 | 3.80 | 19 | 17 |
| 1024 × 1024 | 2879 | 308 | 312 | 305 | 1116 | 306 | 311 | 305 | 9.4 | 3.7 |
| 4096 × 4096 | 214037 | 9026 | 8866 | 18283 | 20481 | 9274 | 9444 | 8509 | 12 | 2.4 |
| 16384 × 8 | 76.1 | 23.4 | 24.7 | 20.9 | 142 | 25.5 | 23.1 | 23.0 | 3.6 | 6.2 |
| 262144 × 8 | 1491 | 1090 | 986 | 983 | 2502 | 996 | 876 | 989 | 1.5 | 2.5 |
| 8 × 16384 | 191 | 28.8 | 29.1 | 24.5 | 62.4 | 39.2 | 26.3 | 40.0 | 7.8 | 1.6 |
| 8 × 262144 | 7211 | 968 | 940 | 893 | 1627 | 1165 | 1022 | 1107 | 8.1 | 1.5 |

Realigned Float64 reductions, in useful GB/s. Operands are offset by one and three elements from a 64-byte boundary.

| n | asum aligned | asum misaligned | asum realigned | dot aligned | dot misaligned | dot realigned |
|---|---|---|---|---|---|---|
| 1000 | 142 | 133 | 108 | 318 | 202 | 202 |
| 8192 | 161 | 84 | 114 | 170 | 93 | 163 |
| 32768 | 166 | 84 | 117 | 159 | 88 | 162 |
| 65536 | 163 | 83 | 116 | 74 | 61 | 73 |
| 100000 | 100 | 69 | 84 | 32 | 32 | 32 |

IAMAX floating-point and integer search keys, in nanoseconds or microseconds per call as marked, with their throughput ratio.

| type | n | floating-point keys | integer keys | gain |
|---|---|---|---|---|
| Float64 | 1000 | 90.8 ns | 78.6 ns | 1.16 |
| Float64 | 16384 | 1219 ns | 931 ns | 1.31 |
| Float64 | 65536 | 4840 ns | 3699 ns | 1.31 |
| Float64 | 1000000 | 293 µs | 295 µs | 1.0 |
| ComplexF64 | 16384 | 2836 ns | 2544 ns | 1.11 |
| ComplexF64 | 65536 | 17180 ns | 16061 ns | 1.07 |

Concurrent GEMV, in microseconds per call per caller and total useful bandwidth. Every caller has separate arrays and workspace; the statistic is the slowest caller in the best of five rounds.

| Float64, β = -1.3 | 1 caller | 8 callers | 16 callers |
|---|---|---|---|
| InnerBLAS 1024², columns from 16 MiB (blocks here) | 318 | 2248 (29.9 GB/s) | 2726 (49.4 GB/s) |
| InnerBLAS 1024², columns from 1 MiB | 329 | 1341 (50.2 GB/s) | 2001 (67.3 GB/s) |
| OpenBLAS 1024² | 327 | 1310 (51.4 GB/s) | 2166 (62.2 GB/s) |
| MKL 1024² | 333 | 1317 (51.1 GB/s) | 1969 (68.4 GB/s) |
| InnerBLAS 4096² | 9547 | 17155 (62.6 GB/s) | 35251 (61.0 GB/s) |
| OpenBLAS 4096² | 10308 | 17646 (60.9 GB/s) | 36046 (59.6 GB/s) |
| MKL 4096² | 8966 | 17006 (63.2 GB/s) | 35705 (60.2 GB/s) |

Level 2 at source e50ca0c: geometric means of InnerBLAS/library time ratios by workload class.

| callers | library | L1 | L2 | L3 | latency | memory |
|---|---|---|---|---|---|---|
| 1 | OpenBLAS | 0.645 | 0.595 | 1.09 | 0.503 | 0.998 |
| 1 | MKL | 1.04 | 0.945 | 1.11 | 0.663 | 0.997 |
| 8 | OpenBLAS | 0.526 | 0.531 | 0.656 | 0.447 | 1.07 |
| 8 | MKL | 0.977 | 0.969 | 0.96 | 0.563 | 1.09 |

Mixed GEMV loops: 200 matrices with 1–2,500 rows and columns per thread, about 1 GB per thread. Times are milliseconds for the slowest thread in the best of five rounds.

| threads | InnerBLAS | OpenBLAS | MKL |
|---|---|---|---|
| 1 | 68.1 ms | 70.4 | 66.0 |
| 2 | 71.8 | 73.5 | 69.3 |
| 4 | 79.5 | 81.3 | 78.2 |
| 8 | 119.2 | 120.6 | 115.2 |
| 16 | 251.0 | 256.2 | 251.1 |

Mixed small GEMV loops: 4,000 matrices with 1–256 rows and columns per thread, about 260 MB per thread. Times are milliseconds.

| threads | InnerBLAS | Streaming(0) | OpenBLAS | MKL |
|---|---|---|---|---|
| 1 | 23.8 ms | 21.3 | 21.0 | 20.5 |
| 2 | 25.7 | 23.0 | 23.2 | 21.9 |
| 4 | 28.6 | 26.2 | 25.7 | 24.2 |
| 8 | 38.3 | 35.7 | 35.9 | 35.6 |
| 16 | 77.6 | 73.7 | 73.1 | 72.0 |

Cache-resident GEMV loops: 40 small matrices per thread, about 2.6 MB, repeated 100 times. Times are milliseconds.

| threads | InnerBLAS | Streaming(0) | OpenBLAS | MKL |
|---|---|---|---|---|
| 1 | 11.9 ms | 11.5 | 11.8 | 11.6 |
| 2 | 12.2 | 11.8 | 12.1 | 11.9 |
| 4 | 13.7 | 14.9 | 13.2 | 12.7 |
| 8 | 20.6 | 20.1 | 20.2 | 19.2 |
| 16 | 61.6 | 54.7 | 59.1 | 58.6 |

Individual cache-resident GEMV shapes, in nanoseconds per call.

| | 200×1 | 200×3 | 200×8 | 37×37 | 128×64 | 256×256 | 9×256 | 256×16 |
|---|---|---|---|---|---|---|---|---|
| InnerBLAS | 43 | 51 | 68 | 116 | 421 | 3796 | 571 | 149 |
| OpenBLAS | 107 | 144 | 152 | 214 | 668 | 4773 | 696 | 358 |
| MKL | 68 | 80 | 123 | 155 | 535 | 3255 | 463 | 258 |

Narrow GEMV, in cycles per column at 3.7 GHz.

| rows × columns | InnerBLAS | OpenBLAS | MKL |
|---|---|---|---|
| 1 × 256 | 4.00 | 2.19 | 6.15 |
| 4 × 256 | 4.01 | 5.39 | 6.42 |
| 8 × 256 | 4.09 | 5.93 | 6.61 |
| 9 × 256 | 8.09 | 9.77 | 6.36 |
| 16 × 256 | 4.24 | 7.77 | 6.95 |
| 8 × 4096 | 4.02 | 4.70 | 5.77 |
| 9 × 4096 | 8.53 | 8.97 | 6.16 |
| 32 × 4096 | 16.87 | 21.33 | 18.30 |

## Reproduction and data

Run measurement scripts sequentially from the repository root, using the
recorded Julia version and source snapshots. Read each script’s header for
arguments and output paths; a rerun can overwrite its output files. Reproducing
a source comparison requires the recorded revisions, not just running both
variants against the current package.

Scripts: [bench_backends.jl](bench_backends.jl), [gemv_callers.jl](gemv_callers.jl), [gemv_cols.jl](gemv_cols.jl), [gemv_complex_sweep.jl](gemv_complex_sweep.jl), [gemv_pf2.jl](gemv_pf2.jl), [gemv_pkg_bench.jl](gemv_pkg_bench.jl), [gemv_proto.jl](gemv_proto.jl), [gemv_proto_bench.jl](gemv_proto_bench.jl), [gemv_small.jl](gemv_small.jl), [gemv_small_cols.jl](gemv_small_cols.jl), [hw_iamax.jl](hw_iamax.jl), [hw_realigned.jl](hw_realigned.jl), [iamax_int.jl](iamax_int.jl), [iamax_u.jl](iamax_u.jl), [l2_mkl.jl](l2_mkl.jl), [l2_sweep.jl](l2_sweep.jl), [mixed_cache.jl](mixed_cache.jl), [mixed_cache_stream.jl](mixed_cache_stream.jl), [mixed_small.jl](mixed_small.jl), [mixed_small_stream.jl](mixed_small_stream.jl), [mixed_threads.jl](mixed_threads.jl), [narrow.jl](narrow.jl), [prefetch_dot2.jl](prefetch_dot2.jl), [realign_check.jl](realign_check.jl), [realign_proto.jl](realign_proto.jl), [shapes_cache.jl](shapes_cache.jl), [short_check.jl](short_check.jl), [tall_forms.jl](tall_forms.jl).

Data and metadata: .
