# Alignment peeling of `Fast` on a Xeon W-2145, November 1, 2026

These measurements are the evidence for the sizes from which `Fast()` peels
the head of a misaligned operand (`Peeled`, `src/fast_peel.jl`): `asum`,
`nrm2`, the dot products, `axpy_dot!`, and `gemv!` and `trmv!` with `'T'` or
`'C'`.

## Method

The machine is an Intel Xeon W-2145 (Skylake-SP, AVX-512, 32 KiB L1 and
1 MiB private L2), Julia 1.13.0, one thread pinned to core 2, automatic
bounds checks. The loops compiled in the process were padded against the
JCC erratum:

```sh
export JULIA_LLVM_ARGS=-x86-branches-within-32B-boundaries
taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl level1 > 2026-11-01_xeon_alignment_peeling_level1.txt
taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl gemv > 2026-11-01_xeon_alignment_peeling_gemv.txt
taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl trmv > 2026-11-01_xeon_alignment_peeling_trmv.txt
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

| bytes per operand | `asum` Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---|---|---|---|
| 16 KiB | 1.01; 0.94 | 1.02; 0.96 | 1.02; 0.96 | 1.03; 1.03 |
| 32 KiB | **0.90**; 0.86 | **0.88**; 0.85 | **0.87**; 0.83 | **0.98**; 0.95 |
| 64 KiB | **0.53**; 0.53 | **0.53**; 0.53 | **0.53**; 0.53 | **0.51**; 0.50 |
| 256 KiB | **0.51**; 0.50 | **0.51**; 0.51 | **0.51**; 0.51 | **0.49**; 0.49 |
| 1 MiB | **0.83**; 0.77 | **0.82**; 0.76 | **0.86**; 0.71 | **0.83**; 0.72 |

| bytes per operand | `nrm2` Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---|---|---|---|
| 16 KiB | 1.01; 0.96 | 1.01; 0.94 | 1.01; 0.93 | 1.01; 0.95 |
| 32 KiB | **0.90**; 0.87 | **0.90**; 0.88 | **0.89**; 0.87 | **0.89**; 0.87 |
| 64 KiB | **0.78**; 0.77 | **0.77**; 0.78 | **0.76**; 0.78 | **0.77**; 0.79 |
| 256 KiB | **0.77**; 0.75 | **0.77**; 0.78 | **0.77**; 0.79 | **0.77**; 0.78 |
| 1 MiB | **0.91**; 0.85 | **0.88**; 0.92 | **0.92**; 0.84 | **0.92**; 0.88 |

| bytes per operand | `dotc` Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---|---|---|---|
| 8 KiB | **0.74**; 0.64 | **0.73**; 0.62 | 1.03; 0.99 | 1.03; 0.94 |
| 16 KiB | **0.52**; 0.51 | **0.52**; 0.48 | 1.01; 1.00 | **0.82**; 0.81 |
| 32 KiB | **0.56**; 0.57 | **0.56**; 0.56 | **0.75**; 0.72 | **0.64**; 0.62 |
| 64 KiB | **0.96**; 0.95 | **0.97**; 0.97 | **0.73**; 0.72 | **0.60**; 0.59 |
| 256 KiB | **0.97**; 0.95 | **0.96**; 0.95 | **0.71**; 0.71 | **0.62**; 0.63 |
| 1 MiB | **1.00**; 1.00 | **1.00**; 1.00 | **1.00**; 1.01 | **1.00**; 1.02 |

| bytes per operand | `axpy_dot!` Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---|---|---|---|
| 8 KiB | **0.72**; 0.54 | **0.76**; 0.61 | 0.99; 0.87 | 1.00; 0.89 |
| 16 KiB | **0.61**; 0.52 | **0.61**; 0.59 | **0.91**; 0.79 | **0.82**; 0.73 |
| 32 KiB | **0.69**; 0.65 | **0.67**; 0.65 | **0.73**; 0.68 | **0.79**; 0.75 |
| 256 KiB | **0.66**; 0.65 | **0.67**; 0.66 | **0.69**; 0.69 | **0.74**; 0.74 |
| 1 MiB | **1.00**; 1.02 | **1.00**; 0.99 | **1.00**; 0.99 | **1.00**; 1.01 |

Bold entries take the head. Peeling reaches the aligned time wherever the
operands stay in L1 or L2. At 16 KiB the operands of `asum` and `nrm2` stay
in L1, where misalignment costs at most 7%, and the single accumulator chain
of the ComplexF32 dot product limits its loop: there a head took 1.02 to
1.05 of the time in an earlier run, so `PEEL_DOT_BYTES ÷ U` starts it at
32 KiB. The real dot products from 64 KiB compare with the default, which
loads misaligned real operands of that size realigned. `axpy_dot!` of a
complex type at 8 KiB gains nothing with a head, so `PEEL_AXPY_DOT_VECTORS`
counts vectors of the kernel, 16 KiB for a complex type. The operands of the
dot products at 1 MiB come from L3, whose bandwidth, not the alignment,
limits the loop; `asum` and `nrm2` read one operand and still gain there.

## `gemv!` with `'T'` (`'C'` for complex types)

`Fast` / misaligned default at the measured shapes; bold entries take the
head (columns of at least 16 vectors, matrices of at least 16 KiB):

| m × n | Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---|---|---|---|
| 128 × 32 | 1.00 | **0.71** | 1.01 | **0.87** |
| 128 × 256 | 1.00 | **0.61** | 1.00 | **0.87** |
| 256 × 32 | **0.77** | **0.54** | **0.89** | **0.76** |
| 256 × 256 | **0.65** | **0.55** | **0.87** | **0.92** |
| 512 × 4 | 1.08 | **0.97** | **1.03** | **0.78** |
| 512 × 32 | **0.55** | **0.50** | **0.77** | **0.72** |
| 512 × 256 | **0.54** | **0.85** | **0.92** | **1.00** |
| 2048 × 4 | **0.45** | **0.51** | **0.65** | **0.63** |
| 2048 × 32 | **0.50** | **0.49** | **0.64** | **0.85** |
| 2048 × 256 | **1.00** | **1.00** | **1.00** | **1.00** |

Shorter columns and smaller matrices take no head: with the two masked steps
per column of the peeled form they took 1.02 to 1.27 of the time in a run
with lower thresholds. The matrices of 2 MiB and more come from L3.

Below the thresholds the `Fast` methods select the default algorithm itself.
The calls of under 50 ns there gave ratios from 0.84 to 1.26 in this script,
which differ from process to process by the placement of the compiled code
of the two call sites; an interleaved comparison of both calls in one
process gave 0.98 to 1.03 for `gemv!` with matrices of 16 × 4 to 64 × 32 and
for `asum`, `nrm2`, `dotc` and `axpy_dot!` of 1 and 4 KiB.

## `trmv!` with `'T'` (`'C'` for complex types)

`Fast` / misaligned default, on a matrix close to the identity whose columns
start at one offset; the parts of the columns start at row 1 for `uplo = 'U'`
(a lower `op(A)`), which share one head, and below the diagonal for `'L'`,
each with a head of its own, so that the aligned default does not align them
and gives no bound. Bold entries take the head (orders of at least 16
vectors):

| n | Float32 U | L | Float64 U | L | ComplexF32 U | L | ComplexF64 U | L |
|---|---|---|---|---|---|---|---|---|
| 128 | 1.00 | 1.01 | **0.90** | **0.96** | 0.99 | 1.00 | **0.96** | **1.01** |
| 256 | **0.91** | **0.96** | **0.72** | **0.78** | **1.00** | **1.03** | **0.87** | **0.93** |
| 512 | **0.76** | **0.79** | **0.81** | **0.87** | **0.97** | **0.99** | **0.99** | **1.00** |
| 1024 | **1.01** | **1.01** | **1.01** | **1.02** | **0.99** | **1.00** | **1.01** | **1.00** |

The aligned default for `'U'` took 0.60 to 0.87 of the misaligned time at
orders 128 to 512. The matrices of order 1024 come from L3.

## Limits

These timings cover one Xeon. The later calibrated Float32 Level 1
[M1 study](2026-11-03_m1_level1.md) finds small costs in individual cases
and gains for fused AXPY_DOT. Other types and GEMV/TRMV still need stable
M1 validation; an unaligned-load cost alone does not predict the time of
the complete peeled kernel.
