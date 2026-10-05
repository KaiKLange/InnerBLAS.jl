# Block sizes of the packed gemm! with concurrent callers, Xeon W-2145

Date: 2026-10-05. Source: the commit that adds this directory. Julia 1.13.0
on an Intel Xeon W-2145: 8 cores, a private 1 MiB L2 per core and an 11 MiB
L3 that the cores share. The process ran on CPUs 0 to 7, one per core, with
`taskset`, on an otherwise idle machine; Linux placed the Julia threads.

## Question

`Packed` and the default `BySize` take `mc` for a packed block of `op(A)` of
about 384 KiB and `nc = 2048` (`PACKED_A_BYTES`, `PROFILE_NC`), measured
with one caller (`gemm_packed_skylake-avx512_20261004`). Callers of InnerBLAS
run on several threads at once and share the caches above L2, so blocks
sized for one caller could be too large for several. `kc` is `PROFILE_KC`
in every configuration, so every configuration gives the same bits; `mc`
and `nc` change only the speed.

## Method

`blocks.jl` runs 1, 2, 4 and 8 callers at once, each on its own thread with
its own 1024 × 1024 matrices and workspace, all starting together after a
barrier in each of 5 rounds. It times `Packed` with the default tile and with
the tile of `gemm_profile(T, :avx512)`, for packed blocks of `op(A)` of
about 96, 192, 384 and 768 KiB, rounded down to whole micro-panels (64 KiB
for the 32-row tile), and `nc` from 256 to 4096: 320 configurations for
Float64 and ComplexF64. The command, from the repository root, was:

```sh
taskset -c 0-7 julia --project=bench -t8 \
    doc/measurements/gemm_callers_skylake-avx512_20261005/blocks.jl \
    > doc/measurements/gemm_callers_skylake-avx512_20261005/blocks.tsv
```

## Results

GF/s per caller, from the median span of the rounds; the default and the
worst configuration as fractions of the best for that caller count:

| type | tile | callers | best GF/s per caller | best A KiB, nc | default 384 KiB, 2048 | worst of the grid |
|---|---|---|---|---|---|---|
| Float64 | default | 1 | 66.0 | 768, 2048 | 0.98 | 0.82 (96, 256) |
| Float64 | default | 2 | 63.4 | 384, 1024 | 1.00 | 0.82 (96, 256) |
| Float64 | default | 4 | 59.6 | 384, 4096 | 0.99 | 0.80 (768, 2048) |
| Float64 | default | 8 | 51.8 | 384, 4096 | 0.96 | 0.85 (768, 256) |
| Float64 | avx512 | 1 | 90.3 | 768, 4096 | 1.00 | 0.84 (768, 256) |
| Float64 | avx512 | 2 | 84.3 | 384, 2048 | 1.00 | 0.73 (768, 256) |
| Float64 | avx512 | 4 | 77.3 | 384, 4096 | 0.99 | 0.66 (768, 512) |
| Float64 | avx512 | 8 | 66.0 | 192, 512 | 0.94 | 0.71 (768, 256) |
| ComplexF64 | default | 1 | 43.5 | 192, 1024 | 0.99 | 0.92 (192, 256) |
| ComplexF64 | default | 2 | 42.6 | 192, 4096 | 0.98 | 0.93 (96, 256) |
| ComplexF64 | default | 4 | 40.5 | 768, 1024 | 0.99 | 0.88 (96, 2048) |
| ComplexF64 | default | 8 | 39.4 | 384, 2048 | 1.00 | 0.83 (96, 4096) |
| ComplexF64 | avx512 | 1 | 93.4 | 384, 2048 | 1.00 | 0.89 (768, 256) |
| ComplexF64 | avx512 | 2 | 90.8 | 384, 4096 | 1.00 | 0.91 (64, 2048) |
| ComplexF64 | avx512 | 4 | 86.3 | 768, 2048 | 0.98 | 0.72 (64, 2048) |
| ComplexF64 | avx512 | 8 | 72.7 | 64, 256 | 1.00 | 0.68 (64, 4096) |

- **The default is near the best at every caller count**: 0.94 to 1.00 of the
  best configuration, 0.94 for the AVX-512 Float64 tile with 8 callers. The
  configurations best over all caller counts differ from it by at most 4%,
  about the variation between rounds.
- **`mc`**: a block of 384 KiB is best or within 2% at every caller count.
  The packed block of `op(A)` stays in the L2, which each core has to
  itself, so the callers do not divide it.
- **`nc`**: from 1024 to 4096 the speeds are within a few percent; 256 loses
  up to 13% and 512 up to 6%, from packing `op(A)` again for every block of
  columns.
- **Scaling**: each caller's rate falls from 1 to 8 callers by 10% to 27%:
  Float64 with the AVX-512 tile from 90 to 66 GF/s, with the default tile
  from 66 to 52, ComplexF64 from 93 to 73 and from 44 to 39. The fall is the
  same for every block size, so the block sizes cannot recover it; the
  lower clock rate with every core active and the shared L3 and memory are
  likely causes, which this run did not measure.

The block sizes stay as they are. On a machine whose L2 the cores share,
such as the M1, whose 12 MiB L2 four performance cores share, four callers'
packed blocks of `op(B)` at `nc = 2048` (4 MiB each in Float64) exceed it;
there the block sizes may depend on the number of callers. The script takes
the numbers of callers and the register file of the profile as arguments for
such a run (`blocks.jl 1,2,4 neon` with `-t4`).
