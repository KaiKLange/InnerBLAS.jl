# `Fast()` with the timed tile on a Xeon W-2145

On x86-64 a process can time two register tiles of `gemm!` once per BLAS
element type and use the wide one where its time is below 90% of the
default tile's time (`PLAIN_WIDE_TILE`). Before the commit of this record
only a call without an algorithm read that choice. The
[record of December 20](../2026-12-20_x86_fast_gemm/README.md#choices-not-taken)
measured what an explicit `Fast()` lost by it. With this commit a public
`gemm!` call with unprofiled Fast, with `Fast()` or without an algorithm,
reads the choice. Fast with a profile and every other algorithm do not.

Results, with the full package image and AVX-512 code:

- The process chose the wide tile for all four types in every run.
- For thin outputs of tall products with more than one inner step, `Fast()`
  took 0.64 of the time of Fast with the default tile (0.45 to 1.15 over 36
  cases), and 0.66 (0.48 to 1.22) with two callers. For square products of
  orders 16 to 256 it took 0.62 (0.43 to 1.03), and 0.63 with two callers.
  The complex types gain most: 0.56 and 0.49, against 0.73 and 0.77 for the
  real types.
- A call without an algorithm takes the time of `Fast()`: 1.00 (0.98 to
  1.02) in both groups.
- MKL took 0.84 of the `Fast()` time for the thin outputs (0.55 in the
  record of December 20) and 1.05 for the square products (0.66). OpenBLAS
  took 1.16 and 1.15.
- Every call gave the bits of Fast with the default tile.
- The entry point reads one atomic value more. Products of orders 4 and 8
  that keep the default tile took 0.1 to 20 ns longer across the trees, 5 ns
  on average, at 54 to 157 ns per call.
- The first `Fast()` call of a process without a workspace times the tiles:
  0.45 ms in place of 0.11 ms for `Float64`, 0.94 ms in place of 0.19 ms
  for `ComplexF32`. A call with a workspace never times.
- The library grew by 1,460,312 bytes (0.2%).
- The wide tile is slower for one group of products: updates (`beta != 0`)
  of real products whose rows end in a masked vector after one to three
  whole vectors, 9 to 15 and 17 to 31 rows of `Float64`. With 4 to 64
  columns it took 1.45 of the default tile's time for one to two vectors
  (1.00 to 2.13) and 1.09 for two to four (0.75 to 1.52). The call without
  an algorithm had this cost before this commit; `Fast()` has it now. A
  masked store covers the bytes of its whole vector, which reach into the
  next column, and the load of that column waits for the store. The
  [record of the store order](../2026-12-21_x86_masked_stores/README.md)
  measures the commit that removes this wait for real tiles.

## Trees and method

Two trees were built with the full precompile workload in private depots:

| Tree | Source |
|:--|:--|
| `fast` | `0085344b`, before the change |
| `tile` | the commit of this record |

### Builds

| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |
|:--|--:|--:|--:|
| fast | 16:55 | 9.66 | 667,129,904 |
| tile | 18:09 | 9.67 | 668,590,216 |

Other work ran during the builds, so the build times do not compare the
trees. The library of `tile` holds the entry points of the wide tile for
the calls with `Fast()` of the precompile workload.

A process runs on two physical cores (`taskset -c 2,3`, `-t2`), with
address randomization off and one thread in the BLAS library. `tile.jl`
measures all methods of a case in one process, in a random order in each
of 15 rounds, and reports the median over the last 11 rounds of the ratio
of two methods in the same round. Its products are the update
`C = C - A*B'` with scalars of the element type and a workspace of the
size of the query of `Fast()`. A second measurement of `Fast()` in each
case (`control`) gave 0.98 to 1.05 of the first with one caller, 0.94 to
1.05 with two and 0.97 to 1.12 in the process with MKL.

## `Fast()` beside the default tile

The default tile is `Fast(gemm_profile(T, :default))`, which reads no
choice. Ratios are geometric means with the range over the cases.

| Products | Cases | Fast() / default tile | two callers | Call without an algorithm / Fast() | OpenBLAS / Fast() | MKL / Fast() |
|:--|--:|--:|--:|--:|--:|--:|
| Thin: 1,024 to 16,384 rows, 16 columns, 8 to 48 steps | 36 | 0.64 (0.45–1.15) | 0.66 (0.48–1.22) | 1.00 (0.98–1.02) | 1.16 (0.70–2.48) | 0.84 (0.61–1.30) |
| Thin, one inner step | 12 | 1.01 (0.96–1.05) | 1.01 (1.00–1.05) | 1.00 (0.99–1.01) | 1.38 (1.15–1.82) | 0.84 (0.55–1.19) |
| Square: orders 16 to 256 | 20 | 0.62 (0.43–1.03) | 0.63 (0.43–1.04) | 1.00 (0.98–1.01) | 1.15 (0.74–1.94) | 1.05 (0.78–1.89) |
| Square: orders 4 and 8 | 8 | 1.03 (0.75–1.17) | 1.01 (0.74–1.17) | 0.99 (0.96–1.01) | 1.29 (0.77–1.67) | 1.91 (1.37–2.43) |

| Products | Real types | Complex types |
|:--|--:|--:|
| Thin, more than one inner step | 0.73 (0.50–1.15) | 0.56 (0.45–0.69) |
| Square, orders 16 to 256 | 0.77 (0.61–1.03) | 0.49 (0.43–0.63) |

A product with one inner step streams its output in both tiles, so the
tile does not matter there. Cases in which `Fast()` took more than 1.02 of
the time of the default tile:

- `Float64` with 16,384 rows, 16 columns and 32 steps: 1.15 with one
  caller and 1.22 with two. The record of December 20 found the wide tile
  slower for tall real products with 32 and 48 steps, by up to 1.56.
- `Float64` and `Float32` with 1,024 rows and one step: 1.03 and 1.05,
  where both calls run the same stream.
- The real products of orders 4 and 8 and `Float32` of order 16, which
  keep the default tile by the shape rule: 1.03 to 1.17 in this process,
  8 to 12 ns of 70 to 120 ns. The next section measures the entry point in
  separate processes.

## The entry point

`entry.jl` times the update of orders 4 and 8 with a workspace in each
tree, the least of nine batches of 300,000 calls and of two processes per
tree. `Fast()` in the tree `fast` reads no choice. The default profile
reads none in either tree and bounds the difference between two builds.

| Type | Product | Fast() before (ns) | Fast() (ns) | Call without an algorithm before (ns) | Call without an algorithm (ns) | Default profile before (ns) | Default profile (ns) |
|:--|:--|--:|--:|--:|--:|--:|--:|
| Float64 | 4 x 4, 1 step | 54.0 | 61.0 | 54.4 | 58.1 | 54.3 | 53.6 |
| Float64 | 4 x 4, 4 steps | 55.9 | 64.0 | 56.2 | 61.0 | 56.0 | 55.2 |
| Float64 | 8 x 8, 8 steps | 61.6 | 63.2 | 62.0 | 63.0 | 65.3 | 65.3 |
| Float32 | 4 x 4, 1 step | 54.6 | 56.3 | 55.1 | 58.0 | 54.5 | 54.4 |
| Float32 | 4 x 4, 4 steps | 57.8 | 57.9 | 59.8 | 60.1 | 56.6 | 56.0 |
| Float32 | 8 x 8, 8 steps | 97.4 | 99.1 | 97.7 | 99.3 | 103.0 | 97.6 |
| ComplexF64 | 4 x 4, 1 step | 63.6 | 64.2 | 60.3 | 64.4 | 59.8 | 59.7 |
| ComplexF64 | 4 x 4, 4 steps | 66.6 | 72.3 | 67.7 | 70.0 | 67.8 | 64.3 |
| ComplexF64 | 8 x 8, 8 steps | 235.8 | 160.6 | 144.6 | 162.7 | 234.7 | 232.8 |
| ComplexF32 | 4 x 4, 1 step | 80.2 | 86.0 | 80.7 | 84.6 | 80.7 | 81.8 |
| ComplexF32 | 4 x 4, 4 steps | 88.3 | 94.1 | 90.0 | 98.0 | 94.3 | 87.0 |
| ComplexF32 | 8 x 8, 8 steps | 137.0 | 157.4 | 139.8 | 148.1 | 140.1 | 142.4 |

`ComplexF64` of order 8 takes the wide tile. Over the eleven other
products, which keep the default tile, `Fast()` took 5.3 ns longer on
average (0.1 to 20.4), the call without an algorithm 3.7 ns (0.3 to 8.3)
and the default profile 1.4 ns less (7.3 less to 2.2 more). The test of
the choice alone, one atomic load and the shape rule, took 3 ns in a
separate loop; the rest is the layout of the two builds.

## First calls

`first.jl` times the first call of a process for one form of the call, for
`Float64` and then `ComplexF32`, on operands of order 100 (ms):

| Call | Float64 before | Float64 | ComplexF32 before | ComplexF32 |
|:--|--:|--:|--:|--:|
| without an algorithm; scalars of the element type | 0.48 | 0.47 | 0.97 | 0.94 |
| without an algorithm; integer scalars | 0.46 | 0.46 | 0.93 | 0.91 |
| Fast(); scalars of the element type | 0.11 | 0.45 | 0.19 | 0.94 |
| Fast(); integer scalars | 0.11 | 0.48 | 0.16 | 0.99 |
| Fast(); flags and integer scalars | 0.11 | 0.46 | 0.17 | 0.87 |
| Fast(); flags; scalars of the element type; workspace | 0.11 | 0.13 | 0.18 | 0.20 |

A first call without a workspace times the two tiles on a product of
order 96, as the call without an algorithm does. The second and third
calls took 0.025 to 0.104 ms.

## Products of few rows

`updates.jl` compares the two tiles as explicit algorithms with a
workspace, for products of 5 to 128 rows by type, 1 to 64 columns and 1 to
16 inner steps, with `op(B) = B` and `op(B) = B'`, for `C = A*op(B)`
(`beta = 0`) and for the update `C = C - A*op(B)` (`beta = 1`). The table
gives the time of the wide tile over that of the default tile by the
number of vectors of the wide tile that the rows take: eight elements of
`Float64` and `ComplexF64`, sixteen of `Float32` and `ComplexF32`. The
last vector is masked unless the rows are whole vectors.

The table excludes 200 rank-one controls per value of `beta`. Both
profiles stream the same update when `k = 1` from 16 rows for `Float64`
and `ComplexF64`, 32 for `ComplexF32` and 64 for `Float32`. In those
controls the wide profile took more than 1.05 times the default profile's
time in 37 cases with `beta = 0` and 39 with `beta = 1`.

| Type | beta | Columns | under 1 vector | 1 to 2 vectors | 2 to 4 vectors | 4 to 8 vectors | whole vectors |
|:--|--:|:--|--:|--:|--:|--:|--:|
| Float64 | 0 | 1 |  | 0.86 (0.74–0.93) | 0.72 (0.62–0.80) | 0.73 (0.64–0.78) | 0.73 (0.58–0.90) |
| Float64 | 0 | 4 to 64 |  | 0.80 (0.68–0.96) | 0.67 (0.54–0.80) | 0.75 (0.69–0.83) | 0.70 (0.56–0.87) |
| Float64 | 1 | 1 |  | 0.86 (0.74–0.93) | 0.73 (0.63–0.82) | 0.73 (0.63–0.80) | 0.73 (0.58–0.91) |
| Float64 | 1 | 4 to 64 |  | 1.45 (1.00–2.13) | 1.09 (0.75–1.52) | 0.75 (0.67–0.81) | 0.71 (0.57–0.91) |
| Float32 | 0 | 1 |  | 0.86 (0.74–0.95) | 0.73 (0.60–0.83) | 0.82 (0.75–0.87) | 0.80 (0.67–1.03) |
| Float32 | 0 | 4 to 64 |  | 0.80 (0.61–0.94) | 0.66 (0.47–0.84) | 0.78 (0.67–0.91) | 0.73 (0.57–0.95) |
| Float32 | 1 | 1 |  | 0.87 (0.76–0.94) | 0.73 (0.60–0.85) | 0.82 (0.75–0.88) | 0.80 (0.67–1.01) |
| Float32 | 1 | 4 to 64 |  | 1.43 (0.94–2.11) | 1.12 (0.80–1.63) | 0.78 (0.67–0.88) | 0.74 (0.57–0.95) |
| ComplexF64 | 0 | 1 | 0.68 (0.50–1.01) | 0.48 (0.34–0.71) | 0.79 (0.61–1.04) |  | 0.65 (0.51–0.86) |
| ComplexF64 | 0 | 4 to 64 | 0.63 (0.54–0.78) | 0.58 (0.44–0.69) | 0.58 (0.53–0.65) |  | 0.50 (0.39–0.73) |
| ComplexF64 | 1 | 1 | 0.67 (0.54–0.84) | 0.48 (0.35–0.62) | 0.80 (0.67–1.00) |  | 0.66 (0.51–0.83) |
| ComplexF64 | 1 | 4 to 64 | 0.81 (0.66–0.93) | 0.72 (0.50–0.92) | 0.60 (0.55–0.67) |  | 0.51 (0.39–0.68) |
| ComplexF32 | 0 | 1 | 0.79 (0.68–0.94) | 0.63 (0.44–0.74) | 0.88 (0.76–1.04) |  | 0.76 (0.66–0.93) |
| ComplexF32 | 0 | 4 to 64 | 0.65 (0.57–0.82) | 0.62 (0.44–0.80) | 0.64 (0.60–0.72) |  | 0.53 (0.44–0.72) |
| ComplexF32 | 1 | 1 | 0.72 (0.68–0.81) | 0.60 (0.47–0.72) | 0.89 (0.78–1.04) |  | 0.75 (0.67–0.94) |
| ComplexF32 | 1 | 4 to 64 | 0.82 (0.67–0.98) | 0.74 (0.50–0.93) | 0.65 (0.59–0.75) |  | 0.53 (0.46–0.69) |

For `beta = 0`, the largest wide-to-default time ratio among the 1,560
tile comparisons was 1.04. For `beta = 1`, 261 ratios exceeded 1.05.
The largest was 2.13 (`Float64`, 15 rows, 64 columns, one step).
The slowdowns concentrate in real updates
of 4 to 64 columns whose rows end in a masked vector after one to three
whole ones. The rule of `PLAIN_WIDE_TILE` was fitted with `beta = 0`
([measurements](../2026-11-21_plain_calls.md)), and takes the wide tile
for these rows. The complex updates gain less than the complex products
for the same reason and stay below the default tile's time.

The same cost shows across the trees for rank-one updates of 4 to 15 rows
and 1 to 64 columns (the public calls of
[`stream.jl`](../2026-12-20_x86_fast_gemm/stream.jl), geometric means of
the medians of two processes per tree, `tile` over `fast`):

| Type | Fast() | Call without an algorithm | Default algorithm |
|:--|--:|--:|--:|
| Float64 | 1.47 (1.05–2.15) | 1.04 (0.95–1.18) | 1.01 (0.92–1.27) |
| Float32 | 1.12 (1.01–1.27) | 1.01 (0.96–1.07) | 0.97 (0.88–1.02) |
| ComplexF64 | 0.88 (0.67–1.11) | 1.09 (0.96–1.20) | 1.00 (0.96–1.04) |
| ComplexF32 | 1.04 (0.95–1.21) | 1.09 (0.96–1.27) | 0.99 (0.95–1.03) |

`Float64` with 12 and 15 rows takes the wide tile and its masked stores
(105 ns to 209 ns for 16 columns); two processes of one tree differed by
0.64 to 1.19 in single cases.

## Limits

- One CPU with AVX-512. In the record of December 20 the process with AVX2
  code kept the default tile for all four types; that code was not built
  again.
- One build per tree. The comparisons inside a process do not depend on
  the build; the entry point and the rank-one updates across the trees do.
- The test suite ran on six other physical cores during the session.
- A process that calls `gemm!` only with a workspace never times and
  keeps the default tile.
- Other kernels and compositions under Fast do not read the choice.

## Reproduction

```sh
sh bench/results/2026-12-21_x86_fast_tile/run.sh OUT REVISION
dev/records.sh fetch bench/results/2026-12-21_x86_fast_tile
python3 bench/results/2026-12-21_x86_fast_tile/summarize.py
```

`run.sh` builds the two trees and writes the CSV files and logs to `OUT`;
`REVISION` is the commit of this record. `summarize.py` prints the tables
from the CSV files beside it. The time columns of the files of `tile.jl`
and `stream.jl` are in microseconds.
