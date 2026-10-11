# Groups of columns in `ger!`, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-03. The comparison is between `d7d0559` (before), where the
Vectorized `ger!` updates one column per pass, and `86685c0` (after), where it
updates groups of `ger_group(T)` columns: 4 for real types and 2 for complex
types, then groups of half as many. The tree measured as "after" is
`86685c0` with the test and comment changes of the commit that adds this
directory; the kernel code is the same. The setup was Julia 1.13.0 on an
Intel Xeon W-2145 (Skylake-SP). Each process was pinned to core 6 with
`taskset`, on an otherwise idle machine. All runs used the default algorithm,
`Vectorized{W,2}`.

## Method

`small.jl` times small matrices for the four BLAS types with a real `α`. It
takes the minimum over 5 Chairmarks runs of 0.1 s. `shapes.jl` times square,
tall, wide, L2-sized and misaligned matrices. It also covers the complex
types with a complex `α`, and takes the minimum over 3 runs of 0.2 s. The
inputs come from `Xoshiro(1)`. Both scripts load InnerBLAS from the first
entry of `JULIA_LOAD_PATH`, so one script measures any source tree. With a
checkout of `d7d0559` in `<before>` and the repository root as the working
directory, the commands were:

```sh
D=doc/measurements/ger_groups_skylake-avx512_20261003
run() { JULIA_LOAD_PATH="$1:$PWD/bench:@stdlib" taskset -c 6 julia $3 $D/$2.jl; }
for r in 1 2; do
  run <before> small "" > $D/small_before_$r.tsv
  run $PWD small "" > $D/small_after_$r.tsv
done
run <before> shapes "" > $D/shapes_before.tsv
run $PWD shapes "" > $D/shapes_after.tsv
run <before> shapes "-C haswell --compiled-modules=no" > $D/shapes_before_haswell.tsv
run $PWD shapes "-C haswell --compiled-modules=no" > $D/shapes_after_haswell.tsv
julia $D/ratios.jl $D/shapes_before.tsv $D/shapes_after.tsv
```

`<before>` needs the repository's `Manifest.toml`. With `-C haswell
--compiled-modules=no`, every package is compiled in the process for AVX2, so
the AVX-512 package image cannot be loaded instead. The `.tsv` files in this
directory are the results. `ratios.jl` prints the time after divided by the
time before: below 1, the groups are faster.

Short calls vary by up to about 15% between processes. Code placement
differs between package images, so even the before tree changes between
runs: for example, 5 × 5 Float64 took 12.7 ns here and 15.2 ns in an earlier
session. The ratios below are single runs. A ratio within about 0.1 of 1
should not be read as a change.

## Results

Time after divided by time before, `shapes.jl`, real `α`:

| shape | Float64 AVX-512 | Float64 AVX2 | Float32 AVX-512 | ComplexF64 AVX-512 | ComplexF32 AVX-512 |
|---|---|---|---|---|---|
| 8 × 8 | 0.79 | 0.77 | 0.73 | 0.78 | 0.81 |
| 16 × 16 | 0.63 | 0.74 | 0.59 | 0.68 | 0.71 |
| 32 × 32 | 0.54 | 0.68 | 0.63 | 0.67 | 0.72 |
| 64 × 64 | 0.61 | 0.80 | 0.65 | 0.84 | 0.82 |
| 128 × 128 | 0.96 | 0.85 | 0.98 | 1.00 | 0.91 |
| 256 × 256 | 1.01 | 0.84 | 0.97 | 0.89 | 1.00 |
| 1024 × 1024 | 1.01 | 1.02 | 1.00 | 0.94 | 0.98 |
| 4096 × 4096 | 0.98 | 1.01 | 0.99 | 0.97 | 1.03 |
| 16384 × 4 | 0.89 | 0.68 | 0.86 | 0.97 | 0.90 |
| 262144 × 8 | 0.69 | 0.71 | 0.63 | 0.81 | 0.82 |
| 8 × 16384 | 0.61 | 0.57 | 0.22 | 0.96 | 0.62 |
| 4 × 262144 | 0.99 | 0.52 | 0.28 | 0.86 | 0.47 |
| 1024 × 64 | 1.09 | 1.18 | 1.02 | 1.00 | 1.01 |
| 2048 × 32 | 1.06 | 1.03 | 1.09 | 0.88 | 1.09 |
| 1024 × 32 | 1.09 | 0.90 | 1.03 | 1.09 | 1.05 |
| 16387 × 4 | 1.02 | 1.00 | 1.26 | 1.03 | 1.02 |
| view 1000 × 64 | 1.10 | 0.77 | 1.00 | 1.06 | 1.01 |

With a complex `α`, ComplexF64 and ComplexF32 take 0.47 to 1.05 of the time
before, on both targets (`shapes_*.tsv`).

`small.jl`, real `α`, the range over its two runs:

| shape | Float64 | Float32 | ComplexF64 | ComplexF32 |
|---|---|---|---|---|
| 1 × 1 to 7 × 7 | 1.04–1.34 | 0.61–1.05 | 0.71–0.93 | 0.67–0.97 |
| 8 × 8 to 32 × 32 | 0.47–0.75 | 0.42–0.55 | 0.60–0.71 | 0.62–0.76 |
| 3 × 17, 2 × 64 | 0.72–0.78 | 0.28–0.44 | 0.37–0.53 | 0.48–0.67 |
| 17 × 3, 64 × 2 | 0.59–0.96 | 0.95–1.14 | 0.69–0.82 | 0.88–1.24 |

The groups take about half the time for matrices of 8 to 64 rows and
columns. They also take 0.2 to 1 of the time for wide matrices of few rows
and 0.6 to 0.85 for tall matrices from memory (262144 × 8), with AVX-512 and
AVX2 code. The costs:

- Float64 matrices of up to 7 rows and columns take 1.04 to 1.34 times as
  long. Their tail-only path loses to the loop over single columns of
  `d7d0559`, which LLVM specialized for each number of rows below the vector
  width.
- Matrices of 256 KB to 1 MB with columns of 8 to 16 KB, held in L2, take up
  to 1.1 times as long with AVX-512 code. With AVX2 code, 1024 × 64 Float64
  takes 1.18 times as long. Groups of several columns read L2 more slowly
  than one column at a time here.
- Some single values above 1.1 do not repeat in other runs: Float32 16387 ×
  4 at 1.26, ComplexF32 64 × 2 at 1.24 in one of two runs.

## Apple M1

A review of the change on an Apple M1 (Julia 1.12, eight alternating, warmed,
paired rounds) found:

- Float32 1024 × 16 and ComplexF64 1024 × 16 with a real `α` are faster.
- ComplexF32 with a complex `α` was consistently 2–3% slower at 1024 × 16 and
  2048 × 128.
- Every result was equal to `Reference()` bit for bit, and the timed calls
  allocated nothing.

That script and its results are on the reviewing machine and not in this
directory. The M1 measurements do not yet cover small matrices.

## Level 2 harness record

`bench/compare.jl level2 --backends=innerblas,openblas,mkl --callers=1,8` at
`3a3f606`, from a clean tree, ran on 2026-10-04 with no run disturbed:
`level2_skylake-avx512_20261004_*.toml` in `doc/measurements`. These are the
first records of the suite with `ger!`, which covers squares of 1 to 64, 128
to 4096, and tall matrices of 2^10, 2^14 and 2^18 rows with 1 to 32 columns.
The libraries' `ger!` is called with one BLAS thread. `bench/report.jl` gives
these geometric means of the time of InnerBLAS over the library's `ger!`, by
class (below 1, InnerBLAS is faster):

| callers | library | L1 | L2 | L3 | latency | memory |
|---|---|---|---|---|---|---|
| 1 | OpenBLAS | 0.449 | 0.901 | 0.949 | 0.344 | 0.886 |
| 1 | MKL | 0.806 | 0.964 | 0.984 | 0.545 | 0.973 |
| 8 | OpenBLAS | 1.0 | 0.449 | 1.05 | 0.336 | 0.951 |
| 8 | MKL | 0.81 | 0.789 | 1.02 | 0.433 | 1.02 |

The class of a case depends on the caller count, so the two rows of one
library cover different cases. `harness_ger.jl` prints every `ger!` case of
the records:

```sh
julia --project=bench doc/measurements/ger_groups_skylake-avx512_20261003/harness_ger.jl \
    doc/measurements/level2_skylake-avx512_20261004_*.toml
```

A selection, with the median time per call and its ratio to each library:

| callers | m × n | InnerBLAS | / OpenBLAS | / MKL |
|---|---|---|---|---|
| 1 | 4 × 4 | 13.7 ns | 0.35 | 0.28 |
| 1 | 7 × 7 | 27.1 ns | 0.43 | 0.40 |
| 1 | 16 × 16 | 35.5 ns | 0.32 | 0.58 |
| 1 | 32 × 32 | 92.4 ns | 0.40 | 0.76 |
| 1 | 64 × 64 | 333 ns | 0.59 | 0.93 |
| 1 | 256 × 256 | 7.93 µs | 0.98 | 0.92 |
| 1 | 4096 × 4096 | 10.4 ms | 1.01 | 1.01 |
| 1 | 1024 × 32 | 4.1 µs | 1.06 | 0.96 |
| 1 | 16384 × 4 | 9.94 µs | 0.83 | 0.96 |
| 1 | 262144 × 8 | 1.37 ms | 0.83 | 0.92 |
| 8 | 32 × 32 | 91.3 ns | 0.42 | 0.79 |
| 8 | 4096 × 4096 | 37.9 ms | 0.96 | 0.99 |
| 8 | 262144 × 8 | 5.0 ms | 0.85 | 1.04 |
| 8 | 262144 × 32 | 23.1 ms | 0.97 | 1.05 |

With one caller, InnerBLAS takes 0.26 to 0.59 of OpenBLAS's time and 0.28 to
0.97 of MKL's for every square up to 64. From 128 up, and on the tall
matrices, it is within 0.77 to 1.02 of MKL. It is 2 to 13% slower than
OpenBLAS on tall matrices of 1024 rows with 1, 8, 16 or 32 columns (85
against 75 ns at 1024 × 1). With eight callers on separate matrices, the
matrices from memory run at 1.0 to 1.05 of MKL's time, which is bound by
the shared memory bandwidth.
