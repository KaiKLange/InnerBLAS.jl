# gemm! with register files of 512 bytes, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-10. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP,
AVX-512), pinned to core 2 with `taskset` on an otherwise idle machine,
turbo off, with package images of one partition (section 1.5 of the
implementation plan), each from a clone of its own and a depot of its own.
`skylake_*` ran native code, and `haswell_*` code for `-C haswell`, 16
registers of 32 bytes: 512 bytes, the register file of AVX2 and the size
of that of NEON (32 registers of 16 bytes). `*_4382a43` ran 4382a43, the
commit before the blocks of steps of 02a069e, `*_203d1c7` ran 203d1c7, and
`*_after` the code of this record: 6f9c067, which loads and stores the
whole vectors of the edge tiles of `gemm!` without masks, and the change
of this record.

## Purpose

A review of 203d1c7 on an Apple M1 found, against fbe67a8:

- the unpacked default ComplexF64 `gemm!('C', 'N', ...)` of 96 × 96 × 96
  took 388 μs, against 284 μs (1.37 times as long);
- the unpacked `gemm_profile(ComplexF32, :neon)` (W = 8, R = 2) of
  `A*B`, 9 × 24 × 96, took 10.5 μs, against 7.1 μs (1.47 times);
- the default Float64 `BySize` with a workspace and both operands
  transposed, 15 × 262 × 3, took 1.36 times as long.

Which of these do the register file and the instruction set explain, and
which hold on this machine?

## Method

`cases.jl` times the cases above and their neighbors. From the root of
each clone:

```sh
taskset -c 2 julia --project=bench doc/measurements/gemm_register_file_20261010/cases.jl > skylake_after.txt 2>&1
taskset -c 2 julia -C haswell --project=bench doc/measurements/gemm_register_file_20261010/cases.jl > haswell_after.txt 2>&1
```

The first line of each output names the targets of the loaded image.

## Findings

Blocks of steps from the rows of `A`, the default tiles, time of
`op(A)*B` with 203d1c7 divided by that with 4382a43, on 96 × 96 × 96 and
64 × 64 × 256:

| type | skylake | haswell |
|---|---|---|
| Float64 | 0.64 | 1.01–1.03 |
| Float32 | 0.44 | 0.74–0.75 |
| ComplexF64 | 0.89–0.90 | 1.26–1.43 |
| ComplexF32 | 0.88–0.89 | 0.93 |

The default ComplexF64 tile holds 384 bytes of accumulators, and a block
of 4 steps 256 bytes more, which a register file of 512 bytes does not
hold; a load of one element moves its 16 bytes whole, so the blocks save
little. ComplexF64 loads one element at a time, as at 4382a43: its
times in `*_after` are those of 4382a43, 1.10 to 1.12 times those of
203d1c7 with AVX-512. The threshold of `rank_k_transposed` of the default
ComplexF64, which 203d1c7 changed for the blocks, is that of 4382a43
again, `PackThreshold(16, 4, 8, 0)`. The other types keep the blocks.

The edge tiles of R vectors, with the whole vectors unmasked (6f9c067):
`*_after` took 0.89 to 1.01 times the time of 203d1c7 with AVX-512 and
0.74 to 1.06 with `-C haswell`, whose masked moves are slower. NEON has
no masked load or store, and LLVM emulates each with a branch per lane;
the M1 was not measured again.

Both operands transposed: on this machine as well, the default Float64
`BySize` takes the unpacked driver for 8 to 15 rows of `C`, which took
1.9 to 2.1 times the time of the packed algorithm for 262 and 512 columns
of `C` and an inner dimension of 3. The threshold of 4382a43,
`PackThreshold(32, 16, 0, 0)`, stays: on the shapes of
`doc/measurements/gemm_both_skylake-avx512_20261009` with 8 to 15 rows of
`C`, either algorithm took as little as half the time of the other,
without a bound on the rows, columns or inner dimension that separates the
shapes where each is faster, and the threshold before,
`PackThreshold(32, 8, 1, 0)`, which packs them all, took up to 2.18 times
the time of the faster algorithm there, against up to 2.00.

## Limits

The M1 times are those of the review, on battery with Low Power Mode, and
were not measured again with this code. Code for `-C haswell` on this
machine has the register file of AVX2 but not its latencies and ports.
