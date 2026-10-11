# Masked edge tiles of gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-05. Source: the commit that adds this directory and
`gemm_tile_edge!`, against `47da687`. Julia 1.13.0 on an Intel Xeon W-2145
(Skylake-SP, AVX-512), pinned to core 6 with `taskset` on an otherwise idle
machine.

## Algorithm

After the tiles of whole vectors, the rows that remain of `C` took single
vectors of halving width, one compiled tile per width: `log2 W + 1` row
variants per layout and form of the products. With `A` by columns they now
take one tile of one vector whose loads of `A` and stores of `C` are masked
to the remaining rows, with the same operations per element and so the same
bits. With `A` by rows (`transpose(A)*B`) the remaining rows still take
tiles of halving width: the elements of a row panel are a stride apart, and
the three masked forms tried for them were slower than the halving tiles at
few rows, with `W = 16` up to 2.6 times as long when each lane was loaded
under a test, 2 times when the lanes were filled in a loop, and 9.5 times
with a masked gather.

## Specialization budget

`bench/budget.jl`, 3 repeats, on a tree with this change against `47da687`:

| quantity | 47da687 | masked edges |
|---|---|---|
| precompile | 48.8 s | 45.6 s |
| package image | 49.98 MB | 47.21 MB |
| load | 165 ms | 160 ms |
| method specializations | 8583 | 8112 |

Masked edges for every layout, the row panels included, gave 44.95 MB: the
halving tiles of the row panels cost 2.3 MB.

The records of clean trees are
`budget_skylake-avx512_20261005_innerblas_c1_9623e5e8.toml` (`47da687`) and
`budget_skylake-avx512_20261005_innerblas_c1_3324f27b.toml` (`15b6179`, this
change). The second gives the same image, 47.20 MB, but 48.7 s of
precompilation and 166 ms of load: it ran while another benchmark used a
neighboring core, so its times are not comparable; the table above is the
run on a quiet machine.

## Speed of the edges

`edges.jl` times the default `gemm!` without a workspace, which runs the
unpacked driver, with `m` from 1 to `2W + 7` and `3W + 3` rows and
`n = k = 32`, and squares of 3 to 21, for NN and TN. It ran twice on each
tree, alternating (`edges_47da687_*.txt`, `edges_masked_*.txt`), and each
time below is the lesser of the two runs. From the repository root, on each
tree:

```sh
taskset -c 6 julia --project=bench doc/measurements/gemm_edges_skylake-avx512_20261005/edges.jl
```

Time with masked edges divided by the time at `47da687`, over the values of
`m`:

| type | flags | median | min | max (m) | more than 10% slower | more than 10% faster | squares 3, 5, 7, 12, 13, 21 |
|---|---|---|---|---|---|---|---|
| Float64 | NN | 0.86 | 0.46 | 1.33 (1) | 4 of 24 | 13 of 24 | 0.64, 0.63, 0.60, 1.06, 0.74, 0.82 |
| Float64 | TN | 1.00 | 0.96 | 1.02 (4) | 0 of 24 | 0 of 24 | 1.01, 1.02, 1.03, 0.98, 1.00, 0.99 |
| Float32 | NN | 0.70 | 0.34 | 1.27 (4) | 4 of 40 | 27 of 40 | 0.64, 0.63, 0.63, 0.82, 0.52, 0.71 |
| Float32 | TN | 0.98 | 0.97 | 1.01 (5) | 0 of 40 | 0 of 40 | 1.01, 1.02, 1.01, 1.00, 1.01, 0.98 |
| ComplexF64 | NN | 1.05 | 0.83 | 1.71 (1) | 5 of 15 | 4 of 15 | 0.69, 1.14, 0.82, 0.95, 1.06, 1.02 |
| ComplexF64 | TN | 0.98 | 0.96 | 0.99 (13) | 0 of 15 | 0 of 15 | 1.00, 0.98, 0.99, 0.98, 0.98, 0.99 |
| ComplexF32 | NN | 0.89 | 0.50 | 1.51 (1) | 8 of 24 | 12 of 24 | 0.68, 0.64, 0.61, 1.14, 0.80, 0.85 |
| ComplexF32 | TN | 0.96 | 0.93 | 0.97 (1) | 0 of 24 | 0 of 24 | 1.00, 1.00, 0.97, 0.96, 0.96, 0.96 |

- **NN.** The masked tile is one call where the halving tiles were up to
  `log2 W + 1`, and is faster for most remainders: 0.70 to 0.89 of the time
  at the median for the real types and ComplexF32, 0.34 to 0.83 at best, and
  0.5 to 0.8 for most small squares. It computes a whole vector for any
  remainder, so with 1 or 2 rows left it took up to 1.3 times as long for
  the real types and 1.5 to 1.7 times for the complex ones; ComplexF64 NN,
  whose vector of 4 elements leaves at most 3 rows, is 1.05 at the median.
- **TN.** The same tiles as before: 0.93 to 1.03.
