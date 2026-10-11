# Unpacked gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: `544f924`, clean tree. Julia 1.13.0 on an Intel Xeon
W-2145 (Skylake-SP, AVX-512), one BLAS thread, each backend in its own process
pinned to core 6 on an otherwise idle machine. OpenBLAS through
`LinearAlgebra.BLAS`, MKL through MKL.jl.

## Method

`gemm_compare.jl` times `C = α*op(A)*op(B) + β*C` on square matrices of
`n = 1` to 512, with `α = 1` and `β = 0.5`, for the four pairs of flags `'N'`
and `'T'`, in Float64 and Float32. Every call uses the same arrays, so they
stay in the cache that holds them: up to 4 MiB in Float64 at `n = 512`.

For InnerBLAS the script times three algorithms:

- the default, `Unpacked` with the budget tile, 8 × 6 for Float64 and
  16 × 6 for Float32;
- the tile of 4 vectors of 64 bytes by 6 columns with an unroll of 2, called
  32x6 in the tables (64 × 6 for Float32);
- the tile of 2 vectors by 6 columns, called 16x6 (32 × 6 for Float32).

Every algorithm gives the same bits. From the repository root, the commands
were:

```sh
D=doc/measurements/gemm_unpacked_skylake-avx512_20261004
for b in innerblas openblas mkl; do
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL taskset -c 6 \
        julia --project=bench $D/gemm_compare.jl $b > $D/gemm_$b.tsv
done
julia $D/ratios.jl $D/gemm_innerblas.tsv $D/gemm_openblas.tsv $D/gemm_mkl.tsv
```

`ratios.jl` prints every case. Its "best tile" column is the faster of the
two explicit tiles.

## Results

Time per call and its ratio to the libraries (below 1, InnerBLAS is faster),
Float64:

| flags | n | default | best tile | OpenBLAS | MKL | default / OpenBLAS | default / MKL | best / OpenBLAS | best / MKL |
|---|---|---|---|---|---|---|---|---|---|
| NN | 1 | 26.3 ns | 26.8 ns | 33.2 ns | 79.5 ns | 0.79 | 0.33 | 0.81 | 0.34 |
| NN | 8 | 81.9 ns | 84.6 ns | 62.0 ns | 140 ns | 1.32 | 0.58 | 1.37 | 0.60 |
| NN | 16 | 365 ns | 236 ns | 159 ns | 225 ns | 2.29 | 1.62 | 1.48 | 1.05 |
| NN | 32 | 1.95 µs | 913 ns | 681 ns | 859 ns | 2.86 | 2.27 | 1.34 | 1.06 |
| NN | 64 | 13.4 µs | 6.24 µs | 5.54 µs | 5.11 µs | 2.42 | 2.62 | 1.13 | 1.22 |
| NN | 128 | 95.3 µs | 44.5 µs | 64.2 µs | 39.6 µs | 1.48 | 2.41 | 0.69 | 1.12 |
| NN | 256 | 904 µs | 467 µs | 438 µs | 370 µs | 2.06 | 2.44 | 1.07 | 1.26 |
| NN | 512 | 10.8 ms | 7.72 ms | 3.07 ms | 2.83 ms | 3.51 | 3.81 | 2.51 | 2.73 |
| NT | 32 | 1.44 µs | 927 ns | 661 ns | 867 ns | 2.17 | 1.66 | 1.40 | 1.07 |
| NT | 128 | 106 µs | 51.4 µs | 61.8 µs | 40.5 µs | 1.72 | 2.62 | 0.83 | 1.27 |
| TN | 8 | 116 ns | 119 ns | 200 ns | 206 ns | 0.58 | 0.56 | 0.59 | 0.58 |
| TN | 32 | 3.07 µs | 2.60 µs | 1.54 µs | 1.94 µs | 1.99 | 1.58 | 1.69 | 1.34 |
| TN | 128 | 157 µs | 138 µs | 68.3 µs | 54.8 µs | 2.30 | 2.87 | 2.01 | 2.51 |
| TT | 32 | 2.14 µs | 1.23 µs | 766 ns | 1.93 µs | 2.79 | 1.11 | 1.61 | 0.64 |
| TT | 128 | 91.4 µs | 56.2 µs | 69.3 µs | 54.8 µs | 1.32 | 1.67 | 0.81 | 1.03 |

In terms of the FMA peak, 118 GF/s for Float64, and the plan's criteria
(section 3.7):

- **Default tile.** It reaches about 0.33 to 0.40 of the peak from `n = 32`
  on. Its 6 accumulators are fewer than the 8 that the latency needs on this
  machine, and the 64-byte tile that fits the 16 registers of AVX2 is this
  size.
- **Best tile, NN and NT.** From `n = 32` to 256, 0.6 to 0.8 of the peak,
  1.0 to 1.5 times the time of the libraries. At `n = 128`, InnerBLAS is
  faster than OpenBLAS.
- **Criterion "at least 70% of peak in L2".** Met by the best tile at
  `n = 128` (0.80), not by the default.
- **Criterion "50% at 32 to 64".** Met by the best tile (0.57 to 0.84), not
  by the default.
- **Below `n = 16`.** InnerBLAS takes 0.23 to 1.5 times the time of OpenBLAS,
  and less than MKL at every size up to 8. Sizes that are not multiples of
  the tile are the slow ones, up to 2.5 times OpenBLAS at `n = 3` and 5,
  where the edges take several tiles of one column, one call each.
- **`n = 512`.** 2.5 to 3.5 times the time of the libraries. Without packing,
  the panels of `A` are read again for every group of columns, from L2 and
  L3. This is the purpose of the packed and blocked drivers (sections 3.8 and
  3.9).
- **TN.** The tile reads the rows of `A` one element at a time and reaches
  about a quarter of NN, 2 to 4 times the time of the libraries from
  `n = 32` on. Before this change it ran the loops of the reference kernel,
  15 to 145 times slower than the libraries.

## Specialization budget

`bench/budget.jl` at `544f924` (`budget_skylake-avx512_20261004_*.toml`)
against `00cdf16` (`budget_skylake-avx512_20261003_*.toml`), two days and
several commits earlier:

| quantity | 00cdf16 | 544f924 |
|---|---|---|
| precompile | 18.8 s | 23.6 s |
| package image | 27.5 MB | 39.9 MB |
| load | 134 ms | 148 ms |
| method specializations | 5185 | 7017 |

The precompile workload compiles `gemm!` for the four BLAS types:

- all nine pairs of flags in the character form, and four wrapper forms;
- with the scalar types of the entry point;
- with the tiles of every edge.

That workload is most of the difference. The `ger!` column groups of
`abe0671` add the rest.
