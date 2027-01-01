# [Fast policy](@id fast-policy)

```@meta
CurrentModule = InnerBLAS
```

[`Fast`](@ref) chooses algorithms from the call's explicit policy, dimensions,
element types, layout, and available workspace. It permits reassociation and
trailing-bit differences across targets, layouts, operand addresses, workspace
choices, and package versions. Its choices preserve compute precision, robust
arithmetic, exceptional values, zero-scalar access rules, structure, pivot rules,
and partial output on failure. Integer overflow and dual-number branch rules
remain unchanged. A performance choice is not a speed guarantee.

When you omit the algorithm, primal kernels use `Fast()` and direct
pullbacks use their reproducible defaults. For a portable, reproducible
schedule, pass the result of [`default_algorithm`](@ref)`(kernel, T)`.
The individual kernel docstrings specify the argument and output contracts.

On x86-64, `gemm!` has an extra choice with unprofiled Fast: a call with
`Fast()` or without an algorithm. The first such call without a workspace
for each BLAS element type times two bitwise-equivalent tiles. A call with
a workspace can use the cached choice but never initiates timing. The
workspace must meet the default tile's minimum. The call uses the wide
tile only if the workspace also meets that tile's minimum.
Fast with a profile skips this choice: `Fast(gemm_profile(T, :default))`
keeps the default tile. Other kernels do not read the choice. See
[`PLAIN_WIDE_TILE`](@ref) for the shape and timing rules.

Level 3 calls with optional scratch space can borrow the calling task's
workspace when all operands have the same BLAS element type. In the rules
below, "with workspace" includes this borrowed buffer. [Workspace](@ref)
explains the borrowing thresholds and when a call can allocate.

## Profiles and setup

`Fast()` uses portable defaults. `Fast(p)` uses the matrix register tiles and
blocks of a [`GemmProfile`](@ref). In a tiled profile, GEMM and both TRSM sides must be
[`BySize`](@ref) algorithms with `kc = PROFILE_KC`; incompatible tiles raise
`ArgumentError`. A profile built for one BLAS type can be used with another,
although its tiles need not suit that other type. Profiles for generic element
types contain only `Reference()`. Passing one to `Fast` selects the portable defaults.

`Fast(Tuned())` resolves [`tuned_profile`](@ref) on first use for each compute
type. The process cache and dynamic dispatch can allocate. Code requiring
allocation-free calls should construct `alg = Fast(tuned_profile(T))` during
setup and pass it across a function barrier to a worker specialized on its type.
Factorizations, inverses, QR, TRMM with workspace, and the basic congruences
resolve this profile once before choosing their internal route.

Profiles apply to matrix products and triangular solves, including their roles
inside factor solves, weighted and triple products, congruences, generalized
reductions, and factorizations. TRMM uses the profile's `bysize`, or its packed
algorithm when the packing rule selects it. A complex left TRMM with
`op(A) = A` keeps the default tile from order 32 for ComplexF64 and 96 for
ComplexF32 through order 2047 under a profile of the `:avx512` register
file. On x86-64 it also keeps it under a profile of another label whose
`bysize` has the first unpacked tile of `:avx512`, as a measured profile
that keeps the tile has; the row block of the tile does not enter. Both
tiles give the same bits. `Fast(Tuned())` takes the rule where the call has
a workspace or takes the workspace of the task; a smaller call without a
workspace runs the tile of the tuned profile. A direct `BySize` and
`Tuned()` run the tile of their algorithm.
On x86-64, under a profile whose packed tile is the first of `:avx512`, a
complex left TRMM with a workspace packs from smaller orders
(`TRMM_LEFT_TILE_PACK`): with `op(A)` transposed or conjugated from order
192 for ComplexF32 and 512 for ComplexF64 when `B` has at least a quarter
as many columns as rows, and for ComplexF64 from order 480 when it has at
least as many; with `op(A) = A` from order 960 with at least a quarter as
many columns. Fast takes the workspace of the task for these products, and
its workspace query returns the packed bytes. The packing rule comes before
the rule of the default tile: a product with `op(A) = A` that packs by it
runs the packed driver of the profile, and one that does not pack, by its
shape, its layout or a missing workspace, keeps the default tile. All
these routes give the same bits
([measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-24_xeon_caller_remedies/README.md#left-trmm-under-the-avx512-profile)).
`Fast(p)` reads the block rules of the profile's `bysize`
([`PackedBlocks`](@ref)) where it runs the packed driver of that algorithm
for a product on a triangle, a symmetric product or a left `trmm!`, also
for the real transposed left `trmm!` that Fast packs, whose workspace query
sizes the blocks of the rule; the rules of `Fast()` are those of the default
algorithm, which has none. Under the `:avx512` profiles the products on a
triangle of every BLAS type and the symmetric products of Float32 and
Float64 take blocks of `op(A)` of 128 KiB, and the products on a triangle of
Float64 and ComplexF64 two blocks of columns, at the orders of the entries
of [`PACKED_BLOCKS`](@ref), with the bits and the workspace queries of the
blocks of the packed algorithm: with 8 callers at once on the Xeon W-2145
they took 0.71 to 0.98 of the time, and with one caller 0.93 to 1.04
([measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-24_xeon_caller_remedies/README.md#packed-blocks-of-the-triangle-and-symmetric-products)). `Fast(p)` also reads the range `triangle_orders`
of the profile's `bysize`: for an order in it, the products on a triangle
with `op(A) = A` run the unpacked driver of that algorithm at every inner
dimension, with the bits of every other route. The range is empty in the
default algorithm and in the profiles of `:avx2` and `:neon`; the `:avx512`
profiles hold the orders of [`TRIANGLE_ORDERS`](@ref), `128:240` for Float32,
`120:264` for Float64, `24:48` for ComplexF32 and `24:64` for ComplexF64, at
which the driver runs a tile of 8 columns in place of the first tile of
`:avx512`
([measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-24_xeon_caller_remedies/README.md#triangle-route)).
With the first real tile of `:avx512` in the profile's `bysize`, a `gemm!`
of Float32 or Float64 with `op(A) = A`, `op(B) = B`, exactly 8 columns of
`C` and at most one vector of 64 bytes of rows that reaches the unpacked
driver takes its 8 columns in one pass of a tile of 1 vector by 8 columns
([measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-24_xeon_caller_remedies/README.md#thin-and-small-gemm-routes)).
A `gemm!` under
`Fast(p)` takes the copy of a transposed `op(A)` by the threshold `a_copy`
of the profile's `bysize` when the call has a workspace that holds the
copy, and without a workspace when its work reaches `TASK_WORKSPACE_WORK`
and it runs on the workspace of the task; no profile of the tables holds
such a threshold. Profiles do not change Level 1 or
Level 2 selection, batch selection, prepacking, direct pullbacks, Enzyme derivative
kernels, or QR's vectorized solve role.
When `Widened{F}(Fast(profile))` increases precision, the widened kernels
ignore the profile. Calls that keep the storage type and delegate to the
inner `Fast` use its profile and workspace rules.

Current accepted profiles preserve the arithmetic of the corresponding
`Fast()` call except for small congruences: a profile can select the default
composition in place of a small tiled route. This current implementation fact
does not strengthen the Fast reproducibility contract.

## Workspace and composed algorithms

Use the same Fast policy in a call and its workspace query. The query covers
all selected paths and generic or mixed-type fallbacks; a particular call may
use fewer bytes. GEMM and SYMM queries also include documented optional copies.
A supplied workspace must meet the mandatory minimum even if the selected path
does not use all of it. Accuracy queries bound every selected accumulation order.

Inner Fast roles in [`Blocked`](@ref), QR's [`Unblocked`](@ref), and
[`Sided`](@ref) resolve before validation and workspace sizing. The outer
algorithm's block sizes and crossovers remain explicit; inner Fast threshold
fields do not replace them. [`Split`](@ref) keeps its split-triangle composition.

`pack_b` and `pack_triangle` resolve Fast once and store a concrete packed
algorithm. Reuse calls take the packed operand without another Fast argument.
Fast triangle packing requires `Val('L')` or `Val('R')`; its size query also
accepts a character side. Packing retains its native-type restrictions and has
no Enzyme rules. Direct pullbacks select their supported derivative compositions.
With an explicit `Fast` policy, the Cholesky, LU, inverse and factor-solve
pullbacks use unprofiled Fast steps for operands of one BLAS type and
reference steps otherwise. This includes triangular products. The workspace
queries cover all these steps.

For a Fast QR pullback, pass `primal_workspace=true` to both the pullback
and its workspace query if you supplied a buffer to the primal. Pass
`false` if you omitted it, even if QR borrowed task-local storage.
The pullback applies the same borrowing threshold. All factors and
cotangents must have the same element type.

For SYMM and HEMM with unprofiled Fast, warm task scratch can pay for
expanding the stored triangle below the general Level 3 work threshold, on
`Matrix` operands and, on AArch64, on strided matrices with row stride two.
On x86-64 the call on `Matrix` operands borrows from order 8 of the symmetric matrix
(12 for Float32 on the right) when the other dimension of the product is at
least that order, and from order 12 when it is at least half the order. On
other architectures it borrows for square products: from order 16 on the
left, and on the right from 24 for Float32, 48 for ComplexF32 and 16 for
Float64 and ComplexF64. On AArch64, unprofiled Fast also borrows from
order 16 for dense products whose other dimension is at least twice the
order. When all three strided matrices have row stride two, the other
dimension need only reach half the order, again from order 16. Remaining
shapes, layouts and explicit profiles follow the general work threshold.

## Vector and matrix-vector routes

Eligible unit-stride reductions can peel a head up to the next 64-byte boundary.
Peeling changes which elements share a lane, so results can depend on operand
addresses. The same array gives the same bits on repeated calls in a fixed
floating-point environment; a copy at another address can give different bits.

| Family | Current selection |
| --- | --- |
| Real dot products, ASUM, fused AXPY/DOT | Masked tails replace serial tails on eligible short inputs. |
| Complex dot products | Interleaved components use two accumulator pairs from length seven; smaller inputs use the default. |
| ASUM | Four accumulators from 4 KiB; from 32 KiB, peeling of eligible misaligned inputs with the same four accumulators. |
| NRM2 and SUMSQ | Peeling from 32 KiB for eligible misaligned inputs. |
| Dot products | Ordinary peeled routes use `PEEL_DOT_BYTES ÷ U` per operand with matching cache-line offsets; interleaved complex routes use their own cutoff. |
| Fused AXPY/DOT | Peeling from 128 kernel vectors when all operands share a cache-line offset. |
| Transposed GEMV | Peeling requires at least sixteen vectors per column and a 16 KiB matrix whose columns share a cache-line offset; a masked remainder head can avoid a serial tail. |

For untransposed Float64 GEMV on AArch64, Fast streams one column at
a time when the matrix occupies at least 16 MiB, has 1,024 to 3,072
rows and at least 1,024 columns, and all three operands have unit first
stride. The output holds the accumulators when the converted `β` is
zero. Otherwise this route needs a workspace. Each row still receives
the products in increasing column order.

For ComplexF64 GERC on AArch64, Fast groups four output columns when
the converted scalar is −1, the matrix has 8,192 to 24,576 rows and
8 to 32 columns, and both vectors and the matrix have unit first stride.
Each vector register holds one complex element.

For ComplexF64 HER2 on AArch64, Fast updates both terms in one pass
at orders 32 to 64 when both vectors and the rows within each matrix
column have unit stride. Each term keeps the arithmetic of a separate
rank-one update.

### Symmetric and Hermitian matrix–vector products

For SYMV and HEMV, the table gives the **largest order that keeps the
reproducible default**. At larger orders Fast can process two stored
columns together, using each load for a row update and a dot product.

| Target | Float32 | Float64 | ComplexF32 | ComplexF64 |
| --- | ---: | ---: | ---: | ---: |
| x86-64 | 32 | 16 | 64 | 16 |
| AArch64 | 32 | 24 | 64 | 16 |
| Other | 64 upper, 80 lower | 24 | 64 | 16 |

The fused path needs unit stride down the columns of `A` and along `x`.
When `β == 0`, a unit-stride `y` of the compute type can hold the sums.
Otherwise they go in the workspace or, if none was supplied, in a stack
buffer of at most 64 KiB. If no buffer fits, the call keeps the default.
On x86-64 the real kernels align row blocks to the first row for upper
storage and to the last row for lower storage. Masked loads at the triangle
boundary keep consecutive updates on the same blocks.

### Transposed triangular matrix–vector operations

For Float32 and ComplexF32, TRMV below order 256 and TRSV below order 128
use eight lanes instead of sixteen. Eligible unit-stride TRSV calls above
order 36 (48 for ComplexF32) solve a block of unknowns at a time and use
GEMV to update the remaining contributions. Blocks hold eight unknowns for
Float64 and ComplexF64, 32 for ComplexF32 and one vector for Float32.
Larger TRMV calls can peel the start of each column. Vector width and
block size affect the order of accumulation.

With a workspace and unit stride down the matrix columns, Fast can first
copy a strided vector into contiguous storage. The table gives the orders
at which this explicit copy runs. A single number means that order and
above. The underlying vectorized driver can also use scratch storage.

| Target | Operation | Float32 | Float64 | ComplexF32 | ComplexF64 |
| --- | --- | ---: | ---: | ---: | ---: |
| x86-64 | TRMV | 48 | 64 | 48 | 112 |
| x86-64 | TRSV | 95 | 160–512 | 160 | 128 |
| AArch64 | TRMV | 256 | 143 | — | — |
| AArch64 | TRSV | 87 | 87 | 87 | 87 |
| Other | TRMV | 511 | 193 | — | — |
| Other | TRSV | 95 | 95 | 95 | 95 |

### Shared-matrix batches

A shared-matrix GEMV batch can become one GEMM when the batch has at least four
columns, the output has at least `gemv_batch_rows` rows, and `op(A)` of shape
`m × n` has `n >= 16` and is near square (`n <= 2m` and `m <= 2n`).
This applies to real BLAS
types with any transpose flag and to ComplexF32 with `'T'` or `'C'`. It also
requires one of these conditions:

- for `'N'`, an output column occupies fewer than 256 bytes;
- for `'T'` or `'C'`, `n <= 64`;
- the matrix occupies at least 1 MiB for real types or 1.5 MiB for ComplexF32.

The converted `α` must be finite. Scaling a zero block sum by an infinite
`α` could otherwise produce a NaN where the batch loop returns an infinity.
Other batches retain the ordinary loop, which can share loads between pairs
of columns. Use [`gemv_batch_workspace_size`](@ref)`(T, m, n, b, alg)` for
a batch of `b` columns. It covers GEMM packing when eligible. A smaller
buffer sufficient for one GEMV column remains valid, but GEMM can then run
unpacked. On AArch64 the product also runs unpacked with a full workspace
for dense, unpadded, non-transposed matrices of one real BLAS type when
both dimensions are 480 to 608 and the batch width is 8 to 32 for Float32
or 8 to 16 for Float64. The workspace query still covers both orientations.

## Matrix products and triangular kernels

For operands of one BLAS type, GEMM can use SIMD inner products when
A is transposed or conjugate-transposed, B is untransposed,
both output dimensions are at most `gemm_dots_max` (32 by default), and A
occupies at most 512 KiB. The inner dimension must be at least 128; at least
64 for up to four output rows, and 32 for outputs of at most 4 × 4. The same
route accepts untransposed A for one output row whose A row has unit stride,
from an inner dimension of 16, for at most `gemm_dots_max` output columns or
a B of at most 2 MiB. The 512 KiB limit on A still applies.

For dense, unpadded `transpose(A) * B` with a short inner dimension
divisible by four, Fast can skip packing and task scratch. Float32 uses
four-step row loads. ComplexF32 keeps the profile's row loads. The usual
workspace minimum still applies to a supplied buffer.

- On AArch64, unprofiled Float32 takes this route with 2,048 to 4,096 rows,
  eight columns and 4 to 32 steps.
- On x86-64, Float32 and ComplexF32 take it with the first `:avx512` tiles,
  1,024 to 4,096 rows, 8 to 16 columns and 4 to 12 steps. The inner dimension
  must fit one packed block.

With one inner step, GEMM streams the output columns instead of running a
tile when A is untransposed, all three matrices have unit row stride and
the same BLAS element type, and `α` is nonzero. B can have any transpose
flag. The stream keeps GEMM's complex multiply-add order and applies both
scalars. It needs no scratch: a call without a workspace does not borrow
the workspace of the task. A profile keeps the standard stream below.

- On x86-64, it runs for `Float64`, `ComplexF64` and `ComplexF32` from two
  64-byte vectors of rows per component (16, 16 and 32 rows) and for
  `Float32` from four (64 rows). Four columns of a real output share each
  load of A, and the last one to three columns take one pass. A complex
  output takes one column per pass.
- On AArch64, it runs for complex matrices with at least 1,024 rows, with
  32-byte vectors and one column per pass except for the tall updates below.

For complex BLAS types on x86-64, unprofiled Fast uses the default packed
tile for 4,096 to 16,384 rows, 4 to 10 columns and 32 to 64 inner steps.
A must be stored, B transposed or adjointed and all three matrices of the
same type with unit row stride. The size query includes the packed blocks
regardless of flags. With a shorter buffer the ordinary minimum and
`BySize` policy apply. An explicit profile keeps its own tile and thresholds.

On AArch64, real matrices with 2,048 to 4,096 rows, 16 output columns and
24 to 32 inner steps run the default tiles without packing. A must be
untransposed, the three matrices need unit row stride and the same BLAS
element type, and A and C need columns without padding between them. A
profile with other tiles packs as usual. The workspace checks still apply,
and a call without a workspace does not borrow the workspace of the task.

For Float64 on AArch64, unprofiled Fast also skips packing when A is
untransposed, B is transposed or adjointed, and the product has 512
to 2,048 rows, 48 to 64 columns and 48 to 64 inner steps. All three
matrices must have unit row stride, with no padding between columns of
A or C. A supplied workspace still has to meet the ordinary minimum.

On AArch64, unprofiled Fast specializes `C -= A * B'` for 8,192 to
24,576 rows and 8 to 64 output columns. A is untransposed, all three
arrays have the same element type and unit row stride, and the converted
scalars are −1 and 1. The workspace query and checks are unchanged.

- For Float64, either transpose flag on B is accepted. With at most 52 columns,
  24 to 48 inner steps and enough scratch, the first four columns share a pass
  with the copy of A. The remaining groups reuse that copy. An exact
  final tile covers one to three columns. With one inner step, four
  columns at a time share each load of A without packing.
- For ComplexF64, B is conjugate-transposed. With one or two inner
  steps, three output columns share the loads of A. Both cases stream
  without packing. For two steps the kernel accumulates both products
  before updating C. Two separate `gerc!` calls round after each update.

For ComplexF64 HER2K on AArch64, unprofiled Fast can update one triangle
in a single pass when A and B each have one stored column, `β = 1`,
`α` is nonzero, the order is 32 to 1,024 and all operands have unit
row stride. The first product is rounded before the second update, and
the diagonal is made real.

On AArch64, unprofiled Fast fuses the two triangle updates of SYR2K and
HER2K for stored inputs with two to four columns. All three matrices
must have unit row stride and the same element type. The order ranges
from 32 to 1,024 for ComplexF64. For Float64 it starts at 32 and ends at
512, 256 or 128 for two, three or four columns respectively. The kernel
computes both sums separately and rounds the first update before the
second. The ordinary workspace checks still apply.

SYRK, HERK and GEMMT can use the corresponding inner products for a
triangle with unit-stride operands and at least 256 inner steps. Float64
triangles with more than four rows require at least 512 steps. The first
operand must be transposed or conjugate-transposed, except that GEMMT accepts an
untransposed first operand for order one. The second operand must be
untransposed. Setting `gemm_dots_max=0` disables all these inner-product
routes for nonempty outputs.

Left TRMM with transposed, unit-stride real operands of one BLAS type packs
when workspace is supplied, its order `m >= trmm_pack_order`, and its output
column count reaches:

- for upper triangular `op(A)`: 16 below order 12 and 12 from it, or `m ÷ 32`
  when that is larger;
- for lower triangular `op(A)`: 8 through order 32, 16 through order 64 and 24
  above, or `m ÷ 8` when that is larger.

`trmm_pack_columns` caps both counts, and `trmm_pack_order` is 4 by default.

Otherwise TRMM uses the ordinary triangular driver with the default or
profile tiles. For real transposed left products, `TRMM_TRANSPOSED_TILES`
sets the sizes at which it uses GEMM register tiles.
The workspace query covers every transpose and triangle flag for its dimensions.

For packed Float32 TRMM on AArch64, the left, lower, untransposed case
uses two four-lane vectors per column on diagonal blocks when the packed
tile has one 16-lane vector, six columns and one inner step. Rectangular
updates keep the packed tile. This preserves the order of all terms.

TRSM can solve blocks of 64 unknowns and use GEMM to update the unsolved
rows on the left or columns on the right. This changes the order of
summation. The route requires a workspace, unit-stride operands of one
BLAS type and a nonzero converted `α`. Right solves also require a
transposed or conjugate-transposed matrix.

Let `k` be the order of the triangle and `r` the number of right-hand
sides (columns of B on the left, rows on the right). The ranges include
both endpoints. All other cases keep the ordinary substitution driver.

| Order | Left solve | Right solve |
| --- | --- | --- |
| 384–511 | Float64 only, `32 ≤ r ≤ k` | Real types only, `k ÷ 2 ≤ r ≤ k` |
| 512 and above | All four types, `32 ≤ r ≤ k ÷ 4` | Real types, `32 ≤ r ≤ k`. Complex types, `32 ≤ r ≤ k ÷ 4`. |

On x86-64, a Float32 left solve with `32 ≤ r ≤ k` also takes the blocks at
orders 449–896 (`TRSM_FAST_SINGLE`), and a Float64 left solve with
`24 ≤ r ≤ 31` and a transposed matrix at orders 448–1024
(`TRSM_FAST_THIN`). The workspace query with `Fast` covers the blocks of
the architecture on which it runs, for every flag of the matrix. It is
sufficient for either flag; a Float64 solve of 24 to 31 columns with
`op(A) = A`, which does not take the blocks, requires only the workspace of
the solve without blocks, the query of the algorithm that `Fast` resolves
to.

On x86-64, with a workspace that the caller passes or that the call borrows
from the task, a left solve of a complex `B` of at least 32 columns runs on
the rows of `B` for the orders of `TRSM_FAST_ROWS`: a
buffer on the stack takes the transpose of a chunk of the columns, and a
right tile solves it.

| Algorithm | Element type | `op(A) = A` | `op(A)` transposed or conjugated |
| --- | --- | --- | --- |
| Packed tile is the first `:avx512` tile | ComplexF32 | 8–320 | 8–448 |
| Packed tile is the first `:avx512` tile | ComplexF64 | 96–192 | 48–448 |
| Left `BySize` of the type of the default, as with `Fast()` | ComplexF32 | 16–320 | 16–320 |
| Left `BySize` of the type of the default, as with `Fast()` | ComplexF64 | none | 96–320 |

The right tile is the tile of the row: the first `:avx512` tile or the
default right tile. The bits and the workspace queries do not change. With
8 callers on the Xeon W-2145 these solves took 0.40 to 0.95 of the time of
the tiles on the columns of `B`
([record](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
The real types take this form by the `BySize` that `Fast` resolves to, with
or without a workspace (`TRSM_LEFT_ROWS`, `TRSM_PROFILE_ROWS`).

On x86-64, with a workspace and a profile whose packed tile is the first
`:avx512` tile of the element type, a packed right solve of a `B` of at
least 448 rows uses diagonal blocks of at most 128 unknowns where the order
of the matrix is above the `kc` of the profile, 256 in the profiles of the
table (`TRSM_FAST_DIAGONAL`). The orders are 448–896 for complex types
with a transposed or conjugate-transposed matrix, and, for a `B` of at most
as many rows as the order, 448–640 for complex types
with `op(A) = A`, and 512–640 for real types with `op(A) = A`. A packed
left solve of a complex `B` of fewer than 32 columns at orders 448–1536
uses diagonal blocks of at most 64 unknowns. `potrs!` and `getrs!` with a
workspace give the packed solves of such a `B` the same blocks.

With that packed tile and a non-unit diagonal, Fast also packs the following
left solves when both operands have the same type and unit row stride
and enough workspace is available. The order must exceed the
profile's `kc`, which must exceed 64. The size query includes the optional
buffers. A supplied workspace that only meets the profile's original minimum
remains valid and the solve keeps the reference bits.

| Element type | Stored triangle and operation | Order | Columns |
| --- | --- | --- | --- |
| ComplexF64 | Either, no transpose | 448–512 | 8 |
| ComplexF32 | Either, no transpose | 448–500 | 24–31 |
| ComplexF64 | Lower, conjugate transpose | 480–512 | 31 |

## Factorizations and congruences

For BLAS element types, QR with workspace uses blocked QR and switches to its
unblocked panel when the remaining reflector count reaches `qr_crossover`.
Its blocks hold 48 reflector columns when the matrix has at least 512 rows and
columns, and `DEFAULT_QR_NB` otherwise; the pullback follows the same rule.
Without workspace it uses vectorized QR. Reflector products can peel their
alignment heads from 512 rows. Other element types retain the default.

GETRF retains the default blocking. For lower-triangle POTRI on Float32
or Float64 with workspace, Fast copies each block row before multiplying
it, regardless of block size.

TRTRI and the inversion step of POTRI use the unblocked vectorized kernel
through order 384 for real BLAS types, 160 for ComplexF32 and 224 for
ComplexF64. Above order 64 this can change the order of accumulation
relative to the blocked default. The TRTRI rounding-depth and underflow
queries follow this choice.

For operands of one BLAS type, SYGST and HEGST use blocks of 64 from
order 96. The policy's GEMM algorithm supplies both the update and solve
tiles. Pivot and failure rules remain those of the public kernels.

For SYCONG and HECONG, let A have order `m` and C order `n`. For arrays of
one BLAS type, the split composition applies in the following cases.

- `'N'`: `m >= 2n` and `m >= 128`;
- `'T'` or `'C'`, complex types: `m >= 4n` and `m >= 128`, or `m >= 2n` and `m >= 256`;
- `'T'` or `'C'`, real types: `m >= 8n` and `m >= 256`, `m >= 4n` and `m >= 512`, or `m >= 2n` and `m >= 1024`.

When both orders are at most 64, scalar loops, column routes, direct tiles,
or the default composition are selected by the explicit cutoffs in
`src/fast_congruence.jl`. Direct tiles follow the left-associated GEMM3 order;
the scalar and composition routes follow the default congruence order. For
`'N'` the left-associated order is that of the default composition, so the
default algorithm takes the same small routes, with the bits of the composition,
when its algorithm sums the inner dimension in one block.
Profiles can select the composition at additional small orders. Larger ordinary
compositions use panels of 1024 output columns (rows for `'N'`). The split
form stores `m² + mn` intermediate elements. Wider panels can require four
times the default intermediate space. Use the dimensioned workspace query
to include alignment and scratch space for the inner kernels.

## Widened Fast

[`Widened`](@ref)`{F}(Fast())` computes in `promote_type(F, T)`, preserving the
storage-rounding rules of the selected widened algorithm. Widths count compute
lanes. When the compute and storage types coincide, complex BLAS dot products
use native Fast. ASUM, NRM2 and homogeneous BLAS SYMV/HEMV also use native
Fast at unchanged precision. For SYMV/HEMV the query covers native scratch,
and a shorter workspace is rejected. Other supported dot products and GEMV use compute-type SIMD parameters;
mixed or generic operands use the widened reference. Widened GEMV batches use
the same supported kernel selection per column.

Widened TRSV, TRMV, and TRMM use SIMD only with the required workspace, which
holds compute-type copies; without workspace they use the widened reference.
Widened TRSV batches have no workspace interface and use the reference for
every column. Native Fast TRMM packing thresholds do not apply to widened
TRMM. Widened TRSM selects the compute-type left and right tiled defaults with
workspace and the widened reference otherwise. Its size query needs dimensions
because both matrix copies grow with the problem. If widening leaves the
promoted array type unchanged, Fast TRSV, TRMV, TRMM and TRSM use their native
selection, with or without a workspace; the workspace query covers both
possibilities.

Widened GEMM and structured products use their supported compute-type tiled
algorithms and panel conversion paths. Structured workspace queries cover their
packing buffers, and rank-k, rank-2k, and GEMMT retain triangle-specific queries.
When all arrays of a SYMM, HEMM, rank-k, rank-2k or GEMMT call share one BLAS
type that the widening keeps, the call uses the native Fast selection, and
the queries for that type cover both possibilities.
Product and triangular pullbacks use widened tiled algorithms on supported
storage types and reference fallbacks otherwise. Other compositions and direct
pullbacks that accept widened Reference select that reference implementation,
including Split congruences; their queries count compute-type intermediates.

Widening is unsupported by ROTG, primal factorizations and inverses, factor
solves and their pullbacks, and the QR pullback. Native factorization inner
algorithms cannot widen. Unsupported combinations remain explicit errors.
