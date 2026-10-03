# Groups of columns in `ger!`, Xeon W-2145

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
