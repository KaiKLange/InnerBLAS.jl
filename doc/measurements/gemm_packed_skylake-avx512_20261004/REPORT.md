# Packed gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: `f598880`, clean tree. Julia 1.13.0 on an Intel Xeon
W-2145 (Skylake-SP, AVX-512), one BLAS thread, each backend in its own process
pinned to core 6 on an otherwise idle machine. OpenBLAS through
`LinearAlgebra.BLAS`, MKL through MKL.jl. The FMA peak is 118 GF/s for
Float64 and 236 GF/s for Float32 (`doc/measurements/gemm_tile_skylake-avx512_20261004`).

## Method

`packed_compare.jl` times `C = α*op(A)*op(B) + β*C` on square matrices of
128 to 2048 for the four pairs of flags, in Float64 and Float32, with
`α = 1`, `β = 0.5` and the same arrays in every call. For InnerBLAS it times
three algorithms:

- the default `Unpacked`, with the budget tile, one 64-byte vector by 6
  columns;
- `Packed{W,1,6,1}(128, 256, 2048)`, the same tile packed;
- `Packed{W,4,6,2}(192, 256, 2048)`, four vectors by 6 columns.

All three give the reference bits for `k <= 256`. The packed ones give
different bits for larger `k`, since `kc = 256`.

`pack_time.jl` measures the share of packing in a 1024 × 1024 Float64 product
by timing the packing routines alone on the same blocks. From the repository
root, the commands were:

```sh
D=doc/measurements/gemm_packed_skylake-avx512_20261004
for b in innerblas openblas mkl; do
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL taskset -c 6 \
        julia --project=bench $D/packed_compare.jl $b > $D/packed_$b.tsv
done
taskset -c 6 julia --project=bench $D/pack_time.jl > $D/pack_time.txt
```

## Results

GF/s, with the fraction of the FMA peak in parentheses, and the time of the
packed 4 × 6 tile divided by the time of each library (below 1, InnerBLAS is
faster), Float64:

| flags | n | unpacked default | packed 1×6 | packed 4×6 | OpenBLAS | MKL | 4×6 / OpenBLAS | 4×6 / MKL |
|---|---|---|---|---|---|---|---|---|
| NN | 128 | 49.4 (0.42) | 53.9 (0.46) | 75.5 (0.64) | 65.4 | 106 | 0.87 | 1.40 |
| NN | 512 | 23.1 (0.20) | 64.1 (0.54) | 88.2 (0.75) | 84.8 | 94.5 | 0.96 | 1.07 |
| NN | 1024 | 20.4 (0.17) | 62.7 (0.53) | 86.0 (0.73) | 94.9 | 94.9 | 1.10 | 1.10 |
| NN | 2048 | 8.0 (0.07) | 63.9 (0.54) | 85.9 (0.73) | 99.8 | 97.2 | 1.16 | 1.13 |
| NT | 1024 | 14.6 (0.12) | 58.7 (0.50) | 79.6 (0.67) | 85.6 | 91.8 | 1.08 | 1.15 |
| TN | 128 | 27.3 (0.23) | 52.6 (0.45) | 74.0 (0.63) | 61.5 | 76.5 | 0.83 | 1.03 |
| TN | 1024 | 23.6 (0.20) | 62.0 (0.52) | 83.8 (0.71) | 92.5 | 96.7 | 1.10 | 1.15 |
| TN | 2048 | 16.8 (0.14) | 64.4 (0.55) | 86.7 (0.73) | 98.9 | 98.4 | 1.14 | 1.13 |
| TT | 1024 | 14.2 (0.12) | 59.2 (0.50) | 78.9 (0.67) | 85.2 | 93.6 | 1.08 | 1.19 |
| TT | 2048 | 7.9 (0.07) | 63.6 (0.54) | 83.9 (0.71) | 94.8 | 96.4 | 1.13 | 1.15 |

The `.tsv` files hold every case: 128 to 2048, all four pairs of flags and
Float32. Float32 behaves the same: the packed 4 × 6 tile reaches 0.47 to 0.75
of its peak, 0.95 to 1.18 times the time of OpenBLAS and 0.94 to 1.87 times
that of MKL.

- **Large matrices.** Packing removes the loss of the unpacked driver. From
  512 to 2048, the packed tiles keep their speed (0.50 to 0.55 of the peak for
  the budget tile, 0.67 to 0.75 for the 4 × 6 tile), where the unpacked
  default falls to 0.04 to 0.21. Every pair of flags runs at the speed of `A*B`.
  `transpose(A)*B`, which the unpacked driver reads one element at a time,
  runs at 0.71 to 0.73 of the peak.
- **Against the libraries.** The packed 4 × 6 tile takes 0.83 to 0.98 of the
  time of OpenBLAS at 128 to 512, and 1.08 to 1.16 of it from 1024 on. It takes
  1.07 to 1.19 of the time of MKL from 256 on.
- **Plan criteria (section 3.9).** "At least equal to OpenBLAS above 256" is
  met at 512, not from 1024 on. The 85% of the peak is a target for the M1,
  which is not measured. The isolated tile reached 0.90 to 0.94 of the peak
  (record of the tile).
- **Packing.** It takes 5.7% of the time of a 1024 × 1024 Float64 product
  with the operands as stored, and 10.2% with both transposed
  (`pack_time.txt`), above the plan's 5% (section 3.8). Both routines copy one
  element at a time.

## Alternative parameter choices

- **Block sizes.** With the 4 × 6 Float64 tile at 1024 × 1024, `kc` of 256
  or 384 and `mc` of 96 to 384 ran at 84 to 87 GF/s, and the 3 × 8 tile at 82
  to 85. The block sizes are not the limit there.
- **Prefetching the tile of `C`.** A software prefetch of the columns of the
  tile of `C` at the start of `gemm_tile!` halved the speed of the 4 × 6 tile,
  to 54 GF/s packed and 41 unpacked at 128. Its loop had the same
  instructions and no stack access. The prefetch was removed.
