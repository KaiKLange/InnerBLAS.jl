# Alignment peeling of `Fast` on a Xeon W-2145, November 1, 2026

These measurements are the evidence for the sizes from which `Fast()` peels
the head of a misaligned operand (`Peeled`, `src/fast_peel.jl`): `asum`, the
complex dot products, and `gemv!` with `'T'` or `'C'`.

## Method

The machine is an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and
1 MiB private L2), Julia 1.13.0, one thread pinned to core 2, automatic
bounds checks. The loops compiled in the process were padded against the
JCC erratum:

```sh
export JULIA_LLVM_ARGS=-x86-branches-within-32B-boundaries
taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl level1 > 2026-11-01_xeon_alignment_peeling_level1.txt
taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl gemv > 2026-11-01_xeon_alignment_peeling_gemv.txt
```

Without the padding, `asum` of Float64 took 0.6 of the misaligned default
time where the aligned default took 0.52, from the placement of the loop
alone.

Each line gives the minimum time of the default call and of `Fast()` on
operands `off` elements past a multiple of 64 bytes, and of the default call
on aligned operands, the bound of any peeling. `gemv!` takes the rows
`off + 1:off + m` of a matrix whose leading dimension is a multiple of 64
bytes, so every column has the same offset. The ratios below are means over
the misaligned offsets (1, the middle and the last element of a cache line);
a ratio below one is faster.

## Level 1 (`Fast` / misaligned default; aligned default / misaligned default)

| bytes per operand | `asum` Float32 | Float64 | ComplexF32 | ComplexF64 | `dotc` ComplexF32 | ComplexF64 |
|---|---|---|---|---|---|---|
| 16 KiB | 1.00; 0.95 | 1.00; 0.96 | 1.00; 0.97 | 1.01; 0.97 | 1.00; 0.98 | **0.81**; 0.77 |
| 32 KiB | **0.86**; 0.84 | **0.87**; 0.85 | **0.86**; 0.84 | **0.97**; 0.96 | **0.74**; 0.73 | **0.64**; 0.63 |
| 64 KiB | **0.53**; 0.52 | **0.52**; 0.52 | **0.53**; 0.52 | **0.51**; 0.50 | **0.73**; 0.72 | **0.63**; 0.62 |
| 256 KiB | **0.51**; 0.52 | **0.51**; 0.51 | **0.51**; 0.51 | **0.49**; 0.49 | **0.71**; 0.71 | **0.62**; 0.62 |
| 1 MiB | **0.83**; 0.83 | **0.81**; 0.89 | **0.80**; 1.06 | **0.80**; 0.80 | **1.00**; 1.00 | **1.00**; 1.01 |

Bold entries take the head. Peeling reaches the aligned time wherever it
applies. At 16 KiB the operands of `asum` and of the ComplexF32 dot product
stay in L1, where misalignment costs at most 5%, and the single accumulator
chain of the ComplexF32 dot product limits its loop: there a head took 1.02
to 1.05 of the time in an earlier run, so `PEEL_DOT_BYTES ÷ U` starts it at
32 KiB. The two operands of the dot products at 1 MiB come from L3, whose
bandwidth, not the alignment, limits the loop.

## `gemv!` with `'T'` (`'C'` for complex types)

`Fast` / misaligned default at the measured shapes; bold entries take the
head (columns of at least 16 vectors, matrices of at least 16 KiB):

| m × n | Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---|---|---|---|
| 128 × 32 | 1.04 | **0.72** | 1.01 | **0.88** |
| 128 × 256 | 1.00 | **0.61** | 1.00 | **0.86** |
| 256 × 32 | **0.79** | **0.54** | **0.88** | **0.77** |
| 256 × 256 | **0.65** | **0.52** | **0.86** | **0.92** |
| 512 × 4 | 1.08 | **0.95** | **0.98** | **0.79** |
| 512 × 32 | **0.56** | **0.51** | **0.77** | **0.72** |
| 512 × 256 | **0.57** | **0.83** | **0.89** | **1.00** |
| 2048 × 4 | **0.44** | **0.51** | **0.64** | **0.63** |
| 2048 × 32 | **0.50** | **0.52** | **0.64** | **0.86** |
| 2048 × 256 | **1.00** | **1.00** | **1.00** | **1.00** |

Shorter columns and smaller matrices take no head: with the two masked steps
per column of the peeled form they took 1.02 to 1.27 of the time in a run
with lower thresholds. The matrices of 2 MiB and more come from L3.

Below the thresholds `Fast()` runs the default kernel. The calls of under
50 ns there gave ratios from 0.9 to 1.25 in this script, which differ from
process to process by the placement of the separately compiled code; an
interleaved comparison of both calls in one process gave 0.98 to 1.02 for
Float32 and Float64 matrices of 16 × 4 to 64 × 32.

## Limits

One machine. An Apple M1 loads unaligned vectors without a penalty, so the
peeled forms can only cost there; the sizes are not yet measured on it
(`doc/implementation_plan.md`).
