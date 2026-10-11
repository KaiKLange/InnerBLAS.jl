# Complex register tile of the matrix product, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: the commit that adds this directory and the
complex tile in `src/level3/gemm/tile.jl`. Julia 1.13.0 on an Intel Xeon
W-2145 (Skylake-SP, two AVX-512 FMA units), pinned to core 6 with `taskset`
on an otherwise idle machine. AVX2 code is compiled in the process with
`-C haswell --compiled-modules=no`, so the AVX-512 package image cannot be
loaded instead.

## Method

`tile_peak.jl` times `gemm_tile!` for each complex tile, `kc` and unroll, as
`doc/measurements/gemm_tile_skylake-avx512_20261004` does for the real tile:

- `A`: an `R W × kc` panel of complex elements stored by columns.
- `B`: a `kc × NR` panel stored by rows (`RowPanel`), the layout of a packed
  `B`.
- `C`: the tile, stored by columns.
- `α = β = 1`, both complex, and the plain form of the products
  (`TileProduct{false,false,false}`). The other forms differ only in the
  signs of the FMAs and the order of two of them.
- Every call uses the same panels, so they stay in whichever cache holds
  them.

A complex multiply-add counts 8 flops, its four real FMAs. The fraction of
peak is the rate divided by the FMA peak that `fma_rate` of
`bench/calibration.jl` measures in the same process: 118 GF/s for Float64
with AVX-512 code and 59 GF/s with AVX2 code, 236 and 118 GF/s for Float32.
The commands, from the repository root, were:

```sh
D=doc/measurements/gemm_complex_tile_skylake-avx512_20261004
taskset -c 6 julia --project=bench $D/tile_peak.jl > $D/tile_peak.tsv
taskset -c 6 julia -C haswell --compiled-modules=no --project=bench $D/tile_peak.jl \
    > $D/tile_peak_haswell.tsv
```

## Results

Fraction of the FMA peak, the better of the unrolls `KU = 1` and `KU = 2`.
The tile has `R W` rows of complex elements and `NR` columns. "Bytes of
parts" is the size of a vector of `W` real or `W` imaginary parts, and
"accumulators" counts the vectors `2 R NR` of the tile.

| ComplexF64 tile | bytes of parts | accumulators | AVX-512, kc = 128 | AVX-512, kc = 256 | AVX2, kc = 128 | AVX2, kc = 256 |
|---|---|---|---|---|---|---|
| 4 × 4 | 32 | 8 | 0.35 | 0.36 | 0.73 | 0.73 |
| 4 × 6 | 32 | 12 | 0.39 | 0.38 | 0.76 | 0.75 |
| 8 × 3 | 32 | 12 | 0.37 | 0.37 | 0.57 | 0.57 |
| 4 × 8 | 32 | 16 | 0.40 | 0.41 | 0.63 | 0.63 |
| 8 × 3 | 64 | 6 | 0.63 | 0.60 | 0.63 | 0.64 |
| 8 × 4 | 64 | 8 | 0.68 | 0.67 | 0.67 | 0.63 |
| 8 × 6 | 64 | 12 | 0.74 | 0.74 | 0.63 | 0.69 |
| 16 × 3 | 64 | 12 | 0.70 | 0.72 | 0.53 | 0.55 |
| 8 × 8 | 64 | 16 | 0.73 | 0.82 | 0.67 | 0.69 |
| 16 × 4 | 64 | 16 | 0.73 | 0.76 | 0.57 | 0.58 |
| 8 × 12 | 64 | 24 | 0.75 | 0.79 | 0.67 | 0.70 |
| 16 × 6 | 64 | 24 | 0.77 | 0.81 | 0.66 | 0.68 |
| 24 × 4 | 64 | 24 | 0.75 | 0.78 | 0.58 | 0.60 |

| ComplexF32 tile | bytes of parts | accumulators | AVX-512, kc = 128 | AVX-512, kc = 256 | AVX2, kc = 128 | AVX2, kc = 256 |
|---|---|---|---|---|---|---|
| 8 × 4 | 32 | 8 | 0.28 | 0.28 | 0.71 | 0.72 |
| 8 × 6 | 32 | 12 | 0.31 | 0.32 | 0.82 | 0.80 |
| 16 × 3 | 32 | 12 | 0.32 | 0.31 | 0.57 | 0.57 |
| 8 × 8 | 32 | 16 | 0.34 | 0.34 | 0.67 | 0.65 |
| 16 × 3 | 64 | 6 | 0.64 | 0.60 | 0.62 | 0.58 |
| 16 × 4 | 64 | 8 | 0.71 | 0.67 | 0.56 | 0.56 |
| 16 × 6 | 64 | 12 | 0.73 | 0.75 | 0.62 | 0.64 |
| 32 × 3 | 64 | 12 | 0.70 | 0.72 | 0.56 | 0.57 |
| 16 × 8 | 64 | 16 | 0.77 | 0.77 | 0.65 | 0.67 |
| 32 × 4 | 64 | 16 | 0.74 | 0.78 | 0.58 | 0.59 |
| 16 × 12 | 64 | 24 | 0.78 | 0.81 | 0.68 | 0.69 |
| 32 × 6 | 64 | 24 | 0.78 | 0.82 | 0.67 | 0.69 |
| 48 × 4 | 64 | 24 | 0.76 | 0.79 | 0.59 | 0.60 |

- **Budget tile.** The default tile has 32-byte vectors of parts by 6
  columns (ComplexF64 4 × 6, ComplexF32 8 × 6). Its 12 accumulators of 32
  bytes, the two vectors of parts of `A` and the two broadcasts take the 16
  registers of AVX2, as the real budget tile does. It reaches 0.75 to 0.82
  with AVX2 code. With AVX-512 code it reaches 0.31 to 0.39, because its
  vectors fill half of a register.
- **64-byte vectors of parts.** With AVX-512 code, tiles of 16 to 24
  accumulators reach 0.76 to 0.82 at `kc = 256`. The tile of 6 accumulators,
  which has the 384 bytes of accumulators of the budget, reaches 0.58 to
  0.64 on both register files. With AVX2 code these tiles need more than the
  16 registers and reach 0.53 to 0.70.
- **Against the real tile.** The best complex tiles reach about 0.82, and
  the best real tiles 0.88 to 0.94. Per FMA, a complex tile issues twice the
  broadcasts of a real tile with as many columns, and it shuffles the parts
  of `A`. Which of these limits it is not measured.

No tile is near its best on both register files. The 32-byte budget tile
loses about half of the AVX-512 rate, and the 64-byte tiles about 0.1 of
the AVX2 rate against it. The tile changes only the speed, so a caller can
pass a tile measured on its machine (plan, section 3.10).

The unroll `KU = 2` changes the rate of a tile by -0.09 to +0.10 of the
peak, as for the real tile.

An earlier run of the same code gave rates within about 0.05 of the peak
of these for the cases compared.

## The store of `α` and `β`

A real and a complex `α` or `β` have different stores. The tile takes them as
`ScalarParts`, the parts and the kind, so one compiled tile serves the four
pairs of kinds. The tile chooses one of four stores at the start of the
store, and each store is straight-line code.

A store that branches on the kinds for each vector it stores ran the same
loop, but with twice the instructions in the tile (1178 against 563 for
ComplexF64 8 × 12). It took 460 ns against 206 ns at `kc = 16`, and 2500 ns
against 2060 ns at `kc = 256` (the same 8 × 12 tile, AVX-512 code). It saves
about 1.6 MB of package image, and is not used.

## gemm! against OpenBLAS and MKL

Source: `dd64b02`, clean tree, one BLAS thread, each backend in its own
process pinned to core 6. OpenBLAS through `LinearAlgebra.BLAS`, MKL through
MKL.jl. `gemm_compare.jl` times `C = α*op(A)*op(B) + β*C` on square
matrices of `n = 1` to 512, with `α = 1` and `β = 0.5`, for seven pairs of
flags in ComplexF64 and ComplexF32. Every call uses the same arrays, so they
stay in the cache that holds them: up to 12 MiB in ComplexF64 at `n = 512`.

For InnerBLAS the script times:

- the default, `Unpacked` with the complex budget tile (ComplexF64 4 × 6);
- two tiles of 64-byte vectors of parts: `W64x2x6`, 2 vectors by 6 columns
  (ComplexF64 16 × 6), and `W64x1x6` (ComplexF64 8 × 6);
- up to `n = 128`, the loops of the reference kernel, which complex types
  ran before `dd64b02`.

Every algorithm gives the same bits. From the repository root:

```sh
D=doc/measurements/gemm_complex_tile_skylake-avx512_20261004
for b in innerblas openblas mkl; do
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL taskset -c 6 \
        julia --project=bench $D/gemm_compare.jl $b > $D/gemm_$b.tsv
done
julia $D/ratios.jl $D/gemm_innerblas.tsv $D/gemm_openblas.tsv $D/gemm_mkl.tsv
```

`ratios.jl` prints every case; "best tile" is the faster of the two
explicit tiles. Time per call and its ratio to the libraries (below 1,
InnerBLAS is faster):

| type | flags | n | reference | default | best tile | OpenBLAS | MKL | default / OpenBLAS | default / MKL | best / OpenBLAS | best / MKL |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ComplexF64 | NN | 1 | 16.5 ns | 31.2 ns | 31.2 ns (W64x1x6) | 107.0 ns | 73.3 ns | 0.29 | 0.43 | 0.29 | 0.43 |
| ComplexF64 | NN | 8 | 865.0 ns | 246.0 ns | 160.0 ns (W64x1x6) | 361.0 ns | 342.0 ns | 0.68 | 0.72 | 0.44 | 0.47 |
| ComplexF64 | NN | 16 | 6.99 µs | 1.4 µs | 611.0 ns (W64x2x6) | 1.43 µs | 808.0 ns | 0.98 | 1.74 | 0.43 | 0.76 |
| ComplexF64 | NN | 32 | 57.0 µs | 8.07 µs | 3.42 µs (W64x2x6) | 6.43 µs | 3.62 µs | 1.25 | 2.23 | 0.53 | 0.94 |
| ComplexF64 | NN | 64 | 520.0 µs | 66.6 µs | 25.3 µs (W64x2x6) | 35.8 µs | 23.0 µs | 1.86 | 2.89 | 0.71 | 1.1 |
| ComplexF64 | NN | 128 | 4.36 ms | 524.0 µs | 205.0 µs (W64x2x6) | 219.0 µs | 172.0 µs | 2.39 | 3.04 | 0.94 | 1.19 |
| ComplexF64 | NN | 256 | - | 7.14 ms | 2.94 ms (W64x2x6) | 1.64 ms | 1.34 ms | 4.36 | 5.33 | 1.79 | 2.19 |
| ComplexF64 | NN | 512 | - | 65.0 ms | 26.9 ms (W64x2x6) | 11.9 ms | 10.6 ms | 5.46 | 6.15 | 2.26 | 2.55 |
| ComplexF64 | NC | 32 | 56.8 µs | 8.18 µs | 3.64 µs (W64x2x6) | 6.54 µs | 3.63 µs | 1.25 | 2.25 | 0.56 | 1.0 |
| ComplexF64 | NC | 128 | 4.45 ms | 549.0 µs | 226.0 µs (W64x2x6) | 222.0 µs | 173.0 µs | 2.47 | 3.17 | 1.01 | 1.3 |
| ComplexF64 | NC | 512 | - | 74.3 ms | 30.8 ms (W64x2x6) | 12.4 ms | 10.7 ms | 5.98 | 6.96 | 2.48 | 2.89 |
| ComplexF64 | TN | 32 | 57.5 µs | 11.8 µs | 4.71 µs (W64x2x6) | 6.47 µs | 3.67 µs | 1.82 | 3.2 | 0.73 | 1.28 |
| ComplexF64 | TN | 128 | 4.34 ms | 627.0 µs | 272.0 µs (W64x2x6) | 218.0 µs | 172.0 µs | 2.88 | 3.65 | 1.25 | 1.59 |
| ComplexF64 | TN | 512 | - | 39.5 ms | 23.6 ms (W64x1x6) | 12.1 ms | 10.4 ms | 3.26 | 3.82 | 1.95 | 2.28 |
| ComplexF64 | CN | 32 | 57.4 µs | 11.7 µs | 4.69 µs (W64x2x6) | 6.46 µs | 3.68 µs | 1.81 | 3.19 | 0.73 | 1.28 |
| ComplexF64 | CN | 128 | 4.37 ms | 627.0 µs | 270.0 µs (W64x2x6) | 218.0 µs | 172.0 µs | 2.88 | 3.65 | 1.24 | 1.57 |
| ComplexF64 | CN | 512 | - | 39.3 ms | 23.8 ms (W64x1x6) | 12.1 ms | 10.3 ms | 3.25 | 3.81 | 1.97 | 2.31 |
| ComplexF64 | TT | 32 | 56.6 µs | 8.38 µs | 4.16 µs (W64x2x6) | 6.5 µs | 3.69 µs | 1.29 | 2.27 | 0.64 | 1.13 |
| ComplexF64 | TT | 128 | 4.4 ms | 524.0 µs | 228.0 µs (W64x2x6) | 222.0 µs | 173.0 µs | 2.36 | 3.03 | 1.02 | 1.32 |
| ComplexF64 | TT | 512 | - | 63.6 ms | 27.5 ms (W64x2x6) | 12.5 ms | 10.5 ms | 5.09 | 6.06 | 2.2 | 2.62 |
| ComplexF32 | NN | 8 | 858.0 ns | 135.0 ns | 134.0 ns (W64x1x6) | 299.0 ns | 309.0 ns | 0.45 | 0.44 | 0.45 | 0.43 |
| ComplexF32 | NN | 32 | 57.2 µs | 4.47 µs | 1.69 µs (W64x2x6) | 4.12 µs | 2.02 µs | 1.09 | 2.21 | 0.41 | 0.84 |
| ComplexF32 | NN | 128 | 4.34 ms | 259.0 µs | 92.0 µs (W64x2x6) | 119.0 µs | 81.5 µs | 2.18 | 3.18 | 0.77 | 1.13 |
| ComplexF32 | NN | 512 | - | 31.3 ms | 13.8 ms (W64x2x6) | 5.92 ms | 5.09 ms | 5.28 | 6.14 | 2.32 | 2.7 |

In terms of the FMA peak, 118 GF/s for Float64 FMAs, and with 8 flops per
complex multiply-add:

- **Against the reference loops.** From `n = 16` to 128, the loops take 3
  to 9 times the time of the default in ComplexF64 and 7 to 17 times in
  ComplexF32, and 8 to 47 times that of the best tile. At `n = 1` the loops
  are faster, 17 ns against 31 ns.
- **Default tile.** About 0.27 of the peak from `n = 32` to 128 (NN), and
  0.14 to 0.16 at 256 and 512, where the operands no longer fit L2 and the
  panels of `A` are read again for every group of columns. It takes 1.1 to
  2.9 times the time of OpenBLAS from `n = 32` to 128, and 3 to 6 times at
  512.
- **Best tile.** 0.65 to 0.70 of the peak from `n = 32` to 128 (ComplexF64
  NN), equal to OpenBLAS at 128 and 0.84 to 1.19 times the time of MKL for
  NN in both types. At 256 and 512, 0.34
  to 0.39 of the peak, about twice the time of the libraries. Packing
  (plan, sections 3.8 and 3.9) is the remedy, as for the real types.
- **Below `n = 16`.** The default takes 0.28 to 0.96 times the time of
  OpenBLAS at every size and pair of flags, and up to 1.38 times that of MKL
  (ComplexF64 TN at `n = 12`).
- **TN and CN.** The tile reads the rows of `A` one element at a time: up to
  `n = 128`, 1.3 to 1.5 times the time of NN with the best tile in
  ComplexF64, and 1.8 to 2.1 times in ComplexF32. At 512
  ComplexF64 TN is faster than NN, because NN reads `A` again for every
  group of columns.

## Specialization budget

`bench/budget.jl` at `dd64b02` (`budget_skylake-avx512_20261004_innerblas_c1_02011c70.toml`,
3 repeats) against `a26ca06`, the commit before
(`budget_skylake-avx512_20261004_innerblas_c1_6e232bb7.toml`, 1 repeat):

| quantity | a26ca06 | dd64b02 |
|---|---|---|
| precompile | 34.8 s | 41.8 s |
| package image | 38.6 MB | 47.1 MB |
| load | 150 ms | 157 ms |
| method specializations | 7177 | 8246 |

The precompile workload compiles the complex `gemm!` for the nine pairs of
flags and four wrapper forms, with real and complex scalars. The nine pairs
give nine forms and panel layouts of the tile, each with the tiles of every
edge: 126 tiles for the two complex types. The store that branches on the
kind of each scalar per vector saves 1.6 MB of image and costs the time
stated above.

## Generated code

The vectorization test inspects the budget tile in the plain form and in the
form with both conjugations and swapped factors, with `B` by rows and by
columns. It runs with code for haswell, skylake-avx512, icelake-server,
sapphirerapids and znver3 to znver5. The loop has 24 vector FMAs per step,
no stack access and no scalar arithmetic. In AVX2 code for ComplexF64, each
step loads the 4 elements of `A` as two 32-byte vectors, separates their
parts with 4 shuffles, and broadcasts 12 parts of `B` from memory.
