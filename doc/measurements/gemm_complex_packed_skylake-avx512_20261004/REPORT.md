# Packed complex gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: the commit that adds this directory and complex
packing in `src/level3/gemm/packed.jl`. Julia 1.13.0 on an Intel Xeon W-2145
(Skylake-SP, AVX-512), pinned to core 6 with `taskset` on an otherwise idle
machine.

## Packing share and the split panel

`pack_time.jl` times a 1024 × 1024 complex `gemm!` with
`Packed{W,2,6,1}(96, 256, 2048)`, `W` elements of 64 bytes of parts
(ComplexF64 16 × 6, ComplexF32 32 × 6), and the packing it does: all of
op(B) once and all of op(A) once, since `nc >= n`. It then times the tile of
the same size alone, as `doc/measurements/gemm_complex_tile_skylake-avx512_20261004`
does, on a packed `A` with separate parts (`SplitPanel`) and on interleaved
elements, with `B` by rows. The command, from the repository root, was:

```sh
D=doc/measurements/gemm_complex_packed_skylake-avx512_20261004
taskset -c 6 julia --project=bench $D/pack_time.jl > $D/pack_time.txt
```

| type | flags | total | packing of B | packing of A | share |
|---|---|---|---|---|---|
| ComplexF64 | NN | 90.8 ms | 1.60 ms | 1.47 ms | 3.4% |
| ComplexF64 | CC | 90.4 ms | 2.11 ms | 1.10 ms | 3.5% |
| ComplexF32 | NN | 44.9 ms | 0.70 ms | 0.37 ms | 2.4% |
| ComplexF32 | CC | 45.1 ms | 0.89 ms | 0.45 ms | 3.0% |

The plan's criterion, less than about 5% above size 512, is met. Packing one
element at a time, before the vector packing of this commit, took 5.2% to
10.2% in an exploratory run of the same script.

| tile | kc | interleaved `A` | split `A` |
|---|---|---|---|
| ComplexF64 16 × 6 | 128 | 0.73 | 0.81 |
| ComplexF64 16 × 6 | 256 | 0.78 | 0.87 |
| ComplexF32 32 × 6 | 128 | 0.72 | 0.81 |
| ComplexF32 32 × 6 | 256 | 0.78 | 0.87 |

Fraction of the FMA peak. The split panel removes the shuffles of the parts
of `A` and gains 0.08 to 0.09 of the peak. The 1024 × 1024 ComplexF64
product above runs at 0.80 of the peak.

## Against OpenBLAS and MKL

Source: `19713b8`, clean tree, one BLAS thread, each backend in its own
process pinned to core 6. `packed_compare.jl` times `C = α*op(A)*op(B) + β*C`
on square matrices of `n = 128` to 1024, with `α = 1` and `β = 0.5`, for five
pairs of flags in ComplexF64 and ComplexF32: the default `Unpacked`, `Packed`
with the complex budget tile (32-byte vectors of parts by 6 columns) and with
the tile of 2 vectors of 64-byte parts by 6 columns, both with
`(mc, kc, nc) = (96, 256, 2048)`, and the libraries:

```sh
D=doc/measurements/gemm_complex_packed_skylake-avx512_20261004
for b in innerblas openblas mkl; do
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL taskset -c 6 \
        julia --project=bench $D/packed_compare.jl $b > $D/packed_$b.tsv
done
```

Time per call, the ratios of the 2 × 6 tile to the libraries (below 1,
InnerBLAS is faster), and its fraction of the FMA peak, 118 GF/s for
ComplexF64 and 236 GF/s for ComplexF32 at 8 flops per complex multiply-add:

| type | flags | n | unpacked default | packed budget | packed 2x6 | OpenBLAS | MKL | 2x6 / OpenBLAS | 2x6 / MKL | 2x6 fraction of peak |
|---|---|---|---|---|---|---|---|---|---|---|
| ComplexF64 | NN | 128 | 488 µs | 417 µs | 199 µs | 219 µs | 173 µs | 0.91 | 1.15 | 0.72 |
| ComplexF64 | NN | 256 | 7.38 ms | 3.25 ms | 1.47 ms | 1.63 ms | 1.34 ms | 0.90 | 1.09 | 0.78 |
| ComplexF64 | NN | 512 | 65 ms | 25.2 ms | 11.3 ms | 11.9 ms | 10.5 ms | 0.95 | 1.08 | 0.80 |
| ComplexF64 | NN | 1024 | 1.13 s | 201 ms | 91 ms | 91.1 ms | 82.3 ms | 1.00 | 1.11 | 0.80 |
| ComplexF64 | NC | 128 | 558 µs | 417 µs | 199 µs | 220 µs | 174 µs | 0.90 | 1.14 | 0.72 |
| ComplexF64 | NC | 256 | 7.71 ms | 3.26 ms | 1.49 ms | 1.71 ms | 1.35 ms | 0.88 | 1.11 | 0.76 |
| ComplexF64 | NC | 512 | 71.4 ms | 25.4 ms | 11.5 ms | 12.3 ms | 10.5 ms | 0.94 | 1.10 | 0.79 |
| ComplexF64 | NC | 1024 | 1.38 s | 201 ms | 93.1 ms | 93.6 ms | 82.9 ms | 0.99 | 1.12 | 0.78 |
| ComplexF64 | CN | 128 | 625 µs | 414 µs | 195 µs | 216 µs | 172 µs | 0.90 | 1.14 | 0.73 |
| ComplexF64 | CN | 256 | 5.13 ms | 3.25 ms | 1.49 ms | 1.62 ms | 1.32 ms | 0.92 | 1.13 | 0.76 |
| ComplexF64 | CN | 512 | 39.3 ms | 25 ms | 11.2 ms | 12.1 ms | 10.3 ms | 0.93 | 1.09 | 0.81 |
| ComplexF64 | CN | 1024 | 331 ms | 200 ms | 92 ms | 92 ms | 81.2 ms | 1.00 | 1.13 | 0.79 |
| ComplexF64 | TT | 128 | 527 µs | 414 µs | 197 µs | 220 µs | 174 µs | 0.89 | 1.13 | 0.72 |
| ComplexF64 | TT | 256 | 6.83 ms | 3.25 ms | 1.47 ms | 1.68 ms | 1.35 ms | 0.87 | 1.09 | 0.77 |
| ComplexF64 | TT | 512 | 61.8 ms | 25.1 ms | 11.3 ms | 12.4 ms | 10.5 ms | 0.91 | 1.07 | 0.81 |
| ComplexF64 | TT | 1024 | 1.14 s | 201 ms | 89.8 ms | 94.2 ms | 83.2 ms | 0.95 | 1.08 | 0.81 |
| ComplexF64 | CC | 128 | 528 µs | 414 µs | 200 µs | 220 µs | 174 µs | 0.91 | 1.14 | 0.71 |
| ComplexF64 | CC | 256 | 5.95 ms | 3.24 ms | 1.48 ms | 1.71 ms | 1.35 ms | 0.87 | 1.10 | 0.77 |
| ComplexF64 | CC | 512 | 64.9 ms | 25.1 ms | 11.5 ms | 12.5 ms | 10.5 ms | 0.92 | 1.09 | 0.79 |
| ComplexF64 | CC | 1024 | 1.14 s | 201 ms | 91.7 ms | 91.8 ms | 83.2 ms | 1.00 | 1.10 | 0.79 |
| ComplexF32 | NN | 128 | 257 µs | 200 µs | 93.7 µs | 119 µs | 82 µs | 0.79 | 1.14 | 0.76 |
| ComplexF32 | NN | 256 | 2.28 ms | 1.54 ms | 713 µs | 864 µs | 661 µs | 0.83 | 1.08 | 0.80 |
| ComplexF32 | NN | 512 | 30.5 ms | 11.8 ms | 5.54 ms | 5.77 ms | 5.05 ms | 0.96 | 1.10 | 0.82 |
| ComplexF32 | NN | 1024 | 252 ms | 95.2 ms | 44.6 ms | 45 ms | 40.2 ms | 0.99 | 1.11 | 0.82 |
| ComplexF32 | NC | 128 | 270 µs | 198 µs | 93.5 µs | 122 µs | 82.8 µs | 0.77 | 1.13 | 0.76 |
| ComplexF32 | NC | 256 | 2.44 ms | 1.55 ms | 719 µs | 844 µs | 664 µs | 0.85 | 1.08 | 0.79 |
| ComplexF32 | NC | 512 | 33.7 ms | 11 ms | 5.56 ms | 5.84 ms | 5.13 ms | 0.95 | 1.08 | 0.82 |
| ComplexF32 | NC | 1024 | 308 ms | 95.8 ms | 45.2 ms | 46.5 ms | 41.5 ms | 0.97 | 1.09 | 0.81 |
| ComplexF32 | CN | 128 | 268 µs | 202 µs | 95.4 µs | 122 µs | 83.2 µs | 0.78 | 1.15 | 0.75 |
| ComplexF32 | CN | 256 | 2.12 ms | 1.54 ms | 717 µs | 852 µs | 658 µs | 0.84 | 1.09 | 0.79 |
| ComplexF32 | CN | 512 | 18.5 ms | 11.8 ms | 5.42 ms | 5.71 ms | 5.08 ms | 0.95 | 1.07 | 0.84 |
| ComplexF32 | CN | 1024 | 148 ms | 94.7 ms | 44.3 ms | 43.2 ms | 40 ms | 1.03 | 1.11 | 0.82 |
| ComplexF32 | TT | 128 | 267 µs | 200 µs | 93.9 µs | 122 µs | 84.3 µs | 0.77 | 1.11 | 0.76 |
| ComplexF32 | TT | 256 | 2.36 ms | 1.54 ms | 719 µs | 854 µs | 665 µs | 0.84 | 1.08 | 0.79 |
| ComplexF32 | TT | 512 | 31.7 ms | 11.8 ms | 5.58 ms | 5.79 ms | 5.13 ms | 0.96 | 1.09 | 0.82 |
| ComplexF32 | TT | 1024 | 240 ms | 95.1 ms | 44.9 ms | 45 ms | 41.3 ms | 1.00 | 1.09 | 0.81 |
| ComplexF32 | CC | 128 | 267 µs | 201 µs | 94 µs | 122 µs | 84.3 µs | 0.77 | 1.11 | 0.76 |
| ComplexF32 | CC | 256 | 2.39 ms | 1.55 ms | 715 µs | 826 µs | 667 µs | 0.87 | 1.07 | 0.80 |
| ComplexF32 | CC | 512 | 29.4 ms | 11.8 ms | 5.53 ms | 5.78 ms | 5.08 ms | 0.96 | 1.09 | 0.82 |
| ComplexF32 | CC | 1024 | 241 ms | 95.1 ms | 44.8 ms | 45.1 ms | 41.2 ms | 0.99 | 1.09 | 0.81 |

- **Packed, 2 × 6 tile.** 0.71 to 0.84 of the peak at every size and pair of
  flags; 0.77 to 1.03 times the time of OpenBLAS, and 1.07 to 1.15 times
  that of MKL. Conjugation and transposition cost nothing measurable, since
  packing applies them.
- **Packed, budget tile.** 0.34 to 0.38 of the peak: its 32-byte vectors fill
  half of the AVX-512 registers (`gemm_complex_tile_skylake-avx512_20261004`).
- **Unpacked default.** From `n = 256` on, 1.4 to 6.9 times the time of the
  packed budget tile, because it reads the panels of `A` again for every
  group of columns.

## Specialization budget

`bench/budget.jl` at `19713b8`
(`budget_skylake-avx512_20261004_innerblas_c1_0602faea.toml`): precompile
41.9 s, package image 47.2 MB, load 157 ms, 8254 method specializations,
against 41.8 s, 47.1 MB, 157 ms and 8246 at `dd64b02`. The precompile
workload does not run `Packed`, so complex packing adds little to the image.
