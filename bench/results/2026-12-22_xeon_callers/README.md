# Level 3 with 8 and 16 callers on a Xeon W-2145

The suite `level3_focus` of the harness, run for `84ea321f` with 8 and 16
concurrent callers against OpenBLAS 0.3.30 and MKL 2025.2 at one thread
per caller, for the four BLAS types. `innerblas-fast` is `Fast()` on every
kernel, with the timed tile of `gemm!`, which was the wide tile for all
four types in every process. `innerblas-tuned` is
`Fast(tuned_profile(T))`, measured once in each process.

A ratio is the time of InnerBLAS over the time of the library for one case;
below 1 InnerBLAS is faster. The time of a case is the minimum over the
rounds of the time of the slowest caller, the smaller of the two passes. A
table entry is the geometric mean of the ratios of its cases.

Results:

- All 16,288 results passed their accuracy checks without an allocation.
- Against MKL, `Fast()` takes 0.98 to 1.07 of the time for the real types
  and 1.25 to 1.43 for the complex types. The tuned profile takes 0.89 to
  0.95 and 0.98 to 1.08.
- Against OpenBLAS, `Fast()` takes 0.61 to 0.71 for the real types and
  0.83 to 0.96 for the complex types, and the tuned profile 0.56 to 0.73.
- The complex symmetric, Hermitian and rank-k products with `Fast()` take
  1.8 to 2.0 times the time of MKL with 8 callers and 1.45 to 1.9 with 16,
  and 1.2 to 1.7 times the time of OpenBLAS. They run the default tile. The
  tuned profile takes 0.89 to 1.31 of the MKL time.
- With the tuned profile these kernels stay above MKL: `potrs!` (1.15 to
  1.37), the rank-2k products (1.09 to 1.31), complex `trmm!` (1.16 to
  1.31) and complex `trsm!` (1.13 to 1.22).
- `gemm!`, `potrf!`, `potri!` and `getrf!` take less time than MKL for every
  type with the tuned profile (0.43 to 0.96, except `gemm!` for
  `ComplexF32` with 8 callers, 1.01).
- A call with 16 callers takes 1.97 to 2.17 of its time with 8 callers for
  InnerBLAS and 2.08 to 2.32 for the libraries: the second logical CPU of
  each core adds no throughput for these kernels on this machine.
- The records store `disturbed = true`, because the harness of `84ea321f`
  counted the unmeasured L3 bandwidth of 8 and 16 callers as infinite
  calibration drift. With the rule of `3a0392c7`, 55 of the 64 records are
  within the 5% threshold. The 9 others have 8 callers, and
  5 of them are `innerblas-tuned`.

## Machine and method

Xeon W-2145: 8 cores, 16 logical CPUs, 32 KiB of L1 and 1 MiB of L2 per
core, 11 MiB of L3. Turbo was off and the frequency capped at 3.7 GHz, with
the governor `performance` and transparent huge pages. Julia 1.13.4 ran
the full package image of a clone at `84ea321f` from a private depot
(670,356,016 bytes, AVX-512 code, one image thread).

`run.py` runs the jobs of `bench/compare.jl`, one process of `bench/run.jl`
per backend, element type, caller count and pass, one at a time. The second
pass reverses the order of the backends. A process with 8 callers is
restricted to one logical CPU of each core (`taskset -c 0-7`) and a process
with 16 callers runs on every logical CPU; the callers are not pinned
inside that set. Each case runs 20 rounds: all callers restore their
operands, wait at a barrier and time a batch
([concurrent callers](../../README.md#19-concurrent-callers)).

The machine is shared. `run.py` reads the CPU time of everything but the
job every five seconds. A job starts after a minute below 0.75 cores of
other work, and a job with more than 0.75 cores of other work in a window
of 15 seconds is stopped and repeated. Three attempts were repeated
(`jobs.csv`). The largest window of other work in a valid job was 0.39 to
0.64 cores for 10 of the 32 jobs with 8 callers and for 2 of the 32 with 16
callers (0.51 and 0.71), and at most 0.13 cores for the others.

| Callers | Type | Cases | Time of one job (min) |
|--:|:--|--:|--:|
| 8 | Float64 | 234 | 17–20 |
| 8 | ComplexF64 | 275 | 56–59 |
| 8 | Float32 | 234 | 4–8 |
| 8 | ComplexF32 | 275 | 7–10 |
| 16 | Float64 | 234 | 32–34 |
| 16 | ComplexF64 | 275 | 103–108 |
| 16 | Float32 | 234 | 6–10 |
| 16 | ComplexF32 | 275 | 10–13 |

The tables leave out the 176 results of cases marked `placement_sensitive`
(one to five cases per type and caller count), as `bench/report.jl` does.
48 results carry the check flag `loose`.

## All cases

| Callers | Type | Cases | Fast / OpenBLAS | Fast / MKL | Tuned / OpenBLAS | Tuned / MKL |
|--:|:--|--:|--:|--:|--:|--:|
| 8 | Float64 | 231 | 0.71 | 1.07 | 0.63 | 0.95 |
| 8 | Float32 | 233 | 0.63 | 1.00 | 0.56 | 0.89 |
| 8 | ComplexF64 | 274 | 0.96 | 1.41 | 0.73 | 1.06 |
| 8 | ComplexF32 | 272 | 0.87 | 1.43 | 0.66 | 1.08 |
| 16 | Float64 | 231 | 0.71 | 1.01 | 0.63 | 0.89 |
| 16 | Float32 | 231 | 0.61 | 0.98 | 0.56 | 0.89 |
| 16 | ComplexF64 | 270 | 0.86 | 1.25 | 0.67 | 0.98 |
| 16 | ComplexF32 | 272 | 0.83 | 1.31 | 0.65 | 1.03 |

Cases above 1.1 times the MKL time:

| Callers | Type | Cases | Fast | Tuned |
|--:|:--|--:|--:|--:|
| 8 | Float64 | 231 | 128 | 72 |
| 8 | Float32 | 233 | 124 | 71 |
| 8 | ComplexF64 | 274 | 202 | 123 |
| 8 | ComplexF32 | 272 | 208 | 136 |
| 16 | Float64 | 231 | 103 | 45 |
| 16 | Float32 | 231 | 114 | 56 |
| 16 | ComplexF64 | 270 | 191 | 94 |
| 16 | ComplexF32 | 272 | 201 | 110 |

## By the level that holds the operands

Ratios against MKL. `summarize.py` prints the ratios against OpenBLAS and
the few cases held in L3.

| Callers | Type | L1 Fast | L1 Tuned | L2 Fast | L2 Tuned | Memory Fast | Memory Tuned |
|--:|:--|--:|--:|--:|--:|--:|--:|
| 8 | Float64 | 0.74 | 0.70 | 1.16 | 1.01 | 1.19 | 1.04 |
| 8 | Float32 | 0.62 | 0.63 | 1.04 | 0.90 | 1.27 | 1.10 |
| 8 | ComplexF64 | 0.90 | 0.80 | 1.41 | 1.08 | 1.63 | 1.16 |
| 8 | ComplexF32 | 1.04 | 0.90 | 1.47 | 1.14 | 1.63 | 1.13 |
| 16 | Float64 | 0.75 | 0.73 | 1.10 | 0.95 | 1.08 | 0.94 |
| 16 | Float32 | 0.63 | 0.67 | 1.03 | 0.90 | 1.18 | 1.05 |
| 16 | ComplexF64 | 0.92 | 0.80 | 1.28 | 1.01 | 1.36 | 1.02 |
| 16 | ComplexF32 | 1.01 | 0.86 | 1.37 | 1.11 | 1.43 | 1.06 |

## By kernel against MKL

Each entry is Fast / Tuned.

8 callers:

| Kernel | Float64 | Float32 | ComplexF64 | ComplexF32 |
|:--|--:|--:|--:|--:|
| `gemm!` | 0.84 / 0.86 | 0.82 / 0.83 | 0.92 / 0.93 | 0.98 / 1.01 |
| `gemmt!` | 1.30 / 1.01 | 1.15 / 0.97 | 1.80 / 1.08 | 1.75 / 1.14 |
| `symm!` | 1.22 / 0.96 | 1.22 / 0.90 | 2.04 / 1.07 | 2.01 / 1.04 |
| `hemm!` | – | – | 2.00 / 1.06 | 2.02 / 1.05 |
| `syrk!` | 1.14 / 1.01 | 1.22 / 1.09 | 1.83 / 1.07 | 1.79 / 1.11 |
| `herk!` | – | – | 1.82 / 1.11 | 1.84 / 1.15 |
| `syr2k!` | 1.33 / 1.13 | 1.20 / 1.10 | 1.89 / 1.14 | 1.93 / 1.22 |
| `her2k!` | – | – | 1.87 / 1.16 | 2.00 / 1.28 |
| `trmm!` | 1.24 / 1.05 | 1.26 / 1.10 | 1.41 / 1.31 | 1.40 / 1.30 |
| `trsm!` | 1.42 / 1.13 | 1.29 / 1.06 | 1.84 / 1.22 | 1.88 / 1.19 |
| `potrf!` | 0.74 / 0.68 | 0.47 / 0.43 | 0.91 / 0.65 | 0.93 / 0.68 |
| `potri!` | 0.73 / 0.69 | 0.59 / 0.55 | 0.90 / 0.83 | 0.92 / 0.86 |
| `potrs!` | 1.71 / 1.37 | 1.29 / 1.23 | 2.29 / 1.37 | 2.44 / 1.36 |
| `trtri!` | 0.77 / 0.73 | 0.68 / 0.62 | 0.94 / 1.01 | 0.98 / 1.02 |
| `getrf!` | 0.87 / 0.81 | 0.87 / 0.80 | 1.10 / 0.83 | 1.06 / 0.81 |
| `getrs!` | 1.00 / 0.89 | 0.85 / 0.82 | 1.47 / 1.08 | 1.48 / 1.05 |
| `geqrf!` | 0.97 / 0.93 | 0.66 / 0.64 | 1.20 / 0.89 | 1.22 / 0.93 |

16 callers:

| Kernel | Float64 | Float32 | ComplexF64 | ComplexF32 |
|:--|--:|--:|--:|--:|
| `gemm!` | 0.86 / 0.86 | 0.84 / 0.87 | 0.84 / 0.84 | 0.94 / 0.96 |
| `gemmt!` | 1.28 / 0.98 | 1.24 / 1.00 | 1.64 / 1.03 | 1.64 / 1.12 |
| `symm!` | 1.14 / 0.83 | 1.17 / 0.91 | 1.59 / 0.90 | 1.75 / 1.01 |
| `hemm!` | – | – | 1.58 / 0.89 | 1.74 / 1.01 |
| `syrk!` | 1.10 / 0.96 | 1.14 / 1.04 | 1.51 / 0.95 | 1.61 / 1.07 |
| `herk!` | – | – | 1.45 / 0.94 | 1.62 / 1.11 |
| `syr2k!` | 1.45 / 1.19 | 1.35 / 1.22 | 1.77 / 1.09 | 1.87 / 1.28 |
| `her2k!` | – | – | 1.78 / 1.11 | 1.92 / 1.31 |
| `trmm!` | 1.09 / 0.99 | 1.17 / 1.06 | 1.25 / 1.19 | 1.24 / 1.16 |
| `trsm!` | 1.21 / 0.97 | 1.17 / 0.98 | 1.69 / 1.18 | 1.69 / 1.13 |
| `potrf!` | 0.70 / 0.66 | 0.51 / 0.48 | 0.82 / 0.63 | 0.90 / 0.70 |
| `potri!` | 0.71 / 0.69 | 0.62 / 0.59 | 0.87 / 0.83 | 0.88 / 0.83 |
| `potrs!` | 1.41 / 1.15 | 1.23 / 1.17 | 2.01 / 1.32 | 2.18 / 1.30 |
| `trtri!` | 0.78 / 0.74 | 0.70 / 0.66 | 0.92 / 0.98 | 0.95 / 0.97 |
| `getrf!` | 0.80 / 0.75 | 0.82 / 0.76 | 0.99 / 0.79 | 0.97 / 0.78 |
| `getrs!` | 0.98 / 0.89 | 0.92 / 0.89 | 1.49 / 1.12 | 1.50 / 1.11 |
| `geqrf!` | 1.00 / 0.96 | 0.73 / 0.72 | 1.15 / 0.94 | 1.23 / 1.00 |

## By kernel against OpenBLAS

Each entry is Fast / Tuned.

8 callers:

| Kernel | Float64 | Float32 | ComplexF64 | ComplexF32 |
|:--|--:|--:|--:|--:|
| `gemm!` | 0.91 / 0.94 | 0.88 / 0.89 | 0.70 / 0.71 | 0.66 / 0.68 |
| `gemmt!` | 0.18 / 0.14 | 0.20 / 0.17 | 0.28 / 0.17 | 0.27 / 0.18 |
| `symm!` | 1.07 / 0.85 | 1.00 / 0.73 | 1.67 / 0.88 | 1.57 / 0.82 |
| `hemm!` | – | – | 1.65 / 0.88 | 1.58 / 0.82 |
| `syrk!` | 1.03 / 0.92 | 0.97 / 0.87 | 1.57 / 0.92 | 1.43 / 0.88 |
| `herk!` | – | – | 1.58 / 0.96 | 1.56 / 0.98 |
| `syr2k!` | 1.19 / 1.01 | 1.06 / 0.97 | 1.53 / 0.92 | 1.44 / 0.91 |
| `her2k!` | – | – | 1.53 / 0.95 | 1.55 / 0.99 |
| `trmm!` | 1.08 / 0.92 | 1.01 / 0.88 | 0.88 / 0.81 | 0.81 / 0.75 |
| `trsm!` | 0.44 / 0.35 | 0.37 / 0.30 | 0.92 / 0.61 | 0.80 / 0.51 |
| `potrf!` | 0.61 / 0.56 | 0.52 / 0.47 | 0.99 / 0.71 | 0.89 / 0.65 |
| `potri!` | 0.40 / 0.38 | 0.28 / 0.26 | 0.62 / 0.57 | 0.48 / 0.45 |
| `potrs!` | 0.44 / 0.35 | 0.36 / 0.35 | 1.22 / 0.73 | 1.15 / 0.64 |
| `trtri!` | 0.28 / 0.26 | 0.18 / 0.17 | 0.47 / 0.51 | 0.35 / 0.36 |
| `getrf!` | 0.71 / 0.67 | 0.71 / 0.65 | 1.04 / 0.78 | 0.89 / 0.68 |
| `getrs!` | 0.52 / 0.46 | 0.43 / 0.42 | 0.72 / 0.53 | 0.59 / 0.42 |
| `geqrf!` | 0.59 / 0.57 | 0.51 / 0.49 | 0.82 / 0.61 | 0.73 / 0.56 |

16 callers:

| Kernel | Float64 | Float32 | ComplexF64 | ComplexF32 |
|:--|--:|--:|--:|--:|
| `gemm!` | 0.92 / 0.93 | 0.88 / 0.91 | 0.66 / 0.66 | 0.67 / 0.68 |
| `gemmt!` | 0.16 / 0.12 | 0.17 / 0.14 | 0.26 / 0.16 | 0.23 / 0.15 |
| `symm!` | 1.12 / 0.82 | 0.96 / 0.75 | 1.24 / 0.70 | 1.43 / 0.82 |
| `hemm!` | – | – | 1.24 / 0.70 | 1.42 / 0.82 |
| `syrk!` | 1.05 / 0.91 | 0.94 / 0.87 | 1.27 / 0.79 | 1.40 / 0.94 |
| `herk!` | – | – | 1.25 / 0.81 | 1.46 / 1.00 |
| `syr2k!` | 1.23 / 1.02 | 1.11 / 1.00 | 1.40 / 0.87 | 1.39 / 0.96 |
| `her2k!` | – | – | 1.39 / 0.87 | 1.47 / 1.00 |
| `trmm!` | 1.01 / 0.92 | 0.92 / 0.83 | 0.83 / 0.79 | 0.76 / 0.71 |
| `trsm!` | 0.45 / 0.36 | 0.35 / 0.29 | 0.86 / 0.60 | 0.73 / 0.49 |
| `potrf!` | 0.62 / 0.59 | 0.54 / 0.51 | 0.87 / 0.67 | 0.82 / 0.64 |
| `potri!` | 0.40 / 0.39 | 0.28 / 0.26 | 0.63 / 0.60 | 0.47 / 0.45 |
| `potrs!` | 0.46 / 0.37 | 0.37 / 0.36 | 1.14 / 0.75 | 1.06 / 0.63 |
| `trtri!` | 0.28 / 0.26 | 0.18 / 0.17 | 0.50 / 0.53 | 0.34 / 0.35 |
| `getrf!` | 0.66 / 0.62 | 0.69 / 0.64 | 0.90 / 0.71 | 0.78 / 0.63 |
| `getrs!` | 0.53 / 0.48 | 0.44 / 0.43 | 0.69 / 0.52 | 0.55 / 0.41 |
| `geqrf!` | 0.61 / 0.58 | 0.47 / 0.46 | 0.80 / 0.65 | 0.71 / 0.58 |

## Largest ratios against MKL with the tuned profile

| Callers | Type | Tuned / MKL | Fast / MKL | Case |
|--:|:--|--:|--:|:--|
| 8 | Float64 | 1.86 | 2.36 | `trsm!` 16 × 512, left, lower, N |
| 8 | Float64 | 1.71 | 2.18 | `potrs!` of order 128 with 128 right-hand sides |
| 8 | Float32 | 1.62 | 2.03 | `gemm!` 4096 × 8 with 8 inner steps, transposed A |
| 8 | Float32 | 1.53 | 1.77 | `potrs!` of order 512 with 512 right-hand sides |
| 8 | ComplexF64 | 2.87 | 2.87 | `trmm!` 1024 × 1024, left, upper, C, unit diagonal |
| 8 | ComplexF64 | 2.67 | 2.64 | `trmm!` 1024 × 1024, left, lower, T |
| 8 | ComplexF32 | 2.78 | 2.76 | `gemm!` 4096 × 8 with 8 inner steps, transposed A |
| 8 | ComplexF32 | 2.54 | 3.28 | `trsm!` 16 × 512, left, lower, N |
| 16 | Float64 | 1.86 | 2.23 | `trsm!` 16 × 512, left, lower, N |
| 16 | Float64 | 1.64 | 2.03 | `potrs!` of order 128 with 128 right-hand sides |
| 16 | Float32 | 2.14 | 2.28 | `gemm!` 4096 × 8 with 8 inner steps, transposed A |
| 16 | ComplexF64 | 2.28 | 2.56 | `trsm!` 512 × 16, left, lower, N |
| 16 | ComplexF64 | 2.13 | 2.16 | `trmm!` 1024 × 1024, left, upper, N |
| 16 | ComplexF32 | 3.15 | 3.26 | `trsm!` 16 × 512, left, lower, N |
| 16 | ComplexF32 | 2.69 | 2.64 | `gemm!` 4096 × 8 with 8 inner steps, transposed A |

The table gives the two largest ratios of each row of `summarize.py`
without four `Float64` and `Float32` cases of order 32 with 16 callers
(1.74 to 2.90, with `Fast()` at 0.75 to 1.37). They belong to the two
timing modes of the next section.

## Two timing modes of small cases

A case held in L1 has two timing modes in this record: the slowest caller
takes two to three times as long in one as in the other, and the mode can
change between the two passes of one backend. With 16 callers, `Float64`
`trmm!` of 32 × 32 (left, lower, T) took 4.2 µs in one pass of `Fast()` and
10.1 µs in the other, 3.1 and 6.8 µs with MKL and 4.4 and 8.4 µs with
OpenBLAS. The smaller pass hides the slow mode unless both passes have it:
the tuned profile took 7.7 and 7.6 µs here, and 6.3 µs in both passes on
the right side, where MKL took 2.2 and 5.1 µs. These ratios (2.5 and 2.9)
do not compare the algorithms. With 8 callers the two passes of this case
agree within 1% for `Fast()` and for the tuned profile.

The slow results have two causes. The first is a low clock frequency of
the cores. The harness of `84ea321f` started the callers of a case on
threads that had slept and timed the first round directly after one
warm-up round, so the 20 rounds of a case of a few microseconds could end
before the cores had left their lowest frequency. The
[record of December 24](../2026-12-24_xeon_caller_remedies/README.md#busy-period-of-the-timed-rounds)
reproduces this mode with 8 and with 16 pinned callers, for `Fast()` and
for MKL, at 3.0 times the usual time, and on the path of this record in 12
of 88 results of cases held in L1. It needs neither two callers on one core
nor callers that are not pinned, and pinned callers have no slow result
when every caller runs the case for 30 ms before its first timed round,
which the harness does since `3e3c5926`. The second cause belongs to
callers that are not pinned, as in this record: `gemm!` of order 32 then
also has results near 1.6 to 1.8 and 3.3 to 3.6 times the usual time, and
with that busy period 1 to 3% of the calls after 0.1 s or more of sleep
stay at 1.5 to 1.9 times. This cause was not measured further.

In this record the two passes of a backend differ by more than 1.5 for 59
of the 772 pairs of results of cases held in L1 with 16 callers and for 18
of 772 with 8 callers, and for 2 of 1552 of the cases held in L2 with
either caller count (`summarize.py` prints the counts). A ratio of this
record holds a slow mode where both passes of one of its two backends have
it.

The rounds without a busy period also end before the processor lowers its
clock frequency under sustained 512-bit arithmetic, which takes about 3 ms
from the start of the callers. `gemm!` of 128 × 128 with 128 inner steps
for `Float64` takes 5 to 12% longer after a busy period than in such
rounds, with 8 and with 16 callers, and more for MKL than for `Fast()`:
their ratio is 1.05 to 1.06 without the period and 0.99 to 1.04 with it.
The times of this record are those of callers that use a kernel briefly
after idle. Of the other 22 `Float64` cases that the record of December 24
repeated on the path of this record with 16 callers, none has this
difference.

| Callers | Type | `innerblas-fast` | `innerblas-tuned` | `openblas` | `mkl` |
|--:|:--|--:|--:|--:|--:|
| 8 | Float64 | 1.038 (1.79) | 1.031 (1.65) | 1.031 (2.44) | 1.039 (2.13) |
| 8 | Float32 | 1.014 (1.22) | 1.022 (1.42) | 1.012 (1.17) | 1.013 (1.17) |
| 8 | ComplexF64 | 1.022 (1.69) | 1.020 (1.42) | 1.011 (1.37) | 1.017 (1.58) |
| 8 | ComplexF32 | 1.013 (1.41) | 1.013 (1.12) | 1.010 (1.99) | 1.010 (1.13) |
| 16 | Float64 | 1.055 (3.35) | 1.066 (3.19) | 1.027 (2.78) | 1.041 (2.66) |
| 16 | Float32 | 1.042 (2.93) | 1.037 (3.36) | 1.023 (3.37) | 1.020 (2.69) |
| 16 | ComplexF64 | 1.018 (1.71) | 1.035 (3.50) | 1.016 (2.49) | 1.032 (3.35) |
| 16 | ComplexF32 | 1.010 (1.95) | 1.016 (1.45) | 1.012 (2.75) | 1.017 (3.40) |

The table gives the geometric mean, and in parentheses the maximum, of the
larger over the smaller time of a case in the two passes of one backend.
`summarize.py` also prints the count of the pairs of passes that differ by
more than 1.5 and the spread between the callers of a result: the
slowest-caller minimum over the least time of any call, by cache level.

## 16 callers against 8

Time of a call with 16 callers over its time with 8 callers, per backend:

| Type | Cases | `innerblas-fast` | `innerblas-tuned` | `openblas` | `mkl` |
|:--|--:|--:|--:|--:|--:|
| Float64 | 231 | 2.17 | 2.17 | 2.16 | 2.31 |
| Float32 | 231 | 2.08 | 2.13 | 2.15 | 2.13 |
| ComplexF64 | 270 | 2.05 | 2.13 | 2.30 | 2.32 |
| ComplexF32 | 272 | 1.97 | 2.05 | 2.08 | 2.14 |

Twice the callers at 1.97 to 2.32 times the time give 0.86 to 1.02 of the
throughput of 8 callers.

## Calibration drift

Each caller's share of the L3 cache is 1.375 MiB with 8 and with 16
callers, beside 1 MiB of L2, and the sweep of the calibration has no
working set between them. The L3 bandwidth of these caller counts is
unmeasured (`NaN`) in both calibrations of every record. The harness of
`84ea321f` counted that as infinite drift, so every record stores
`calibration_drift = inf` and `disturbed = true`, and `bench/report.jl`
excludes every pair. Since `3a0392c7` the rule does not compare a last
cache level that both calibrations report unmeasured. `summarize.py`
evaluates that rule on the stored calibrations; the records are unchanged.

All 32 records with 16 callers are within the 5% threshold (at most 4.8%).
Of the 32 records with 8 callers, 9 are outside it:

| Type | Backend | Pass | Terms above 5% |
|:--|:--|--:|:--|
| Float64 | `innerblas-tuned` | 1 | L3 sum with one caller 20.7% |
| Float64 | `innerblas-tuned` | 2 | L3 scale with one caller 5.5% |
| Float64 | `openblas` | 2 | FMA peak of `Float64` with 8 callers 7.2%, memory update and copy with one caller 6.3% and 5.9% |
| ComplexF64 | `innerblas-tuned` | 1 | L3 update, sum and scale with one caller 6.5%, 6.3% and 5.4% |
| ComplexF64 | `innerblas-tuned` | 2 | FMA peak of `Float64` with 8 callers 7.4% |
| Float32 | `openblas` | 1 | L3 update, scale and sum with one caller 6.1%, 6.0% and 5.5% |
| ComplexF32 | `innerblas-tuned` | 1 | FMA peak of `Float64` with 8 callers 7.4% |
| ComplexF32 | `innerblas-fast` | 2 | L3 sum with one caller 5.9% |
| ComplexF32 | `mkl` | 1 | FMA peak of `Float64` with 8 callers 7.1% |

`summarize.py --accepted` uses only the records within the threshold. The
ratios of all cases then change by at most 0.01. Both passes of
`innerblas-tuned` with 8 callers are outside it for `Float64` and
`ComplexF64`, so the tuned ratios of these two rows rest on records outside
the threshold.

## Limits

- One machine with AVX-512 code. One build of the package image.
- The callers of one job are not pinned to logical CPUs. With 16 callers
  two callers share a core. Callers that are not pinned add slow results
  to the times of small cases, also when the rounds have a busy period.
- The rounds of a case started without a busy period, so the times of
  cases held in L1 have two modes (section "Two timing modes of small
  cases"), and a case whose 20 rounds end within about 3 ms was timed
  before the clock frequency falls under 512-bit arithmetic: `gemm!` of
  order 128 for `Float64` is 5 to 12% faster here than after a busy period.
- Other work on the machine stayed below 0.75 cores during a job, not at
  zero.
- 9 records with 8 callers are outside the drift threshold, among them all
  four tuned records of `Float64` and `ComplexF64`.
- `tuned_profile(Float64)` chose the row-block parameter 4 for the unpacked
  tile in the first pass with 8 callers and 8 in the three other
  `innerblas-tuned` processes of `Float64`. The profiles of the other types
  were the same in their four processes.
- The suite has 2 cases of `gemmt!`, 2 to 4 of the rank-2k products and 5
  of `potrs!`, `getrf!` and `geqrf!` per type.
- MKL ran with its sequential layer on an Intel CPU.

## Reproduction

```sh
sh bench/results/2026-12-22_xeon_callers/run.sh OUT 84ea321f
dev/records.sh fetch bench/results/2026-12-22_xeon_callers
python3 bench/results/2026-12-22_xeon_callers/summarize.py
```

`run.sh` clones the repository, builds the bench environment in a private
depot and starts `run.py`, which writes the records, `jobs.csv` and the
logs of the jobs to `OUT/out`. The branch `records` holds the records as
`records/*.toml.gz`, `jobs.csv`, `driver.log`, `build.log` and `logs/`;
`jobs.csv` names each record without the `.gz` suffix. `summarize.py`
prints the tables from the records beside it.
