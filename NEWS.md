# Release notes

## Unreleased

- `BySize` holds block rules for its packed driver: the public type
  `PackedBlocks` states a block of rows of `op(A)` in bytes, equal blocks of
  columns and the orders of the products that take them. The keywords
  `triangle_blocks` (`syrk!`, `herk!`, `gemmt!`, `syr2k!`, `her2k!`),
  `symmetric_blocks` (`symm!`, `hemm!`) and `left_blocks` (`trmm!` on the
  left) of `BySize`, `GemmProfile`, `gemm_profile` and `measure_gemm_profile`
  set them. The table `PACKED_BLOCKS`, with the accessor
  `packed_blocks(T, register_file)`, holds the rules of the profiles. Its
  entry `left` of Float64 for `:avx512` is
  `PackedBlocks(0, 512, 1, 768:1000)`: under that profile a left `trmm!` of
  Float64 whose rows and columns both lie in 768 to 1000 takes its columns
  in two equal blocks, also in `Fast` with the profile, in a
  measured profile and `Tuned()` with the thresholds of `:avx512`, and on
  AArch64 where the profile is named. Every entry of the other register
  files is `PackedBlocks()`, which applies
  to no product, so their products run the blocks of the packed
  algorithm of their profile. A rule changes the speed and not the bits. The workspace queries of the products on a triangle and of the
  symmetric products do not change with a rule; `trmm_workspace_size` returns
  the bytes of the blocks of `left_blocks`, which are no more than those of
  the packed algorithm and can be fewer for a product of more columns. The
  queries with dimensions of `trtri!` and `potri!` with a `BySize` panel
  (`trtri_workspace_size(T, n, alg)`, `potri_workspace_size(T, n, alg)`)
  size the same blocks; the queries without dimensions and those of the
  pullbacks, which run the default algorithm of `trmm!` also under `Fast`
  with a profile, do not change.
- The `:avx512` profiles run other blocks of the packed driver for the
  products on a triangle and the symmetric products: the entries `triangle`
  and `symmetric` of `PACKED_BLOCKS` for `:avx512` state blocks of `op(A)` of
  128 KiB in place of 384 KiB. `syrk!`, `herk!`, `gemmt!`, `syr2k!` and
  `her2k!` take them at the orders 256 to 768 for Float32, 288 to 480 for
  Float64, 192 to 512 for ComplexF32 and 192 to 288 for ComplexF64, for
  Float64 and ComplexF64 with their columns in two equal blocks, where
  their inner dimension is at least the first order of the range; `symm!`
  and `hemm!` take them where both dimensions of the output lie in 384 to
  512 for Float32 and in 192 to 320 for Float64. The rules hold with the `BySize` of
  the profile and `Fast` with the profile, in a measured profile and
  `Tuned()` with the thresholds of `:avx512` when the measured tile is the
  first tile of `:avx512`, and on AArch64 where the profile is named. They
  change the speed only: the bits and the workspace queries are those of
  the blocks of the packed algorithm. With 8 callers at once on the Xeon
  W-2145 the products took 0.71 to 0.98 of the time, and with one caller
  0.93 to 1.04.
- `BySize` holds a range of orders, `triangle_orders`, a keyword of its
  constructors. For `op(A) = A` and an order in the range, `syrk!`, `herk!`,
  `gemmt!`, `syr2k!` and `her2k!` run the unpacked driver of the algorithm
  at every inner dimension, in place of the selection by the threshold
  `rank_k`. The range changes the speed and not the bits, and the workspace
  queries do not change with it. For the first tile of `:avx512`, the
  driver runs a tile of 8 columns at these orders, 3 vectors of 64 bytes by
  8 columns for the real types and 1 vector by 8 columns for the complex
  types; every other tile runs as it is. Without the keyword the range is
  `1:0`, and the default algorithms hold no order. A product on a triangle with a `BySize` of the
  first tile of `:avx512`, as in the `:avx512` profiles, compiles the
  driver for both tiles: on the Xeon W-2145 the first calls of
  the products on a triangle with `Fast` and that profile take 3.2 to 3.7 s
  more per BLAS type, and the package image is 0.18 MB larger, 0.28 MB
  together with the orders of the `:avx512` profiles.
- The `:avx512` profiles hold triangle orders, the entries of the new table
  `TRIANGLE_ORDERS` (`triangle_orders(T, file)`): `128:240` for Float32,
  `120:264` for Float64, `24:48` for ComplexF32 and `24:64` for ComplexF64.
  At these orders `syrk!`, `herk!`, `gemmt!`, `syr2k!` and `her2k!` with
  `op(A) = A` run the unpacked driver at every inner dimension, with the
  tile of 8 columns. This holds for `gemm_profile(T, :avx512)` on every
  architecture, for `Fast` with such a profile, for the factorizations and
  weighted products that run these products with its `BySize`, and for
  `measure_gemm_profile`, `tuned_profile` and `Tuned()` when the measured
  tile is the first tile of `:avx512` and the thresholds of the measured
  profile are those of `:avx512`; a measured profile with another tile
  holds no order. In the range, a stored `A`
  whose columns are 1024 or 2048 bytes apart no longer packs; larger
  multiples of 1024 bytes pack as before. The bits and the workspace
  queries do not change. On the Xeon W-2145 the measured products at these
  orders take 9% (Float32) to 18% (Float64) less time with 8 callers in
  the geometric mean of an element type, by the least time over the
  processes of the measurement. `GemmProfile`, `gemm_profile` and
  `measure_gemm_profile` take the keyword `triangle_orders`; the other
  register files hold no order.
- `BySize` holds a threshold `a_copy` (`PackThreshold`), a keyword of its
  constructors: a `gemm!` with `op(A)` transposed and `op(B) = B` whose
  rows and columns of `C` and inner dimension reach it copies `op(A)` into
  the workspace and runs the unpacked driver of `op(A) = A`, as the wide
  products of 128 columns and more already do, within the same limits (one
  vector of rows, an `op(A)` of at most 128 KiB, no packing by `a_columns`).
  `gemm_workspace_size` with dimensions includes the copy for such a
  product; the least workspace of `gemm!` and the query without dimensions
  do not change, and a `gemm!` with a workspace below the copy runs as
  without the threshold. The kernels that size an inner `gemm!` by that
  query and require their own query with dimensions (`gemm3!`, `sycong!`,
  `hecong!`, and `getrf!` and `geqrf!` with `Blocked`) include the copy, so
  their least workspace grows with a threshold. The bits do not change.
  Without the keyword no product
  reaches the threshold, and no algorithm or profile of the package holds
  one, so every route and every query is unchanged.
- The positional constructors of `BySize` are unchanged. `BySize{U,P}(...)`
  with the type parameters written out takes the keywords of the block
  rules, `triangle_orders` and `a_copy` as well, and the printed form of a
  `BySize` is a call of `BySize(...)` without the keywords that have their
  defaults.
- On x86-64 the store of a packed tile that covers the last columns of `C`
  with all of its columns executes no masked load or store at the addresses
  of its columns after the last column of `C`. Without a lane such an
  operation reads and writes nothing, but on the Xeon W-2145 it takes 11 to
  13 ns on a page that no memory backs or that is inaccessible and 5.5 to
  5.7 ns on a page that is marked free, against 0.3 to 1.1 ns on a page in
  use. With no memory behind the pages after `C`, `gemm!` of 4096 × 8 with
  8 inner steps, a transposed `A` and the packed tile of the `:avx512`
  profile took 1.6 to 3.0 times its time with present pages, and `syrk!` of
  order 32 with 64 inner steps 1.12 to 1.16 times; these ratios are 0.95 to
  1.05. A product whose masked vector of the last rows reaches
  past the last element of `C` keeps a dependence on those pages. The bits
  do not change. The package image grows from 673,240,120 to 678,894,792
  bytes.
- `Unpacked{W,4,6,2}` with vectors of 64 bytes of Float32 or Float64, the
  first real tile of the register file `:avx512`, runs an output of exactly
  8 columns and at most `W` rows (8 for Float64, 16 for Float32) with
  `op(A) = A`, `op(B) = B` and unit-stride columns of the three arrays in
  one pass of a tile of 1 vector by 8 columns with 1 step, in place of a
  group of 6 columns and a group of 2. This holds wherever the unpacked
  driver of that tile runs such a product: `gemm!` with the algorithm, with
  the `BySize` of `gemm_profile(T, :avx512)`, with `Fast` and such a
  profile, and with a measured profile and `Tuned()` that keep the tile.
  The bits do not change. On the Xeon W-2145 such a product takes
  0.67 to 0.87 of its time with 1 and 8 callers.
- `measure_gemm_profile`, `tuned_profile` and `Tuned()` give a ComplexF32
  profile whose fastest tile is one of `:avx512` the row block of
  `GEMM_ROW_BLOCK_BYTES` for that register file, 8 steps, in place of the
  first of the timed candidates, 2 steps with the default register files:
  such a tile loads elements from the timed panel with every block, so the
  timing does not rank them. The unpacked algorithm of the measured profile
  changes on such a machine; its bits do not. The measurement with
  `row_shapes`, the other element types and the profiles of the table are
  unchanged.
- On x86-64 a complex left `trmm!` with a workspace packs from smaller
  orders when the packed tile of its `BySize` is the first of the register
  file `:avx512`: with `gemm_profile(T, :avx512).bysize`, with a measured
  profile that keeps the tile, and with `Tuned()` and `Fast` with such a
  profile. With `m` rows and `n` columns of `B`, a product with `op(A)`
  transposed or conjugated packs from order 192 for ComplexF32 and 512 for
  ComplexF64 when `4n >= m`, and for ComplexF64 from order 480 when
  `n >= m`; a product with `op(A) = A` packs from order 960 when `4n >= m`
  (`TRMM_LEFT_TILE_PACK`), where `Fast` with the profile then runs the
  packed driver in place of the default tile. The bits do not change:
  every route of a complex left product gives those of `Reference()`.
  `trmm_workspace_size` with these algorithms returns the packed bytes at
  these sizes for every flag, where it returned 0 below order 2048
  (ComplexF64, 512 × 512: 2580669 bytes), and a call with a shorter
  workspace, also an empty one,
  raises an `ArgumentError`; without a workspace argument `BySize` and
  `Tuned()` run the unpacked route, and `Fast` takes the workspace of the
  task. The kernels whose left `trmm!` calls all have `op(A) = A` size them
  by that flag, so their queries with dimensions, which are the least
  workspace that they accept, grow only where such a product packs:
  `sycong_workspace_size` and `hecong_workspace_size` with a transposed or
  conjugated `trans` on the split route of `Fast` with such a profile, from
  `A` of order 960 when `4n >= m` (ComplexF64, `A` of order 1000 and `C` of
  order 500: 26531643 bytes, from 26457852), and
  `trtri_workspace_size(T, n, alg)` and `potri_workspace_size(T, n, alg)`
  with such a `BySize` as the panel, for a block column of at least 240
  columns beside at least 960 rows where its packed bytes exceed those of
  the solve. With the default blocks of 64 columns, which `Fast` with the
  profile keeps, the queries of `trtri!` and `potri!` do not change. Nor do
  those of `hegst!`, of the other routes of the congruences and of the
  pullbacks, which run the default algorithm of `trmm!`. The default
  algorithms, `Fast()`,
  the other profiles and every algorithm on another architecture are
  unchanged.
- On x86-64 `Fast` with a profile whose `bysize` has the first unpacked
  tile of the register file `:avx512` under another label, as a profile of
  `measure_gemm_profile` or `tuned_profile` that keeps the tile, runs a
  complex left `trmm!` with `op(A) = A` on the default tile from order 32
  for ComplexF64 and 96 for ComplexF32, as `Fast(gemm_profile(T, :avx512))`
  does on every architecture. On the Xeon W-2145 such a profile took 1.03
  to 1.25 times the time of the profile of the table for these products of
  ComplexF64 and 1.01 to 1.17 times for ComplexF32.
  `Fast(Tuned())` takes the rule where the call has a workspace or takes
  that of the task. The bits and the workspace queries do not change.
- On x86-64, `trsm!` with `Fast`, a workspace and a profile whose packed
  tile is the first `:avx512` tile of the element type runs the packed right
  solves of a `B` of at least 448 rows with diagonal blocks of at most 128
  unknowns (`TRSM_FAST_DIAGONAL`), where the order of `A` is above the `kc`
  of the profile, 256 in the profiles of the table: at orders 448 to 896 for
  a complex type with `op(A)` transposed or conjugated, and, for a `B` of at
  most as many rows as the order, at orders 448 to 640 for a complex type
  with `op(A) = A` and 512 to 640 for a real type with `op(A) = A`. The bits
  and the workspace queries do not change.
- On x86-64, `trsm!` with `Fast`, a workspace and such a profile runs the
  packed left solves of a complex `B` of fewer than 32 columns at orders 448
  to 1536 with diagonal blocks of at most 64 unknowns, where the order is
  above the `kc` of the profile
  (`TRSM_FAST_DIAGONAL`). The bits and the workspace queries do not change.
- On x86-64, `trsm!` from the left with `Fast` and a workspace takes the
  blocks of 64 rows for a Float32 `B` of 32 columns up to the order at
  orders 449 to 896 (`TRSM_FAST_SINGLE`). The bits of these solves change,
  with `Fast()` and with `Fast` and a profile, within the rounding depth of
  `Fast`, which does not change. `trsm_workspace_size` with `Fast` covers
  the blocks on x86-64 and returns at least the bytes that it returned
  before.
- On x86-64, `trsm!` from the left with `Fast` and a workspace takes the
  blocks of 64 rows for a Float64 `B` of 24 to 31 columns with `op(A)`
  transposed at orders 448 to 1024 (`TRSM_FAST_THIN`). The bits of these
  solves change, with `Fast()` and with `Fast` and a profile, within the
  rounding depth of `Fast`, which does not change. `trsm_workspace_size`
  with `Fast` covers the blocks for these shapes with every flag of `op(A)`
  and returns at least the bytes that it returned before. It is sufficient
  for either flag; a call with `op(A) = A`, which does not take the blocks,
  requires only the workspace that it required before, the query of the
  algorithm that `Fast` resolves to.
- On x86-64, `potrs!` with `Fast`, a workspace and a profile whose packed
  tile is the first `:avx512` tile of the element type runs the packed solve
  of a complex `B` of fewer than 32 columns at orders 448 to 1536 with the
  diagonal blocks of 64 unknowns of `trsm!` (`TRSM_FAST_DIAGONAL`). The
  bits and the workspace queries do not change, and both solves keep the
  reproducible drivers.
- On x86-64, `getrs!` with `Fast`, a workspace and such a profile runs the
  packed solves of a complex `B` of fewer than 32 columns at orders 448 to
  1536 with the diagonal blocks of 64 unknowns of `trsm!`
  (`TRSM_FAST_DIAGONAL`); the solves with the transposed factors run
  unpacked and do not change. The bits and the workspace queries do not
  change.
- On x86-64, a left solve of `trsm!` on the rows of a Float32 `B`
  (`TRSM_LEFT_ROWS`) by a `BySize` whose packed driver has the first
  `:avx512` tile runs that tile, on chunks of whole tiles of right-hand
  sides, in place of the default right tile, from order 48 and from order
  16 with at least 48 right-hand sides: with the `:avx512` profile,
  with `Fast` and that profile, in `potrs!`, `getrs!` and the blocked
  factorizations with them, and with an explicit `BySize` that states the
  tile. The bits and the workspace queries do not change.
- On x86-64, a left solve of `trsm!` of Float64 arrays by a `BySize` whose
  packed driver has the first `:avx512` tile runs that tile on the rows of
  `B` for at least 32 right-hand sides (`TRSM_PROFILE_ROWS`): at orders 96
  to 320 with `op(A)` transposed, and at orders 96 to 128 with `op(A) = A`
  and at most as many columns as rows. The bits and the workspace queries
  do not change.
- On x86-64, `trsm!` from the left with `Fast` and a workspace, passed or
  borrowed from the task, runs on the rows of a complex `B` of at least 32
  columns for the orders of `TRSM_FAST_ROWS`, with the first `:avx512` tile
  for a profile that states it and with the default right tile for
  `Fast()`. The bits and the workspace queries do not change.

## 0.1.0

The first release. It has no tag yet, and these notes follow the source
until it has one.

InnerBLAS provides dense linear algebra for applications that distribute
work across Julia threads. Each kernel runs on the calling thread. Callers
can supply reusable scratch space and choose a reproducible arithmetic
order. See the [user guide](doc/src/guide.md) for examples.

### Operations

- Vector, matrix–vector and matrix kernels, including reductions, batched
  operations, triple products and generalized eigenproblem reductions.
- Cholesky, LU and QR factorizations, Cholesky and LU solves, and triangular
  and Cholesky inverses. The [README](README.md#operations) lists the operations.
- Pullbacks for reverse mode of the matrix products, the factorizations,
  their solves and the inverses, and Enzyme rules in a package extension.
- Vectorized kernels for `Float32`, `Float64`, `ComplexF32` and `ComplexF64`.
  Other supported types generally use reference loops. Some integer
  products use column updates, and explicit widening can use SIMD on
  narrower storage.
- Reusable packed operands use an internal layout. Banded matrices and
  the BLAS packed-storage format are outside the scope of this release.

### Requirements

- Julia 1.13 or later, on x86-64 or AArch64.
- The default package image covers selected calls for all four BLAS
  element types. Its initial build took about 17 minutes and up to 9.7 GB
  of memory on a Xeon W-2145. Use
  `precompile_types` to precompile fewer types and reduce memory use
  ([installation](README.md#installation), [compilation guide](doc/src/compilation.md)).
- Without hardware fused multiply-add, the software fallback preserves
  the arithmetic but costs about 58 ns per `Float64` product on a Xeon
  W-2145 ([reproducibility](doc/src/guide.md#reproducibility)).

### Reproducibility

Within one release, an algorithm that does not contain `Fast` returns
identical bits across machines for fixed inputs, parameters and
floating-point environment. Arithmetic NaNs can differ in sign and payload.

Ordinary primal calls use `Fast()` when you omit the algorithm. It permits
reassociation and differences in the last bits between targets, layouts,
operand addresses, workspace choices and package versions. It preserves
compute precision, the handling of exceptional values and zero scalars,
matrix structure, pivot rules and partial output. Direct pullbacks use
their reproducible defaults when you omit the algorithm.

`default_algorithm(kernel, T)` returns the reproducible schedule of a
kernel for arrays of element type `T`. A later release may return another
schedule where measurements favor it, and its notes then state the change.
Record the package version and the algorithm’s `repr` to identify the
schedule used for a result. The printed form includes constructor arguments.
For bitwise reproduction, keep the same release.

```julia
using InnerBLAS
print(repr(InnerBLAS.default_algorithm(InnerBLAS.trsm!, Float64)))
```

Equal bits between two kernels, between a call with and without a
workspace, or between a profile and the default hold only where a docstring
states them.

### Reproducible defaults

The table lists the algorithms returned by `default_algorithm` for the
four BLAS element types. `W` counts lanes of the compute type.

| Kernels | Default |
|:--|:--|
| Vector kernels and reductions except `copy!`, `fill!` and `rotg`, plus `gemv!`, `symv!`, `hemv!`, the rank-1 and rank-2 updates, `trsv!`, `trmv!` and `trmm!`; the batched forms | `Vectorized{W,U}()` with `W` and `U` per kernel and type. The algorithm has no size parameter. |
| `rotg` | `Reference()` for the scalar rotation constructor. |
| `geqrf!` and its pullback | `Unblocked` with three vectorized kernels. QR processes one reflector at a time. |
| `copy!`, `fill!` | `Streaming{W,2}(16777216)`: requests non-temporal stores for unit-stride arrays from 16 MiB (combined size for `copy!`). Actual cache behavior depends on the target. The bits are those of `Vectorized{W,2}` at every size. |
| `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, triple products, generalized eigenproblem reductions and pullbacks except that of `geqrf!` | `BySize(unpacked, packed, thresholds...)` |
| `trsm!`, `potrs!`, `getrs!` | `Sided(left, right)` of two `BySize` algorithms with the solve thresholds of each side |
| `potrf!`, `getrf!`, `trtri!`, `potri!` | `Blocked(64, update, solve, panel; crossover=0)`: blocks of up to 64 columns, a `BySize` update and a `Sided` solve |

With a workspace, `BySize` can pack a product or solve according to
dimensions, flags and strides. The thresholds are algorithm parameters
and appear in `repr`. The table gives the GEMM tiles, cache blocks and
shape thresholds. The three thresholds in each row correspond to the
three operand orientations shown in the heading.

| Type | Unpacked tile | Packed tile and blocks `(mc, kc, nc)` | `PackThreshold(rows, cols, k, work)` for `op(A) = A`; for `op(A)` transposed and `op(B) = B`; for both transposed |
|:--|:--|:--|:--|
| `Float32` | `Unpacked{16,1,6,1,16}` | `Packed{16,1,6,1}(384, 256, 2048)` | `(96, 6, 12, 2097152)`, `(48, 12, 0, 0)`, `(48, 96, 0, 0)` |
| `Float64` | `Unpacked{8,1,6,1,4}` | `Packed{8,1,6,1}(192, 256, 2048)` | `(96, 6, 12, 884736)`, `(48, 24, 0, 0)`, `(48, 64, 0, 0)` |
| `ComplexF32` | `Unpacked{8,1,6,1,8}` | `Packed{8,1,6,1}(192, 256, 2048)` | `(24, 12, 0, 13824)`, `(32, 24, 0, 64000)`, `(96, 16, 0, 0)` |
| `ComplexF64` | `Unpacked{4,1,6,1,4}` | `Packed{4,1,6,1}(96, 256, 2048)` | `(48, 12, 0, 64000)`, `(40, 40, 0, 0)`, `(48, 12, 0, 32768)` |

The thresholds of the solves (`TrsmThreshold`), of the products on a
triangle and of the column strides (`StrideThreshold`) differ by type, side
and flag. The `trsm!` example above prints all of them.

### Calls without an algorithm

`Fast()` starts from these defaults and selects other schedules by
dimensions, element type, layout and workspace. The
[Fast policy](doc/src/fast_policy.md) describes the selection. Its
thresholds follow measurements on a Xeon W-2145 with AVX-512 and on an
Apple M1. Some rules that follow the Xeon alone apply to x86-64 only, some
that follow the M1 alone apply to AArch64 only, and the others apply on
every architecture. On x86-64, `gemm!` with `Fast()` or without an
algorithm has two register tiles that give the same bits. The first such
call without a workspace times both, once per BLAS element type per
process, and later calls use the wide tile on eligible shapes when its time
was below 90% of the default tile's time. Fast with a profile keeps the
tile of the profile.

### Workspace queries

Use the [workspace guide](doc/src/guide.md#workspace) to distinguish required
buffers from optional scratch space. Size queries return bytes. Related
kernels may share a query. Use `gemm_pullback_workspace_size` for both
`gemm_pullback_a!` and `gemm_pullback_b!`. Some queries have two names,
such as `symv_workspace_size` and `hemv_workspace_size`. Factor solve
queries take the order before the number of right-hand sides, `(T, n, m)`.

### Known limits

- In the Xeon W-2145 measurements at recorded revision `a25cbd52`, `syrk!`, left
  `trsm!` and left `trmm!` without an algorithm took 1.4 to 2.3 times the
  time of MKL for `Float64` and 2.1 to 2.7 times for `ComplexF64`; the
  `:avx512` profile took 0.48 to 0.84 of the plain call time. Profile
  specializations can compile on first use
  ([profiles](doc/src/guide.md#profiles-tuned-to-a-machine)).
- The thresholds of `Fast` are not measured on AMD CPUs, on x86-64 CPUs
  without AVX-512 or on AArch64 CPUs other than the M1.
  The [open work](doc/implementation_plan.md) lists the measurements.
- CI runs the tests on Linux x86-64 and compares the reproducible output
  digests of x86-64 and AArch64 Linux weekly. Validation on the M1 is
  local.
