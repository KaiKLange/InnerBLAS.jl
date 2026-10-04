# Complex register tile of the matrix product, Xeon W-2145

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

## Generated code

The vectorization test inspects the budget tile in the plain form and in the
form with both conjugations and swapped factors, with `B` by rows and by
columns. It runs with code for haswell, skylake-avx512, icelake-server,
sapphirerapids and znver3 to znver5. The loop has 24 vector FMAs per step,
no stack access and no scalar arithmetic. In AVX2 code for ComplexF64, each
step loads the 4 elements of `A` as two 32-byte vectors, separates their
parts with 4 shuffles, and broadcasts 12 parts of `B` from memory.
