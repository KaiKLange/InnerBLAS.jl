# Complex dot: width and accumulator count on AVX-512

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


ComplexF64 `dotc` with `Vectorized{W,U}` on a Xeon W-2145 (Skylake-SP core,
AVX-512 with two FMA units), one thread. The default for complex `dot` is
`Vectorized{8,1}`: one accumulator, a pair of vectors of 8 real and 8
imaginary parts. The source, machine and commands are in
[sweep_metadata.toml](sweep_metadata.toml); [summarize.jl](summarize.jl)
prints the tables below from the CSV files.

## Method

- [sweep.jl](sweep.jl) times `W` in 8, 4 and 2 (64-, 32- and 16-byte vectors of
  parts) and `U` in 1, 2, 4 and 6, and also 8 for `W` below 8, at lengths from 8
  to 2^21 elements: below 100 the call overhead and the tail dominate, 512 and
  1000 fit in L1 (32 KiB), 8192 and 20000 in L2 (1 MiB), 131072 in L3 (11 MiB),
  and 2^21 does not fit in L3.
- Each length runs with both operands starting at a multiple of 64 bytes
  ("aligned") and 16 bytes after one ("offset").
- Each value is the minimum over 5 rounds of the time per call of batches of
  calls on the same operands, so the operands of the smaller lengths are in
  cache. The configurations alternate within each round.
- OpenBLAS and MKL `zdotc`, through `LinearAlgebra.BLAS`, each in its own
  process, run the same lengths for comparison.
- [haswell.csv](haswell.csv) repeats `W` in 8 and 4 and `U` in 1, 2 and 4 with
  code compiled for AVX2 (`-C haswell`) on the same machine. It shows the code
  shape of an AVX2 target, not the timing of an AVX2 processor, whose ports
  differ.
- [loops.csv](loops.csv) counts the instructions of the main loop of each
  configuration, from `dev/asm.jl`.

## Results

Time relative to `Vectorized{8,1}` (below 1 is faster), with the time and the
useful bandwidth of `Vectorized{8,1}`; `*` marks the fastest configuration of
each row.

### AVX-512 code

**aligned**: time relative to Vectorized{8,1}; its time in ns and GB/s

|        n |    8,1 ns |   GB/s |   8,1 |   8,2 |   8,4 |   8,6 |   4,1 |   4,2 |   4,4 |   4,6 |   4,8 |   2,1 |   2,2 |   2,4 |   2,6 |   2,8 | OpenBLAS |      MKL |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
|        8 |       8.4 |   30.5 | 1.00* | 1.09  | 1.23  | 1.77  | 1.12  | 1.20  | 1.31  | 1.66  | 1.76  | 1.23  | 1.20  | 1.29  | 1.66  | 1.88  |     1.91 |     2.04 |
|       32 |      16.4 |   62.3 | 1.00* | 1.09  | 1.14  | 1.40  | 1.44  | 1.47  | 1.54  | 1.72  | 1.77  | 2.04  | 1.69  | 1.68  | 2.00  | 2.15  |     1.26 |     1.49 |
|      100 |      35.1 |   91.0 | 1.00  | 0.90* | 0.91  | 1.04  | 1.75  | 1.75  | 1.78  | 1.83  | 1.90  | 3.05  | 1.96  | 1.87  | 2.12  | 2.58  |     1.21 |     0.99 |
|      512 |     144.6 |  113.3 | 1.00  | 0.71* | 0.72  | 1.00  | 1.98  | 1.98  | 1.99  | 2.00  | 2.03  | 3.85  | 2.22  | 2.10  | 2.30  | 2.95  |     0.83 |     0.55 |
|     1000 |     279.6 |  114.5 | 1.00  | 0.72  | 0.70* | 0.85  | 1.99  | 1.99  | 1.98  | 1.99  | 2.00  | 3.90  | 2.33  | 2.13  | 2.32  | 2.95  |     0.92 |     0.53 |
|     8192 |    2265.0 |  115.7 | 1.00  | 0.84* | 0.85  | 0.98  | 2.04  | 1.99  | 1.98  | 1.99  | 2.02  | 3.94  | 2.73  | 2.35  | 2.39  | 2.96  |     1.02 |     0.74 |
|    20000 |    5875.0 |  108.9 | 1.00  | 0.88* | 0.89  | 1.09  | 1.96  | 1.89  | 1.88  | 1.97  | 2.09  | 3.71  | 2.60  | 2.24  | 2.72  | 3.01  |     1.03 |     0.89 |
|   131072 |  155268.0 |   27.0 | 1.00  | 1.00  | 1.00  | 1.00  | 1.01  | 1.00  | 1.00* | 1.00  | 1.00  | 1.01  | 1.01  | 1.01  | 1.01  | 1.00  |     1.01 |     1.01 |
|  2097152 | 3998680.0 |   16.8 | 1.00  | 1.00* | 1.00  | 1.00  | 1.06  | 1.05  | 1.05  | 1.05  | 1.06  | 1.10  | 1.10  | 1.08  | 1.08  | 1.08  |     1.05 |     1.06 |

**offset**: time relative to Vectorized{8,1}; its time in ns and GB/s

|        n |    8,1 ns |   GB/s |   8,1 |   8,2 |   8,4 |   8,6 |   4,1 |   4,2 |   4,4 |   4,6 |   4,8 |   2,1 |   2,2 |   2,4 |   2,6 |   2,8 | OpenBLAS |      MKL |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
|        8 |       8.9 |   28.7 | 1.00* | 1.09  | 1.21  | 1.88  | 1.11  | 1.18  | 1.31  | 1.90  | 1.99  | 1.16  | 1.13  | 1.22  | 1.73  | 1.86  |     1.80 |     1.92 |
|       32 |      15.5 |   66.2 | 1.00  | 0.99* | 1.06  | 1.34  | 1.60  | 1.63  | 1.67  | 1.94  | 1.90  | 2.17  | 1.79  | 1.78  | 2.11  | 2.28  |     1.35 |     1.25 |
|      100 |      34.6 |   92.4 | 1.00  | 0.96* | 1.00  | 1.08  | 1.82  | 1.82  | 1.86  | 1.94  | 2.05  | 3.11  | 2.01  | 1.90  | 2.18  | 2.62  |     1.38 |     1.05 |
|      512 |     147.6 |  111.0 | 1.00  | 0.87  | 0.83* | 1.06  | 1.96  | 1.95  | 1.96  | 2.16  | 2.33  | 3.78  | 2.19  | 2.06  | 2.64  | 2.89  |     1.06 |     0.64 |
|     1000 |     292.3 |  109.5 | 1.00  | 0.87  | 0.84* | 1.03  | 2.01  | 1.93  | 1.90  | 1.96  | 1.99  | 3.74  | 2.19  | 2.02  | 2.19  | 2.82  |     1.04 |     0.70 |
|     8192 |    3345.5 |   78.4 | 1.00  | 0.90  | 0.83* | 0.99  | 1.67  | 1.49  | 1.35  | 1.41  | 1.48  | 2.67  | 1.69  | 1.50  | 1.58  | 2.00  |     0.85 |     0.81 |
|    20000 |    8196.0 |   78.1 | 1.00  | 0.89  | 0.83* | 0.99  | 1.66  | 1.48  | 1.34  | 1.40  | 1.46  | 2.65  | 1.68  | 1.48  | 1.58  | 1.99  |     0.84 |     0.85 |
|   131072 |  155105.0 |   27.0 | 1.00* | 1.01  | 1.00  | 1.00  | 1.01  | 1.00  | 1.01  | 1.01  | 1.00  | 1.03  | 1.01  | 1.01  | 1.01  | 1.01  |     1.00 |     1.01 |
|  2097152 | 4090780.0 |   16.4 | 1.00  | 1.00* | 1.01  | 1.01  | 1.09  | 1.07  | 1.06  | 1.06  | 1.07  | 1.11  | 1.10  | 1.09  | 1.09  | 1.09  |     1.00 |     1.01 |

### AVX2 code (`-C haswell`)

**aligned**: time relative to Vectorized{8,1}; its time in ns and GB/s

|        n |    8,1 ns |   GB/s |   8,1 |   8,2 |   8,4 |   4,1 |   4,2 |   4,4 |
|---|---|---|---|---|---|---|---|---|
|       32 |      24.2 |   42.2 | 1.00* | 1.06  | 1.31  | 1.01  | 1.00  | 1.04  |
|      100 |      60.8 |   52.6 | 1.00* | 1.03  | 1.10  | 1.01  | 1.02  | 1.03  |
|      512 |     286.2 |   57.2 | 1.00  | 1.00  | 1.02  | 1.00  | 1.00* | 1.01  |
|     1000 |     561.1 |   57.0 | 1.00  | 1.00  | 1.01  | 1.00  | 1.00  | 0.99* |
|     8192 |    4513.0 |   58.1 | 1.00  | 1.00  | 1.01  | 1.03  | 1.00  | 0.99* |
|    20000 |   10919.0 |   58.6 | 1.00  | 1.00  | 1.00  | 1.01  | 1.00* | 1.00  |

**offset**: time relative to Vectorized{8,1}; its time in ns and GB/s

|        n |    8,1 ns |   GB/s |   8,1 |   8,2 |   8,4 |   4,1 |   4,2 |   4,4 |
|---|---|---|---|---|---|---|---|---|
|       32 |      26.1 |   39.2 | 1.00  | 1.02  | 1.20  | 0.97* | 0.98  | 1.00  |
|      100 |      61.5 |   52.0 | 1.00* | 1.02  | 1.12  | 1.02  | 1.03  | 1.04  |
|      512 |     287.6 |   57.0 | 1.00* | 1.01  | 1.05  | 1.00  | 1.00  | 1.01  |
|     1000 |     562.1 |   56.9 | 1.00  | 0.99  | 1.05  | 1.02  | 1.00  | 0.99* |
|     8192 |    5000.5 |   52.4 | 1.00  | 0.90  | 0.93  | 1.09  | 0.96  | 0.90* |
|    20000 |   11908.0 |   53.7 | 1.00  | 0.92  | 0.95  | 1.15  | 0.98  | 0.92* |

### Main loop

Per main-loop iteration (from [loops.csv](loops.csv)):

| code | `W`, `U` | FMA | loads | shuffles | stack |
|---|---|---|---|---|---|
| AVX-512 | 8, `U` | 4`U` | 4`U` | 4`U` | 0 for `U` ≤ 6 |
| AVX-512 | 4, `U` | 4`U` | 4`U` | 8`U` | 0 for `U` ≤ 6, 17 for `U` = 8 |
| AVX-512 | 2, 8 | 32 | 34 | 32 | 17 |
| AVX2 | 8, 2 | 16 | 17 | 32 | 2 |
| AVX2 | 8, 4 | 32 | 45 | 64 | 26 |

## Conclusions

- `W = 8` is the fastest width at every length. In L1 and L2, `W = 4` and
  `W = 2` take 1.3 to 4 times as long. Each step splits interleaved `x` and `y`
  into real and imaginary parts by shuffles, and this core runs one shuffle per
  cycle against two FMAs and two loads; at `W = 4` the loop has two shuffles per
  FMA.
- `U = 2` or `U = 4` takes 0.70 to 0.72 times the time of the default in L1
  with aligned operands and 0.83 to 0.87 with offset ones, and 0.83 to 0.90 in
  L2. Each part of an accumulator is a chain of two dependent FMAs per step, so
  two accumulators hide the FMA latency and four add little. `U = 6` loses most
  of the gain. For 32 elements and fewer, where the main loop of `U W` elements
  runs at most once, `U = 1` is fastest or within 1% of the fastest, and
  `U = 2` takes 1.09 times as long as `U = 1` for 8 elements.
- In L3 and memory every configuration takes the same time, within 1% for
  `W = 8`.
- In AVX2 code, `Vectorized{8,2}` keeps 2 stack accesses in its loop and takes
  1.02 to 1.06 times the time of `Vectorized{8,1}` at 32 and 100 elements, the
  same time in L1, and 0.90 to 0.92 of it at the offset lengths in L2;
  `Vectorized{8,4}` spills 26 values.
- With aligned operands in L1, MKL takes 0.53 to 0.55 times the time of the
  default, about 0.75 of `Vectorized{8,2}`. With as many shuffles as FMAs in
  the main loop, the shuffle port limits `W = 8` at any `U`; MKL's margin
  indicates a scheme with fewer shuffles, such as accumulating interleaved
  products and separating the parts once after the loop. That changes the
  order of the sums and the rounding depth.

By section 3.10 of the implementation plan, a gain of more than 10% on one class
changes the default for every machine only if the others lose little;
otherwise it becomes an entry of the tuned table. On AVX-512,
`Vectorized{8,2}` saves 13 to 30% of the time in L1 and 10 to 17% in L2; in
AVX2 code on this machine it costs at most 6% below 100 elements and saves up
to 10% in L2. The default stays `Vectorized{8,1}` until the same sweep on 128-bit
NEON shows the cost there: the kernel's comment records that the M1 spills with
two complex accumulators.
