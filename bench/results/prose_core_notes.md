# Historical tuning observations from core source prose
These passages preserve measurement and development context removed from source
comments and docstrings during the prose review. They describe earlier experiments,
not new measurements or current performance guarantees. Their source revision is
`d47da93492511af08ebc5c29e70324b5174364c6`; line numbers refer to that revision.

Current API contracts remain in the source docstrings. Current Fast selection rules
are in [Fast policy](../../doc/src/fast_policy.md). The latest qualified M1 evidence
is in [the simplification audit](2026-11-07_m1_simplification/README.md). Historical
passages may mention thresholds or behavior that later changed; use the current
source for implementation decisions. Existing report and harness paths are retained
to identify the original experiment. No timing in this archive was rerun for the
prose edit.

## `src/fast.jl:1`

```text
`profile` sets the register tiles and blocks of the level 3 selections.
`Fast()`, a `Fast{Nothing}`, takes those of the defaults. `Fast(`[`Tuned`](@ref)`())`
takes [`tuned_profile`](@ref)`(T)` for the compute type `T` of each call,
and `Fast(p)` takes a [`GemmProfile`](@ref) `p`, such as `tuned_profile(T)`
obtained once or a profile of [`gemm_profile`](@ref). Wherever `Fast()`
runs the default [`BySize`](@ref) of `gemm!` for arrays of one BLAS element
type, a profile runs its `bysize`, and wherever `Fast()` runs the default
[`Sided`](@ref) of `trsm!`, its `trsm`. This covers `gemm!`, `symm!`,
`hemm!`, `gemmt!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `potrs!`,
`getrs!`, the weighted products, `gemm3!`, the composition and split routes
of `sycong!` and `hecong!`, where the `trmm!` of the split form also takes
the profile's `bysize`, `Split(Fast(profile))` for its rank-2k product,
`sy2cong!`,
`he2cong!`, `pocong!`, `sygst!` and `hegst!`, the update and solve roles of
the default `Blocked` of `potrf!`, `getrf!`, `trtri!` and `potri!`, the
panel role of `trtri!` and `potri!`, whose `trmm!` takes the profile's
`bysize` with the bits of its default `Vectorized`, the update role of the
blocked `geqrf!` with a workspace, and the inner Fast
roles of [`Blocked`](@ref) and `Sided`. `trmm!` takes the profile's
`bysize` in place of its default `Vectorized`, as `Tuned()` does, and its
`packed` where the TRMM rule below packs. For `sycong!` and `hecong!` with
both orders at most 64, a profile takes the composition with its `bysize`,
and the bits of the default, in place of the tiles of the small routes at
the orders where that composition took less time with a profile measured on
a Xeon W-2145: most orders of complex types from 9 for `C` and 16 for `A`,
and Float64 orders from about 48; the other orders take the small routes of
`Fast()`. Level 1 and 2 kernels, batches,
prepacking, direct pullbacks, the derivative kernels of the Enzyme rules
and `Widened{F}(Fast(profile))` select as `Fast()` does, and so does the
`Vectorized` solve role of the blocked `geqrf!`. `Fast` takes a profile
whose `bysize` and both sides of whose `trsm` are `BySize` algorithms with
`kc = PROFILE_KC`, as the profiles of `gemm_profile`,
`measure_gemm_profile` and `tuned_profile` for a BLAS element type are,
and raises an `ArgumentError` for another profile. A profile then changes
the speed only: a call gives the bits of the same call with `Fast()`, except
the congruences of those small orders, which give the bits of the default
call on every machine; the workspace query covers the blocks and the route
of the profile, and the accuracy queries are those of `Fast()`.

For [`sycong!`](@ref) and [`hecong!`](@ref) with arrays of one BLAS element
type, `A` of order `m` and `C` of order `n`, a tall basis takes the split
form, [`Split`](@ref) with the default of `gemm!`, and its bits: for
`trans = 'N'` when `m >= 2n` and `m >= 128`; for `'T'` or `'C'` and a complex
type when `m >= 4n` and `m >= 128`, or `m >= 2n` and `m >= 256`; and for a
real type when `m >= 8n` and `m >= 256`, `m >= 4n` and `m >= 512`, or
`m >= 2n` and `m >= 1024`. When both orders are at most 64, the call takes
the small routes that the `sycong!` docstring states: tiles that give the
triangle of [`gemm3!`](@ref) with the order `'L'` and round otherwise than
the default, and, with the bits of the default, the loops of the reference
kernels for both orders at most 2 and the composition for a complex type at
the larger of these orders. Other calls take the
composition in panels of
1024 columns of `C` (rows for `'N'`) instead of 256, with the bits of the
default. The split form needs `m² + mn` elements of workspace, and the wider
panels up to four times the intermediate of the default; the workspace query
covers the route of its dimensions, and the accuracy query the routes of
both flags. On a Xeon W-2145 with AVX-512 code
(`bench/congruence_routes.jl`), the split form took 0.43 to 1.03 of the time
of the default composition at the selected shapes, and the wider panels 0.82
to 1.03 for real and 0.92 to 1.06 for complex types from `n = 1024` to 2048.

The QR crossover is [`DEFAULT_QR_CROSSOVER`](@ref), measured on a Xeon
W-2145 and checked by exploratory Apple M1 measurements of Float64 and
ComplexF64, and the real TRMM rule from measurements of Float32 and Float64 on
a Xeon W-2145 with AVX-512 code (`bench/trmm_pack.jl`), where the packed
product took 0.1 to 0.98 times the default with the same workspace inside the
rule and up to 2.1 times outside it, with few columns of a large upper
triangle; on the M1 it took 0.53 to 0.66 times at orders 128 and 512. They are
performance choices, not a guarantee of a speedup on every machine or
shape. Skipping the packing of
complex transposed products saved time on the M1 up to order 512
(`trmm_unpacked_max=512`), and took 1.2 to 1.6 times as long as the default
with the same workspace on a Xeon W-2145 with AVX-512 code from order 128 to
512, so the portable default leaves it off. All thresholds are nonnegative
`Int` values. A zero `trmm_unpacked_max` disables the complex unpacked
preference for nonempty outputs. A crossover of `typemax(Int)` disables the corresponding selection
below that size.

`asum`, `nrm2`, `sumsq`, `dotc`, `dotu`, `dot` and `axpy_dot!`, and `gemv!`
and `trmv!` with `'T'` or `'C'`, of one BLAS element type peel the elements
of a unit-stride operand before its first element at a multiple of 64 bytes:
from `PEEL_ASUM_BYTES` (32 KiB) for `asum`, `PEEL_NRM2_BYTES` (32 KiB) for
`nrm2` and `sumsq`, `PEEL_DOT_BYTES ÷ U` per operand (8 KiB for real types,
16 KiB for the complex types) for dot products and
`PEEL_AXPY_DOT_VECTORS` (128) vectors for `axpy_dot!`, whose operands start
at the same offset within a cache line, for `gemv!` from columns of
`PEEL_GEMV_VECTORS` (16) vectors in a matrix of `PEEL_GEMV_BYTES` (16 KiB)
whose columns all start at one offset, and for `trmv!` from orders of
`PEEL_GEMV_VECTORS` vectors with such columns. The vector loads after the
head then start at multiples of 64 bytes; on a Xeon W-2145 these calls took
0.44 to 0.97 of the time of the default on misaligned operands in L1 and L2.
The bits then depend on the address of the operand: the same array gives
the same bits on every call, and a copy at another offset can give others.
Shorter calls run the default.

`symv!` and `hemv!` of one BLAS element type with unit-stride `A` and `x`,
when `y` (for `β == 0`, with unit stride and the compute type) or the
workspace holds the accumulators, take the stored triangle by groups of
`SYMV_FUSED_COLUMNS` (2) columns, each column vector loaded once for the
update of the other elements and for a vector accumulator of the products of
the column with `x`, summed by the tree of `hsum` at the end of the column.
`trsv!` with `op(A)` transposed, one BLAS element type and unit-stride `A`
and `x` solves from order `TRSV_FAST_ORDER + 1` (65) by blocks of
`TRSV_FAST_BLOCK` (32) unknowns, the terms of the unknowns before a block by
`gemv!` with `op(A)`. On a Xeon W-2145 with AVX-512 code these took 0.40 to
0.91 (`symv!`, `hemv!`) and 0.62 to 1.01 (`trsv!`) times the time of the
default at orders 127 to 1024, and on the same machine with AVX2 code
`symv!` and `hemv!` took 0.48 to 0.99 times at orders 32 to 512. Their bits depend on the vector
width and the group or block size, not on addresses; other calls run the
default. `trmv!` and `trsv!` with `op(A)` transposed of Float32 and
ComplexF32 take vectors of 8 lanes in place of 16 below the orders of
`FAST_NARROW_ORDERS` (256 and 128), which took 0.60 to 0.99 times the time
there. `gemv_batch!` of at least `GEMV_BATCH_GEMM_COLUMNS` (4) columns of a
real type, or of ComplexF32 with `op(A)` transposed, with at least
`gemv_batch_rows` output rows and a near-square
`op(A)` of at most `GEMV_BATCH_GEMM_INNER` (64) columns for `'T'` and
`'C'`, or an output column of fewer than `GEMV_BATCH_GEMM_N_BYTES` (256)
bytes for `'N'`, or of at least `GEMV_BATCH_GEMM_BYTES` (1 MiB for the real
types, 1.5 MiB for ComplexF32), and a finite α, runs as one `gemm!` (0.26
to 1.19 times the time of the batch in cache, 0.19 to 1.08 times beyond
these bytes). `trsm!` from the left with a workspace, an order from
`TRSM_FAST_ORDER` (512) and 32 to a quarter of the order columns solves by
blocks of `TRSM_FAST_BLOCK` (64) rows with one `gemm!` update per block
(0.68 to 1.06 times the time of the solve without blocks), and from the
right with `op(A)` transposed and 32 to a quarter of the order rows by
blocks of as many columns (0.35 to 1.00 times). `getrf!` of a
BLAS type with at most `GETRF_FAST_ORDERS` columns (128, 64 for complex
types) and at least as many rows factors by recursion (`RecursiveGetrf`),
and `potri!` with `'L'` of Float32 and Float64 with a workspace multiplies
by copied adjoints of its diagonal blocks (`TransposedLauum`); on a Xeon
W-2145 they took 0.62 to 1.05 and 0.52 to 0.97 times the time of the
default. Below the sizes of the heads, the real dot products, `asum` and
`axpy_dot!` of unit-stride operands from `W` elements and of lengths that
are not multiples of `W` add the elements after the last full vector as one
vector with the other lanes zero (`Masked`) in place of a serial tail (0.44
to 0.97 times the time), and `asum` takes `FAST_ASUM_WIDE_U` (4)
accumulators from `FAST_ASUM_WIDE_BYTES` (4 KiB) (0.80 to 0.92 times). The
complex dot products of unit-stride operands from `FAST_INTERLEAVED_MIN` (7)
elements accumulate the products of the interleaved components, one fused
multiply-add per product in place of two (`Interleaved`, 0.35 to 0.97 times
the time of the default up to 256 KiB). `gemm!` of a BLAS type with
`op(A)` transposed, `op(B) = B`, an inner dimension of at least
`GEMM_DOTS_INNER` (256), at most `gemm_dots_max` (32 by default) rows and columns of
`C` and an `A` of at most `GEMM_DOTS_BYTES` (512 KiB) computes each element
as an inner product of `Vectorized` (0.21 to 0.36 times the time of the
default on held-out shapes), and so does `gemm!` with `op(A) = A` and
`op(B) = B` for one row of `C` whose row of `A` has unit stride (0.07 to
0.32 times); `syrk!`, `herk!` and `gemmt!` with `op(A)` transposed
and these shapes compute the elements of their triangle so, Float64 of more
than 4 rows from `RANK_K_DOTS_FLOAT64` (512) steps (0.08 to 0.97 times).
`geqrf!` from `QR_PEEL_ROWS` (512) rows takes
the heads of `Peeled` in the reflector products of its unblocked panel
(0.85 to 0.98 times the time). `hegst!` and `sygst!` of one BLAS element
type from order `HEGST_FAST_ORDER` (96) take the blocked reduction
`Blocked(HEGST_FAST_BLOCK, d, d)` (64) with the tiles `d` of the policy
(0.68 to 0.94 times the time of the default at orders 96 and 128).
```

## `src/checks.jl:1`

```text
A check whose outcome is known only at run time builds its error in a
separate `@noinline` function (`throw_*`). An error message built in the
caller makes every call set up a GC frame for it, which in the precompiled
package cost 3 to 7 ns per call of a level 1 kernel on Skylake-AVX512, more
than `copy!` of 32 elements takes.
```

## `src/checks.jl:124`

```text
The length of `x` as an `Int`. A range of `Int128` or `UInt64` values reports
its length in its own type; the kernels count in `Int`. An entry point
computes each length once and passes it to the kernel. The length of a view
with a step range is the difference of the ends at step one. At other steps
it is the quotient of that difference by the step in `Float64`, which is
exact for differences below 2^52, in place of the integer division of
`length`, which takes about 10 ns per operand on x86.
```

## `src/fast.jl:450`

```text
The rows from which `geqrf!` with `Fast` takes the heads of `Peeled` in the
reflector products of its unblocked QR, alone or as the panel of the
blocked one: the rows below the diagonal start one row lower at each step,
so that their offset within a cache line changes from column to column. The
products of the parts of at least `PEEL_GEMV_VECTORS` vectors of a matrix
whose columns all start at one offset take the rows up to the next multiple
of 64 bytes first. On a Xeon W-2145 with AVX-512 code the factorization took
0.85 to 0.98 times the time of the default from 512 rows, and 1.00 to 1.04
times at 64 to 256 rows, where few products take a head.
```

## `src/fast.jl:526`

```text
Whether a real left TRMM of order m with n columns and op(A) transposed,
lower triangular or not, packs. On a Xeon W-2145 with AVX-512 code, at
orders 64 to 256, the packed product took 0.72 to 0.94 times the time of
the tiles (`fast_trmm_tiles`) for Float64 with an upper op(A) from 16
columns and a lower one from 32, and 0.4 to 0.8 for Float32; with 4 to 12
columns it took up to 2.4 times as long. The query packs for the rule of an
upper op(A), which includes the other.
```

## `src/fast.jl:537`

```text
The orders of `A` up to which the real left `trmm!` with `op(A)` transposed
and [`Fast`](@ref) takes the register tiles of the default `gemm!` in place
of the inner products in lanes, when it does not pack: up to `upper` for an
upper triangular `op(A)` and up to `lower` for a lower triangular one with at
least `lower_columns` columns. The tiles give the bits of the reference
order. On a Xeon W-2145 with AVX-512 code they took 0.43 to 0.95 times the
time of the inner products for an upper `op(A)` at orders 16 to 256 with 4
to 128 columns, and 0.60 to 0.98 for a lower one up to order 192 with 12 or
more columns, where with 4 or 8 columns from order 128 and from order 256
they took up to 1.4 times as long.
```

## `src/fast_congruence.jl:44`

```text
The columns of C, or its rows for `trans = 'N'`, per panel of the Fast
composition, in place of `CONGRUENCE_PANEL`. `symm!` and `hemm!` pack A
once per panel: on a Xeon W-2145, panels of 1024 took 0.82 to 1.03 of the
time of panels of 256 for real types and 0.92 to 1.06 for complex types from
n = 1024 to 2048, the larger ratios for m below n/4.
```

## `src/fast_congruence.jl:55`

```text
The largest orders of the scalar loops of the small routes. On a Xeon
W-2145, the loops took 0.6 times the time of `gemm3!` at order 2 and up to
1.1 times at order 3, where the tiles take less.
```

## `src/fast_congruence.jl:60`

```text
The largest order of C and the least order of A of the column form of a
real type (`src/level3/congruence_tiles.jl`). On a Xeon W-2145, for C of
order 1 to 3, it took 0.48 to 1.03 times the time of the tiles for A of
order 16 to 64 and up to 2.7 times for A of order 4 to 15
(`bench/congruence_small_routes.jl`): its vectors hold rows of A, of
which a small A has few.
```

## `src/fast_congruence.jl:69`

```text
The orders from which a complex type takes the composition in place of the
tiles: `(a, b, c, d)` for C of order `n >= a` and A of order `m >= b`, or
`n >= c` and `m >= d`. The packed products of the composition split the
complex operands into their parts once, where the tiles split them at each
step, and C of odd order leaves a part of a vector in each column of the
tiles. On a Xeon W-2145, over orders m of A from 8 to 64 and n of C from 16
to 64 (`bench/congruence_small_routes.jl`), the route of these rules took at
most 1.05 times the time of the faster of the two at all but 14 of 864
shapes and at most 1.10 times at all of them.
```

## `src/fast_congruence.jl:87`

```text
The orders from which `Fast` with a profile takes the composition with the
profile's tile in place of the tiles of the small routes, whose bits it then
gives instead of those of `Fast()`. A measured profile runs the packed
products of the composition faster than the default tile does, most for
complex types, where the tiles also leave a part of a vector in each column
for C of an order that is not a multiple of 8. On a Xeon W-2145
(`bench/congruence_small_routes.jl` with `profile`), over orders m of A
from 8 to 64 and n of C from 4 to 64, with the profile measured there, the
composition took 0.45 to 1.07 times the time of the tiles at the selected
complex shapes, and 1.14 at one, and the tiles at most 1.15 times that of
the composition at the others; for Float64 the composition took 0.77 to
0.99 times at the selected shapes and the tiles at most 1.06 times at the
others, and for Float32 the tiles took less at every shape.
```

## `src/fast_congruence.jl:116`

```text
The route of a Fast congruence of a BLAS type `T` with `A` of order `m` and
`C` of order `n`, `left` for `trans = 'T'` or `'C'`. Up to
`CONGRUENCE_FAST_ORDER`, the routes skip the entry checks of the composed
kernels:
- `:direct`, both orders at most `CONGRUENCE_DIRECT_ORDER`: the loops of
  the reference kernels of the composition, one element at a time, on the
  triangle of A.
- `:columns`, for a real type with C of order at most
  `CONGRUENCE_COLUMN_ORDER` and A of order at least
  `CONGRUENCE_COLUMN_LEAST_ORDER`: the column form of the tiles, with their
  bits.
- `:tiled`, the other orders, except those of a complex type that
  `congruence_complex_composition` selects: the tiles of
  `src/level3/congruence_tiles.jl`, with the operations of `gemm3!` with
  the order `'L'`, `(op(U)*A)*U` or `(U*A)*op(U)`, on the dense matrix of
  A, which they read from its triangle, and only the triangle of C.
With `profiled`, for `Fast` with a profile, the orders that
`congruence_profile_composition` selects also take `:composition`.
Larger orders take `:composition`, in panels of `FAST_CONGRUENCE_PANEL`, or
for a tall basis `:split`, the split form of `Split` with the default of
`gemm!`, whose bits it has. The split form costs `m²n + 2mn²` flops against
`2m²n + mn²`, but its `trmm!` takes longer per flop than `symm!`, more so
for `U` on the left and a real type. The thresholds come from Float32,
Float64, ComplexF32 and ComplexF64 on a Xeon W-2145 with AVX-512 code
(`bench/congruence_routes.jl`) and are the same on every machine.
```

## `src/fast_congruence.jl:314`

```text
At most half a vector of rows: tiles of half the width. On a
Xeon W-2145, ComplexF32 products Y of 4 × 32 and 4 × 64 took 0.7
times as long and ComplexF64 of 2 × 32 0.64 times; real types
gained less than 0.1 or lost.
```

## `src/fast_congruence.jl:526`

```text
The orders from which `hegst!` and `sygst!` with `Fast`, of arrays of one
BLAS element type, take the blocked reduction of LAPACK,
`Blocked(HEGST_FAST_BLOCK, d, d)` with `d` the tiles of the policy
(`fast_tiles`), in place of the composition of two solves or products on
the full matrix, which does twice its multiplications. On a Xeon W-2145 the
blocked reduction took, at order 96, 0.79 to 0.91 times as long as the
composition for Float64 (0.68 to 0.84 with the tiles of the `:avx512`
profile), 0.84 to 0.86 for ComplexF64, 0.72 to 0.81 for Float32 and 0.87 to
0.94 for ComplexF32, at order 128 0.68 to 0.91, and 0.29 to 0.55 times at
order 1024 (`hegst!`); at order 80 it took 0.82 to 1.04 times as long, and
from order 64 the blocks are the composition itself. The bits are those of
the blocked reduction, whose depth the Fast queries include.
```

## `src/fast_level1.jl:6`

```text
Each accumulator takes at most `k = ⌈n/(U W)⌉` vectors, so the depth is that
of `Vectorized{W,U}` without its tail term, `W` or `2W - 1`, and no larger.
A masked lane of every operand is zero, so no product of an infinite element
with zero enters, and `axpy_dot!` zeroes the masked lanes of the updated `y`
before they enter and stores only the lanes of its elements. A serial tail
of up to `W - 1` dependent operations bounds the speed of short calls: on a
Xeon W-2145 with AVX-512 code, the masked tail took 0.57 to 0.70 (Float32)
and 0.83 to 0.94 (Float64) of the time of the default for the real dot
products of 31 or 15 to 255 elements, 0.46 to 0.97 for `asum` and 0.44 to
0.95 for `axpy_dot!`.
```

## `src/fast_level1.jl:340`

```text
The length of a unit-stride `x` from which the complex dot products of
`Fast` take `Interleaved`. Shorter calls take the default: on a Xeon W-2145
with AVX-512 code its serial loop took 0.8 to 1.0 times the time of
`Interleaved` at 3 to 6 elements of ComplexF32, and `Interleaved` took 0.56
to 0.92 of the time of the default from 7 elements, and 1.05 times at 8 and
9 elements of ComplexF64, which the default takes as one vector and a tail
of one.
```

## `src/fast_level1.jl:354`

```text
The accumulator pairs of the complex dot products of `Fast` (`Interleaved`),
on vectors of 64 bytes: 8 elements of ComplexF32 and 4 of ComplexF64. Two
pairs and the two operands of an iteration take 384 bytes, the budget of the
rule of `dot`. On a Xeon W-2145, four pairs took 0.85 to 0.95 of the time
of two in L1 with AVX-512 code and 1.05 to 1.3 times with AVX2 code, and
the same time in L2.
```

## `src/fast_level1.jl:368`

```text
The size of a unit-stride operand from which `asum` with `Fast` takes
`FAST_ASUM_WIDE_U` accumulators (`Masked`) in place of the three of the
default, up to `PEEL_ASUM_BYTES`, from which it takes the head of `Peeled`
with the accumulators of the default. In L1 the chains of additions of
three accumulators bound the speed: on a Xeon W-2145 with AVX-512 code four
took 0.80 to 0.92 of the time from 4 to 16 KiB, and six or eight no less
than four; at 1 and 2 KiB four took up to 1.09 times the time.
```

## `src/fast_level2.jl:43`

```text
The orders below which `trmv!` and `trsv!` with `op(A)` transposed and `Fast`
take vectors of 8 lanes for the types whose default has 16 (Float32 and
ComplexF32): the inner products and the reductions of a column then cost
half the lanes. On a Xeon W-2145 with AVX-512 code `trmv!` took 0.60 to 0.99
times the time of the default below order 256 and 0.96 to 1.19 times from
it, and `trsv!` took 0.67 to 0.95 times up to order 64 and, by blocks
(`BlockedTrsv`), 0.85 to 0.97 times the time of blocks of 16 lanes at
orders 96 and 127, and up to 1.09 times from order 160 for ComplexF32. The
types with 8 lanes took up to 2.2 times as long with 4.
```

## `src/fast_level2.jl:194`

```text
The batch columns and the columns of `op(A)` from which `gemv_batch!` with
`Fast` computes the batch as one `gemm!`, for an `op(A)` of `m × n` with
`n <= 2m` and `m <= 2n`, and `m >= alg.gemv_batch_rows`: for a real BLAS
type with every `trans`, and for ComplexF32 with `'T'` or `'C'`; with
`'N'` while a column of the output takes fewer than
`GEMV_BATCH_GEMM_N_BYTES` bytes (63 rows of Float32, 31 of Float64), and
with `'T'` or `'C'` for at most `GEMV_BATCH_GEMM_INNER` columns of `op(A)`,
or for an `op(A)` of at least `GEMV_BATCH_GEMM_BYTES` bytes (1 MiB for the
real types, 1.5 MiB for ComplexF32) with every `trans`.
The default batch takes its columns in pairs that share the loads of `A`
(`gemv_pair_kernel!`). On a Xeon W-2145 with AVX-512 code, at 4 and 16
batch columns and 468 near-square `op(A)` from 16 to 192 inside these
bounds, the product took 0.26 to 1.19 times the time of that batch
(geometric mean 0.60; above 1.0 only for Float32 `'T'` with 4 columns and
48 or 64 columns of `op(A)`). Outside them it took 0.66 to 1.57 times
(geometric mean 1.01), most for rows of `'N'` that are a multiple of four
vectors and from 112 columns of `op(A)` with `'T'` and `'C'`; these shapes
keep the batch up to `GEMV_BATCH_GEMM_BYTES`. At 4 and 16 batch columns
and square `op(A)` of orders 192 to 1024, with β of 0 and 0.5, the product
took 0.19 to 1.08 times the time of the batch from 1 MiB for the real
types (most in 0.2 to 0.7, the batch then reading `A` once per pair of
columns or per column) and 0.70 to 0.95 times from 1.5 MiB for
ComplexF32 with `'T'`, which took up to 1.38 times at 1 MiB; between
512 KiB and 1 MiB it took 0.68 to 1.53 times.
ComplexF64, and the complex types with `'N'`, took up to 2.7 times as long
at order 128, and other shapes up to 1.7 times as long (`op(A)` of
300 × 8, 8 × 300, 40 × 160, 50 × 1000 and 3 × 3); they keep the batch.
So does a non-finite α: the product adds α times the
sum of each block of the inner dimension, and an infinite α would turn a
zero block sum into NaN where the batch gives an infinity. The accuracy
queries of `gemv!` with `Fast` cover the bound of the product.
```

## `src/fast_level3.jl:18`

```text
The shapes for which `gemm!` with `Fast` computes each element of `C` as an
inner product of `Vectorized` (`default_gemv(T)`): a BLAS type, `op(A)`
transposed or conjugated and `op(B) = B`, whose rows and columns are both
contiguous in memory, an inner dimension `k` of at least
`GEMM_DOTS_INNER`, at most `alg.gemm_dots_max` rows and columns of `C`
(`GEMM_DOTS_OUTPUT` by default), and
an `A` of at most `GEMM_DOTS_BYTES`. Each element then runs `W` chains of
fused multiply-adds where a register tile runs one. On a Xeon W-2145 with
AVX-512 code this took 0.18 to 0.37 times the time of the default
(geometric means by type and inner dimension from 256) on the shapes of the
rule, and 0.21 to 0.36 with a worst case of 1.04 on 177 held-out shapes.
Shorter inner dimensions lost up to 1.43 times from 64 outputs, an `A` of 1
MiB up to 1.6 times, and other flags up to 10 times, where the strided
loads of a row of `op(A)` or a column of `op(B)` bound the speed.

With `op(A) = A` and `op(B) = B`, the same rule applies to one row of `C`
when the elements of the row of `A` have unit stride, as in a `1 × k`
`Matrix`: there the tile of the default runs one chain per element over a
masked vector of rows. On the Xeon, products of 1 row and 1 to 32 columns
took 0.07 to 0.32 times the time of the default (inner dimensions from
256). Rows of `A` with another stride keep the default: 2 rows took 0.26 to
0.9 times the time where complex or of at most 8 columns, but their kernels
for the strided rows added 7.6 MB to the package image, and 2 real rows of
16 or more columns took up to 1.1 times as long and 3 rows up to 2.1 times.
```

## `src/fast_level3.jl:191`

```text
The rows of a block of `trsm!` from the left with `Fast`, and the order
from which it takes the blocks, for `B` of at least 32 and at most a quarter
of the order columns, with a workspace. Each block is solved by the
selected `trsm!` and subtracted from the rows after it (or before it, for an
upper `op(A)`) by one `gemm!`, which sums the block's terms of each element
before it subtracts them: the order of the sums depends on the block size.
From the right with `op(A)` transposed or conjugated, `B` of at least 32 and
at most a quarter of the order rows takes blocks of as many columns, each
subtracted from the columns after it (before it, for a lower `op(A)`).
A profile takes the same blocks with its tiles: the solves give the bits of
the reference with every tile and the products the bits of the default, so
the bits are those of `Fast()`.
On a Xeon W-2145 with AVX-512 code this took 0.68 to 1.06 times the time of
the solve without blocks (geometric means 0.82 to 0.91 by type) on held-out
shapes of orders 512 to 2048 with the default tiles; with the tiles of a
measured profile it took up to 1.23 times as long, and at orders 256 to 384
and with 16 columns up to 1.8 times in some cases. From the right with
`op(A)` transposed it took 0.35 to 1.00 times the time (geometric means 0.59
to 0.86 by type) on held-out shapes of orders 512 to 2048 with the default
tiles, and up to 1.36 times at single shapes with the tiles of a profile;
with `op(A) = A` it took up to 1.29 times as long and keeps the solve.
```

## `src/fast_peel.jl:5`

```text
On a Xeon W-2145 with AVX-512 code, unaligned loads of operands in L1 and L2
took up to twice the time of aligned ones (`bench/alignment_peeling.jl`,
`bench/results/2026-11-01_xeon_alignment_peeling.md`). Calibrated Float32
Level 1 measurements on an Apple M1 found small costs for individual cases
and gains for fused AXPY_DOT; other types still need stable measurements
(`bench/results/2026-11-03_m1_level1.md`).
```

## `src/fast_peel.jl:85`

```text
The size of a misaligned operand from which `asum` with `Fast` adds a head
(`Peeled`). On a Xeon W-2145 the peeled loads took 0.86 to 0.97 of the time
at 32 KiB, about half from 64 to 256 KiB, and the same time at 16 KiB and
less, where the operand stays in L1.
```

## `src/fast_peel.jl:95`

```text
The size of each misaligned operand, divided by the number `U` of
accumulators, from which `dotc`, `dotu` and `dot` with `Fast` add a head
(`Peeled`), for operands at the same offset within a cache line: 8 KiB for
the four accumulators of a real type and 16 KiB for the two of the complex
types (the complex dot products of `Fast` take `Interleaved`, with its head
from `INTERLEAVED_PEEL_BYTES`). With fewer
accumulators the chains, not the loads, limit the loop of a smaller operand
in L1. On a Xeon W-2145 the peeled loads took 0.62 to 0.82 of the time from
16 KiB for ComplexF64, and for ComplexF32 with two accumulators 0.83 to 0.88
at 16 KiB and 0.62 to 0.73 from 24 KiB, and 0.99 to 1.03 below 16 KiB; with
one accumulator ComplexF32 took 1.02 to 1.05 of the time with a head at 16
KiB.
```

## `src/fast_peel.jl:113`

```text
The rows, in vectors of the kernel, and the size of a matrix from which
`gemv!` with `'T'` or `'C'` and `Fast` adds a head of rows (`Peeled`), for a
matrix whose columns all start at the same offset within a cache line: a
column stride of a multiple of 64 bytes, or one column. The head and the
last vector of each column take two masked steps, which shorter columns and
smaller matrices do not recover: on a Xeon W-2145 they took 1.02 to 1.13 of
the time, and from these sizes 0.44 to 1.0, about half for real types in L1
and L2.
```

## `src/fast_peel.jl:129`

```text
The rows after the last vector of a column from which `gemv!` with `'T'` or
`'C'` and `Fast` takes them as a masked head when the alignment adds no head
(`Peeled`): for columns of `k` rows and `r = k mod W >= GEMV_HEAD_ROWS`, the
rows 1 to r enter as the first vector with the other lanes zero, and the
vectors start at row `r + 1`, so that no row is added serially; columns of
`k < W` rows are then one masked vector, for vectors of 16 lanes only. A
unit-stride matrix of the element type of the call only. On a Xeon W-2145
with AVX-512 code, 32 columns took 0.41 to 0.91 of the time of the default
from r = 4, and 0.92 to 1.25 for r = 1 and 2; columns shorter than 8 lanes
took up to 2.4 times as long, and for 16 lanes 0.34 to 0.85 from 4 rows.
```

## `src/fast_peel.jl:248`

```text
The size of a misaligned operand from which `nrm2` and `sumsq` with `Fast`
add a head (`Peeled`). On a Xeon W-2145 aligned operands took 0.74 to 0.87 of
the time from 32 KiB and 0.91 to 0.98 below, where the classification of the
components, not the loads, limits the loop.
```

## `src/fast_peel.jl:272`

```text
The vectors of the kernel in each misaligned operand from which `axpy_dot!`
with `Fast` adds a head (`Peeled`), for `x`, `y` and `z` at the same offset
within a cache line: 8 KiB for a real type and 16 KiB for a complex one,
whose vectors hold `W` elements of two components. On a Xeon W-2145 the
peeled calls took 0.56 to 0.72 of the time from 8 KiB for real types and
0.69 to 0.87 from 16 KiB for complex types, where at 8 KiB they took the same
time as the default.
```

## `src/flags.jl:160`

```text
The real diagonal of a complex Hermitian update (`herk!`, `her!`): the
kernels compute the real part of a diagonal element with the operations
of the reference kernel and also an imaginary part, which is replaced by
zero. For a strided matrix only the imaginary parts are stored, one at a
time: the loop of loads and stores of whole elements, whose addresses lie
a run-time stride apart, compiles to gathers and scatters with AVX-512,
which cost about 30 cycles each under the microcode of a Xeon W-2145.
The method takes the IEEE types only: the elements of other complex types,
such as `Complex{BigFloat}`, are not stored inline as two real parts.
```

## `src/level1/axpy_dot_vectorized.jl:1`

```text
The default is the default of `dotc` (`default_algorithm(axpy_dot!, ...)`),
so that the default call gives the bits of `axpy!` followed by `dotc` with
their defaults. On a Xeon W-2145 with AVX-512 code, the fused default took
75 to 85 percent of the time of the two calls for real and ComplexF32
vectors from 64 to 10^6 elements, and 80 to 98 percent for ComplexF64; the
loop holds `U` accumulators, three operands and the broadcasts of `α`,
more than the nominal 384 bytes for the real defaults with `U = 4`.
```

## `src/level1/copy_vectorized.jl:90`

```text
Below the threshold the loop of Vectorized, inlined: a call costs 1-4 ns
per copy of a short vector.
```

## `src/level1/copy_vectorized.jl:182`

```text
One element; a non-unit-stride complex element as one store of a vector of
its two components, where the store of a `Complex` takes one per
component: a strided `fill!` of ComplexF64 took 0.52 to 0.68 of the time
on a Xeon W-2145.
```

## `src/level1/dot_vectorized.jl:31`

```text
The defaults: vectors of 64 bytes, four accumulators for a real type, two
for `ComplexF64` and one for `ComplexF32`. The rule: the accumulators and
the operands of one iteration take at most 384 bytes, three quarters of
the 512 bytes of vector registers of both 128-bit NEON and AVX2, leaving
room for temporaries. A real iteration holds 4 accumulators and 2 operands
of 64 bytes; a complex one with one accumulator 2 (real and imaginary
parts) and 4 operands. Two complex accumulators exceed the rule, and
timings decide the exception: for `ComplexF64`, `Vectorized{8,2}` is faster
than one accumulator in L1 and L2 on a Xeon W-2145 with AVX-512 code and on
an Apple M1, and close to it with AVX2 code, with 2 stack accesses in its
loop; for `ComplexF32` two accumulators are slower on the M1, so it keeps
one. On NEON the real default keeps 16 independent hardware
vector chains: two lanes for Float64 and four for Float32. The ComplexF32
default has four chains per part, each updated by two dependent fmas.
```

## `src/level1/nrm2_vectorized.jl:121`

```text
Other unit-stride arrays than `Vector` pass their address: a view
passed to the callees of `vnrm2` that are not inlined gave the loop a
GC frame and spills, 1.3 to 1.5 times the time of a `Vector` up to 128
elements on a Xeon W-2145.
```

## `src/level1/nrm2_vectorized.jl:358`

```text
Whether a vector of x[lo:hi], whole vectors of W elements, has a component
strictly between zero and `t_sml`. Not inlined: inlined into `vnrm2`, it
made the loop of the groups of every vector 4-5% slower on a Xeon W-2145,
although it runs only for groups with a zero or a small component.
```

## `src/level2/gemv/dot.jl:109`

```text
An element of the scalar tail of a column. A strided matrix of a real
floating-point type loads it by an unordered atomic load, as `gather_vec`
does: with plain loads, LLVM's SLP vectorizer combined the loads of the C
columns of a row into one hardware gather, which took about 30 cycles per
row on a Xeon W-2145 with the microcode mitigation of gather data sampling.
The value loaded is the same.
```

## `src/level2/gemv_vectorized.jl:1`

```text
A matrix of `GEMV_COLUMNS_BYTES` and more with `GEMV_COLUMNS_MIN` columns
and more takes the column form instead
when `β == 0` or the call passes a workspace: the accumulators, `y` itself
or the workspace, are zeroed, and groups of `U` columns are added to all
of them in column order, the lanes of each vector by `fma` with the `U`
columns one after the other; at the end `y = fma_axpy(α, acc, scale(β,
y))`, with `-0.0` for `β == 0`. Each element again collects its terms in
the order of the columns from zero and is then stored as by the blocks,
so the bits are the same. The form reads `A` as `U` contiguous streams,
which the hardware prefetches across pages; the blocks read a piece of
`U W` rows per column at the stride of the leading dimension, one page
per column for a large leading dimension, which on a Xeon W-2145 ran at
half the memory bandwidth of the column form for a 4096 × 4096 Float64
matrix and no faster in the caches from `GEMV_COLUMNS_BYTES`. A matrix of
few columns is different: its pieces form as many sequential streams as
columns, which the hardware prefetches, and the column form streams `y`
once per group of `U` columns, half of the traffic of `A` for `U = 4`; a
262144 × 8 Float64 matrix in memory ran at 22.9 GB/s in blocks and 16.5
in columns, and 262144 × 32 at 11.5 and 13.7. With `β != 0` and no
workspace the blocks apply at every size.

The defaults follow the rule of `dot`: the accumulators, the operands and
the broadcasts live in one step of the loop take at most 384 bytes, six
vectors of 64 bytes. A real type takes `U = 4`: the `'N'` form holds 4
accumulators, the vector of `A` of the row vector in hand and one
broadcast, and the `'T'` form 4 accumulators, one vector of `x` and one of
`A`. A complex type holds two vectors per accumulator and per operand, so
`U = 1` fills the rule; `U = 2` is the exception that timings decide: it
is faster than `U = 1` in L1 and L2 on a Xeon W-2145 with AVX-512 code and
on an Apple M1 for both precisions and all three forms, at a small cost on
matrices of 16 rows and fewer. With AVX2 code the `'N'` loop has no stack
access and the `'T'` loop 4 to 6.
```

## `src/level2/symv_fused.jl:41`

```text
The columns that `symv!` and `hemv!` with `Fast` take at once, with the
vectors of the default `gemv!` (src/level2/symv_fused.jl). The number changes
the order of the sums and so the bits of `Fast`. On a Xeon W-2145 with
AVX-512 code, 2 took the least time of 1, 2, 4 and 8 columns, or at most
1.13 times the least, at orders 32 to 1024 for Float64 and Float32, and for
the complex types up to order 256; 4 took 0.92 to 0.95 of its time at 512
and 1024 for the complex types but 1.8 times as long for ComplexF32 at order
32. Vectors of half the default width were slower from order 256.
```

## `src/level2/symv_vectorized.jl:115`

```text
The columns of the stored triangle that the vectorized `symv!` and `hemv!`
take at once, at most 8, and the lanes of the vectors of the columns: the
sums of their own elements run as independent chains, each in its order,
held in the lanes of a vector with the rows read in blocks transposed in
registers, and the columns update the other elements together. A width `W`
of the algorithm above 8 takes 8. Their number changes the speed and not the
bits: on a Xeon W-2145, groups of 8 columns with vectors of 16 lanes, which
read the sums one element at a time, took 4 to 5 times as long for Float32.
```

## `src/level2/symv_vectorized.jl:234`

```text
The largest dense matrix, in bytes, for which the vectorized `symv!` takes
two groups of `SYMV_COLUMNS` columns at once for a real type with
unit-stride columns: the rows that both groups take run in one pass, whose
two chains of sums are independent, so that the latency of one chain does
not bound the pass. The operations of each element and their order are those
of the two groups one after the other, so the bound changes the speed and not
the bits. On a Xeon W-2145 with AVX-512 code the pairs took 0.81 to 0.95
times as long at orders 32 to 512 for Float32 and 0.90 to 0.97 for Float64
up to order 384, and 0.98 to 1.07 times from 2 MiB, where the matrix streams
from the L3 cache.
```

## `src/level2/symv_vectorized.jl:449`

```text
Component k (0 the real part, 1 the imaginary part) of `a[i, j]` by an
unordered atomic load: the elements of a row are a stride apart, and the
compiler combines plain loads of them into a hardware gather, which took
about 30 cycles per vector on a Xeon W-2145.
```

## `src/level2/symv_vectorized.jl:467`

```text
The element `A[i, j]` of a row; for a real unit-stride column address by an
unordered load (`unordered_part`), as the compiler combines the plain loads
of the C elements of a row into a hardware gather. On a Xeon W-2145 that
took Float64 `symv!` 'L' with a workspace of orders 67 to 255 0.87 to 0.97
times its time, and Float32 and the upper triangle 0.99 to 1.01; complex
types keep plain loads, which with unordered loads measured 0.96 to 1.05.
```

## `src/level2/symv_vectorized.jl:496`

```text
Without a workspace: blocks of SYMV_ROW_VECTORS vectors of W rows, then
single vectors, then vectors of halving width. Each block sums the
terms of its rows over the columns of the dense matrix in increasing order
from zero, in registers (`symv_block_sums`), and stores its elements as
`finish` does, so every element receives the operations of the column
form. The sums take the conjugation of `hemv!` as a run-time flag and do
not depend on the scalars, so that one method serves every call of an
element type: as a type parameter the conjugation took 0.85 to 0.92 times
as long for the complex types on the Xeon, for twice their code.
```

## `src/level2/symv_vectorized.jl:549`

```text
The orders up to which the default algorithm of `symv!` and `hemv!` for a
BLAS type, with an `A` of unit stride, takes the blocks of rows of
`SYMV_ROW_VECTORS` vectors also when `y` or the workspace can hold the
accumulators of the column form, for the upper and the lower triangle. The
blocks of rows load W elements per vector of the default width, where the
column form takes 8 lanes, and have no fixed work per group of columns;
both forms give the same bits. On a Xeon W-2145 with AVX-512 code, with
`β == 0`, the blocks of rows took 0.34 to 0.98 times the time of the column
form up to these orders (Float32 upper 0.42 to 0.95 up to 320, lower 0.50 to
0.96 up to 192; Float64 upper 0.34 to 0.92 up to 160, lower 0.35 to 0.98 up
to 64; ComplexF32 0.45 to 0.77 up to 448; ComplexF64 0.47 to 0.96 up to
224), and 0.94 to 1.23 times above them up to 512 KiB for the real types
(Float32 lower 1.05 at 255, upper 1.05 at 362; Float64 upper 0.94 to 1.14
from 176, lower 1.01 to 1.23 from 96). With β ≠ 0, ComplexF32 took 0.96 to
1.13 times at orders 512 to 724, and ComplexF64 0.98 to 1.45 times at
orders 256 to 724 except 0.86 to 0.90 at order 362.
```

## `src/level2/symv_vectorized.jl:620`

```text
The blocks before the rows of the block, those of its rows with the
diagonal blocks, and those after them: r - 1 is a multiple of W, and
the loops before and after the rows hold no call, which in the loop of
every block made the Float64 calls of order 128 to 256 on a Xeon W-2145
take up to 1.37 times as long.
```

## `src/level2/symv_vectorized.jl:679`

```text
The diagonal block of the vector of rows from rv: column c of the dense
block is column c of the stored triangle in the lanes on its side of the
diagonal and row c, conjugated for `hemv!`, in the others, and the diagonal
of `hemv!` is its real part with a zero imaginary part. The columns are
loaded as vectors of their stored lanes, the others zero
(`stored_lanes_load`), and transposed in registers.
Not inlined: the block of each vector is taken once per call, and its code
in the loop of the blocks, inlined for each vector, made the Float64 calls
of order 128 to 256 on a Xeon W-2145 take up to 1.24 times as long.
```

## `src/level2/symv_vectorized.jl:700`

```text
Rows r, ..., r + W - 1 of column i with only the lanes lo to hi loaded,
by a masked load, and the others zero, so that no element of the other
triangle is read. The lane indices have the width of the elements. On a
Xeon W-2145, against full loads of the diagonal blocks, which read the
other triangle, the default calls of order 3 to 255 took 0.99 to 1.11
times the time for Float32 (mean 1.05), 0.91 to 1.16 for Float64 (mean
1.01) and 0.96 to 1.07 for the complex types; masks computed at run time
from 64-bit lane indices took up to 1.44.
```

## `src/level2/syr_vectorized.jl:74`

```text
With a workspace, a strided vector operand of the element type of a
unit-stride A is copied into it once (`workspace_vector`) and the columns
load the copy with unit stride, with the bits of the call without one;
otherwise each column loads the strided elements of its rows again, which
on a Xeon W-2145 made Float32 `syr!` of order 127 to 176 take 3.5 times
its unit-stride time. The copy reads a strided operand by atomic loads and
the columns read a unit-stride one by address, which need aligned
components: a call with a vector whose components are not aligned takes the
layout kernel, which reads that vector by indexing.
```

## `src/level2/trsv.jl:301`

```text
TRSV is an explicit exception to the nominal register-budget heuristic:
reducing column grouping slows the untransposed solves on an Apple M1.
Narrower transposed tiles remain an explicit tuning option, not a portable
default.
```

## `src/level2/trsv_blocked.jl:34`

```text
The unknowns of a block of `trsv!` with `op(A)` transposed and `Fast`, and
the order up to which such calls take the default (src/level2/trsv_blocked.jl).
The block size changes the order of the sums and so the bits of `Fast`. On a
Xeon W-2145 with AVX-512 code, blocks of 32 took 0.64 to 1.02 times the time
of the default at orders 256 to 1024 for every BLAS type and both triangles,
blocks of 64 and 128 took 0.98 to 1.16 times the time of blocks of 32 there,
and at order 64 the blocked solve took 0.93 to 1.07 times the time of the
default.
```

## `src/level2/trsv_vectorized.jl:103`

```text
With a workspace, the column forms of both kernels and the inner products
of `trmv!` run on a copy of a strided `x` of the element type of a
unit-stride `A` in it, at a 64-byte boundary, which is copied back once.
The loops load `x` by its own layout with the same operations, so the bits
are those of the call without a workspace; the column forms otherwise load
and store the strided elements of each vector once per group of `U`
columns, which on a Xeon W-2145 made Float32 and ComplexF32 calls of order
127 to 512 take 3 to 4.4 times their unit-stride time. `trsv!` with `op(A)`
transposed reads each element of `x` once per block and is not copied.
Below order `TRIANGULAR_COPY_ORDER` the two copies cost more than they
save: calls of orders 4 to 16 took up to 1.2 times as long with the copy,
and calls of order 24 and 32 took 0.80 to 1.07 times as long.
```

## `src/level2/trsv_vectorized.jl:181`

```text
Whether the column forms take groups of `STRIDED_GROUP_COLUMNS` columns in
place of U: a strided `x` is loaded and stored element by element once per
group, and the terms of each element keep their order for every group size,
so the bits do not depend on it. On a Xeon W-2145 without a workspace and
with `x` of stride 2, groups of 8 took 0.57 to 0.93 times the time of the
default groups for orders 40 to 64 and 0.38 to 0.90 for 127 to 256, except
Float32 `trsv!` at 40 and 48 (0.99 to 1.03), and 1.04 to 1.26 times at order
31 and below.
```

## `src/level2/trsv_vectorized.jl:265`

```text
The column form of trmv! for op(A) = A: groups of C columns, increasing for
an upper and decreasing for a lower triangle, then single columns. At
`TRMV_OVERLAP_LANES` lanes or more, W ÷ 2 or more elements of a group after
its last full vector take one overlapping vector (`columns_update!`) in
place of one element at a time. On a Xeon W-2145 that took Float32 and
ComplexF32 calls of orders 32 to 256 0.79 to 0.98 times their time, where
the overlap of any remainder took up to 1.16 times at order 24 and up to
1.46 at 40 for ComplexF32; at 8 lanes, Float64 and ComplexF64 took 0.92 to
1.13 times with any remainder.
```

## `src/precompile/workloads.jl:210`

```text
A bounded set of explicit choices measured by the M1 harness.
Parameters are caller inputs on every target; no target is queried.
```

## `src/reference/gemm.jl:51`

```text
Machine integers with `op(A) = A`: the columns of C take `β C` and then the
columns of A scaled by `α op(B)[p, j]` in increasing `p`, each term the
product and then the sum, which reads A along its columns (`scale_column!`,
`update_column!`). Wrapping arithmetic is exact modulo 2^n, so `Reference`
gives the bits of the order above; `Checked` and `Saturating` overflow and
saturate in this order. On a Xeon W-2145 `Reference` takes a tenth of the
time of the order above at orders 64 to 512, as long as the generic `mul!`
of LinearAlgebra.
```

## `src/simd/loops.jl:71`

```text
Run the loop of an elementwise kernel, `loop!(alg, layout, args..., n, h)`, with
the head `h` of its output `out` (`align_head`) if `head` is `Val(true)` and
`h = 0` if it is `Val(false)`. An output of `max_bytes` bytes or more takes no
head (`align_head`). Callers use `takes_head` to select the head
path and otherwise invoke their loop directly. Inlining the head path
into short calls that use no head costs about 1 ns; selection adds a
comparison of the output size.
```

## `src/simd/loops.jl:141`

```text
The size from which the elementwise Level 1 kernels (`copy!`, `swap!`,
`fill!`, `scal!`, `axpy!`, `axpby!`, `rot!`) align the stores of their output
(`takes_head`, `aligned_loop`). Julia allocates arrays of about 2 KiB and
more at multiples of 64 bytes, so the head applies to views and matrix
columns that start inside a cache line. On a Xeon W-2145 with AVX-512 code, the
head took misaligned outputs of 2 to 4 KiB 0.56 to 0.88 times the time
without it; at 0.5 and 1 KiB `copy!` and `axpy!` took up to 1.4 times the
time with it. The results do not change.
```

## `src/simd/realigned.jl:34`

```text
The size of an operand from which the real `dot` on misaligned unit-stride
operands loads its vectors realigned (`Realigned`). Below it the realigned
loads were slower on a Xeon W-2145 in L1 and on an Apple M1 at 32 KiB; from
it on, the operands fill the L2 of the Xeon and the loads that cross cache
lines limit its speed, while the M1 loses nothing. The choice changes only
the speed.
```

## `src/tuning.jl:6`

```text
- `:avx2`, 16 registers of 32 bytes (x86-64 with AVX2 and without AVX-512);
- `:avx512`, 32 registers of 64 bytes (x86-64 with AVX-512);
- `:neon`, 32 registers of 16 bytes (AArch64 with NEON, such as Apple M1).

The x86 tiles were chosen by timing packed and complete products on a Xeon
W-2145 with AVX2 and AVX-512 code, and the NEON tiles on an Apple M1; NEON
uses 1x6 for complex GEMM, faster there than 2x4 in both precisions. The
32-byte 2x4 complex tile uses 512 bytes of accumulators alone, exceeding the
nominal budget before inputs. Register accounting is a heuristic; measured
complete products determine preference. These tables do not establish
optimality across shapes or CPUs; re-measure with `measure_gemm_profile` and
the harness before changing them.
```

## `src/tuning.jl:36`

```text
The bytes of each row of `A` in a block of steps of the unpacked algorithm of
`gemm!`, `syrk!` and `herk!`, of the default (`:default`) and of the
profiles of each register file of [`GEMM_TILES`](@ref), for each BLAS type:
the tile reads the rows of `A`
(`transpose(A)*B` and the transposed `syrk!` and `herk!`) in blocks of `KB`
steps, these bytes divided by the size of an element, at least 1 and at most
`W` ([`Unpacked`](@ref)`{W,R,NR,KU,KB}`); 0 reads one element per lane and
step. A block takes registers besides the accumulators of the tile; a load
of one element per lane can require separate loads and lane insertion
instructions; the cost depends on the target and element type. The table uses 32-byte Float64 blocks for the portable default,
16-byte blocks for AVX2, and 64-byte settings for AVX-512. NEON uses scalar
Float64 row loads and 16-byte Float32 blocks. Complex scalar fallbacks apply
regardless of the requested block when the tile does not support block loads.
Profiles give ComplexF64 the default's block setting, clamped to their vector
width, so equivalent settings share one algorithm type. ComplexF32 keeps its
requested setting because narrower edge tiles can use block loads. The
settings come from sweeps of every block size on a Xeon W-2145 and an Apple
M1.
```

## `src/tuning.jl:65`

```text
The register tiles of the unpacked algorithm of `trsm!` on the left side in
the profiles ([`GemmProfile`](@ref)), for each register file of
[`GEMM_TILES`](@ref), as its entries `(vector bytes, R, NR, KU)`. The solve
of a tile on the left runs one chain through the rows of each vector, with
one chain per 32 bytes of the columns of a row, so it favors one vector of
rows and many columns. Profiles use their GEMM tile for packed updates.
Right-side solves also use that tile, except that complex profiles with NEON
thresholds, named or measured, use 2x4. The portable default instead uses a
separate 2x3 right tile, faster for most shapes with AVX-512 code. For real
right solves, the 1x6 tile of the `:avx2` and `:neon` profiles is faster than
2x3 with AVX2 code on a Xeon W-2145 and on an Apple M1.

`:avx2` and `:neon` use the portable left tile; `:avx512` uses 16 columns
for real types and 8 for complex types, faster for left solves with AVX-512
code. These are explicit profile settings, not CPU detection. With AVX-512
code the row solve of these tiles spills registers and their update loops do
not; on a Xeon W-2145, tiles of 6, 8 or 12 columns took 0.98 to 1.74 times
as long at orders 16 to 512 with 64 columns, so the spills cost less than
the columns they serve.
```

## `src/tuning.jl:92`

```text
The portable and AVX-512 entries come from timings of shape, column stride
and alignment on a Xeon W-2145. AVX2 and NEON use the portable entries;
their TRSM thresholds are not independently tuned. On the left, below the
order `kc` packing pays for a real type with `op(A)` transposed, from 64
columns of Float32 and 128 of Float64 with the default tiles and from 96
to 256 rows and 128 to 256 columns with those of the AVX-512 profile, and
for ComplexF64 with `op(A) = A` from order 256 with the tiles of the
profile, and for ComplexF32 with `op(A)` transposed from 64 rows and 128
columns with the tiles of the profile, where packed solves took 0.67 to 0.97
times the time of unpacked ones at orders 64 to 256 and 128 to 256 columns;
other packed complex solves with `op(A)` transposed took up to 3.5 times as
long as unpacked ones up to order 256 with the tiles of the profile,
ComplexF64 up to 1.16 times with 128 columns at order 256, and gained at
most a twentieth with the default ones, and the
solves that these entries leave unpacked took 0.68 to 0.99 times as long
unpacked as packed. The
thresholds `large` set the solves of larger orders that pack: with `op(A) = A`, at orders 320 to 2048 and 5 to
192 columns, packing paid for Float32 from order 512 and about `18 × 10^6`
multiply-adds with either tile, and for Float64 from order 448 with the
default tile and 384 with that of the AVX-512 profile. The packed complex
tiles of the AVX-512 profile run at about twice the rate of the default ones:
with them packing paid from order 384 for ComplexF64 and 448 for ComplexF32
with 12 or more columns, and with the default tiles it gains at most about a
quarter, with 24 or more columns. Packed left solves of 5 to 12 columns
took up to 2.9 times as long as unpacked ones, which take the column form
of `trsv!` for `op(A) = A` from the orders of [`TRSM_COLUMN_ORDERS`](@ref). The size, stride-span, alignment and order
conditions are alternatives, as defined by `TrsmThreshold`. Above the packed
algorithm's `kc`, `BySize` also packs right-side solves of enough elements
(`TRSM_RIGHT_ORDER_ELEMENTS`).
```

## `src/tuning.jl:213`

```text
The portable and AVX-512 entries come from shape sweeps on a Xeon W-2145
that compare the packed driver with the blocked unpacked one, with the row
blocks of each profile; AVX2 shares the portable thresholds. The NEON entries
come from a shape sweep on an Apple M1 with its profile row blocks, and the
NEON Float32 transposed rank-k cutoff from held-out shapes with deeper
reductions.
```

## `src/tuning.jl:378`

```text
The default TRSM uses the portable GEMM tile on the left and two vectors
by three columns on the right. Right solves advance by columns; independent
vectors of rows provide concurrent arithmetic chains within each column.
The packed complex solves take one vector of 64 bytes for the same rows
(`TRSM_RIGHT_WIDE_ORDER`): on a Xeon W-2145 they took 0.57 to 0.96 times
the time with AVX-512 code for B of 256 to 512 rows and 48 to 128 columns,
and 0.98 to 1.04 times with AVX2 code.
```

## `src/tuning.jl:400`

```text
The bytes of the packed block of op(A) that sets `mc`, a portable table
choice: with `kc = 256`, the speed of Float64 products varies little over
`mc` from 96 to 384 rows on a Xeon W-2145.
```

## `src/tuning.jl:495`

```text
The unpacked algorithm of the right side of `trsm!` for a profile with the
thresholds of `file`: the GEMM tile `unpacked`, except 2x4 for complex types
with NEON thresholds, which the M1 right-solve comparison favors for
ComplexF64 over the 1x6 GEMM tile.
```

## `src/workspace.jl:63`

```text
`Base.mul_with_overflow` for `Int128`. Two factors of magnitude at most 2^63
give a product of magnitude at most 2^126, which cannot overflow, so they
take a plain multiplication. The checked multiplication of Base for
`Int128` is a software routine of about 60 ns on a Xeon W-2145, which
dominated the workspace queries of small calls.
```

## `src/reference/nrm2.jl:31`

```text
The moves are checked once per block, not once per component, and a move
scales the selected accumulator or zero (`nrm2_move`). The compiler may
evaluate a rare branch for every component and select the result; scaling
an unselected small `a_med` by `s_big²` would give a subnormal product, which
x86 processors handle in microcode, about a hundred cycles.
```
