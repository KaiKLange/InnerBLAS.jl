# Design measurements

These measurements support the choices that `doc/design.md` describes; the
sections below follow its sections. Unless an entry says otherwise, they were
taken on a Xeon W-2145 with AVX-512 code and one caller, at the commits that
added the choice, without a stored record. They show the size of a
difference, not a current baseline, and they are not performance guarantees.
A time ratio "0.6 to 0.9" is the time of the selected form divided by the
time of the form it replaces, over the stated sizes. Reproducible dated
measurements are indexed in the [measurement harness](../README.md).

## 2. Common kernel contracts

### Widening

Float16 storage computed in Float32 unless stated:

| Kernel and size | Selected driver | Widened reference |
|:--|:--|:--|
| `gemm!`, 256-cube, packed | 0.43 ms | 18 ms |
| `gemm!`, 128-cube, unpacked | 0.11 ms | 2.3 ms |
| `trsm!`, order 1024, packed | 14 ms | 1.2 s |
| `trsm!`, order 300, unpacked | 0.61 ms | 15 ms |
| `trmm!`, order 300, 300 columns, vectorized | 1.1 to 1.8 ms | 43 ms |
| `trmm!`, Float32 in Float64, same size | 1.5 to 2.5 ms | 15 to 16 ms |
| `trmv!`, order 2000, vectorized | 0.17 to 0.19 ms | 6.5 ms |
| `trsv!` column form, order 2000 | 0.18 ms | 6.5 ms |

The drivers were added at `d6c1594`, `a163270` and `14d8c33`. A copy of `A`
in the compute type, in place of converting loads, took 3.7 ms for `trmv!`
and `trsv!` at order 2000.

### Integer arithmetic

The column order of `gemm!` with `op(A) = A` and of `gemv!` with `'N'` is
about ten times as fast as the reference order, as fast as the generic
`mul!` of LinearAlgebra. At order 512, a checked `gemm!` takes 1.7 to 3.4
times as long as the wrapping one on `Int8` to `Int32` and 2.9 times on
`Int64`, and a saturating one 1.0 to 2.0 times on `Int8` to `Int32` and 3.8
times on `Int64`. The column orders were added at `f7f31de` and `dbe8af3`.

## 5. Level 2 kernels

### SYMV and HEMV

Two column groups at once over a dense matrix of at most `SYMV_PAIR_BYTES`
took 0.81 to 0.97 times the single groups at orders 32 to 512 and gained
nothing on larger matrices. Against OpenBLAS at orders 8 to 2048:

| Type | Groups of `SYMV_COLUMNS` | Groups of 16 lanes |
|:--|:--|:--|
| Float64 | 1.1 to 1.75 | |
| Float32 | 1.05 to 2.2 | 5 to 12 |
| ComplexF64 | 0.52 to 1.25 | |
| ComplexF32 | 0.86 to 1.7 | 5 to 12 |

With `β != 0` and no workspace, the blocks of `SYMV_ROW_VECTORS` rows took
0.74 to 3.0 times OpenBLAS at orders 8 to 2048, the reference loops 10 to 25
times.

### SYR and SYR2

At order 2000 a Float64 `syr!` takes 1.0 ms, half of `ger!` and as long as
OpenBLAS, and `syr2!` 1.2 ms.

### TRSV

The transposed path with a strided `x` is at most 12 percent slower than with
a contiguous one at orders 32 to 2048.

## 7. Unpacked `gemm`

### Unpacked tiles

Float64 NN at order 32: 1.26 µs with the column addresses of a stored real
`B` computed once per tile, 1.53 µs with addresses derived from the column
stride at each step; NT took 1.13 µs. Products whose columns of `A` in a
block of steps span at least `GEMM_COLUMN_BLOCK_SPAN`, run by blocks of rows
of `GEMM_ROW_BLOCK_SPAN`, took 0.3 to 0.95 times as long as by groups of
columns over all rows, square ones 0.83 to 1.07 times.

### `Vectorized` gemm

Against OpenBLAS at `k = 256` to 4096:

| Shape | `Vectorized` | Default |
|:--|:--|:--|
| `op(A)` transposed, Float64 and Float32, one element | 0.6 to 1.0 | 4 to 13 |
| `op(A)` transposed, Float64 and Float32, 2 × 2 to 16 × 16 | 1.0 to 1.5 | 1.7 to 22 |
| `op(A) = A`, a single row of `A` | 0.1 to 0.2 | |
| `op(A)` transposed, ComplexF64 up to 64 × 64 | 0.1 to 1.9 | 0.6 to 2.7 |

Four columns per block of row loads, in place of `DOTS_COLUMNS = 2`, lost up
to 3.5 times at `k = 256` for the real types.

With `op(A) = A` and unit-stride columns, at `k = 256` to 4096 and 4 × 4 to
64 × 64 elements, against OpenBLAS:

| Row loads | Float64 | Float32 |
|:--|:--|:--|
| Blocks of `DOTS_ROWS` rows for `DOTS_ROW_COLUMNS` columns | 0.46 to 2.0 | 0.73 to 2.6 |
| Square blocks of `W` rows for 2 columns | 1.1 to 2.3 | 2.1 to 4.8 |
| Every row gathered | 2.7 to 5.1 | 2.4 to 8.3 |

With AVX2 code the blocks of `DOTS_ROWS` rows take 0.45 to 0.92 times the
square blocks. At 64 × 64 × 8192, where `A` streams from L3 for each block
of columns, Float64 takes 4.4 times OpenBLAS and Float32 8.6 times. The
complex types gather, at 0.5 to 4.0 times OpenBLAS; with AVX2 code their
transposed blocks took up to 1.3 times as long as the gathers. The combined
tree `hsums` took 0.85 to 0.97 times the separate trees at `k = 64` to 256,
and up to 1.14 times in the few columns of `gemv!`.

## 9. Blocked `gemm`

### Packing rules of `BySize`

The rank-k products and the left `trsm!` with a strided `A` and a unit-stride
`B`, packed by the rule for operands without unit-stride columns, are 2 to 25
times faster than in the reference loops. On the right, a strided `A` read by
the tiles takes 1.0 to 1.4 times the time of a unit-stride one (Float64 and
ComplexF64, orders 16 to 1024), against 9 to 120 times in the reference loops.

The copy of `op(A)` (`GEMM_COPY_A_BYTES`) for products with `op(A)`
transposed and a stored `B` of 8 to 128 rows took 0.33 to 1.07 times as
long as without it, 0.67 to 0.98 times on the geometric mean of each type
and profile; narrower products, and fewer rows, took up to 4 times as long
with the copy.

## 10. Profiles and setup-time tuning

### Fast(Tuned())

With `bench/fast_tuned.jl`, time of `Fast(Tuned())` divided by that of
`Fast()`:

| Kernel and route | Sizes | Ratio |
|:--|:--|:--|
| Float64 `sycong!`, composition | orders 128 to 1024 | 0.62 to 0.71 |
| ComplexF64 `hecong!`, composition | orders 128 to 1024 | 0.44 to 0.49 |
| Float64 `sycong!`, split route of tall bases | `m` 256 to 1024, `n` 64 to 256 | 0.69 to 0.90 |
| ComplexF64 `hecong!`, split route of tall bases | same | 0.51 to 0.88 |
| `gemm!` and `trsm!` | orders 64 to 1024 | 0.45 to 0.88 |

That is at most 0.04 more than `Tuned()` and mostly less, except for the
complex `'C'` shape 256 by 64 (0.57 against 0.51). On the small congruence
routes of order 64 `Fast(Tuned())` took the time of `Fast()`, while
`Tuned()` took 0.52 to 0.70. For `gemm!` and `trsm!` `Tuned()` gives the
same ratios. `Fast(tuned_profile(T))` took the time of `Fast(Tuned())`
within a few percent at these sizes.

## 11. Rank-k products, SYMM and HEMM

### Rank-k crossings

Whole real crossings of the diagonal took the Float64 products of the
AVX-512 profile 4 to 12 percent less time than one-vector pieces, Float32
the same. The rank-k thresholds of that profile still separate the faster
driver, within 6 percent at the threshold itself.

### SYMM and HEMM

At order 200:

| Product | Packed | Unpacked | Element loads in the other triangle | Reference loops |
|:--|:--|:--|:--|:--|
| Float64, `A` on the left | 0.25 ms | 0.45 ms | 0.63 ms | 12 ms |
| Float64, `A` on the right | | 0.42 ms | 1.24 ms | |
| ComplexF64 | 1.5 ms | 2.2 to 2.4 ms | | |
| Float16 widened to Float32, left | 0.24 ms | 1.0 ms | | 15 ms (widened) |
| Float16 widened to Float32, right | | 0.72 ms | | |

The unpacked ComplexF64 product takes about the time of the unpacked
`gemm!`. A small order with the dense copy of the stored triangle took 0.34
to 0.95 times as long as the packers of the view, the least with the tiles
of the AVX-512 profile (Float32 0.34 to 0.81 up to order 256); the default
complex tiles gained nothing. Inlining the ranges of both triangles into
every tile added 43 MB to the package image (274 to 314 MB) for 10 percent
at order 200 and 25 to 30 percent at order 32. The tiles of the panel on
either side, in the package image for the precompiled calls without a
workspace, take 19 MB of it (of 240 MB with bounds checks).

## 12. `trsm` and `trmm`

### TRSM copies

Float64 at order 2048: a right-side copy of 116 or 120 rows, leading
dimension 128, and a left-side `kc` of 244 or 248, leading dimension 256, ran
within the variation of their neighbours. `gemm!` on operands of leading
dimension 4096 ran within 4 percent of 4112 for every pair of flags at
orders 512 and 1024.

### TRSM right-hand sides

A tile of `NR` columns takes about twice as long as `trsv!` for one column
at orders 64 to 256, and for one complex row 3 to 8 times as long at orders
64 to 1024. A strided `B` without unit-stride columns (orders 64 to 1024,
rows two elements apart): a left solve by the tiles takes 1.1 to 2.4 times
as long as with unit-stride columns and a right solve 1.3 to 5 times,
against 10 to 35 times in the reference loops.

### TRSM column form

Time divided by that of `trsv!` on each column:

| ComplexF64 columns | Orders | Column form | Tiles |
|:--|:--|:--|:--|
| 2 to 4 | from 256 | 0.33 to 0.8 | 1.0 to 2.0 |
| 5 to 16 | from 1024 | 0.33 to 0.49 | 0.9 to 1.5 |

Below the `wide` orders of `TRSM_COLUMN_ORDERS`, the column form took up to
2.9 times as long as the complex tiles of the AVX-512 profile.

### TRSM packing

The packed complex tiles of the AVX-512 profile pay from order 384 or 448
with 12 columns. Left solves of 5 to 12 columns took up to 2.9 times as long
packed as unpacked, in the tiles or in the column form; packing pays from 12
to 24 columns at order 2048 and from 24 to 96 at order 512.

### TRMM

| Form | Comparison | Ratio |
|:--|:--|:--|
| Left, `op(A) = A`, vector-by-vector steps, AVX-512 profile tile, real | orders 32 to 128 | 0.35 to 0.8 |
| same | from order 256 | 0.75 to 0.95 |
| same, complex | | 0.6 to 0.97 |
| Left, `op(A)` transposed, real: lanes against scalar loops, AVX-512 code | | 0.70 to 0.95 |
| same, AVX2 code | | 0.87 to 1.0 |
| Left, `op(A)` transposed, complex: masked loads against loads per lane, ComplexF32 | orders 16 to 64 | 0.6 to 0.85 |
| same, ComplexF64 | orders 16 to 64 | 0.85 to 0.95 |

In the real transposed form, the scalar loops, whose lengths change from
element to element, took half the time of the product at order 128. Blocks of
steps of a power-of-two stride that spanned 1 MiB took up to twice as long as
those of `trmm_tile_steps`.

Against OpenBLAS, a Float64 product of order 1024 takes 1.9 times as long
with the workspace and the default tile, 1.2 times with the packed algorithm
of the AVX-512 profile, and 2.6 to 4.3 times without a workspace. With the
AVX-512 profile at orders 512 and 1024, the products with a workspace took
0.49 to 0.81 times the time of the default, the complex ones 0.71 to 1.08
times that of OpenBLAS and the real ones 1.03 to 1.39 times, and the left
products with `op(A) = A` without a workspace 0.55 to 0.64 times the time of
the default.

## 13. Factorizations

### LU panels

At order 64 the vectorized panel blocks took 0.27 to 0.46 times the time of
an upper panel that transposes the earlier rows again for each row, and
0.54 to 0.7 times that of the lower panel by columns.

### QR

Time divided by that of LAPACK:

| Algorithm | Type | Orders | Ratio |
|:--|:--|:--|:--|
| `blocked_geqrf` | Float64 | 32 to 256 | 0.5 to 0.8 |
| `blocked_geqrf` | Float64 | 512 to 1024 | 1.0 to 1.1 |
| `blocked_geqrf` | ComplexF64 | | 0.5 to 1.5 |
| Default, unblocked | | 16 to 128 | 0.5 to 0.7 |
| Default, unblocked | | 256 to 1024 | 1.2 to 4.4 |
| Reference loops | | from 64 | 2 to 14 |

### TRTRI

The vectorized inverse by groups of 4 columns took 0.25 to 0.46 times as
long as the products by TRMV and SCAL column by column at orders 32 and 64,
and the blocked `trtri!` 0.24 to 0.55 times as long up to order 64 and 0.4
to 0.8 times at order 128. The packed blocks of the products by TRMM took
0.91 and 0.82 times as long at orders 512 and 1024 for Float64 and 0.82 and
0.74 times for ComplexF64. Against OpenBLAS, a Float64 upper inverse takes
0.4 to 0.6 times as long from order 128 to 512 and 0.85 times at order 1024;
with `Tuned()` as panel, update and solve the inverses of order 1024 take
0.44 to 0.52 times for the real types and 0.92 to 1.21 times for the
complex ones, which took 1.5 to 2.1 times with the default.

### POTRI

At order 64 the vectorized product of the diagonal block took 0.05 to 0.1
times as long as the scalar one for the upper triangle and 0.1 to 0.11
times for the lower one; `potri!` took 0.25 to 0.4 times as long at orders
32 to 64, 0.4 to 0.65 times at order 128 and 0.55 to 0.85 times at order
256. Against OpenBLAS, a Float64 upper inverse takes 0.9 to 1.4 times as
long from order 128 to 1024.

## 14. Fast selections

Time of the Fast selection divided by that of the default, with AVX-512
code unless stated:

| Selection | Sizes | Ratio |
|:--|:--|:--|
| `Peeled` heads, from the thresholds (`bench/alignment_peeling.jl`, [report](2026-11-01_xeon_alignment_peeling.md)) | | 0.44 to 0.97 |
| `FusedSymv` | orders 127 to 1024 | 0.40 to 0.91 |
| `FusedSymv`, Float32 | order 32 | 1.04 |
| `FusedSymv`, AVX2 code | orders 32 to 512 | 0.48 to 0.99 |
| `BlockedTrsv` | | 0.62 to 1.01 |
| `gemv_batch!` as one `gemm!`, 300 near-square shapes | | 0.05 to 1.00 |
| Left `trsm!` blocks, default tiles, held-out shapes | orders 512 to 2048 | 0.68 to 1.06 |
| Right `trsm!` blocks, `op(A)` transposed, held-out shapes | orders 512 to 2048 | 0.35 to 1.00 |
| `gemm!` as inner products, held-out shapes, geometric means by type | | 0.21 to 0.36 (worst 1.04) |
| `geqrf!` with `Peeled` products | from 512 rows | 0.85 to 0.98 |
| `geqrf!` with `Peeled` products | below 512 rows | 1.00 to 1.04 |
| `TransposedLauum` in `potri!` | orders 64 to 1024 | 0.52 to 0.97 |
| `RecursiveGetrf`, real types | | 0.62 to 0.86 |
| `RecursiveGetrf`, complex types | | 0.73 to 1.05 |
| ComplexF32 dots with two accumulators | from 256 elements | 0.70 to 0.91 |

Misaligned loads took up to twice the time of aligned ones in L1 and L2.
Aligned operands of `symv!` and `hemv!` took at least 0.8 of the time of
misaligned ones, so they take no head.

Rejected or restricted forms:

- `gemv_batch!` as one `gemm!` for short outputs with long inner
  dimensions, tall outputs with short ones and ComplexF64 took up to 2.7
  times as long as the batch.
- Right `trsm!` blocks with `op(A) = A` took up to 1.29 times the time of
  the solve.
- `gemm!` as inner products for other flags, shorter inner dimensions and
  larger `A` lost up to 10 times.
- ComplexF32 dots with two accumulators at stride two took 1.10 times as
  long.
- A recursive `trtri!`, `X12 = -(X11 A12) X22`, took 0.74 to 0.93 times the
  time of the default for complex types from order 96 and 0.88 to 1.01 for
  real types from 256; with the solve by the diagonal block in place of the
  second product, 0.96 to 1.08 times. Its residual has no depth bound.

At orders up to 64 `trtri!` takes 0.3 to 0.5 times the time of MKL; from
192 it takes 1.08 to 1.45 times (Float64) and 1.8 to 2.2 times
(ComplexF64), in its `trmm!` and `trsm!` tiles.

Without the precompiled `Fast` calls the first call compiled for 0.4 to
1.2 s (`symv!`, `trsv!`, `trmv!`), 1.7 s (`potri!`) and 2.9 to 4.4 s
(`trsm!`) for Float64 and ComplexF32; with them each takes at most 0.09 s,
for 25.7 MiB more image (350.7 MiB) and 19 s more precompilation (5 min
10 s).

Widened Fast TRMM and TRSM with the compute-type copies of `A` and `B`, for
Float64 data with `Widened{Float32}`, would take 1.3 to 2.2 times the time
of `Fast`.

## Open work

These measurements motivate items of the
[implementation plan](../../doc/implementation_plan.md).

- Float64 left `trsm!` solves of 8 to 12 columns at order 1536 took up to
  1.3 times the packed time at `e6bc196`.
- `gemm!` as inner products (`GEMM_DOTS_INNER`) for shapes of `op(A) = A`:
  from inner dimension 256 it took 0.34 to 0.84 times the default time on
  average by type, but up to 4.2 times at single shapes.
- The blocked Fast TRSM at orders 256 to 384, with 16 right-hand sides and
  from the right with `op(A) = A`, took up to 1.8 times as long as without
  blocks; with the tiles of a measured profile the blocks took up to 1.23
  (left) and 1.36 (right) times as long at single shapes. With the default
  tiles TRSM takes 1.7 to 3.4 times the time of MKL at every order.
- The M1 congruence route candidates on the Xeon (2026-11-04): `Fast()` took
  0.74 to 1.05 times the time of the composition for complex symmetric
  orders 24 to 48 (0.85 to 0.97 at order 32), and its split 0.62 to 0.83
  times for Float64 `N` near `(512, 64)`.
- Fast lower `potri!` of ComplexF64 took 1.13 to 1.28 times as long with the
  copied adjoint of `TransposedLauum`.
- Recursive panels inside the blocked `getrf!` took 1.1 to 1.5 times the
  time of the default from order 256.
