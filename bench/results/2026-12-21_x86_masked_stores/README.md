# The order of masked tile stores on a Xeon W-2145

An edge tile of a product stores the last vector of each column under a
mask. When the tile ends at the last row of the output, the masked vector
of a column covers bytes of the next column: a store of 8 `Float64` lanes
into a column of 12 rows reaches 4 elements into the next one. x86-64 does
not forward a masked store to a load that overlaps it, so in an update
(`beta != 0`) that stores column by column the load of each column waited
for the store of the column before it. The
[record of the tile choice](../2026-12-21_x86_fast_tile/README.md#products-of-few-rows)
found the cost: the wide tile of `PLAIN_WIDE_TILE` took 1.45 of the default
tile's time for real updates of 9 to 15 `Float64` rows.

With the commit of this record, the store of a tile with masked vectors on
x86-64 takes the value of a vector, which reads `C`, before the stores
that can cover its bytes (`masked_column_store`):

- a tile of several vectors stores a column after the values of the next
  column, for real tiles;
- a tile of one vector takes every value before its first store, for real
  tiles and for complex tiles with real scalars.

The elements and their operations do not change, so every result keeps
its bits. Results, with the full package image and AVX-512 code:

- Real updates of 4 to 64 columns with the wide tile took 0.55 and 0.56 of
  the time before (0.34 to 0.82) for rows of one to two vectors, and 0.63
  (`Float64`) and 0.60 (`Float32`) for two to four vectors. The wide tile now takes
  0.80 of the default tile's time there, as it does with `beta = 0`, in
  place of 1.45. Of 1,560 tile comparisons with `beta = 1`, 259 exceeded a
  time ratio of 1.05 before the change and none did afterwards.
- The default tile has one vector, which is masked for a real product of
  fewer rows than lanes. An update of order 4 took 39 to 45 ns in place of
  54 to 64 ns, and a `Float32` update of order 8 took 62 to 64 ns in place
  of 98 to 99 ns. Rank-one updates of 4 to 15 rows and 1 to 64 columns took
  0.73 of the time before for `Float64` (0.32 to 1.05) and 0.60 for
  `Float32` (0.33 to 0.97).
- The rank-k products store through the same function: real `syrk!`
  updates of orders 6 and 12 took 0.75 and 0.84 of the time before.
- Complex updates with real scalars and one masked vector, 5 to 7 rows of
  `ComplexF64` and 9 to 15 of `ComplexF32` with the wide tile, took 0.60
  and 0.62 of the time before.
- Real products with `beta = 0` took 0.99 to 1.02 of the time before, and
  whole vectors and the default tile of 9 rows or more 0.98 to 1.03.
- The library grew by 1,827,280 bytes (0.3%).
- Two groups keep the order of the columns and the wait: complex tiles of
  several vectors, and stores with a complex scalar. The sections on the
  orders and the limits give their numbers.

## Trees and method

| Tree | Source |
|:--|:--|
| `tile` | the commit before this record |
| `store` | the commit of this record |
| `columns`, `first`, `branch` | `store` with one patch of this directory: an order not taken |

### Builds

| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |
|:--|--:|--:|--:|
| tile | 18:09 | 9.67 | 668,590,216 |
| store | 18:00 | 9.78 | 670,417,496 |
| columns | 16:23 | 9.81 | 670,714,624 |
| branch | 18:03 | 9.75 | 676,040,584 |

The library of `first` had 670,538,912 bytes; its build log was not kept.
Other work ran during the builds.

The processes, pinning and scripts are those of the
[record of the tile choice](../2026-12-21_x86_fast_tile/README.md#trees-and-method).
`updates.jl` ran twice per tree, and a time is the least of the two
processes. Ratios are geometric means with the range over the cases.

## The order of a masked store

`stores.jl` runs the update `C = C*x + x` on 18 columns with SIMD.jl,
without the package: two vectors of 8 `Float64` lanes per column with a
masked second one, and one masked vector per column, in groups of six
columns as a tile stores them. Time per column:

| Vectors of a column | Rows | Column by column (ns) | Loads of the next column first (ns) | Loads of the tile first (ns) |
|--:|--:|--:|--:|--:|
| 2 | 15 | 6.73 | 2.06 | 2.26 |
| 2 | 12 | 6.44 | 1.88 | 1.68 |
| 2 | 9 | 6.75 | 1.76 | 2.59 |
| 1 | 7 | 6.32 |  | 1.32 |
| 1 | 5 | 6.60 |  | 1.32 |
| 1 | 3 | 6.32 |  | 1.36 |

One masked vector of 3 rows covers two more columns, so a tile of one
vector takes every load first.

## Products of few rows

`updates.jl` compares the wide and the default tile as explicit algorithms
with a workspace: `C = A*op(B)` (`beta = 0`) and `C = C - A*op(B)`
(`beta = 1`) with 4 to 64 columns and 1 to 16 inner steps. The columns of
the tables give the rows in vectors of the wide tile: 8 elements of
`Float64` and `ComplexF64`, 16 of `Float32` and `ComplexF32`. The scalars
have the element type.

Each set of 1,760 cases per `beta` includes 200
[rank-one controls](../2026-12-21_x86_fast_tile/README.md#products-of-few-rows)
where both profiles stream the update. Tables of tile timings exclude
these controls. With `beta = 1`, 46 controls exceeded a ratio of 1.05
before the change and 42 afterwards. The separate complex grid with
real scalars excludes 80 such controls per `beta`.

The wide tile over the default tile, before and after:

| Type | beta | 1 to 2 vectors, before | after | 2 to 4 vectors, before | after |
|:--|--:|--:|--:|--:|--:|
| Float64 | 0 | 0.80 (0.69–0.98) | 0.78 (0.68–0.91) | 0.66 (0.52–0.80) | 0.68 (0.57–0.79) |
| Float64 | 1 | 1.45 (0.97–2.15) | 0.80 (0.69–0.91) | 1.09 (0.76–1.53) | 0.68 (0.58–0.82) |
| Float32 | 0 | 0.79 (0.65–0.95) | 0.79 (0.59–0.97) | 0.66 (0.50–0.86) | 0.68 (0.54–0.88) |
| Float32 | 1 | 1.44 (0.99–2.09) | 0.80 (0.62–0.97) | 1.13 (0.79–1.59) | 0.68 (0.55–0.87) |

The time of each tile after over its time before:

| Type | beta | Wide tile, 1 to 2 vectors | 2 to 4 vectors | 4 to 8 vectors | whole vectors | Default tile, all rows |
|:--|--:|--:|--:|--:|--:|--:|
| Float64 | 0 | 1.00 (0.92–1.08) | 1.02 (0.94–1.16) | 1.01 (0.97–1.07) | 1.01 (0.95–1.08) | 0.99 to 1.01 |
| Float64 | 1 | 0.55 (0.34–0.82) | 0.63 (0.41–0.82) | 1.01 (0.97–1.07) | 1.01 (0.94–1.07) | 1.00 to 1.01 |
| Float32 | 0 | 1.00 (0.91–1.06) | 1.02 (0.93–1.17) | 0.99 (0.91–1.02) | 1.01 (0.95–1.09) | 0.99 to 1.00 |
| Float32 | 1 | 0.56 (0.34–0.80) | 0.60 (0.39–0.82) | 0.99 (0.91–1.03) | 1.01 (0.94–1.08) | 1.00 to 1.01 |
| ComplexF64 | 0 | 1.01 (0.96–1.06) | 0.98 (0.89–1.06) |  | 1.00 (0.94–1.08) | 1.00 to 1.01 |
| ComplexF64 | 1 | 1.00 (0.95–1.09) | 0.97 (0.91–1.05) |  | 0.98 (0.86–1.06) | 0.99 to 1.00 |
| ComplexF32 | 0 | 1.02 (0.96–1.12) | 0.99 (0.96–1.01) |  | 1.00 (0.96–1.08) | 0.99 to 1.00 |
| ComplexF32 | 1 | 1.01 (0.95–1.06) | 0.98 (0.93–1.03) |  | 1.00 (0.95–1.07) | 0.98 to 0.99 |

The rows of the default tile in this grid are whole vectors or follow
whole tiles, whose masked vector does not start a column; its gain is in
the updates of fewer rows than lanes below. A complex scalar by type
selects a store by a call per column, which the commit does not change:
the complex rows bound the difference between the two builds.

A complex tile stores with real scalars inline (`updates.jl` with the
argument `real`). The wide tile after over before, with 4 to 64 columns:

| Type | beta | under 1 vector | 1 to 2 vectors | 2 to 4 vectors | whole vectors |
|:--|--:|--:|--:|--:|--:|
| ComplexF64 | 0 | 0.97 (0.77–1.06) | 1.01 (0.94–1.11) | 1.00 (0.92–1.07) | 1.01 (0.96–1.11) |
| ComplexF64 | 1 | 0.60 (0.40–0.84) | 1.00 (0.93–1.12) | 0.99 (0.91–1.04) | 1.01 (0.97–1.11) |
| ComplexF32 | 0 | 1.01 (0.88–1.10) | 1.04 (0.95–1.17) | 1.01 (0.94–1.07) | 1.00 (0.92–1.08) |
| ComplexF32 | 1 | 0.62 (0.42–0.85) | 1.00 (0.95–1.08) | 1.00 (0.95–1.04) | 1.01 (0.96–1.05) |

The wide tile over the default tile for these updates of fewer rows than
one vector went from 1.03 (0.73 to 1.40) to 0.61 for `ComplexF64` and from
1.07 (0.78 to 1.53) to 0.67 for `ComplexF32`. With one to two vectors it
stays at 0.82 and 0.85 (0.52 to 1.24), where the products with `beta = 0`
take 0.60 and 0.64. Across all column counts, the number of complex
updates with real scalars for which the wide tile took more than 1.05
times the default time fell from 122 to 30 out of 784.

## Updates of orders 4 and 8

`entry.jl` of the record of the tile choice, the least of two processes
per tree (ns). The real products of order 4 and the `Float32` product of
order 8 are one masked vector of the default tile:

| Type | Product | Fast() before | Fast() | Call without an algorithm before | Call without an algorithm | Default profile before | Default profile |
|:--|:--|--:|--:|--:|--:|--:|--:|
| Float64 | 4 x 4, 1 step | 60.7 | 39.9 | 58.0 | 40.6 | 54.1 | 38.8 |
| Float64 | 4 x 4, 4 steps | 63.8 | 41.4 | 61.0 | 41.7 | 56.5 | 40.4 |
| Float64 | 8 x 8, 8 steps | 63.5 | 60.7 | 64.3 | 61.2 | 61.2 | 61.3 |
| Float32 | 4 x 4, 1 step | 56.3 | 38.6 | 57.9 | 39.0 | 58.1 | 40.6 |
| Float32 | 4 x 4, 4 steps | 57.9 | 40.8 | 60.2 | 40.9 | 56.0 | 44.9 |
| Float32 | 8 x 8, 8 steps | 99.1 | 62.4 | 99.3 | 63.1 | 97.7 | 64.4 |
| ComplexF64 | 4 x 4, 1 step | 64.2 | 64.2 | 64.3 | 64.5 | 59.7 | 61.4 |
| ComplexF64 | 4 x 4, 4 steps | 71.7 | 72.4 | 70.0 | 73.4 | 66.1 | 65.2 |
| ComplexF64 | 8 x 8, 8 steps | 161.5 | 165.4 | 160.0 | 159.2 | 230.5 | 232.1 |
| ComplexF32 | 4 x 4, 1 step | 84.7 | 85.9 | 84.8 | 86.8 | 80.4 | 81.8 |
| ComplexF32 | 4 x 4, 4 steps | 93.4 | 93.0 | 98.0 | 97.3 | 86.8 | 87.6 |
| ComplexF32 | 8 x 8, 8 steps | 152.4 | 158.9 | 141.3 | 155.7 | 139.6 | 145.3 |

The complex scalars of this script have the element type, so the complex
rows run code that the commit does not change.

Rank-one updates of 4, 8, 12 and 15 rows and 1 to 64 columns (the public
calls of [`stream.jl`](../2026-12-20_x86_fast_gemm/stream.jl), two
processes per tree, `store` over `tile`):

| Type | Fast() | Call without an algorithm | Default algorithm |
|:--|--:|--:|--:|
| Float64 | 0.73 (0.32–1.05) | 0.71 (0.32–1.06) | 0.87 (0.30–1.04) |
| Float32 | 0.60 (0.33–0.97) | 0.60 (0.32–1.00) | 0.56 (0.31–1.03) |
| ComplexF64 | 1.00 (0.97–1.03) | 1.00 (0.96–1.05) | 1.01 (0.96–1.05) |
| ComplexF32 | 0.99 (0.97–1.01) | 1.00 (0.95–1.03) | 1.00 (0.98–1.02) |

Two processes of one tree differed by 0.86 to 1.10 in single cases.

## Rank-k products

The tiles of the rank-k products store through the same function, with a
range of lanes per column on a diagonal block. `triangle.jl` times `syrk!`
for the real types and `herk!` for `ComplexF64`, of orders 6 to 100 with 4
and 32 inner steps and both triangles, with `Fast()`, the default algorithm
and the profile of the wide tile. The least time of two processes per
tree, `store` over `tile`:

| Type | Algorithm | beta = 0 | beta = 1 |
|:--|:--|--:|--:|
| Float64 | `Fast()` | 1.00 (0.96–1.04) | 0.95 (0.70–1.07) |
| Float64 | default | 0.99 (0.92–1.03) | 0.95 (0.67–1.07) |
| Float64 | wide profile | 1.00 (0.96–1.03) | 0.95 (0.69–1.02) |
| Float32 | `Fast()` | 0.99 (0.93–1.09) | 0.90 (0.64–1.04) |
| Float32 | default | 0.99 (0.92–1.09) | 0.90 (0.64–1.04) |
| Float32 | wide profile | 1.02 (0.99–1.07) | 0.90 (0.68–1.04) |
| ComplexF64 | `Fast()` | 0.99 (0.97–1.03) | 0.99 (0.92–1.05) |
| ComplexF64 | default | 0.99 (0.93–1.02) | 0.99 (0.91–1.04) |
| ComplexF64 | wide profile | 1.00 (0.96–1.03) | 0.98 (0.81–1.03) |

| Order, real types | beta = 0 | beta = 1 |
|--:|--:|--:|
| 6 | 0.97 (0.92–1.05) | 0.75 (0.67–0.81) |
| 12 | 0.97 (0.92–1.02) | 0.84 (0.64–1.02) |
| 20 | 1.00 (0.96–1.03) | 1.00 (0.95–1.03) |
| 31 | 1.02 (0.98–1.08) | 0.99 (0.88–1.07) |
| 48 | 1.02 (0.96–1.09) | 1.00 (0.97–1.04) |
| 100 | 1.00 (0.98–1.02) | 1.01 (0.99–1.04) |

The updates of orders 6 and 12 gain as the products of few rows do, and
the larger orders keep their time. The two processes of the tree `tile`
differed by 0.89 to 1.23 in single cases.

## `Fast()` beside the default tile

`tile.jl` of the record of the tile choice on the tree `store`:

| Products | Cases | Fast() / default tile | two callers | Call without an algorithm / Fast() | OpenBLAS / Fast() | MKL / Fast() |
|:--|--:|--:|--:|--:|--:|--:|
| Thin, more than one inner step | 36 | 0.66 (0.47–1.25) | 0.65 (0.46–1.20) | 1.00 (0.97–1.03) | 1.13 (0.64–2.34) | 0.85 (0.60–1.27) |
| Thin, one inner step | 12 | 1.01 (0.99–1.06) | 1.01 (1.00–1.05) | 1.00 (0.99–1.00) | 1.37 (1.13–1.79) | 0.85 (0.54–1.13) |
| Square, orders 16 to 256 | 20 | 0.62 (0.42–1.02) | 0.61 (0.43–1.04) | 1.00 (0.97–1.01) | 1.14 (0.72–1.85) | 1.05 (0.70–1.81) |
| Square, orders 4 and 8 | 8 | 1.05 (0.77–1.23) | 1.02 (0.79–1.15) | 0.99 (0.95–1.01) | 1.45 (0.74–2.02) | 2.14 (1.50–3.04) |

These products are as in the tree `tile`: their tiles are whole or follow
whole tiles. For the real products of orders 4 and 8 this script gives
`Fast()` 1.14 to 1.23 of the time of the default profile, and `entry.jl`
above gives 0.91 to 1.03 for the same calls in separate functions.

## The orders of the stores

Three other orders were built as patches of the commit:

| Tree | Order |
|:--|:--|
| `store` | The stores of a column after the values of the next column; every value first for one vector; complex tiles of several vectors by column |
| `columns` (`columns.patch`) | The same, and complex tiles of several vectors as real ones |
| `first` (`first.patch`) | Every value of the tile before its first store, for every tile |
| `branch` (`branch.patch`) | As `first` for `beta != 0`, by column for `beta = 0` |

The wide tile after over before, 4 to 64 columns, scalars of the element
type; each order beside the tree `tile` of its own session:

| Type | Order | beta = 1, 1 to 2 vectors | beta = 0, 1 to 2 vectors | beta = 0, 2 to 4 vectors | Default tile, all cases |
|:--|:--|--:|--:|--:|--:|
| Float64 | `store` | 0.55 (0.34–0.82) | 1.00 (0.92–1.08) | 1.02 (0.94–1.16) | 1.00 (0.91–1.14) |
| Float64 | `columns` | 0.55 (0.34–0.80) | 1.00 (0.90–1.20) | 1.03 (0.94–1.12) | 1.00 (0.89–1.16) |
| Float64 | `first` | 0.56 (0.36–0.80) | 1.03 (0.93–1.13) | 1.09 (0.95–1.26) | 1.00 (0.90–1.15) |
| Float64 | `branch` | 0.55 (0.34–0.83) | 0.97 (0.87–1.18) | 0.98 (0.89–1.07) | 0.97 (0.85–1.20) |
| Float32 | `store` | 0.56 (0.34–0.80) | 1.00 (0.91–1.06) | 1.02 (0.93–1.17) | 1.00 (0.86–1.19) |
| Float32 | `columns` | 0.56 (0.36–0.81) | 0.99 (0.91–1.11) | 1.03 (0.93–1.18) | 1.02 (0.91–1.18) |
| Float32 | `first` | 0.56 (0.36–0.79) | 1.01 (0.91–1.11) | 1.07 (0.94–1.28) | 1.01 (0.88–1.17) |
| Float32 | `branch` | 0.54 (0.34–0.77) | 0.95 (0.86–1.05) | 0.96 (0.89–1.08) | 0.99 (0.86–1.20) |
| ComplexF64 | `store` | 1.00 (0.95–1.09) | 1.01 (0.96–1.06) | 0.98 (0.89–1.06) | 1.00 (0.87–1.10) |
| ComplexF64 | `columns` | 1.03 (0.93–1.19) | 1.08 (0.97–1.30) | 1.00 (0.93–1.06) | 1.00 (0.94–1.10) |
| ComplexF64 | `first` | 0.99 (0.91–1.11) | 1.01 (0.96–1.08) | 0.99 (0.89–1.04) | 1.00 (0.88–1.08) |
| ComplexF64 | `branch` | 0.95 (0.85–1.13) | 0.98 (0.89–1.14) | 0.97 (0.86–1.04) | 1.01 (0.84–1.39) |
| ComplexF32 | `store` | 1.01 (0.95–1.06) | 1.02 (0.96–1.12) | 0.99 (0.96–1.01) | 0.99 (0.90–1.11) |
| ComplexF32 | `columns` | 1.03 (0.94–1.16) | 1.06 (0.92–1.37) | 0.98 (0.93–1.02) | 0.99 (0.88–1.12) |
| ComplexF32 | `first` | 1.01 (0.95–1.07) | 0.99 (0.92–1.05) | 1.00 (0.95–1.03) | 1.00 (0.92–1.09) |
| ComplexF32 | `branch` | 1.00 (0.93–1.12) | 1.02 (0.89–1.28) | 0.97 (0.91–1.03) | 0.97 (0.89–1.09) |

- `first` holds the values of the whole tile, and real products with
  `beta = 0` of two to four vectors took 1.09 and 1.07 of the time before.
- `branch` has no cost with `beta = 0` and holds both orders in each tile:
  the library grew by 7,450,368 bytes, four times the growth of `store`.
- `columns` gains for complex updates of several vectors with real
  scalars, 0.76 and 0.77 of the time before for one to two vectors. The
  tile of 2 vectors of 8 `ComplexF64` elements by 6 columns then moves
  registers through the stack (table below), in the store with complex
  scalars too, which the tile shares: `ComplexF64` products with `beta = 0`
  of one to two vectors took 1.08 of the time before with scalars of the
  element type and 1.04 with real scalars, against 1.01 and 1.01 in
  `store`. The `ComplexF32` tile moves registers in every tree; its
  products took 1.06 and 1.05, against 1.02 and 1.04 in `store`.

`registers.jl` counts in the native code of an edge tile of 6 columns the
instructions that move a vector register to or from the stack, with the
lines of the code in parentheses:

| Type | Lanes | Vectors | `tile` | `store` | `columns` |
|:--|--:|--:|--:|--:|--:|
| Float64 | 8 | 1 | 0 (205) | 0 (207) | 0 (207) |
| Float64 | 8 | 2 | 0 (315) | 0 (314) | 0 (314) |
| Float64 | 8 | 3 | 0 (373) | 0 (374) | 0 (374) |
| Float64 | 8 | 4 | 0 (437) | 0 (460) | 0 (460) |
| Float32 | 16 | 1 | 0 (227) | 0 (229) | 0 (229) |
| Float32 | 16 | 2 | 0 (335) | 0 (334) | 0 (334) |
| Float32 | 16 | 4 | 0 (457) | 0 (482) | 0 (482) |
| ComplexF64 | 4 | 1 | 0 (537) | 0 (530) | 0 (530) |
| ComplexF64 | 8 | 1 | 0 (608) | 0 (596) | 0 (596) |
| ComplexF64 | 8 | 2 | 0 (862) | 0 (862) | 74 (863) |
| ComplexF32 | 8 | 1 | 0 (564) | 0 (559) | 0 (559) |
| ComplexF32 | 16 | 1 | 0 (682) | 0 (664) | 0 (664) |
| ComplexF32 | 16 | 2 | 76 (949) | 76 (949) | 77 (938) |

The `ComplexF32` tile of 2 vectors of 16 elements has 76 such
instructions in every tree.

## Limits

- One CPU with AVX-512 code. The order applies to every x86-64 target;
  AVX2 code and Zen were not measured. Other architectures keep the order
  of the columns.
- Complex tiles of several vectors with real scalars keep the wait: the
  wide tile takes 0.82 (`ComplexF64`) and 0.85 (`ComplexF32`) of the
  default tile's time for updates of one to two vectors, and 0.60 and 0.64
  for the products with `beta = 0`.
- A store with a complex scalar, which a scalar of a complex type is,
  stores by a call per column and keeps the wait: with one masked vector
  the wide tile takes 0.81 to 0.82 of the default tile's time for updates
  and 0.61 to 0.65 for products with `beta = 0`.
- The wait needs a tile that starts a column and ends at the last row:
  products of fewer rows than one tile. An edge tile after whole tiles
  does not load the bytes that its masked stores cover.
- One build per tree. Single cases of the default tile, whose code for
  these rows does not change, differ by 0.86 to 1.19 between the builds,
  and its class means by 0.98 to 1.03.
- The test suite ran on six other physical cores during the sessions.

## Reproduction

```sh
sh bench/results/2026-12-21_x86_masked_stores/run.sh OUT BEFORE AFTER
dev/records.sh fetch bench/results/2026-12-21_x86_fast_tile
dev/records.sh fetch bench/results/2026-12-21_x86_masked_stores
python3 bench/results/2026-12-21_x86_masked_stores/summarize.py
```

`run.sh` builds the five trees and writes the CSV files and logs to `OUT`;
`BEFORE` and `AFTER` are the commits before and of this record.
`summarize.py` prints the tables from the CSV files beside it, with the
functions of the summary of the record of the tile choice.
