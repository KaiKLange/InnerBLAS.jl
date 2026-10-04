# Packed complex gemm!, Xeon W-2145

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
