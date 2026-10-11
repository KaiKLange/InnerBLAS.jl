# Vectorized packing of gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: `8984992`, clean tree. Julia 1.13.0 on an Intel Xeon
W-2145 (Skylake-SP, AVX-512), one thread, pinned to core 6 on an otherwise
idle machine. The FMA peak is 118 GF/s for Float64 and 236 GF/s for Float32
(`doc/measurements/gemm_tile_skylake-avx512_20261004`).

`8984992` copies whole micro-panels of an operand with unit-stride columns by
vectors, and where the operand and the panel have different orders, it
transposes blocks of 64 bytes in registers. The previous record,
`doc/measurements/gemm_packed_skylake-avx512_20261004` (source `f598880`),
measured the same driver with packing one element at a time. Packing moves
values only, so both give the same bits.

## Method

`pack_time.jl` is the script of the previous record: it times a 1024 × 1024
Float64 `gemm!` with `Packed{8,4,6,2}(128, 256, 2048)` and the packing
routines alone on the same blocks. `packed_innerblas.tsv` is the output of
`../gemm_packed_skylake-avx512_20261004/packed_compare.jl innerblas`, which
times the default `Unpacked`, `Packed{W,1,6,1}(128, 256, 2048)` and
`Packed{W,4,6,2}(192, 256, 2048)` on square matrices of 128 to 2048, for the
four pairs of flags, in Float64 and Float32. OpenBLAS and MKL were not
measured again: the comparisons use `packed_openblas.tsv` and `packed_mkl.tsv`
of the previous record, measured on the same machine on the same day. From the
repository root, the commands were:

```sh
D=doc/measurements/gemm_packing_skylake-avx512_20261004
taskset -c 6 julia --project=bench $D/pack_time.jl > $D/pack_time.txt
OPENBLAS_NUM_THREADS=1 taskset -c 6 julia --project=bench \
    doc/measurements/gemm_packed_skylake-avx512_20261004/packed_compare.jl innerblas \
    > $D/packed_innerblas.tsv
```

## Results

The share of packing in the 1024 × 1024 Float64 product (`pack_time.txt`):

| flags | packing of B (ms) | packing of A (ms) | share | share one element at a time |
|---|---|---|---|---|
| NN | 0.643 | 0.369 | 4.1% | 5.7% |
| TT | 0.841 | 0.451 | 5.3% | 10.2% |

GF/s of the packed 4 × 6 tile, Float64, with the fraction of the peak, the
previous record's GF/s, and the time divided by that of each library:

| flags | n | GF/s | previous | OpenBLAS ratio | MKL ratio |
|---|---|---|---|---|---|
| NN | 128 | 84.0 (0.71) | 75.5 | 0.78 | 1.26 |
| NN | 512 | 92.1 (0.78) | 88.2 | 0.92 | 1.03 |
| NN | 1024 | 89.5 (0.76) | 86.0 | 1.06 | 1.06 |
| NN | 2048 | 87.4 (0.74) | 85.9 | 1.14 | 1.11 |
| NT | 1024 | 84.4 (0.72) | 79.6 | 1.01 | 1.09 |
| TN | 128 | 82.9 (0.70) | 74.0 | 0.74 | 0.92 |
| TN | 1024 | 87.8 (0.74) | 83.8 | 1.05 | 1.10 |
| TT | 128 | 80.2 (0.68) | 70.4 | 0.75 | 0.95 |
| TT | 1024 | 87.9 (0.74) | 78.9 | 0.97 | 1.07 |
| TT | 2048 | 85.3 (0.72) | 83.9 | 1.11 | 1.13 |

- **Packing.** The share fell below the plan's 5% (section 3.8) with the
  operands as stored, and to 5.3% with both transposed. The rest of the
  transposed case is the copy of `Bᵀ`: each row of a micro-panel is 48 bytes
  of a column of `B`, and the copy moves to the next column after them, where
  the copy of `B` as stored reads each column in a stream. Copying 1 to 64
  micro-panels per column took 1.37 to 0.87 ms, best at 4 to 8, and a
  software prefetch of the columns 2 to 16 steps ahead did not shorten it.
- **Speed.** The packed 4 × 6 tile is faster in every case of the `.tsv`: by 1
  to 14% in Float64 and 2 to 37% in Float32, most at 128 and with a
  transposed `B`. It reaches 0.68 to 0.78 of the peak in Float64 and 0.65 to
  0.80 in Float32, and every pair of flags runs within 0.07 of the peak of
  `A*B`. The budget tile packed reaches 0.48 to 0.55 of the peak in Float64
  and 0.47 to 0.57 in Float32. The default `Unpacked` does not pack and is
  unchanged within the spread of repeated runs.
- **Against the libraries.** The packed 4 × 6 tile takes 0.74 to 0.93 of the
  time of OpenBLAS up to 512, 0.97 to 1.06 at 1024 and 1.11 to 1.14 at 2048 in
  Float64, and 1.03 to 1.13 of the time of MKL from 256 on. The plan's
  criterion of section 3.9, at least equal to OpenBLAS above 256, holds
  to 512 and within 6% at 1024.
