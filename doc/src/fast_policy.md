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

Ordinary primal calls without an algorithm use `Fast()`. Direct pullbacks
use their reproducible defaults when the algorithm is omitted. Each workspace
query sizes its corresponding call. Level 3 kernels with optional scratch space can
borrow the calling task's workspace for arrays of one BLAS element type.
[Workspace](@ref) gives the thresholds for general and
triangular products. Pass
[`default_algorithm`](@ref)`(kernel, T)` for the reproducible algorithm of a
kernel.

This page describes the current implementation. The individual kernel docstrings
specify argument and output contracts. Historical timings belong in
`bench/results/`; the harness is documented in `bench/README.md`.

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
`op(A) = A` keeps the default tile under a profile of the `:avx512` register
file from order 32 for ComplexF64 and 96 for ComplexF32 up to order 2047,
where the default tile is faster; the bits are the same. Profiles do not
change level 1 or 2
selection, batch selection, prepacking, direct pullbacks, Enzyme derivative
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
The pullbacks of the factorizations, inverses and factor solves run every
step with `Fast`, the triangular products included, on arrays of one BLAS
type, and the default otherwise; their workspace queries with `Fast` cover
those steps.
For the QR pullback and its workspace query, set `primal_workspace=true`
when you passed a buffer to the primal call. Otherwise pass `false`, even
when QR borrowed task-local workspace. The pullback applies the same borrowing
threshold. All factors and cotangents must have one element type.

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
| SYMV and HEMV | Above the orders of `FAST_SYMV_DEFAULT_ORDERS` (on x86-64 Float32 32 and Float64 16, on AArch64 Float32 32 and Float64 24, elsewhere Float32 64 upper and 80 lower and Float64 24; ComplexF32 64, ComplexF64 16), with unit-stride A and x, a compatible output for beta zero, a workspace or, without one, a stack buffer of at most 64 KiB (`SYMV_STACK_BYTES`) holds accumulators while two stored columns feed fused updates and dot products. For Float32 and Float64 on x86-64 the row vectors of every pair of columns are the same blocks of one vector of rows, counted from row 1 for the upper triangle and back from the last row for the lower one, with a masked load of the matrix where the stored rows of the pair end inside a block, so that a load of the accumulators reads what one store wrote. Smaller orders keep the default. |
| Transposed TRSV | Above the order `TRSV_FAST_ORDER` (36, ComplexF32 48), eligible calls solve blocks of `TRSV_FAST_BLOCK` unknowns (Float32 16, or 8 with eight lanes, Float64 8, ComplexF32 32, ComplexF64 8) and update preceding contributions through GEMV. |
| Transposed TRMV and TRSV | For Float32 and ComplexF32, a transposed multiply uses eight lanes below order 256 and a transposed solve uses eight lanes below order 128 when the default has sixteen lanes. With workspace and a unit-row-stride matrix, Fast copies a strided vector where the copy was measured to gain. On x86-64: transposed multiplies from order 64 for Float64, 48 for Float32 and ComplexF32 and 112 for ComplexF64; transposed solves at orders 160 to 512 for Float64, from 95 for Float32, 128 for ComplexF64 and 160 for ComplexF32. On AArch64, solves copy from order 87 and Float64 and Float32 multiplies from 143 and 256 respectively. Other targets keep 95, 193 and 511 respectively. Eligible larger TRMV calls can peel their column heads. |

The fused SYMV/HEMV and blocked TRSV reduction orders depend on vector width
and group or block size. Other inputs retain their ordinary fallback.

A shared-matrix GEMV batch can become one GEMM when the batch has at least four
columns, the output has at least `gemv_batch_rows` rows, and `op(A)` of shape
`m × n` has `n >= 16` and is near square (`n <= 2m` and `m <= 2n`).
This applies to real BLAS
types with any transpose flag and to ComplexF32 with `'T'` or `'C'`. It also
requires one of these conditions:

- for `'N'`, an output column occupies fewer than 256 bytes;
- for `'T'` or `'C'`, `n <= 64`;
- the matrix occupies at least 1 MiB for real types or 1.5 MiB for ComplexF32.

Alpha must be finite: scaling a zero GEMM block sum by an infinite alpha could
create a NaN absent from the ordinary batch. Other batches use the ordinary
pair-of-columns loop. The threshold fields let callers retain that loop where
measurements favor it.

## Matrix products and triangular kernels

GEMM can use SIMD inner products when A is transposed, B is untransposed,
both output dimensions are at most `gemm_dots_max` (32 by default), and A
occupies at most 512 KiB. The inner dimension must be at least 128; at least
64 for up to four output rows, and 32 for outputs of at most 4 × 4. The same
route accepts untransposed A for one output row whose A row has unit stride,
from an inner dimension of 16, for at most `gemm_dots_max` output columns or
a B of at most 2 MiB.
Transposed SYRK, HERK, and GEMMT have corresponding triangle routes from 256
inner steps; Float64 triangles with more than four rows require at least 512.
Setting `gemm_dots_max=0` disables the nonempty small-output GEMM route.

Left TRMM with transposed, unit-stride real operands of one BLAS type packs
when workspace is supplied, its order `m >= trmm_pack_order`, and its output
column count reaches:

- for upper triangular `op(A)`: 16 below order 12 and 12 from it, or `m ÷ 32`
  when that is larger;
- for lower triangular `op(A)`: 8 through order 32, 16 through order 64 and 24
  above, or `m ÷ 8` when that is larger.

`trmm_pack_columns` caps both counts, and `trmm_pack_order` is 4 by default.

Without this packing choice TRMM takes the default triangular algorithm, which
runs GEMM register tiles for a real transposed left product at the sizes of
`TRMM_TRANSPOSED_TILES`.
The workspace query covers every transpose and triangle flag for its dimensions.

TRSM with workspace uses blocks of 64 from order 512 when the number of right
hand sides is between 32 and one quarter of the order; a real transposed right
solve takes them up to as many right-hand sides as the order. From order 384
a Float64 left solve takes them from 32 right-hand sides, and a real
transposed right solve from half the order. Left solves update rows
with GEMM; transposed right solves update columns. The block sums change
association. Other solves retain the ordinary substitution driver.

## Factorizations and congruences

For BLAS element types, QR with workspace uses blocked QR and switches to its
unblocked panel when the remaining reflector count reaches `qr_crossover`.
Its blocks hold 48 reflector columns when the matrix has at least 512 rows and
columns, and `DEFAULT_QR_NB` otherwise; the pullback follows the same rule.
Without workspace it uses vectorized QR. Reflector products can peel their
alignment heads from 512 rows. Other element types retain the default.

GETRF runs the default: a recursion on halves of the columns took 0.90 to
1.28 times the time of the blocked default for Float32 and Float64 matrices
of 64 to 128 columns on the Xeon W-2145. Lower POTRI of
Float32 or Float64 with workspace multiplies its block rows on copies in the
workspace at every block size, as the default does where the copies keep
its bits. TRTRI, and the inversion step of POTRI, of a BLAS type up to
the order of `TRTRI_FAST_UNBLOCKED_ORDER` (384 for real types, 160 for
ComplexF32, 224 for ComplexF64) take the unblocked default
Vectorized inverse, whose products beside the diagonal blocks differ in
association from the blocked default above order 64; the matrix of that
order stays in the caches, where the unblocked kernel took 0.74-1.0 of the
blocked time on the Xeon. The rounding-depth and underflow queries of TRTRI
with Fast follow the selected algorithm. SYGST and HEGST from order 96 use a
blocked reduction with block size 64 and the policy's update and solve tiles.
Pivot and failure rules remain those of the public kernels.

For SYCONG and HECONG, let A have order `m` and C order `n`. The call uses
the split composition under these conditions:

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
form needs `m² + mn` workspace elements; wider panels can need four times the
default intermediate. The dimensional query covers the selected route.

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
