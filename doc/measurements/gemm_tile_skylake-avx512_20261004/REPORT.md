# Register tile of the matrix product, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: the commit that adds this directory and
`src/level3/gemm/tile.jl`. Julia 1.13.0 on an Intel Xeon W-2145
(Skylake-SP, two AVX-512 FMA units), pinned to core 6 with `taskset` on an
otherwise idle machine. AVX2 code is compiled in the process with `-C haswell
--compiled-modules=no`, so the AVX-512 package image cannot be loaded
instead.

## Method

`tile_peak.jl` times `gemm_tile!` for each tile, `kc` and unroll:

- `A`: an `R W × kc` panel stored by columns.
- `B`: a `kc × NR` panel stored by rows (`RowPanel`), the layout of a packed
  `B`.
- `C`: the tile, stored by columns.
- `α = β = 1`, and every call uses the same panels.

So the panels stay in whichever cache holds them. At `kc = 128` the largest
Float64 panels take 28 KB, within the 32 KB L1. At `kc = 256` a panel of 16
or more rows no longer fits, and part of the data comes from L2.

The fraction of peak is the rate divided by the FMA peak that `fma_rate` of
`bench/calibration.jl` measures in the same process. That peak is the best of
8, 12 and 16 chains of 32- and 64-byte vectors: 118 GF/s for Float64 with
AVX-512 code and 59 GF/s with AVX2 code, 236 and 118 GF/s for Float32. The
commands, from the repository root, were:

```sh
D=doc/measurements/gemm_tile_skylake-avx512_20261004
taskset -c 6 julia --project=bench $D/tile_peak.jl > $D/tile_peak.tsv
taskset -c 6 julia -C haswell --compiled-modules=no --project=bench $D/tile_peak.jl \
    > $D/tile_peak_haswell.tsv
```

Repeated runs differ by up to about 0.05 of peak for the same case.

## Results

Fraction of the FMA peak, the better of the unrolls `KU = 1` and `KU = 2`.
"Vector bytes" is the width `W` of the tile's vectors in bytes. The tile has
`R W` rows and `NR` columns.

| Float64 tile | vector bytes | AVX-512, kc = 128 | AVX-512, kc = 256 | AVX2, kc = 128 | AVX2, kc = 256 |
|---|---|---|---|---|---|
| 8 × 4 | 64 | 0.46 | 0.48 | 0.78 | 0.83 |
| 8 × 6 | 64 | 0.63 | 0.68 | 0.90 | 0.92 |
| 8 × 8 | 64 | 0.72 | 0.61 | 0.61 | 0.61 |
| 16 × 4 | 64 | 0.76 | 0.69 | 0.59 | 0.54 |
| 16 × 6 | 64 | 0.88 | 0.72 | 0.52 | 0.50 |
| 16 × 8 | 64 | 0.84 | 0.79 | 0.44 | 0.40 |
| 16 × 12 | 64 | 0.85 | 0.88 | 0.48 | 0.46 |
| 24 × 4 | 64 | 0.90 | 0.78 | 0.57 | 0.56 |
| 24 × 6 | 64 | 0.88 | 0.92 | 0.53 | 0.53 |
| 24 × 8 | 64 | 0.88 | 0.92 | 0.46 | 0.40 |
| 32 × 4 | 64 | 0.80 | 0.84 | 0.40 | 0.41 |
| 32 × 6 | 64 | 0.89 | 0.94 | 0.41 | 0.47 |
| 4 × 8 | 32 | 0.36 | 0.39 | 0.66 | 0.70 |
| 8 × 4 | 32 | 0.38 | 0.41 | 0.78 | 0.84 |
| 8 × 6 | 32 | 0.44 | 0.44 | 0.88 | 0.92 |
| 12 × 4 | 32 | 0.46 | 0.45 | 0.92 | 0.91 |

| Float32 tile | vector bytes | AVX-512, kc = 128 | AVX-512, kc = 256 | AVX2, kc = 128 | AVX2, kc = 256 |
|---|---|---|---|---|---|
| 16 × 4 | 64 | 0.46 | 0.48 | 0.78 | 0.83 |
| 16 × 6 | 64 | 0.63 | 0.69 | 0.90 | 0.93 |
| 16 × 8 | 64 | 0.71 | 0.77 | 0.62 | 0.64 |
| 32 × 4 | 64 | 0.75 | 0.68 | 0.60 | 0.55 |
| 32 × 6 | 64 | 0.87 | 0.81 | 0.52 | 0.48 |
| 32 × 8 | 64 | 0.87 | 0.86 | 0.44 | 0.42 |
| 32 × 12 | 64 | 0.88 | 0.91 | 0.44 | 0.42 |
| 48 × 4 | 64 | 0.85 | 0.76 | 0.51 | 0.56 |
| 48 × 6 | 64 | 0.89 | 0.86 | 0.50 | 0.54 |
| 48 × 8 | 64 | 0.88 | 0.93 | 0.47 | 0.47 |
| 64 × 4 | 64 | 0.78 | 0.82 | 0.48 | 0.49 |
| 64 × 6 | 64 | 0.88 | 0.94 | 0.47 | 0.42 |
| 8 × 8 | 32 | 0.36 | 0.39 | 0.66 | 0.70 |
| 16 × 4 | 32 | 0.38 | 0.41 | 0.76 | 0.82 |
| 16 × 6 | 32 | 0.44 | 0.46 | 0.88 | 0.92 |
| 24 × 4 | 32 | 0.45 | 0.46 | 0.90 | 0.91 |

- **AVX-512 code.** Tiles of 18 to 24 accumulators reach 0.88 to 0.94 of
  the peak at `kc = 256`: Float64 32 × 6, 24 × 8, 24 × 6 and 16 × 12, and
  Float32 64 × 6, 48 × 8 and 32 × 12. This meets the plan's criterion of 90% for the best tiles. The
  budget tile, 8 × 6 for Float64 and 16 × 6 for Float32, has 6
  accumulators, fewer than the 8 that two FMA units with a latency of 4
  cycles need, and reaches 0.63 to 0.69.
- **AVX2 code.** The budget tile and the 32-byte tiles of 12 accumulators
  reach 0.88 to 0.93. Tiles of more than 6 accumulators of 64 bytes spill in
  the 16 registers and reach 0.40 to 0.64.

One tile is near its best on both register files only if it is sized for
the smaller register file, which costs about a third of the AVX-512 peak.
The tile does not change the results, so a caller can pass a tile measured
on its machine without losing reproducibility (plan, section 3.10).

The unroll `KU = 2` changes the speed of a tile by up to 0.08 of the peak in
either direction, and by different amounts in repeated runs. In this run it
moved Float64 16 × 12 at `kc = 256` from 0.79 to 0.88, and Float64 32 × 6 at
`kc = 128` from 0.89 to 0.85. For the budget tile LLVM already takes two
steps per iteration with `KU = 1`.

## Generated code

`dev/asm.jl gemm_tile Float64` and the vectorization test inspect the
budget tile. The test cases ran with code for haswell, skylake-avx512,
icelake-server, sapphirerapids and znver3 to znver5, with `B` by rows and by
columns: the loop has 6 vector FMAs per step, no stack access and no scalar
arithmetic. With 64-byte vectors, the larger tiles have no stack access in
AVX-512 code. In AVX2 code with `KU = 1` they keep 92 to 98 stack accesses
per iteration.
