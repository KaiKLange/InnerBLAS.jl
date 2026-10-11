# Thresholds of the default gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: the commit that adds this directory and
`src/level3/gemm/bysize.jl`. Julia 1.13.0 on an Intel Xeon W-2145
(Skylake-SP, AVX-512), pinned to core 6 with `taskset` on an otherwise idle
machine.

`crossover.jl` times, for each BLAS type, the flags NN, TN and TT and a set of
shapes, the default algorithm of `gemm!` without a workspace, which runs the
unpacked driver on blocks of 256 steps, and `BySize` with thresholds 0 and a
workspace, which runs the packed driver; both with the default tiles, and
both with the same bits. The last column states whether the default packs
the shape when the call has a workspace. The command, from the repository
root, was:

```sh
D=doc/measurements/gemm_bysize_skylake-avx512_20261004
taskset -c 6 julia --project=bench $D/crossover.jl > $D/crossover.tsv
```

## Results

The ratio is the time of the unpacked driver divided by that of the packed
driver: above 1, packing is faster.

- **Square.** Packing becomes faster between `n = 16` and 96: from 16 with
  TN (32 in ComplexF32), whose unpacked driver reads the rows of `A` one
  element at a time, and from 24 to 96 with NN and TT. At `n = 1024` the ratio is 2.6 to 3.0 with NN
  and TT and 1.7 to 6.6 with TN.
- **One small dimension, the others 512.** The unpacked driver's tiles run
  down `m` (NN, TN) or `n` (TT, which computes `Cᵀ = B A`). With fewer than
  64 of these rows, packing is slower by up to 2.9 times: it copies each
  element of `op(B)` once for all the rows. With 64 rows or more, it is
  faster with as few as 16 of the other dimensions, by up to 4.1 times with
  few columns and 3.7 times with a short inner dimension, the most with TN;
  the one exception is Float32 NN at 512 × 16 × 512, 1.04 times as slow.
- **Two small dimensions** (the corners). With NN, packing is up to 1.2 times
  slower, at 64 × 16 × 64 in Float32, and gains at most 1.14 times; with TN
  and TT it is faster at nearly every corner, by up to 2.9 times.

The defaults pack a product with at least 64 rows along the tiles, at least 16
of the other two dimensions and at least `64^3` multiply-adds
(`DEFAULT_PACK_MIN_ROWS`, `DEFAULT_PACK_MIN_DIM`, `DEFAULT_PACK_MIN_WORK`).
For the 204 cases that they pack, the packed driver takes 0.15 to 1.04 of the
time of the unpacked one; the two above 1 are Float32 NN at 64³ (1.03) and
at 512 × 16 × 512 (1.04). Of the 240 cases they leave unpacked, 70 would be
more than 1.3 times as fast packed, nearly all of them TN and TT, where the
unpacked driver is slower; the thresholds are those of NN for every pair of
flags.

The unpacked driver on blocks of 256 steps is itself faster than the
unpacked driver over the whole inner dimension for large `k`: at
`n = 1024`, ComplexF64 NN took 1.37 s over the whole dimension
(`gemm_profiles_skylake-avx512_20261004`) and about 0.5 s on blocks here.

## Specialization budget

`bench/budget.jl` at `b8e001a`
(`budget_skylake-avx512_20261004_innerblas_c1_d61ed9bc.toml`, 3 repeats)
against `19713b8` (`budget_skylake-avx512_20261004_innerblas_c1_0602faea.toml`):

| quantity | 19713b8 | b8e001a |
|---|---|---|
| precompile | 41.9 s | 52.4 s |
| package image | 47.2 MB | 51.5 MB |
| load | 157 ms | 166 ms |
| method specializations | 8254 | 8953 |

The measured precompile workload calls `gemm!` with a workspace on matrices
that the default packs, for the nine pairs of flags and the real and complex
scalars of each type, so that such a call does not compile: the packed driver
with the budget tiles, its packing routines and the unpacked driver on
blocks.
