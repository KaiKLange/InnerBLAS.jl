# Columns that do not start at a multiple of 64 bytes in gemv!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09, at dcf21d4. Julia 1.13.0 on an Intel Xeon W-2145
(Skylake-SP, AVX-512, 32 KiB L1 and private 1 MiB L2), pinned to core 2
with `taskset` on an otherwise idle machine, turbo off.

## Purpose

`gemv!` with `'N'` took up to 2.1 times as long for 481 or 487 rows of
Float32 as for 496, and `trsv!` up to 1.5 times as long for an order of 495
as for 496 (`doc/measurements/sizes_skylake-avx512_20261008`, finding 6).
With a leading dimension that is not a multiple of 64 bytes, the columns
start at different offsets within a cache line, and a load of 64 bytes at
the rows of a block spans two lines. Can a kernel with the same bits avoid
the cost?

## Method

`libraries.jl` times `gemv!` with `'N'` and the forward `trsv!` of InnerBLAS,
OpenBLAS and MKL on views of the first rows of a matrix whose leading
dimension is given:

```sh
taskset -c 2 julia --project=bench libraries.jl > libraries.txt
taskset -c 2 julia --project=bench libraries.jl mkl >> libraries.txt
```

`variants.jl` times kernels of the form of the blocks of `gemv!` (blocks of
`U` vectors of `W` Float64 rows whose accumulators run over all columns)
for 128 rows, 8, 96 and 400 columns and leading dimensions of 159 and 160,
with the first column at a multiple of 64 bytes. Every variant gives each
element the operations of the others, which the script checks bit for bit:

- `split`: loads at the rows, as `gemv!`;
- `shifted`: loads at multiples of 64 bytes, `U + 1` per column, and a
  shuffle of two of them into each vector of rows; the offset of a column
  cycles by `ld mod 8` elements, so in chunks of 8 columns that start at an
  offset of 0 each shuffle is a constant;
- `narrow`: vectors of 32 bytes, of which every other one spans two lines;
- `prefetch`: `split` with a prefetch of the lines of the column 4 columns
  ahead, all of them or only the last.

## Findings

| shape | InnerBLAS | OpenBLAS | MKL |
|---|---|---|---|
| Float64, 159 rows, `ld` 159 | 1580 ns | 2048 ns | 1632 ns |
| Float64, 159 rows, `ld` 160 | 786 ns | 1371 ns | 1060 ns |
| Float64, 487 rows, `ld` 487 | 5102 ns | 5374 ns | 4260 ns |
| Float64, 487 rows, `ld` 488 | 2788 ns | 3439 ns | 2614 ns |
| Float32, 481 rows, `ld` 481 | 2569 ns | 2390 ns | 2543 ns |
| Float32, 481 rows, `ld` 496 | 1172 ns | 2112 ns | 1420 ns |

With columns that do not start at a multiple of 64 bytes, InnerBLAS took
1.8 to 2.2 times as long, MKL 1.5 to 1.8 and OpenBLAS 1.1 to 1.6; InnerBLAS
took 0.97 to 1.20 times the time of MKL there. `trsv!` took 1.0 to 1.2 times as long in
all three, within the variation between runs.

The variants, in ns:

| `ld`, columns | split, U = 4 | shifted | narrow | prefetch all | prefetch last |
|---|---|---|---|---|---|
| 159, 8 | 63 | 107 | 85 | 89 | 69 |
| 159, 96 | 1306 | 1105 | 1541 | 1120 | 1339 |
| 159, 400 | 5729 | 5038 | 6586 | 5062 | 5659 |
| 160, 8 | 55 | 86 | 75 | 78 | 63 |
| 160, 96 | 645 | 915 | 1060 | 1106 | 858 |
| 160, 400 | 2907 | 4030 | 4805 | 4522 | 3654 |

With 8 columns, whose 8 KiB stay in L1, the offset costs little; from L2
the split loads took 2.0 times as long. The shuffles and the prefetches
gained 12 to 15% with 96 and 400 columns and stayed at 1.7 times the time
of columns at multiples of 64 bytes. A shuffle runs on the port of one of
the two multiply-adds of a cycle, so a vector of rows takes a cycle either
way. The narrow vectors took longer. A copy of `A` to aligned memory reads
every element once, as `gemv!` does. No variant is in the kernel: the best
would need a compiled chunk per offset cycle, 8 for Float64 and 16 for
Float32, for 12 to 15%, and would slow the columns at multiples of 64 bytes
unless chosen by the address.
