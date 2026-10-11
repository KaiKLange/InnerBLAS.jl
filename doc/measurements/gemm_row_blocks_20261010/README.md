# Blocks of the rows of A by register file, Xeon W-2145 and AArch64 code

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-10. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with package images of one partition (section 1.5 of the
implementation plan), each from a clone of its own and a depot of its own.
`skylake.txt` ran native code, and `haswell.txt` code for `-C haswell`, 16
registers of 32 bytes: 512 bytes, the register file of AVX2 and the size of
that of NEON (32 registers of 16 bytes).

## Purpose

With `op(A)` transposed, the unpacked tiles read the rows of `A` in blocks
of `W` steps transposed in registers
(`doc/measurements/gemm_rows_transposed_skylake-avx512_20261009`). A review
on an Apple M1 found that `transpose(A)*B` with the default unpacked
algorithm took longer with the blocks than with one element at a time:

| type | m × n × k | one element | blocks of W steps |
|---|---|---|---|
| Float64 | 96 × 96 × 96 | 51.29 μs | 67.88 μs |
| Float64 | 64 × 64 × 256 | 63.38 μs | 80.81 μs |
| Float32 | 96 × 96 × 96 | 32.21 μs | 41.87 μs |
| Float32 | 64 × 64 × 256 | 43.29 μs | 51.79 μs |

1.20 to 1.32 times as long, where the blocks took 0.64 (Float64) and 0.44
(Float32) of the time with AVX-512
(`doc/measurements/gemm_register_file_20261010`). Which block suits which
register file?

## Algorithm

The steps of a block are the parameter `KB` of `Unpacked{W,R,NR,KU,KB}`, a
power of two from 1 to `W`, `W` by default. A block of `KB < W` steps loads
`KB` contiguous elements of each row, transposes them in registers for `KB`
rows at a time, and joins the parts of the vector of each step; `KB = 1`
loads one element per lane and step. Each element receives the same
operations in the same order for every `KB`, so the bits are those of the
reference kernel. The profiles take the bytes of a row in a block from
`GEMM_ROW_BLOCK_BYTES`, and `measure_gemm_profile` times those of the given
register files with the fastest tile on a panel of rows.

## Method

`blocks.jl` times the unpacked `gemm!` with `op(A)` transposed ('T', or 'C'
for a complex type) and `A*B`, for each `KB`, with the default tiles and the
first tiles of `:avx512`, on 96 × 96 × 96 and 64 × 64 × 256, and prints the
unpacked algorithm of `measure_gemm_profile`. From the root of each clone:

```sh
taskset -c 2 julia --project=bench doc/measurements/gemm_row_blocks_20261010/blocks.jl > skylake.txt
taskset -c 2 julia -C haswell --project=bench doc/measurements/gemm_row_blocks_20261010/blocks.jl > haswell.txt
```

The first line of each output names the targets of the loaded image.
`aarch64.txt` counts the instructions of the main loop of the default real
tile on a row panel for each `KB`, compiled for an Apple M1 by the LLVM of
llvmlite 0.50 (LLVM 22) from the IR of Julia's LLVM 20:

```sh
julia --project=. doc/measurements/gemm_row_blocks_20261010/aarch64_ir.jl ir
python doc/measurements/gemm_row_blocks_20261010/aarch64_loop.py ir/Float64_*.ll ir/Float32_*.ll
```

## Findings

Time of `op(A)*B` with blocks of 16 bytes of each row divided by that with
blocks of `W` steps, default tiles (`KB` = 2 in Float64 and ComplexF32, 4 in
Float32):

| type | skylake | haswell |
|---|---|---|
| Float64 | 1.07–1.08 | 0.85–0.88 |
| Float32 | 1.10–1.15 | 0.90–0.92 |
| ComplexF32 | 1.44–1.47 | 0.71–0.72 |

ComplexF64 and the complex tiles of two vectors read one element at a time
for every `KB` and take the same time within 3%. Blocks of 32 bytes took
0.91 of the time of `W` steps in Float64 with AVX-512 and 0.90 to 0.92 with
`-C haswell`, and 1.15 and 0.92 to 0.94 in Float32. With the tile of `:avx512`,
`R = 4`, the least time with AVX-512 was at 32 bytes in Float64 (0.87 to
0.96 of `W` steps) and at 16 or 64 bytes in Float32 (0.85 and 1.07 at 16).

On AArch64 (`aarch64.txt`), per 24 fmla of the main loop of the default
tile:

| type | `KB` | instructions | loads | stack loads and stores |
|---|---|---|---|---|
| Float64 | 1 | 49 | 14 | 0 |
| Float64 | 2 | 65.5 | 12 | 4 |
| Float64 | 8 | 52.9 | 13 | 14.5 |
| Float32 | 1 | 57 | 22 | 0 |
| Float32 | 4 | 55.8 | 13.3 | 8.3 |
| Float32 | 16 | 70.8 | 22.2 | 28.6 |

With one element at a time the accumulators and the loads fit the 32
registers, and a load of a pair of lanes is one instruction. The blocks
move registers through the stack, as AVX-512's 32 registers of 64 bytes
need not.

On an Apple M1, a review of 258a35b ran `blocks.jl` and six rounds of the
default tiles in alternating order. Blocks of 16 bytes in Float32 were 17 to
23% faster than one element at a time on both shapes. Float64 was fastest
with one element at a time; its blocks of 32 bytes were 14 to 17% faster
than whole vectors.

`GEMM_ROW_BLOCK_BYTES` therefore takes whole vectors for `:avx512`, 16 bytes
for `:avx2`, and for `:neon` one element at a time in Float64 and 16 bytes
in Float32. The default takes blocks of 32 bytes in Float64, faster than
whole vectors on all three, and whole vectors in the other types. With
these, `measure_gemm_profile` chose with AVX-512 the tile of `:avx512` with
blocks of `W` steps for Float64, and for Float32 a tile of 3 vectors with
blocks of 16 bytes; with `-C haswell`, blocks of 16 bytes for the real
types and ComplexF32.

## Limits

The output of the M1 runs is in
`doc/measurements/gemm_row_blocks_m1_20261010`. `-C haswell` on this machine has the register file of AVX2 but not
its latencies and ports. Two shapes per type.
