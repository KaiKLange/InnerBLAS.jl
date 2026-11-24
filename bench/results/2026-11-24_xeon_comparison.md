# Calls without an algorithm against OpenBLAS and MKL on a Xeon W-2145

The times of the InnerBLAS kernels at source `985449a` against OpenBLAS and
MKL at one thread, from the comparison suites of the harness
([harness](../README.md)), and the changes that followed from them.

## Scope and method

The host is a Xeon W-2145 (Skylake-SP, AVX-512, 8 cores) running Linux 6.8
and Julia 1.13.4, governor `performance`. `dev/run_queue.py` ran the
suites `level1_focus`, `level2_focus`, `level3_focus`,
`factorization_extended` and `compositions` with the element types
Float32, Float64, ComplexF32 and ComplexF64, the backends `innerblas`,
`innerblas-fast`, `innerblas-plain`, `innerblas-tuned`,
`innerblas-profile`, `openblas` and `mkl`, two passes in reversed order,
`--seconds=0.03 --rounds=20`, pinned to two CPUs (`--cpus 6,7`). The
tables use the records of one caller.

The machine was not idle: builds and tests of the package ran on its other
cores during the queue. The harness marked the MKL records of half of
`level1_focus` and of all of `compositions`, and the OpenBLAS records of
half of `compositions`, as disturbed and excludes their pairs, so those
cells are empty. The other ratios carry the same qualification; a ratio
within 10% of one is not a finding. `level3_focus` reached the time limit
of the queue after the records of one caller, and `compositions` during
the records of two callers. The `factorization` suite of 6,894 cases takes
three hours for one backend; it ran separately, with three backends
(section "Factorization suite").

Each cell is the range over the element types of the group of the
geometric mean, over the cases that the model places at a holding level,
of the time of InnerBLAS over that of the library; below 1, InnerBLAS is
faster. "plain" is a call without an algorithm and without a workspace
(`innerblas-plain`); "tuned" is `Fast(tuned_profile(T))`, the profile
measured on the host (`innerblas-tuned`). The reports of `bench/report.jl`
for the six suites, with every case and backend, are in
`2026-11-24_xeon_comparison_reports.tar.gz`.

## Results

### Level 1

| kernel | types | plain/MKL L1 | L2 | L3 | latency | tuned/MKL L3 | plain/OpenBLAS L1 | L2 | L3 | latency |
|---|---|---|---|---|---|---|---|---|---|---|
| `asum` | complex |  |  |  |  |  | 0.18 | 0.57–0.69 | 0.66 | 0.71–0.73 |
| `asum` | real |  |  |  |  |  | 1.02 | 0.48–0.74 |  | 0.57–0.61 |
| `axpby!` | complex |  |  |  |  |  | 0.20–0.22 | 0.19–0.39 | 0.70–0.85 | 0.37–0.43 |
| `axpby!` | real |  |  |  |  |  | 0.23 | 0.19–0.27 | 0.95 | 0.38–0.39 |
| `axpy!` | complex |  |  |  |  |  | 0.52–0.59 | 0.63–0.64 | 0.67–0.96 | 0.46–0.51 |
| `axpy!` | real |  |  |  |  |  | 0.88 | 0.88–0.88 | 0.96 | 0.53–0.57 |
| `copy!` | complex |  |  |  |  |  | 0.51–0.95 | 0.70–0.82 | 0.96–0.97 | 0.72–0.79 |
| `copy!` | real |  |  |  |  |  | 0.93 | 0.79–0.88 | 0.98 | 0.83–0.88 |
| `dot` | real |  |  |  |  |  | 1.17 | 0.75–0.78 | 0.97 | 0.74–0.84 |
| `dotc` | complex |  |  |  |  |  | 0.51–0.58 | 0.55–0.59 | 0.88–0.98 | 0.59–0.65 |
| `dotu` | complex |  |  |  |  |  | 0.51–0.56 | 0.55–0.59 | 0.86–0.98 | 0.53–0.60 |
| `fill!` | complex |  |  |  |  |  | 0.22 | 0.42–0.44 | 0.95 | 0.47–0.52 |
| `fill!` | real |  |  |  |  |  | 0.11 | 0.41 |  | 0.49–0.54 |
| `iamax` | complex |  |  |  |  |  | 0.42 | 0.27–0.35 | 0.95 | 0.67–0.70 |
| `iamax` | real |  |  |  |  |  | 0.30 | 0.28–0.31 |  | 0.73–0.74 |
| `nrm2` | complex |  |  |  |  |  | 0.55 | 0.26–0.35 | 0.92 | 0.66–0.74 |
| `nrm2` | real |  |  |  |  |  | 0.18 | 0.33 |  | 0.78–0.82 |
| `rot!` | complex |  |  |  |  |  | 0.09–0.10 | 0.10–0.19 | 0.35–0.37 | 0.25–0.29 |
| `rot!` | real |  |  |  |  |  | 0.81 | 0.82–0.92 | 0.99 | 0.73–0.76 |
| `scal!` | complex |  |  |  |  |  | 0.61 | 0.74–0.80 | 0.82 | 0.50–0.51 |
| `scal!` | real |  |  |  |  |  | 0.75 | 0.93–0.97 |  | 0.55–0.60 |
| `swap!` | complex |  |  |  |  |  | 0.40–0.51 | 0.72–0.80 | 0.93–0.96 | 0.63–0.65 |
| `swap!` | real |  |  |  |  |  | 0.48 | 0.65–0.71 | 0.96 | 0.65–0.67 |

### Level 2

| kernel | types | plain/MKL L1 | L2 | L3 | latency | tuned/MKL L3 | plain/OpenBLAS L1 | L2 | L3 | latency |
|---|---|---|---|---|---|---|---|---|---|---|
| `gemv!` | complex | 0.69–0.72 | 0.81–0.87 | 1.00 | 0.71 | 1.03 | 0.57–0.67 | 0.79–0.90 | 0.96 | 0.68–0.70 |
| `gemv!` | real | 0.57–0.80 | 0.61–0.98 | 0.99 | 0.47–0.60 | 1.02 | 0.53–0.61 | 0.71–0.76 | 0.97 | 0.45–0.53 |
| `ger!` | complex | 0.59–0.87 | 0.86–1.19 | 0.98–1.01 | 0.33–0.35 | 1.04–1.06 | 0.39–0.57 | 0.67–0.80 | 0.89–0.91 | 0.39–0.46 |
| `ger!` | real | 0.86 | 0.72–1.19 | 1.00 | 0.35–0.43 | 1.04 | 0.96 | 0.76–0.87 | 0.97 | 0.43–0.44 |
| `gerc!` | complex | 0.68–0.87 | 0.85–1.16 | 1.00–1.01 | 0.29–0.32 | 1.03–1.04 | 0.42–0.55 | 0.64–0.79 | 0.91 | 0.35–0.43 |
| `hemv!` | complex | 1.23 | 1.04 | 1.23–1.29 | 0.68–0.74 | 1.01–1.04 | 0.64 | 0.59–0.95 | 0.69–0.87 | 0.63–0.86 |
| `her!` | complex |  | 0.83–1.19 | 1.01–1.05 | 0.38–0.44 | 1.08–1.14 |  | 0.76–0.92 | 0.66–0.80 | 0.52–0.55 |
| `her2!` | complex | 0.54 | 0.52–0.70 | 0.36–0.36 | 0.28–0.31 | 0.40–0.43 | 0.34 | 0.41–0.50 | 0.32 | 0.36–0.38 |
| `symv!` | complex | 0.40 | 0.31–0.36 | 0.26–0.46 | 0.60–0.70 | 0.22–0.38 | 0.61 | 0.58–0.97 | 0.67–0.83 | 0.64–0.84 |
| `symv!` | real |  | 2.06–2.16 | 1.46 | 0.73–0.81 | 1.12 |  | 0.85–0.99 | 1.27 | 0.90–0.93 |
| `syr!` | complex |  | 0.55–0.70 | 0.57–0.66 | 0.46–0.51 | 0.64–0.72 |  | 0.71–0.85 | 0.64–0.80 | 0.53–0.56 |
| `syr!` | real |  | 1.02–1.51 | 0.98 | 0.48–0.52 | 1.06 |  | 1.06–1.31 | 0.91 | 0.53–0.58 |
| `syr2!` | complex | 0.61 | 0.52–0.71 | 0.36–0.36 | 0.30–0.32 | 0.40–0.42 | 0.38 | 0.41–0.49 | 0.32 | 0.38–0.39 |
| `syr2!` | real |  | 0.68–1.05 | 0.32 | 0.36–0.43 | 0.37 |  | 0.69–0.72 | 0.32 | 0.42–0.48 |
| `trmv!` | complex |  | 1.38–1.71 | 1.02–1.27 | 1.32–1.35 | 1.11–1.44 |  | 1.04–1.08 | 0.91–1.01 | 1.05–1.12 |
| `trmv!` | real |  | 1.05–1.21 | 1.06 | 0.97 | 1.17 |  | 0.79–1.13 | 1.03 | 0.89–1.05 |
| `trsv!` | complex |  | 1.31–1.41 | 1.04–1.13 | 1.00–1.06 | 1.12–1.26 |  | 1.15–1.22 | 0.93–1.01 | 1.00–1.03 |
| `trsv!` | real |  | 0.89–1.10 | 0.99 | 0.80–0.81 | 1.10 |  | 0.85–1.07 | 0.97 | 0.83–0.95 |

### Level 3

| kernel | types | plain/MKL L1 | L2 | L3 | latency | tuned/MKL L3 | plain/OpenBLAS L1 | L2 | L3 | latency |
|---|---|---|---|---|---|---|---|---|---|---|
| `gemm!` | complex | 0.89–1.01 | 1.04–1.11 | 0.94–1.09 | 0.36–0.37 | 0.98–1.09 | 0.46–0.50 | 0.60–0.69 | 0.67–0.89 | 0.37–0.41 |
| `gemm!` | real | 0.66–0.66 | 0.89–0.92 | 1.05–1.10 | 0.38 | 1.07 | 0.98–1.00 | 0.88–0.90 | 0.88–0.91 | 0.72–0.82 |
| `gemmt!` | complex |  | 2.13–2.39 | 2.15 |  | 1.08 |  | 0.66–0.71 | 0.25 |  |
| `gemmt!` | real |  | 0.99–1.30 | 1.37–1.40 |  | 1.06–1.12 |  | 0.26–0.35 | 0.11–0.19 |  |
| `geqrf!` | complex | 0.75–0.79 | 1.31–1.37 | 1.64–1.70 |  | 1.00–1.03 | 0.50–0.52 | 0.66–0.79 | 1.13–1.15 |  |
| `geqrf!` | real | 0.48–1.04 | 0.67–1.00 | 0.90–1.07 |  | 0.80–0.90 | 0.38–0.53 | 0.55–0.57 | 0.67–0.84 |  |
| `getrf!` | complex | 0.65–0.69 | 1.12–1.23 | 1.41–1.57 |  | 0.82–0.90 | 0.57–0.62 | 0.76–0.99 | 1.32–1.42 |  |
| `getrf!` | real | 0.53–0.74 | 0.93–1.02 | 0.98–1.03 |  | 0.82–0.87 | 0.59–0.62 | 0.61–0.65 | 0.76–0.86 |  |
| `getrs!` | complex | 1.19–1.99 | 1.43–1.55 | 1.34–1.86 | 0.74 | 1.06–1.19 | 0.45–0.47 | 0.47–0.52 | 0.43–0.96 | 0.47 |
| `getrs!` | real | 1.10–1.23 | 0.94–1.01 | 1.14–1.32 | 0.48–0.54 | 1.03–1.16 | 0.22–0.31 | 0.46–0.46 | 0.76–0.79 | 0.46–0.60 |
| `hemm!` | complex | 2.96 | 2.30–2.54 | 2.26–2.33 |  | 1.09 | 1.74 | 1.61–1.76 | 1.85–1.91 |  |
| `her2k!` | complex |  | 2.02–2.52 | 2.20 |  | 1.10 |  | 1.53–1.65 | 2.05 |  |
| `herk!` | complex | 1.55–1.61 | 2.11–2.12 | 2.14–2.24 |  | 1.10–1.11 | 1.02–1.18 | 1.67–1.70 | 1.83–1.94 |  |
| `potrf!` | complex | 0.32–0.36 | 0.86–0.89 | 1.75–1.80 |  | 0.99–1.03 | 0.48–0.52 | 0.83–0.97 | 1.31–1.34 |  |
| `potrf!` | real | 0.47 | 0.55–0.77 | 0.94–1.02 | 0.23 | 0.76–0.84 | 0.52 | 0.52–0.53 | 0.71–0.81 | 0.47 |
| `potri!` | complex | 0.28–0.33 | 0.98–1.06 | 1.50–1.61 |  | 1.26 | 0.25–0.29 | 0.36–0.51 | 0.89–0.95 |  |
| `potri!` | real | 0.17–0.26 | 0.74–0.85 | 1.11–1.18 |  | 0.95–0.96 | 0.17–0.20 | 0.26–0.34 | 0.68–0.70 |  |
| `potrs!` | complex | 2.00–2.32 | 2.41–2.81 | 2.76–2.80 |  | 1.35–1.40 | 0.59–0.64 | 1.00–1.08 | 1.55–1.60 |  |
| `potrs!` | real | 1.79–1.88 | 2.02–2.04 | 1.68–1.76 |  | 1.31–1.42 | 0.27–0.33 | 0.37–0.45 | 0.52–0.69 |  |
| `symm!` | complex | 2.64 | 2.34–2.48 | 2.29–2.36 |  | 1.09–1.10 | 1.56 | 1.65–1.70 | 1.88–1.93 |  |
| `symm!` | real | 2.04–2.20 | 1.41–1.48 | 1.43 |  | 1.06–1.09 | 1.78–1.84 | 1.00–1.07 | 1.19–1.24 |  |
| `syr2k!` | complex |  | 2.28–2.79 | 2.17 |  | 1.09 |  | 1.63–1.72 | 1.99 |  |
| `syr2k!` | real |  | 1.21–1.43 | 1.38–1.40 |  | 1.07–1.13 |  | 1.00–1.17 | 1.29–1.34 |  |
| `syrk!` | complex | 1.61–1.63 | 2.09–2.15 | 2.16–2.21 |  | 1.09–1.10 | 0.92–1.12 | 1.59–1.64 | 1.80–1.95 |  |
| `syrk!` | real | 0.78–0.84 | 1.36–1.38 | 1.37–1.38 |  | 1.06–1.08 | 0.55–0.57 | 0.99–1.14 | 1.24–1.29 |  |
| `trmm!` | complex | 1.16–1.17 | 1.35–1.37 | 1.70–1.85 |  | 1.39–1.43 | 0.44–0.49 | 0.56–0.62 | 1.07–1.20 |  |
| `trmm!` | real | 1.20–1.38 | 1.26–1.36 | 1.43–1.48 |  | 1.13 | 0.95–0.96 | 0.95–1.02 | 1.31–1.39 |  |
| `trsm!` | complex | 1.56–1.66 | 2.03–2.13 | 2.02–2.20 |  | 1.26–1.37 | 0.38–0.47 | 0.68–0.71 | 1.07–1.25 |  |
| `trsm!` | real | 1.13–1.20 | 1.78–1.80 | 1.48–1.61 |  | 1.18–1.25 | 0.22–0.28 | 0.37 | 0.52–0.68 |  |
| `trtri!` | complex | 0.48–0.57 | 1.01–1.03 | 1.26–1.42 |  | 1.38–1.51 | 0.24–0.27 | 0.23–0.34 | 0.57–0.70 |  |
| `trtri!` | real | 0.28 | 0.77–0.81 | 1.27–1.38 | 0.26 | 0.96–1.01 | 0.18 | 0.15–0.21 | 0.45–0.46 | 0.14 |

### Factorizations and solves

| kernel | types | plain/MKL L1 | L2 | L3 | latency | tuned/MKL L3 | plain/OpenBLAS L1 | L2 | L3 | latency |
|---|---|---|---|---|---|---|---|---|---|---|
| `geqrf!` | complex | 0.81–0.84 | 0.94–1.01 | 1.42–1.43 | 0.64–0.75 | 1.41–1.45 | 0.52–0.57 | 0.67–0.68 | 0.59–0.63 | 0.26–0.29 |
| `geqrf!` | real | 0.83–1.22 | 0.78–1.07 | 1.57 | 0.70–1.01 | 1.58 | 0.48–0.59 | 0.58–0.59 | 0.56 | 0.29–0.33 |
| `getrf!` | complex | 0.73–0.96 | 0.80–0.88 | 1.15–1.31 | 2.03–2.17 | 1.14–1.29 | 0.59–0.75 | 0.63–0.74 | 0.91–1.12 | 1.01–1.04 |
| `getrf!` | real | 0.61–0.95 | 0.76–0.83 | 1.10 | 2.11–2.60 | 1.09 | 0.58–0.83 | 0.62–0.79 | 1.11 | 1.06–1.14 |
| `getrs!` | complex | 3.11 | 1.92–2.69 | 2.05–2.35 | 0.42–1.08 | 1.38–1.53 | 0.38 | 0.47 | 0.65–0.73 | 0.54–0.58 |
| `getrs!` | real | 0.93–1.03 | 1.28–1.32 | 1.44 | 1.62–1.66 | 1.29 | 0.26–0.32 | 0.20–0.29 | 0.26 | 0.93–0.96 |
| `potrf!` | complex |  |  |  | 0.91–1.00 |  |  |  |  | 0.63–0.77 |
| `potrf!` | real |  |  |  | 1.16–1.21 |  |  |  |  | 0.74–0.83 |
| `potri!` | complex |  |  |  | 0.37–0.41 |  |  |  |  | 0.59–0.62 |
| `potri!` | real |  |  |  | 0.30–0.31 |  |  |  |  | 0.50–0.54 |
| `potrs!` | complex | 3.77 | 2.31–3.13 | 2.29–2.55 | 0.57–0.60 | 1.53–1.68 | 0.51 | 0.59 | 0.76–0.82 | 0.47 |
| `potrs!` | real | 1.96–2.47 | 2.32–2.78 | 2.34 | 0.56 | 2.03 | 0.33–0.38 | 0.24–0.32 | 0.30 | 0.36–0.39 |
| `trtri!` | complex |  |  |  | 0.32–0.38 |  |  |  |  | 0.50–0.57 |
| `trtri!` | real |  |  |  | 0.24–0.26 |  |  |  |  | 0.45–0.50 |

### Compositions

| kernel | types | plain/MKL L1 | L2 | L3 | latency | tuned/MKL L3 | plain/OpenBLAS L1 | L2 | L3 | latency |
|---|---|---|---|---|---|---|---|---|---|---|
| `gemm3!` | complex |  |  |  |  |  | 0.58–0.63 | 1.23–1.41 | 1.60–1.74 |  |
| `gemm3!` | real |  |  |  |  |  | 0.91–1.08 | 0.94–1.10 | 1.05–1.13 |  |
| `gemmw!` | complex |  |  |  |  |  | 0.66–0.74 | 1.25–1.38 | 1.48–1.71 |  |
| `gemmw!` | real |  |  |  |  |  | 1.11 | 0.99–1.03 | 1.08 | 0.95 |
| `hecong!` | complex |  |  |  |  |  | 0.51–0.55 | 0.72–0.98 | 0.75–0.79 | 0.34 |
| `hegst!` | complex |  |  |  |  |  | 0.28–0.41 | 0.47–0.60 | 1.24 | 0.43–0.53 |
| `herkw!` | complex |  |  |  |  |  | 0.42–0.56 | 0.45–0.58 | 0.51–0.53 |  |
| `pocong!` | complex |  |  |  |  |  | 0.70–0.78 | 0.92–1.03 | 1.36–1.44 |  |
| `pocong!` | real |  |  |  |  |  | 0.35 | 0.35–0.48 | 0.54–0.59 | 0.49 |
| `sycong!` | complex |  |  |  |  |  | 0.54–0.62 | 0.74–1.04 | 0.76–0.78 | 0.34 |
| `sycong!` | real |  |  |  |  |  | 0.27–0.34 | 0.43–0.48 | 0.47–0.50 | 0.28–0.39 |
| `sygst!` | real |  |  |  |  |  | 0.22–0.32 | 0.36–0.47 | 0.71–0.91 | 0.43–0.52 |
| `syrkw!` | complex |  |  |  |  |  | 0.56–0.65 | 0.56–0.60 | 0.50–0.57 |  |
| `syrkw!` | real |  |  |  |  |  |  | 0.37–0.44 | 0.28 | 0.50–0.63 |

### Factorization suite

The `factorization` suite (6,894 cases, every order from 1 to 32 and steps
to 1024; the solves with 1, a few and many right-hand sides) ran afterwards
for `innerblas-plain`, `mkl` and `openblas` with one caller and one pass at
the same source, which is before `c1d5471`. Tests of the package ran
beside it; the harness marked the `innerblas-plain` record as disturbed
(drift 5.0%) and gives no ratios. The cells below are the geometric mean
of the time of the plain call over that of the library by order, from the
case times of the report, and carry that qualification. The first five
columns compare with MKL, the last five with OpenBLAS.

| kernel | type | 1–8 | 9–32 | 33–128 | 129–512 | 513–1024 | OpenBLAS 1–8 | 9–32 | 33–128 | 129–512 | 513–1024 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `geqrf!` | ComplexF32 | 0.79 | 0.77 | 0.82 | 1.65 | 1.85 | 0.30 | 0.47 | 0.56 | 0.92 | 1.27 |
| `geqrf!` | ComplexF64 | 0.67 | 0.52 | 0.80 | 1.61 | 1.85 | 0.33 | 0.47 | 0.57 | 1.05 | 1.42 |
| `geqrf!` | Float32 | 0.79 | 0.51 | 0.45 | 0.89 | 1.08 | 0.32 | 0.36 | 0.43 | 0.70 | 0.81 |
| `geqrf!` | Float64 | 0.99 | 0.87 | 1.09 | 1.22 | 1.19 | 0.40 | 0.47 | 0.57 | 0.83 | 0.95 |
| `getrf!` | ComplexF32 | 2.18 | 0.65 | 0.71 | 1.46 | 1.74 | 1.04 | 0.63 | 0.56 | 1.01 | 1.46 |
| `getrf!` | ComplexF64 | 2.02 | 0.67 | 0.81 | 1.56 | 1.81 | 1.00 | 0.63 | 0.62 | 1.18 | 1.65 |
| `getrf!` | Float32 | 3.01 | 0.68 | 0.62 | 1.15 | 1.32 | 1.18 | 0.78 | 0.63 | 0.67 | 0.85 |
| `getrf!` | Float64 | 2.87 | 0.87 | 0.79 | 1.02 | 1.14 | 1.14 | 0.71 | 0.60 | 0.62 | 0.85 |
| `getrs!` | ComplexF32 | 0.31 | 1.00 | 1.40 | 2.83 | 2.65 | 0.55 | 0.55 | 0.57 | 1.28 | 1.73 |
| `getrs!` | ComplexF64 | 0.80 | 1.12 | 1.67 | 2.93 | 2.60 | 0.56 | 0.55 | 0.61 | 1.60 | 1.93 |
| `getrs!` | Float32 | 1.64 | 0.83 | 1.06 | 1.53 | 1.57 | 0.85 | 0.53 | 0.49 | 0.50 | 0.75 |
| `getrs!` | Float64 | 1.26 | 0.72 | 1.06 | 1.71 | 1.64 | 0.68 | 0.47 | 0.36 | 0.42 | 0.66 |
| `potrf!` | ComplexF32 | 0.89 | 0.42 | 0.49 | 1.71 | 1.97 | 0.64 | 0.57 | 0.51 | 1.04 | 1.47 |
| `potrf!` | ComplexF64 | 0.71 | 0.35 | 0.39 | 1.83 | 1.98 | 0.78 | 0.60 | 0.52 | 1.23 | 1.60 |
| `potrf!` | Float32 | 1.15 | 0.37 | 0.22 | 0.95 | 1.25 | 0.69 | 0.57 | 0.35 | 0.53 | 0.76 |
| `potrf!` | Float64 | 1.13 | 0.56 | 0.56 | 1.28 | 1.41 | 0.77 | 0.61 | 0.39 | 0.60 | 0.75 |
| `potri!` | ComplexF32 | 0.33 | 0.34 | 0.44 | 1.33 | 1.65 | 0.56 | 0.35 | 0.26 | 0.54 | 1.01 |
| `potri!` | ComplexF64 | 0.30 | 0.29 | 0.39 | 1.44 | 1.74 | 0.53 | 0.33 | 0.29 | 0.75 | 1.25 |
| `potri!` | Float32 | 0.29 | 0.21 | 0.23 | 0.88 | 1.29 | 0.52 | 0.26 | 0.16 | 0.27 | 0.64 |
| `potri!` | Float64 | 0.29 | 0.28 | 0.34 | 1.17 | 1.44 | 0.50 | 0.29 | 0.23 | 0.45 | 0.87 |
| `potrs!` | ComplexF32 | 0.42 | 0.94 | 1.29 | 2.05 | 2.69 | 0.51 | 0.58 | 0.59 | 0.77 | 1.79 |
| `potrs!` | ComplexF64 | 0.48 | 1.03 | 1.48 | 2.34 | 2.54 | 0.50 | 0.59 | 0.63 | 1.18 | 1.90 |
| `potrs!` | Float32 | 0.43 | 0.83 | 1.24 | 1.96 | 1.70 | 0.45 | 0.42 | 0.45 | 0.54 | 0.74 |
| `potrs!` | Float64 | 0.41 | 0.81 | 1.17 | 1.92 | 1.72 | 0.40 | 0.37 | 0.37 | 0.42 | 0.66 |
| `trtri!` | ComplexF32 | 0.34 | 0.56 | 0.64 | 1.20 | 1.35 | 0.58 | 0.38 | 0.23 | 0.32 | 0.66 |
| `trtri!` | ComplexF64 | 0.29 | 0.47 | 0.53 | 1.29 | 1.42 | 0.51 | 0.34 | 0.26 | 0.51 | 0.90 |
| `trtri!` | Float32 | 0.23 | 0.27 | 0.28 | 0.93 | 1.35 | 0.48 | 0.23 | 0.12 | 0.16 | 0.42 |
| `trtri!` | Float64 | 0.21 | 0.28 | 0.36 | 1.19 | 1.55 | 0.45 | 0.26 | 0.19 | 0.29 | 0.62 |

## Findings

- Level 1 is at or below the time of OpenBLAS except the Float64 `dot`
  held in L1 (1.17).
- Level 2 is at or below the time of MKL for the general products and the
  rank-2 updates. Slower: `symv!` and `hemv!` (1.2 to 2.2 times; the real
  cases at 2 times are calls with β ≠ 0 and no workspace, which ran the
  default kernel), the complex `trmv!` and `trsv!` held in L2 (1.3 to
  1.7), and `ger!`, `her!` and `syr!` in single L2 cases (up to 1.5).
- `gemm!` without an algorithm, which times a second tile once per
  process, is within 0.9 to 1.1 times MKL. The other level 3 kernels
  without an algorithm run the default tile and take 1.2 to 1.5 times the
  time of MKL for the real types and 2.0 to 2.8 times for the complex
  types (`syrk!`, `herk!`, `symm!`, `hemm!`, `syr2k!`, `her2k!`, `gemmt!`,
  `trmm!`, `trsm!`), and the factorizations at sizes held in L3 1.0 to 1.8
  times. With the measured profile the same calls are within 1.0 to 1.15
  times MKL; `trmm!` (1.1 to 1.4), `trsm!` (1.2 to 1.4) and the complex
  `trtri!` and `potri!` (1.3 to 1.5) remain above.
- Solves of a small order with many right-hand sides (`potrs!`, `getrs!`
  of 8 × 256 to 64 × 2048) take 1.3 to 3.8 times the time of MKL, with the
  profile 1.3 to 2.0 times.
- `getrf!` of orders 1 to 8 takes 2.0 to 3.0 times the time of MKL (5
  times for Float32 of orders 2 to 4: 124 to 203 ns against 24 to 39 ns)
  and about that of OpenBLAS. From order 9 to 128 it takes 0.6 to 0.9
  times the time of MKL.
- Below order 129 the plain `potrf!`, `potri!`, `trtri!` and `geqrf!`
  take 0.2 to 0.9 times the time of MKL, except the Float64 `geqrf!` (1.0
  to 1.1) and the real `potrf!` of orders 1 to 8 (1.15). From order 129
  the default tile sets the ratio: 0.9 to 1.6 times for the real types and
  1.2 to 2.0 times for the complex types.
- `potrs!` and `getrs!` with at least 32 right-hand sides take 1.2 to 2.1
  times the time of MKL at orders 9 to 64 and 1.5 to 2.9 times above. With
  one right-hand side they take 0.7 to 1.1 times from order 9. The real
  `getrs!` of orders 1 to 8 with one right-hand side takes 55 to 150 ns
  against 28 to 120 ns for MKL, 2 times at orders 1 and 2. The record
  gives 110 to 168 ns for Float32 without transposition; a separate
  timing of those cases gives 55 to 104 ns, the times of Float64.
- `potrs!` and `getrs!` with a workspace take 150 to 170 ns at order 1
  against 50 to 60 ns without one: three workspace queries of 24 ns.
- InnerBLAS is faster than OpenBLAS in most groups; slower are the complex
  products on a triangle and symmetric products with the default tile (1.5
  to 2.0 times) and the complex triple products held in L3 (1.5 to 1.7).

## Changes after the comparison

- `07b51e2`: `symv!` and `hemv!` with `Fast`, β ≠ 0 and no workspace keep
  the fused kernel with a buffer on the stack; such calls take 0.35 to 0.63
  of the earlier time at orders 127 to 1100.
- `c1d5471`: a Float32 left `trsm!` of orders 9 to 448 with at least 32
  right-hand sides runs the right tile on the rows of `B`; `trsm!`,
  `potrs!` and `getrs!` run at 24 GF/s for 16 × 1024 (10 before) and 64
  GF/s for 64 × 2048 (33).
- `3174b82`: the harness check of `potri!` sizes the workspace of its
  `trtri!` for the algorithm of the backend; the tuned backend raised an
  error for ComplexF64 from order 256, so those three cases have no time.

The open items are in the [plan](../../doc/implementation_plan.md).
