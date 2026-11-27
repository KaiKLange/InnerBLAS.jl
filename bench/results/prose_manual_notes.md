# Manual prose context

The original sections were extracted on 2026-11-07 from revision `d47da93492511af08ebc5c29e70324b5174364c6` while separating
current documentation from measurement history. These excerpts retain the
original observations and their limitations. Later additions name their sources. They are not current performance
guarantees or the source of truth for selection rules. No measurements were
run for this edit. Where an excerpt provides no raw record or tested revision,
that provenance remains unavailable. Current policy is in the
[Fast reference](../../doc/src/fast_policy.md); dated reports are indexed in
the [harness](README.md).

## Factorization profile observations

Source: `doc/src/guide.md` at the revision above.

On a Xeon W-2145 with AVX-512 code, `potrf!` took 0.75–0.9 of the time of
the default call for real types and 0.54–0.69 for complex types at orders
256 and 1024, and `getrf!` at order 512 took 0.92 of it for Float64 and
0.67 for ComplexF64. `Blocked(DEFAULT_FACTORIZATION_NB, Tuned(), Tuned())`
and `Fast(Tuned())` select the same algorithms but resolve the profile at
each call and can allocate.

## Workload-specific Fast thresholds

Source: `doc/src/guide.md` at the revision above.

For the measured M1 cases, a minimum of 65
batch output rows avoids the Float32 transposed regressions near order 64;
an output maximum of 16 for ComplexF32 or 31 for Float64 avoids the measured
larger-output GEMM regressions while retaining the smaller-output gains.
Measure neighboring shapes, layouts and caller counts before using these
values for another workload. The workspace and accuracy queries take the
same policy as execution.


## Tuned dispatch and application images

Source: `doc/src/compilation.md` at the revision above.

A setup measurement can allocate and compile many candidates. `Fast()` does
not perform that measurement. `Tuned()` is the convenience entry that measures
lazily and caches a profile per process; passing it inside a small-call loop
can also incur dynamic dispatch and boxing. On a Xeon W-2145, an order-8
`gemm!` took 92 ns with `Tuned()` and 52 ns with the concrete
`tuned_profile(Float64).bysize`, and allocated 32 bytes; reading the cached
profile took 4 ns of the difference, the dynamic call of the kernel with the
boxed algorithm about 20 ns, and mostly the boxes of the scalar arguments the
rest. `trsm!` at order 16 took 35 to 42 ns longer and allocated 16 bytes.
Removing that cost needs the algorithm's type at compile time, which only the
caller has. Explicitly resolve its concrete algorithm before that loop. Warm
every entry form the worker will use; warming a character-form GEMM does not establish coverage for all wrapper,
view, precision or derivative signatures.

For persistent application-specific coverage, place representative calls in a
local startup package's PrecompileTools workload. Use explicit profiles there;
do not measure a host during precompilation and save its winner into an image
intended for another host. The package image holds no register-file profile,
because one costs more than the rest of the image: on a Xeon W-2145, a
dependent package whose workload calls `gemm!` with a workspace and the
`bysize` algorithm of `gemm_profile(T, :avx512)` for the four BLAS types has
an image of 124 MB and adds 0.11 s to loading, and one that calls `trsm!` with
its `trsm` algorithm 176 MB and 0.07 s, against 434 MB for the package image.
They remove first calls of 16 to 22 s for `gemm!` and 18 to 111 s for `trsm!`
per element type. An application that uses one profile and one or two element
types can take these calls into its own workload at a fraction of that size. A custom application sysimage is another option
when package versions are stable. Ordinary session warmup does not by itself
save newly JIT-compiled code for the next process.


## Precompile coverage observations

Source: `doc/design.md` at the revision above.

`src/precompile.jl` executes the core catalogue in
`src/precompile/workloads.jl` for the four BLAS element types on vectors and
matrices. The same catalogue drives fresh-process reuse tests and bounded Fast
probes. For Float32 and Float64 it also covers right-side NEON-profile TRSM
with normal and transposed flags, and workspace-backed real transposed left
TRMM with `Fast()` and `Fast(trmm_pack_columns=32)`. These explicit parameters
run on every target. Default calls on views, as an inner kernel of threaded
code receives them, are also covered: GEMV and `dotc` on matrix columns,
GEMM with a range of whole columns as `A`, SYRK, POTRF with a workspace and
GETRF with and without one on block views, `Fast()` GEMM on block views, and
the default TRMM with a workspace. On a Xeon W-2145 they add 10.9 MB (3%) to
the image and 0.02 s to loading, and remove first calls of 0.06 to 1.4 s
each. Default GEMM and TRSM on block views reuse the drivers
compiled for matrices. SYR, HER, SYR2, HER2, TRSV and TRMV with a workspace
are covered on vectors and on rows of a matrix, the strided vectors that
they copy into the workspace; the strided entries also hold the paths
without a copy. On the Xeon they add 21.0 MB (5%) to the image and 0.02 s
to loading, and remove first calls of 0.17 to 2.9 s with rows and 0.014 to
0.023 s with vectors; the same calls on rows without a workspace take 0.02
to 0.06 s instead of 0.035 to 2.7 s. Other strided vector types, such as
views by step ranges, compile their own strided paths at the first call;
their workspace forms of the six kernels would add about 16 MB to the
image. Operand preparation is outside the compiled calls;
the other optional profile, precision and composition probes are not part
of the package image. Other profiles and argument types can compile on first use. `bench/budget.jl`
measures package-image size, compilation, loading, and first-call costs in
fresh processes. Native section records use the platform size tool, with
explicit unknown status if it is unavailable or ambiguous. Section sizes can
include zero-fill memory and omit file metadata; they are not file-byte totals
or a direct census of inferred Julia IR. Keep type specialization where it
improves the hot loop, and use run-time flags where specialization only
duplicates code. The transposed GEMM output store and real-scalar column
stores emit fixed indices in generated code to limit inference through nested
tuple closures. It keeps the same arithmetic, row masks and scalar edge
stores. First-call probes must separate compilation of a profile-selecting
caller from compilation of the chosen kernel; use a top-level call or an
explicit inference boundary. Fresh-process tests check reuse of default calls
for all four types, including non-unit and zero scalars, public workspace-size
queries, GEMV with a workspace, rank-k kernels, real dot products on
misaligned vector views and the bounded explicit triangular calls.


## Profile dispatch observations

Source: `doc/design.md` at the revision above.

`tuned_profile(T)` caches one measured profile per element type and process,
using a process-local slot initialized by `Base.OncePerProcess` and a lock
that serializes measurements. Only a successful measurement fills the slot;
failed or interrupted initialization can be retried. Loading the package
performs no measurement. `Tuned()` resolves to the profile's BySize algorithm
for `gemm!`, `symm!`, `hemm!`, `gemmt!`, the rank-k and rank-2k products,
`trmm!`, `sycong!` and `hecong!` (also as the inner algorithm of `Split`), to
its Sided algorithm for `trsm!`, `potrs!` and `getrs!`, and to these
algorithms in the inner roles of `Blocked`. The slot stores both algorithms
already boxed, so repeated calls reuse those boxes. This convenience layer can
still allocate small scalar boxes and dispatch dynamically: on the Xeon
W-2145 `Tuned()` added 35 to 42 ns and 16 to 32 bytes to a call of `gemm!` or
`trsm!`, of which reading the slot took 4 ns. A split over the known profile
types would remove the dynamic call but compile every profile's kernels at the
first call, 16 to 111 s per kernel and element type for the AVX-512 profile.
Allocation-sensitive code resolves and passes the concrete algorithm through a
function barrier outside its loop. Profile kernels may compile on first use;
warm the actual signatures at setup.

`Fast(Tuned())` and `Fast(p)` for a `GemmProfile` `p` of a BLAS element type
carry the profile in the type parameter of `Fast`. `Fast` accepts a profile
whose `bysize` and both sides of whose `trsm` are `BySize` algorithms with `kc
= PROFILE_KC`, the condition for the bits of `Fast()`; the profile of another
element type holds `Reference()`, whose `gemm!` does not block `k`, and a
profile built with another `kc` blocks `k` otherwise, so `Fast` rejects both.
`fast_tiles` replaces the default `BySize` and `Sided` (also inside a default
`Blocked`) by the profile's, and `fast_triangular` the default `Vectorized` of
`trmm!` by its `BySize`, also for the `trmm!` of the split route of the
congruences; the `Vectorized` solve role of the blocked QR stays. For
congruences with both orders at most 64, `congruence_fast_route` with a
profile selects the composition with the profile's tile at the orders of
`congruence_profile_composition`, measured on a Xeon W-2145 with the profile
measured there, and the small routes of `Fast()` at the others. For `Fast()`
both return the default unchanged at compile time, so `Fast()` keeps its
resolution and allocation behavior. `Fast(Tuned())` reads the boxed profile as
`Tuned()` does. Where the selections build a `Blocked` from the profile's
roles or take the `packed` of its `BySize` (the factorizations, the inverses,
`geqrf!`, `trmm!` with a workspace, `sycong!` and `hecong!` and their
queries), each such step on the boxed profile boxes a copy of an algorithm of
up to 1.5 KB, so these calls pass `Fast(tuned_profile(T))` to themselves
behind one function barrier, `with_tuned`. Measured Float64 calls on dense
matrices then allocate at most 160 bytes; views are boxed as well, and
`gemm3!` on four views allocated 290 to 430 bytes per call.
`Fast(tuned_profile(T))` has a concrete type and resolves at compile time
behind a function barrier. The derivative kernels of the Enzyme rules run a
profile policy as `Fast()` with its thresholds, as they run the default for
`Tuned()`.

`bench/fast_tuned.jl` compares `Fast(Tuned())` with `Fast()` and `Tuned()`
([measurements](design_measurements.md#fasttuned)). On the
small congruence routes, which `Fast(Tuned())` keeps, it takes the time of
`Fast()`.

The tables rest on the following measurements, which need repeating after a
change to the kernels they select:

- The x86 tiles, blocks and thresholds come from a Xeon W-2145 with AVX2 and
  AVX-512 code. They do not establish optimality across all AVX2 and AVX-512
  CPUs.
- The NEON tiles, row blocks, and GEMM and rank-k thresholds come from an
  Apple M1, with one caller and dense operands. The NEON profile uses
  one-element Float64 loads and 16-byte Float32 blocks.
- The NEON and AVX2 TRSM thresholds are the portable table, not tuned for
  those register files. Complex profiles with NEON thresholds, named or
  measured, use the 2x4 unpacked right solve because ComplexF64 is slower with
  1x6 there.


## Fast implementation observations

Source: `doc/design.md` at the revision above.

Most native Fast calls use their type-specific default. `asum`, `nrm2`,
`sumsq`, the dot products, `axpy_dot!`, and `gemv!` and `trmv!` with `'T'` or
`'C'`, of one BLAS element type take `Peeled` (`src/fast_peel.jl`) in place of
the default `Vectorized` from fixed sizes (`PEEL_ASUM_BYTES`,
`PEEL_NRM2_BYTES`, `PEEL_DOT_BYTES`, `PEEL_AXPY_DOT_VECTORS`,
`PEEL_GEMV_VECTORS`, `PEEL_GEMV_BYTES`): for a unit-stride operand whose first
element is not at a multiple of 64 bytes, the first vector with the lanes
after the head zero in both operands enters the first accumulator and the
vectors start at the next multiple of 64 bytes. `nrm2` takes the head as its
last partial vector and then moves the lanes as after a block; `axpy_dot!`
updates the head elements one at a time before their vector enters; `gemv!`
also adds the rows after its last vector by the last vector of the column with
the other rows zero, and without a head of the address takes the `k mod W`
rows after the last vector of a unit-stride column of `k` rows as its head
when they number `GEMV_HEAD_ROWS` (4) or more, at any column stride and from
any size, and a column of 4 to 15 rows, with vectors of 16 lanes, as one
masked vector. The column is then the `Vectorized{W,1}` dot of the column
and `x` with `W - r` zeros after row `r`, whose depth the queries of `Fast`
cover. On a Xeon W-2145 these took 0.34 to 0.91 of the time of the default
from 4 rows; 1 and 2 rows, and short columns of 8 lanes, were slower.
`trmv!` gives each part of a column of at least `W` rows
the head of its own address. The dot products and `axpy_dot!` take the head
only for operands at the same offset within a cache line, and `gemv!` and
`trmv!` for a column stride of a multiple of 64 bytes or one column. Which
elements share a lane then depends on the address, so a copy at another offset
can give other bits; below the sizes the Fast methods select the default
itself, or the masked tails of the real reductions described below, and
operands that start at multiples of 64 bytes keep its bits (for
`trmv!`, the parts of the columns, of which those below the diagonal start at
offsets of their own). The depth exceeds that of `Vectorized` by at most two,
within the reference bounds that the Fast queries return at these sizes.
Misaligned loads are slower than aligned ones in L1 and L2 ([x86
measurements](2026-11-01_xeon_alignment_peeling.md),
`bench/alignment_peeling.jl`); the calibrated Float32 Level 1 [M1
study](2026-11-03_m1_level1.md) bounds individual peeling
costs and finds gains for fused AXPY_DOT. `trsv!` takes no head, since its
diagonal blocks keep the reference order of the transposed tiles; `symv!` and
`hemv!` take none, since their aligned operands gained little; and `iamax`
gives the same index in any grouping.

The other Fast selections follow. Each is selected by fixed thresholds on the
element type, flags, layout, shape and workspace; the measurements behind them
are in the
[results](design_measurements.md#14-fast-selections).

- `symv!` and `hemv!` of one BLAS element type with unit-stride `A` and `x`
  take `FusedSymv` (`src/level2/symv_fused.jl`) when `y` or the workspace
  holds the accumulators: groups of `SYMV_FUSED_COLUMNS` columns, each
  vector of rows of the group loaded once for the update of the other
  elements in column order and for one vector accumulator per column of its
  products with `x`, whose lanes `hsum` adds at the end of the column. The
  default instead keeps each column's sum in row order and transposes 8 × 8
  blocks in registers, which caps the lanes at 8 and is shuffle-bound. The
  rows of a group keep the default's operations, and the rows after the
  last full vector take the last `W` rows of the range with the lanes before
  them kept as they are. Every sum starts at `+0.0`, as in the default. The
  depth exceeds the reference by at most `trailing_zeros(W) + 2`: the lane
  chain has at most one rounding per term, then the tree, the rows left
  and, for the lower triangle, the sum before the lanes.
- `trsv!` with `op(A)` transposed takes `BlockedTrsv`
  (`src/level2/trsv_blocked.jl`) for unit-stride `A` and `x` from order
  `TRSV_FAST_ORDER + 1`: blocks of `TRSV_FAST_BLOCK` unknowns, forward from
  the first block for a lower `op(A)` and backward otherwise, each block's
  right-hand side updated by `gemv!` with `op(A)`, `α = -1` and `β = 1`
  over the unknowns solved before it, and the block solved by the default
  kernel. Its depth is that of the inner products of `gemv!` over `n`
  terms, their store, and the reference chain of a block. A blocked
  transposed `trmv!` was not faster than the default with its peeling and
  is not selected.
- `trmv!` and `trsv!` with `op(A)` transposed of Float32 and ComplexF32,
  whose default vectors have 16 lanes, take 8 below the orders of
  `FAST_NARROW_ORDERS` (256 and 128), also for the diagonal blocks and the
  inner products of `BlockedTrsv`: a column's inner product and its
  reduction then cost half the lanes, which at these orders outweighs the
  narrower loads. The Fast queries add the depth of the narrow vectors.
- `gemv_batch!` of at least `GEMV_BATCH_GEMM_COLUMNS` columns of a real BLAS
  type, or of ComplexF32 with `op(A)` transposed, with an `op(A)` of
  `m × n` for `GEMV_BATCH_GEMM_ROWS <= n`, `n <= 2m`, `m <= 2n` and
  `m >= alg.gemv_batch_rows` (0 by default), with `'N'` an output column
  of fewer than `GEMV_BATCH_GEMM_N_BYTES` (256) bytes and with `'T'` and
  `'C'` at most `GEMV_BATCH_GEMM_INNER` (64) columns of `op(A)`, or with
  every `trans` an `op(A)` of at least `GEMV_BATCH_GEMM_BYTES` (1 MiB for
  the real types, 1.5 MiB for ComplexF32), and a finite α, runs as one `gemm!`, packed when the workspace holds the query
  of `gemm!` and unpacked otherwise, with the same bits. The product stores
  the sum of each block of the inner dimension, which adds to the underflow
  weight, and adds α times each block sum, so a non-finite α, which would
  turn a zero block sum into NaN, keeps the batch; the Fast queries of
  `gemv!` take the maximum with those of `gemm!`. The rule comes from
  square orders and was checked on other near-square shapes; short outputs
  with long inner dimensions, tall outputs with short ones and ComplexF64
  were slower as one `gemm!` and keep the batch. The size bounds follow
  the column pairs of the default batch, which share the loads of `A`:
  above them the product was as fast as the batch on average and up to
  1.57 times slower in cache. Beyond `GEMV_BATCH_GEMM_BYTES`, where the
  batch reads `A` from L3 or memory once per pair of columns, the product
  took 0.19 to 1.08 times the time of the batch.
- `trsm!` from the left with `Fast`, one BLAS type, unit-stride operands
  and a workspace solves an order from `TRSM_FAST_ORDER` with 32 to a
  quarter of the order columns by blocks of `TRSM_FAST_BLOCK` rows: the
  selected solve of a block, then one `gemm!` of its terms into the rows
  after it (before it for an upper `op(A)`, whose blocks end at the last
  row), the first block with `α` and the first update with `β = α`, as
  LAPACK's blocked solves take them. From the right with `op(A)` transposed
  or conjugated and 32 to a quarter of the order rows, blocks of
  `TRSM_FAST_BLOCK` columns are solved from the first for an upper `op(A)`
  and from the last for a lower one, each followed by one `gemm!` of its
  terms into the other columns; with `op(A) = A` the blocks were slower
  than the solve and are not selected. Each block before an element's own
  adds the store of a `gemm!` sum, at most `cld(k, TRSM_FAST_BLOCK)`
  roundings (twice for a complex type) beyond the reference depth.
  `Fast(profile)` and `Fast(Tuned())` take the same blocks with the tiles of
  the profile: the solves give the bits of the reference with every tile
  and the products those of the default, so a profile keeps the bits of
  `Fast()`. The tile, not the order of the sums, accounts for most of the
  distance to MKL.
- `gemm!` of a BLAS type with `op(A)` transposed and `op(B) = B`, whose rows
  and columns are both contiguous, an inner dimension of at least
  `GEMM_DOTS_INNER`, at most `alg.gemm_dots_max` rows and columns of `C`
  (`GEMM_DOTS_OUTPUT`, 32, by default) and
  an `A` of at most `GEMM_DOTS_BYTES` takes the explicit `Vectorized`
  algorithm of the type's `gemv!`: each element is one inner product of `W`
  chains where a register tile runs one, which a small output cannot fill.
  Its depth and underflow weight are within those of the Fast queries, the
  maximum of the default and the reference. With `op(A) = A` and `op(B) =
  B` it takes the same route for one row of `C` whose row of `A` has unit
  stride, as in a `1 × k` `Matrix` (0.07 to 0.32 times the time of the
  default), through an entry that builds only the kernel of that row.
  Strided rows of `A` keep the default: 2 rows gained where complex or
  narrow, but their kernels added 7.6 MB to the package image. Other flags,
  shorter inner dimensions and larger `A` were slower and keep the default.
  `syrk!`, `herk!` and `gemmt!` with `op(A)` transposed at these shapes, of
  arrays of one BLAS type with unit-stride columns, compute each element of their triangle by the
  same inner product (`rank_k_dots!`), so they keep the bits of `gemm!` with
  `Fast` on the triangle: groups of `DOTS_ROW_COLUMNS` columns, the rows
  off the diagonal block of a group as one product and each column of the
  block as another. Float64 of more than 4 rows takes them from
  `RANK_K_DOTS_FLOAT64` (512) steps; at 256 steps the tiles of the default
  were up to 1.17 times faster after the row-panel routes of section 11.
- `geqrf!` from `QR_PEEL_ROWS` rows takes `Peeled` as the product role of
  its unblocked QR, alone or as the panel of the blocked one: the reflector
  products of parts of at least `PEEL_GEMV_VECTORS` vectors of a matrix
  whose columns share an offset within a cache line add the rows before the
  next multiple of 64 bytes as a head, as `gemv!` with `'C'` under `Fast`
  does. The rows below the diagonal start one row lower at each step, so
  every offset occurs. The QR depth bound covers any order of the inner
  products. Below `QR_PEEL_ROWS` few products take a head. The panels of
  `potrf!` and `getrf!` take no heads: their sums run along rows, and the
  pivot search of `iamax` is exact.
- `potri!` with `'L'` of Float32 and Float64 and a workspace takes
  `TransposedLauum`: the product of the block row before each diagonal block
  by the block's adjoint is `trmm!('L', 'U', 'N')` on a copy of the adjoint
  in the workspace, where the default takes the transposed form, whose
  inner products keep their lane order; the other steps and the depth are
  those of the inner `Blocked`, whose TRMM depth covers every form.
- `getrf!` of a BLAS type with `n <= m` and at most `GETRF_FAST_ORDERS`
  columns factors by recursion (`RecursiveGetrf`): the columns split in
  halves, the right half updated from the left by `trsm!` and `gemm!` with
  the roles of the inner `Blocked`, down to blocks of `GETRF_FAST_BASE`
  columns that take the blocked form's panel on global indices, with its
  pivot rule and interchanges. The depth is within that of blocks of
  `GETRF_FAST_BASE` columns.
- The real dot products, `asum` and `axpy_dot!` of unit-stride operands of
  one BLAS type below the sizes of `Peeled`, from `W` elements and at
  lengths that are not multiples of `W`, take `Masked{W,U}`
  (`src/fast_level1.jl`): the loop of `Vectorized{W,U}` in which the elements
  after the last full vector enter the last block as one vector loaded with
  the other lanes zero, in place of the serial tail. `axpy_dot!` stores only
  the lanes of its elements and zeroes the others before they enter, so a
  nonfinite α adds no NaN. The depth is that of `Vectorized` without its tail
  term. Shorter calls and lengths without a tail take the default, whose
  serial loop is faster below `W`. `asum` takes `FAST_ASUM_WIDE_U` (4)
  accumulators from `FAST_ASUM_WIDE_BYTES` (4 KiB), where the chains of
  three accumulators bound the speed in L1.
- `dotc`, `dotu` and `dot` of unit-stride operands of one complex BLAS type
  take `Interleaved{W,U}` (`FAST_INTERLEAVED_U` pairs of vectors of 64
  bytes) from `FAST_INTERLEAVED_MIN` (7) elements: the accumulators `a` and
  `b` take `x .* y` and `x .* swap(y)` on the interleaved components, and the
  even and odd lanes are added or subtracted after the accumulator tree. Each product enters one
  lane by one fused multiply-add, where the split form of the default
  chains two, and only `y` is shuffled. The last elements enter as a masked
  vector, and operands of `INTERLEAVED_PEEL_BYTES` and more at one offset
  within a cache line take the head of `Peeled`. The Fast queries, the
  maximum of the default and the reference, bound both selections.
- `trtri!` keeps the blocked form under `Fast`. A recursive inverse that
  multiplies the block outside the diagonal by both inverted halves,
  `X12 = -(X11 A12) X22`, is faster for complex types, but its left
  residual `X A - I` contains `|X11| |A12| |X22| |A22|`, which `|X| |A|`
  does not bound when the entries of `X12` cancel, so no depth covers it.
  With the solve by the diagonal block in place of the second product, as
  in the blocked form, it gained nothing.

The precompile workload includes one `Fast` call of `symv!`, of transposed
`trsv!` and `trmv!` at two orders, of the left `trsm!` blocks, of the
recursive `getrf!` and of the lower `potri!` for each BLAS type, since their
first calls otherwise compile for seconds. For Float32 and Float64 it also
includes workspace-backed transposed left TRMM with both `Fast()` and
`Fast(trmm_pack_columns=32)`, covering their unpacked and packed selections.

A Fast policy with a profile (`Fast(Tuned())` or `Fast(p)`, section 10) runs
the profile's algorithms where `Fast()` runs the default tile of a level 3
kernel, composition, factor solve or factorization role; the routes,
thresholds and bits are those of `Fast()`, so the accuracy queries ignore the
profile and the workspace queries take its blocks. The panels of `trtri!` and
`potri!` take the profile's `BySize`, which serves their products of `trmm!`
with the bits of the default `Vectorized`. Level 1 and 2 kernels,
batches, the congruence routes up to order 64, the `trmm!`
role of the blocked QR, prepacking, pullbacks, Enzyme derivative kernels and
widened Fast select as `Fast()` does. QR and TRMM also use explicit
thresholds, shape, type, layout and workspace availability. `sycong!` and
`hecong!` of one BLAS element type select by fixed thresholds on the element
type, the flag and the orders, in `congruence_fast_route`; the workspace and
accuracy queries call the same function. Up to order `CONGRUENCE_FAST_ORDER`
(64), the routes skip the entry checks of the composed kernels: the loops of
the reference kernels on the triangle of `A` for orders up to 2, the
composition for a complex type at shapes with both orders at least 24 and one
at least 40 (`congruence_complex_orders`, per type and flag, listed in the
`sycong!` docstring), and otherwise the tiles of
`src/level3/congruence_tiles.jl`, which give the triangle of `gemm3!` with the
order `'L'` and the dense matrix of `A`, bit for bit: they read `A` as the
broadcast operand from its triangle, with the elements of each diagonal block
chosen when the tile is compiled, and store only the triangle of `C` by the
tiles of `gemm!`, lane-masked on the diagonal. For a real type with `C` of
order at most 3 and `A` of order at least 16, a column form computes the
transpose of the first product with `A` as the vector operand, read by blocks
transposed in registers in the other triangle, with the same bits. The tiles
have other bits than the default composition and the same depth as its
reference; the loops and the composition have the bits of the default. Larger
orders take the split form for a tall basis, and otherwise the composition in
panels of 1024. Workspace-backed QR selects blocked QR with the policy's
crossover. Eligible real transposed left TRMM calls pack, and the others up
to the orders of `TRMM_FAST_TILES`, with or without a workspace, take the
register tiles that read `op(A)` transposed from `A`, with the bits of the
reference order, in place of the inner products in lanes; complex transposed
left calls within the policy's limits avoid packing, a limit of zero by
default. These choices may change the default accumulation order, but preserve
precision, robust arithmetic, zero-scalar behavior and structure. Fast permits
reassociation and trailing-bit differences across targets, layouts, operand
addresses, workspace choices and package versions, including inside wrappers
and inner roles. It has no portable bit-identity guarantee. Compute precision,
robust division and norms, exceptional values, zero-scalar access, structure,
pivot rules and partial-output behavior remain required. Integer overflow and
dual branches retain their own contracts. The current policy introduces no
host detection, compiler fast math or workspace allocation.

Compositions resolve inner Fast roles before validation and sizing. The outer
block size, crossover, GEMM3 association, the congruence panel boundaries of
the explicit algorithms and factorization branch rules remain explicit.
`hegst!` and `sygst!` of one BLAS element type under `Fast` take, from order
`HEGST_FAST_ORDER` (96), LAPACK's blocked reduction `Blocked(64, d, d)`
with the policy's tiles `d` in place of the composition on the full matrix,
which does twice its multiplications: on the Xeon W-2145 it took 0.72 to
0.94 times the time at order 96 for the four BLAS types (Float64 0.79 to
0.91, 0.68 to 0.84 with the `:avx512` tiles), 0.68 to 0.91 at 128 and 0.29
to 0.55 at 1024. The bits are those of `Blocked`; its depth enters the Fast
depth query, and the workspace query is the larger of the two. Below that
order the composition is kept; at order 80 the blocked reduction took 0.82
to 1.04 times the time, and from order 64 the blocks are the composition.
A profile gives the bits of `Fast()`, since each call of the blocked
reduction does.
`Split(Fast())` retains the split composition. Prepacking resolves once and
stores the concrete algorithm in the packed operand; subsequent calls reuse
it. Triangle packing takes a `Val` side to keep its returned plan type
concrete, while its size query also accepts a character.

Widened Fast selects compute-type vector or tiled implementations, with
widened reference fallbacks. The tiled products also select the tiled
algorithm when some arrays have the compute type; the product pullbacks select
it for arrays of one storage type. Reference compositions size intermediates
in the compute type. TRSM compute-type matrix copies require dimensions in the
workspace query. Widened Fast TRMM and TRSM take the selection of `Fast` when
the promoted type of the arrays is already the compute type: no output rounds,
and the copies of `A` and `B` would only cost time. Their workspace queries
for the compute type cover both selections, since a widened call can also be
sized by its compute type. Widening remains unsupported for `rotg`, primal
factorizations and inverses, factor solves and their pullbacks, and QR
pullbacks; native factorization inner roles cannot widen.

Derivative products need their own supported algorithm while retaining the
primal precision policy. QR reverse uses the primal's actual blocked or
unblocked schedule, including workspace availability and crossover: a
`Blocked` call without a workspace runs the reference and is differentiated as
the reference; a direct Fast QR pullback requires the `primal_workspace`
keyword. Factors and cotangents in that pullback have the same element type.
Packing retains its type restrictions and has no Enzyme rules. Unresolved
derivative and query defects belong in the implementation plan.


## Additional driver observations

Source: `doc/design.md` at the revision above. These paragraphs combine
implementation context with the observations that motivated it. Consult the
current design and code for the current mechanism and thresholds.

- A kernel that needs scratch memory takes a unit-stride vector of bytes, such
  as a `Vector{UInt8}` or a `Memory{UInt8}`, or a contiguous view of either,
  and has a companion
  function `<kernel>_workspace_size(T, dims..., params)` that returns the
  required length in bytes. Workspace axes must be one-based. The call writes
  this storage: it must not alias an operand or another active call's workspace,
  and the caller must not access it until the call returns.
- A query checks the algorithm as its kernel does for arrays of element type
  `T`, by the kernel's own check on an empty matrix type of that element type,
  and raises the kernel's `ArgumentError` for an algorithm that the kernel
  rejects, also when the kernel would need no workspace. `Sided` checks the
  types of its two algorithms when it is built; the element types are checked
  by the call and the query of the side.
- A query without dimensions, `<kernel>_workspace_size(T[, params])`, returns
  the largest size of the query over all dimensions, for a caller that sizes
  one workspace per task: the query at dimensions beyond every block of the
  packed algorithm. The queries of `gemm!`, `symm!`, `syrk!`, `gemmt!`,
  `trsm!`, `potrf!`, `getrf!`, `trtri!`, `potri!`, `potrs!` and `getrs!` have
  it (`src/level3/workspace_bounds.jl`), except those of a widened tiled
  `trsm!`; the queries of `gemv!`, `symv!`, `trsv!`, `syr!`, `trmm!`, `geqrf!`, the
  triple products, `hegst!` and the pullbacks grow with the dimensions or
  are not bounded this way and have none.
- The size covers every buffer at its padded size and the worst-case alignment
  slack. For `gemm`: a packed `A` block of `cld(min(r, m), mr) * mr` rows by
  `min(kc, k)` columns, a packed `B` block of `min(kc, k)` rows by
  `cld(min(nc, n), nr) * nr` columns, and `align - 1` bytes per buffer, where
  `align = 64` is the alignment of a packed buffer, independent of the host
  cache line. `r` is `mc`, and for `k < kc` and at least 96 columns in a
  block of `nc` the multiple of `mr`, at least `mc`, whose `k` columns hold
  at most `mc * kc` elements (section 9); a call accepts the smaller block of
  `r = mc`. For `BySize` it is the larger of that
  and the copy of a small transposed `op(A)` that the unpacked driver can take
  (`copy_a_bytes`). The size does not depend on the address of the workspace,
  so any buffer of that length works.
- The kernel checks workspace axes, stride, and length before it writes
  anything, including the output. A size error states the required and given
  lengths.
- Results do not depend on the address or on any length beyond the required
  one. Tests: a buffer of exactly the required length, at every byte offset
  from 0 to `align - 1` within a larger allocation, gives bitwise identical
  results; a buffer one byte shorter raises the error and leaves the output
  unchanged; and the bytes before and after the workspace are filled with a
  guard pattern that must be unchanged after the call.
  `test/workspace_tests.jl` applies this to `Packed` and forced-packed
  `BySize` GEMM, `Packed` SYRK and HERK and their default `BySize` forced to
  pack, `Packed` TRSM and its default `Sided` forced to pack on both sides,
  `Streaming` GEMV and the default GEMV column form. A zero-filled workspace
  holds data after each of these calls, which shows that the call took the
  path that uses it. With `alpha == 0` and NaN- and Inf-filled operands, the
  same algorithms check the workspace and return `beta*C`, or zero for TRSM.

Transposed GEMV computes dot products along stored columns, with explicit lane
reduction. Width affects association; the algorithm's documentation states the
tail order. Transposed GEMV takes the columns after its groups of `U` in
groups of halving width, each column an independent chain; column-streaming
GEMV processes them one at a time. Neither changes a column's arithmetic.
GEMV carries the matrix load layout separately from vector addressing, so
strided vectors retain contiguous real matrix loads; ComplexF64 keeps
two-component loads when the vector loop gathers.
The transposed form loads `x` by its own layout, since it reads and writes
`y` one element at a time, so a strided or generic `y` keeps vector loads of
a unit-stride `x`.
The scalar tail of a column loads each element of a strided real matrix with
an unordered atomic load: with plain loads, LLVM combined the loads of a group
of columns into a hardware gather, which took about 30 cycles per row on a
Xeon W-2145 with the microcode mitigation of gather data sampling. The
opt-in codegen check `Codegen: GEMV, GER and batch kernels avoid gathers`
counts the gathers of these kernels. The scalar tail of the column form, which
SYMV and HEMV also use, keeps plain loads and compiles to gathers for groups of
columns: each row of the tail is one chain of multiply-adds over the columns,
and the gathered elements of the next row are independent of it, so the
gathers overlap the chain; with unordered loads there, `symv!`, `hemv!` and
the column form of `gemv!` took 0.94 to 1.00 times the time on the Xeon, as
did the controls without a tail. Automatic column streaming
requires all three operands to have unit stride; explicit Streaming permits
strided x with contiguous A and y. Parameters and arithmetic order are
unchanged. The row tail is one masked pass: unmasked pieces dispatched at run
time would multiply the generated code for a small gain on isolated tails.

SYMV and HEMV multiply a symmetric or Hermitian matrix given by one stored
triangle with a vector: the reference is the GEMV reference with a symmetric
element access, the other triangle read from the stored one, conjugated for
HEMV after the conversion to the compute type, and the diagonal of HEMV its
real part with a zero imaginary part, the complex number of the dense matrix,
so the bits are those of `gemv!('N')` on the dense matrix for every algorithm
and layout. The vectorized path takes the stored triangle column by column:
the rows of a column beside the diagonal update their accumulators as the
column form of GEMV does, and the column's own element sums the products of
the same rows one at a time, which keeps the order of the reference; a
lane-grouped sum of that half would be another algorithm. The columns run in
groups of `SYMV_COLUMNS = 8`, or of the width when it is smaller, whose own
sums are independent chains, each in its order, held in the lanes of one
vector, or a pair of vectors of parts, for unit-stride columns, the rows read
in blocks of the width transposed in registers; the group updates the other
rows column by column in order, and vectors of wider algorithms take 8 lanes.
For a real type with unit-stride columns and a dense matrix of at most
`SYMV_PAIR_BYTES = 2^21` bytes, two groups run at once over the rows that both
take, so that the passes hold two independent chains of sums; each element
keeps its operations and their order. Larger matrices stream from the L3
cache, where the pairs gain nothing. Groups of 16 lanes, whose sums ran one
element at a time, were several times slower for Float32 and ComplexF32
([measurements](design_measurements.md#symv-and-hemv)). The
accumulators are `y` when `β == 0`, `y` has unit stride and holds the compute
type, and otherwise a `symv_workspace_size` buffer. Without one, an `A` of
unit stride takes blocks of `SYMV_ROW_VECTORS = 4` vectors of rows, whose sums
run over the columns of the dense matrix in increasing order in registers and
are stored at the end of the block: a block of W columns on the stored side of
a vector of rows is W columns of `A`, one on the other side a block of rows
transposed in registers, and the diagonal block of the vector is W columns
loaded as vectors by masked loads of their stored lanes, transposed in
registers and selected lane by lane, so each stored element is read twice
and no element of the other triangle is read. The blocks before and after
the rows of a block run in loops of their own, without the call of the
diagonal blocks. The columns after the last block of W lie after the rows of
every vector: above the diagonal they are W rows of columns of `A`, and below
it the rows of the last W rows of the triangle, loaded as a block that
overlaps the blocks before, without its rows before those columns, and
transposed in registers. The final stores use
the vector forms of `finish`; remainder rows take vectors of halving width,
each retaining increasing column order. The default algorithm of a BLAS type
takes these blocks also with a workspace or with `y` as the accumulators up
to the orders `SYMV_ROW_ORDERS` of the type and triangle (Float32 320 upper
and 192 lower, Float64 160 and 64, ComplexF32 448, ComplexF64 224), where
they took 0.34 to 0.98 times the time of the column form, which takes 8
lanes and fixed work per group of columns. Other layouts run the reference
loops. The depth and the underflow weight are those of the reference
GEMV with `n` columns.

Accumulators start at zero. The store applies alpha and beta in the reference
order; beta zero never reads the output. Full, masked, and triangle stores
share this arithmetic. The tile and inner-loop unroll change speed only.
Full row tiles in a partial GEMM column group load without a row mask; column
ranges still restrict stores. Actual row edges retain masked loads. The
scalar-store fallback uses vector indexing; tuple indexing showed no gain on
complete products.

- With `op(A) = A`, vector loads read columns of A. B may be stored or
  transposed. A stored real B is broadcast from the addresses of its `NR`
  columns, computed once per tile and kept opaque to the compiler, which
  otherwise derives each from the one before at every step; the NN form then
  takes the instructions per step of NT
  ([measurements](design_measurements.md#unpacked-tiles)). A
  complex B keeps its stride. The tiles take the groups of `NR` columns over
  all rows while the columns of A in a block of steps span less than 1 MiB,
  the level 2 cache of the Xeon (`GEMM_COLUMN_BLOCK_SPAN`), and otherwise
  blocks of rows of 256 KiB of A (`GEMM_ROW_BLOCK_SPAN`), each for all the
  groups, which keeps the block in cache. The order changes the speed and not
  the bits.
- With A transposed and B stored, row panels supply A. `KB` consecutive elements
  of each row can be loaded and transposed in registers, retaining step order.
- With both operands transposed, the driver computes `transpose(C)` with swapped
  operands and stores into rows of C. Complex product forms retain the original
  arithmetic order and conjugation.

Column-panel row edges use a tile with a masked final vector. Row-panel edges
use smaller tiles and vector widths. Column edges use a full-width tile with
restricted stores when the input columns are available; narrow products use
specialized smaller column counts. With A by columns of a real type and a
tile of one vector, 1 and 2 columns left (`NARROW_TILE_COLUMNS`) first take
tiles of `NR ÷ w` vectors when that is more than one, which keep the
accumulators of the tile and give each column more independent chains, then
tiles of one vector for the rows left; with the default tile they took 0.5
to 0.8 times as long with AVX-512 code and 0.67 to 1.04 times with AVX2
code. Tiles of 2 vectors by 3 columns took up to 1.23 times as long with
AVX2 code, beyond the register budget, so 3 columns keep the tiles of one
vector. Tiles of several vectors keep them: the `:avx512` tile with such
narrow tiles took up to 1.8 times as long. Edge loads must
stay within the input or allocated padded panel. Edge tests check all
remainders and guard regions.

`Vectorized{W,U}` is another association, an explicit algorithm: each element
of `C` is an element of the `'T'` or `'C'` form of the vectorized `gemv!`, the
stored matrix of `gemv!` holding the rows of `op(A)` as its columns (`A`
itself with `op(A)` transposed, its rows by their strides otherwise) and `x`
column `j` of `op(B)`, over the whole inner dimension without blocks of `kc`.
For `op(B) = Bᴴ` the element is the conjugate of the sum with the conjugation
of `op(A)` exchanged, which is exact, since conjugation and the negation of a
product commute with rounding. Its depth and underflow weight are those of
`gemv!` with the same algorithm. Each element runs `W` independent chains
where a tile runs one per element, so it suits outputs smaller than a tile
with a long inner dimension; it reads `op(A)` once per block of `DOTS_COLUMNS
= 2` columns of `C`, whose elements share each vector of `op(A)`. With `op(A)
= A` and unit-stride columns, blocks of `DOTS_ROWS = 4` rows of a real type
load the vectors of the rows of `A` from blocks of 4 rows and `W` columns, the
4 × 4 blocks of each vector transposed in registers, with the same elements in
each lane, for `DOTS_ROW_COLUMNS = 5` columns of `C`, and the rows left gather
their elements. The shuffles of a transpose run on the port of half the FMAs
of the Xeon, so a block of `W` rows for 2 columns was bound by them. The lanes
of all the elements of a block are summed by one combined tree (`hsums`) with
the additions of `hsum` for each element; the few columns of `gemv!` keep
separate trees, where the combined tree was slower. The complex types gather,
since their transposed blocks were slower with AVX2 code. The algorithm suits
outputs that fit in cache; where `A` streams from L3 for each block of columns
it is several times slower than OpenBLAS
([measurements](design_measurements.md#vectorized-gemm)). The
default keeps the blocks of the reference, which compositions state for their
updates; `getrf!` rejects `Vectorized` for its updates.

The packed driver visits blocks of `nc` output columns, `kc` inner steps,
and `mc` output rows, then register tiles. B is packed once per column/inner
block; A once per row/inner/column block. The first inner block applies beta;
later blocks use beta one. Alpha is applied to each block sum, and the sum
is stored into `C` after each block. Therefore `kc` changes the bits, while
`mc`, `nc`, and tile shape do not. A block of fewer than `kc` steps, `kb`,
and at least `PACKED_WIDE_COLUMNS = 96` columns takes more rows than `mc`:
the multiple of `R W` rows whose `kb` steps hold the `mc kc` elements of a
full block, as many as the workspace holds, so a wide product with a short
inner dimension stores longer pieces of the columns of `C`; narrower blocks
keep `mc` rows, where more rows were slower. Under a widening algorithm each of these
stores rounds to the element type of `C`, so a result takes one storage
rounding per block of `kc` steps (`storage_roundings`), beside the rounding
depth of the compute type.

`BySize` is the default for matching BLAS types. With workspace it packs when
the threshold for the operand form is met, and at every size for an operand
without unit-stride columns, which the unpacked driver reads by the reference
loops, when the workspace holds the packed blocks; the rank-k products and the
left `trsm!` with a strided `A` and a unit-stride `B` take the same rule, and
so do the widened `gemm!` and rank-k products of `Widened{F}(BySize)`, with
the packed blocks in the compute type. On the right the tiles read the
elements of `A` one at a time by its strides, so a strided `A` takes the
unpacked and packed drivers by the thresholds of a unit-stride one
([measurements](design_measurements.md#packing-rules-of-bysize)).
A product with `op(A)` transposed and a stored `B`, with at least 128 columns
of `C` and 4 per row, at least one 64-byte vector of the real type of rows, an
`op(A)` of at most 128 KiB (`GEMM_COPY_A_BYTES`) and no packing by
`a_columns`, copies `op(A)`, conjugated for `'C'`, into a workspace that holds
it, by blocks transposed in registers, and runs the unpacked driver of `op(A)
= A` on the copy: the packed driver copies all of `op(B)` for few rows of `C`
and the unpacked driver of `op(A)` transposed loads the rows of `A` by
transposes, while the copy costs the `m k` elements of `op(A)` and the
unpacked driver of `op(A) = A` streams the columns of `B`; narrower products
and fewer rows were slower with the copy. The query covers the copy, and the
least workspace that a call accepts is still that of the packed driver.
Otherwise it applies the unpacked driver to the same blocks of `packed.kc`
steps. Workspace presence and thresholds change speed only. The default `kc`
is `PROFILE_KC = 256`; a product with `k <= 256` matches the single reference
accumulation.

The arithmetic on the selected triangle follows GEMM with the corresponding
operand flags and algorithm, except for HERK's real diagonal rule. The
unpacked driver visits groups of columns, using full GEMM tiles away from the
diagonal and restricted stores across it. Small triangles use smaller column
groups or one-column tiles according to panel layout. With `op(A)` transposed,
the rows of `A` are a row panel whose edges off the diagonal blocks take tiles
of halving width, each a pass over the steps with its own transposes; below
`rank_k_small_rows` (40 rows for Float64, 64 for ComplexF64, 128 for the
single-precision types) the triangle takes the one-vector column groups of a
small triangle instead, 0.4 to 0.95 times the time on the Xeon W-2145 with the
default and the `:avx512` tiles. One-column tiles remain for row panels of
one row, of at most half a vector of rows (a quarter for a complex type) with
fewer than 32 steps in the block, of two real rows with fewer than 128 steps
and of two complex rows. The packed driver skips
tiles outside the triangle and uses padded panels for partial tiles. A
crossing takes the whole tile when its micro-panel has rows in its last
vector: a real tile of several vectors, and a complex tile of two; other
crossings use one-vector pieces and skip pieces wholly outside the triangle,
since a tile mostly of padded rows, and complex tiles of more vectors on NEON,
cost more than the pieces
([measurements](design_measurements.md#rank-k-crossings)).
Packed crossings and complete unpacked diagonal rows use plain input loads;
genuinely partial rows retain masks or row-panel edge handling. Output masks
always restrict stores to the requested triangle.

`BySize` uses `rank_k` and `rank_k_transposed` thresholds, and for `op(A)`
transposed and `op(B) = B` below `rank_k_small_rows` the threshold
`rank_k_small`, since
the one-vector column groups of a small triangle are faster than the
packed driver over a wider range of orders: the default entries are 48
rows for Float32 and ComplexF32 (with the work term of `rank_k_transposed`)
and 12 for ComplexF64, against 16, 32 and 8 of `rank_k_transposed`; on the
Xeon W-2145 the unpacked driver took 0.44 to 1.02 times as long as the
packed one below them, and up to 1.16 times as long at them. The weighted rank-k
products (`syrkw!`, `herkw!`) and the widened ones decide by `rank_k` and
`rank_k_transposed` alone: their other routes are a weighted copy of
`op(A)` followed by the unpacked `gemmt!`, and widened row panels that
convert each element again for every tile, and with the cuts of
`rank_k_small` they took 0.86 to 1.22 times and 1.3 to 4.3 times as long.
`gemmt!` with both flags transposed also keeps `rank_k_transposed`: its
unpacked driver computes `transpose(C)` from the columns of `B` with whole
tiles, not the one-vector groups, and with the cuts of `rank_k_small` it
took up to 1.11 times as long (Float32 of 32 rows, ComplexF32 of 44 to 47
rows). With `op(A) = A`,
a BLAS type and columns of `A` a multiple of `RANK_K_CONFLICT_BYTES` (1024)
apart, it also packs below the threshold, from `rank_k_conflict_rows` (24
rows for Float64, 48 for Float32, 16 for the complex types) and 32 steps, when
the workspace holds the packed blocks: each unpacked tile reads one column of
`A` per step, and such columns fall into at most 4 of the 64 sets of a 32 KiB
L1 cache of 8 ways. On the Xeon W-2145 these calls took 0.46 to 1.03 times as
long packed at leading dimensions of 256, 512 and 1024, and 1.5 to 1.9 times
as long unpacked as at a leading dimension 8 elements longer. Either driver
gives the same bits. Without workspace it
still applies the same inner blocks as the packed algorithm, with the same
store of each block sum, scaled by alpha, into `C`, and under a widening
algorithm the same one storage rounding per block. The workspace
query is `syrk_workspace_size(T, n, k, alg)` for both operations: for Packed it
has GEMM's buffer size; for BySize it uses the three rank-k thresholds, which
can differ from GEMM thresholds. Tests compare selected entries bitwise with corresponding
GEMM entries, check HERK diagonals separately, and protect the unused triangle.

Unpacked tiles load accumulators from B. Left solves transpose vectors into
rows of columns and solve those rows in order. One-column tiles and tiles
whose real-component vectors exceed 64 bytes solve by lanes; the loop avoids
quadratic growth of generated row-solve code for wide custom tiles.
Right solves advance by columns, with independent vectors of rows. Exact-width
remainder groups are used except for Float32 NR=3 and complex NR>3, where
single-column tails are faster on an Apple M1. Backward
substitution uses panels with negative strides. Transposed left TRSM reads
`W` steps of `W` rows as vectors along the columns of `A` and transposes them
in registers, in tiles of every width over a whole block of rows, as TRSV
does; the remaining steps and a partial last block read single elements.

Two or more columns on the left with `op(A) = A` take the column form of
`trsv!` from the orders of `TRSM_COLUMN_ORDERS`, per element type and number
of columns: two to four columns at once, and five or more in groups of four
and a last group of the columns left. Each vector of a column of `A` is
loaded once for all the columns of a group, and `A` is read as streams,
where a tile reads 64 bytes of each earlier column per block of rows. Every
element receives the operations of `trsv!` on its column, so the bits are
unchanged. Below the orders of the table the tiles are faster, most for
three and four real columns and for ComplexF32, and five or more Float32
columns take the tiles at every order. The complex tiles of 64-byte
vectors, those of the AVX-512 profile, take the later orders of the `wide`
entries, 256 to 1536: they solve blocks of twice as many rows
([measurements](design_measurements.md#trsm-column-form)).
The columns left after the groups of `NR` columns of a left tile, `n mod NR`
with more than `NR` columns, take the column form as well: one column at
every order, by `trsv!`, and more columns from the order of the table for
that many columns. A tile of one or two columns has as few arithmetic chains;
on the Xeon one column took 0.7 times the time of a group of six, and the
column form took 0.79 to 0.96 times the time of the whole solve for one
column left at orders 64 to 512. Below order 64 (`TRSM_REMAINDER_ORDER`) the
tiles keep more than one column of a real type or of a unit diagonal, and
one column of a real type with a unit diagonal: there the column form took
up to 1.22 times as long for two Float64 columns, 1.13 for two ComplexF64
columns with a unit diagonal and 1.10 for one real column with a unit
diagonal.

The default `Sided(left, right)` uses separate BySize algorithms: the portable
GEMM tile on the left and two vectors by three columns on the right. For a
complex type the unpacked right tile holds the rows of its two vectors of 32
bytes in one vector of 64 bytes from order `TRSM_RIGHT_WIDE_ORDER`, 48, and at
every order with a unit diagonal, and the packed right algorithm takes that
wide vector at every order. The divisions of a column then take one vector of
twice the width, whose latency on the Xeon made orders below 48 up to 1.28
times slower; from 48, and without divisions, the wide vector took 0.46 to
1.01 times the time of the two vectors with AVX-512 code, and 1.00 to 1.06
times with AVX2 code. Its registers are those of the two vectors: 12 of 32
bytes for AVX2 and 24 of 16 bytes for NEON. A profile
uses `TRSM_LEFT_TILES` on the left and its GEMM tile on the right, except that
complex profiles with NEON thresholds use 2x4 on the right. A packed left
solve of a complex type solves its diagonal blocks with the left tile of the
BySize, and of a real type with its packed tile. With workspace, BySize packs
when the `TrsmThreshold` of the flag of `op(A)` matches, and above order `kc`
for right solves of `B` with at least 32 rows and 1 MiB of a real type or
16384 elements of a complex type. The threshold `large` of a left solve
applies above order `kc`, where the packed blocks of `A` serve several blocks
of rows; it is an entry of `TRSM_THRESHOLDS` per profile, because the packed
complex tiles of the AVX-512 profile run at about twice the rate of the
default ones. Narrower solves need a matching threshold, since packing them
was slower in shape sweeps on both sides
([measurements](design_measurements.md#trsm-packing)); below
order `kc` packing pays only with `op(A)` transposed. A power-of-two column
stride of B still packs by the stride threshold. The threshold combines size,
a stride-based cache-span estimate, and a condition for columns not aligned to
64 bytes. This constant is a selection heuristic, not a machine query. Without
workspace the driver is unpacked.

- Left with `op(A) = A`: blocks of steps in the order of the terms, of 16 to
  64 steps, as many columns of `A` as span 768 KiB (`trmm_tile_steps`; blocks
  of a power-of-two stride that spanned 1 MiB were slower). Block `K` adds its
  terms to the rows before it, in blocks of 256 rows across all columns, by
  register tiles that continue the sums `B` holds, and then the tiles of its
  diagonal block start each element from zero: in the first `R W` steps of a
  tile, each lane takes the steps from its own row on, its diagonal term
  first, which a mask selects, so that lanes before their row neither read `A`
  nor change (`trmm_tile!`). With unit-stride columns the steps run vector by
  vector: a step on the rows of one vector of the tile masks that vector only,
  takes the vectors on the side of the triangle whole and skips the others,
  which it would not change
  ([measurements](design_measurements.md#trmm)). The inputs
  of block `K` are read before it is written, so the product runs in place.
  The tile is that of the unpacked default `gemm!`.
- Left with `op(A)` transposed and a real type: the inner products of TRMV
  on groups of `trmm_columns(T)`, 4, columns, 2 elements at a time, in blocks
  of elements whose columns of `A` take 512 KiB, each block for all the
  groups. The elements after the last full vector of the 8 elements of a
  group are summed in the lanes of one chain: their parts are loaded by
  masked vectors, those of `A` padded with `-0.0`, whose products leave
  each sum unchanged, and transposed in registers, so that each step is one
  `fma` for all the elements in the order of the scalar loop of TRMV, in
  place of scalar loops whose lengths change from element to element.
- Left with `op(A)` transposed and a complex type: the blocks and tiles of
  `op(A) = A`, which read `op(A)` from `A` (`TransposedA`), with the bits
  of the reference order. The triangle of a full tile loads the elements of
  each row of `op(A)` from a column of `A` by vectors masked to the stored
  triangle, without a unit diagonal, and transposes them in registers; that
  of a partial tile loads one element per lane. The other steps read `op(A)`
  by the transposed blocks of the TRSM tiles.
- Right: blocks of 4 vectors of rows (2 for a complex type) of 4 output
  columns accumulated in registers over all their terms in the order of
  the column form, the first 3 steps with the terms of only some columns of
  the group, in blocks of 256 rows across the groups.

With a workspace of `trmm_workspace_size`, the vectorized algorithm runs
the packed driver with the blocks and the tile of the default `gemm!` on
the left with `op(A) = A`, or every flag for a complex type, for an order
above 64, and on the right for an
order above 256 with at least 128 rows of `B`, or 32 rows with `op(A)`
transposed; smaller right products were faster unpacked on the Xeon. The
explicit algorithm `Packed{W,R,NR,KU}(mc, kc, nc)` runs the packed driver
for every side and flag, with the bits of `Reference`, and the reference
loops for other layouts. The packed driver (`src/level3/trmm_packed.jl`)
takes blocks of `kc` steps in the order of the terms: block `K` adds its
terms to the rows (left) or columns (right) before it by the update tiles
of TRSM on packed operands, the broadcast operand negated so that the
negated vector operand of the TRSM tiles gives the product itself, and its
diagonal block takes blocks of 64 steps the same way, whose diagonal blocks
the tiles above multiply, on a copy of the triangle of `op(A)` for a
transposed flag, or, on the right, the column form. Every element thus
receives the operations of the reference order, for every block size and
tile, so `kc` does not change the bits. TRMM reads only the stored
triangle.

A `BySize` of `gemm!` gives the bits of the default `Vectorized`: the same
inner products and orders, with its unpacked tile for the left products with
`op(A) = A` and its packed algorithm for the products that pack with a
workspace; the complex left products with `op(A)` transposed keep the tile
of the default `gemm!`, which was faster up to order 128. `Tuned()` stands
for the `BySize` of the profile.

GEQRF, the Householder QR factorization, computes one reflector per column
in a stated order, composed of `nrm2` for the norm
of the column below the diagonal, the reflector of LAPACK's `larfg`
without its rescaling of tiny columns, `scal!` for the scaling of the
reflector, `gemv!('C')` for the products of the reflector with the columns
to its right, with the leading one of the reflector as a separate term of
the product, and `gerc!` for their update, with the leading row updated
by a separate term; the leading one is never written into the reflector's
storage. The `Unblocked(norm, product, update)` algorithm names the inner
algorithms: with reference inner kernels the bits are those of the
scalar reference, and the vectorized `nrm2` and `gemv!('C')` accumulate in
lanes, so their bits differ. The unblocked form runs without a workspace:
each column to the right of a reflector takes its product with the
reflector, the element that `gemv!('C')` with `product` computes, and then
its update by the elements of `gerc!`, so every element receives the
operations of the composition. The reflectors are formed in sweeps of
`QR_SWEEP_REFLECTORS` (8) columns: each reflector updates the later columns
of its sweep when it is formed, and the columns after the sweep then take
the sweep's reflectors in order, a group of columns at a time, so the group
stays in cache while the reflectors stream past it; a trailing matrix of at
most `QR_SWEEP_MIN_BYTES` (16 KiB) takes each reflector at once. A column
receives its reflectors in the order of the column-by-column form and its
operations read only that column and the reflector, so the schedule changes
the speed and not the bits. A unit-stride matrix takes groups of at most 8
real or 4 complex or Float32 columns whose rows below the reflector fit
`QR_SWEEP_BYTES` (16 KiB), whose products' independent chains overlap, and
their updates by the group kernel of the vectorized `ger!`. On the Xeon
the sweeps took 0.64 to 0.92 times the time of the column-by-column form
for Float64 from order 80, 0.64 to 0.71 for Float32 from order 64 and 0.86
to 0.98 for the complex types from order 64. The group reads the row of the
reflector, and for a real type its products read the scalar tails of the
columns, by unordered atomic loads, which LLVM does not combine into a
hardware gather; the complex tails keep plain loads, which compile to no
gather. The opt-in codegen check `Codegen: geqrf! column reflections avoid
gathers` counts the gathers of the unit-stride instances. The default, `vectorized_geqrf(T)`, is
the vectorized composition: it uses no workspace, so a default call gives
the same bits with or without one, as the cross-cutting rules require.
The reflector scalars are an
output vector of the element type. The accuracy query returns the test-model
depth `4 k (m + 4)` for a real type and twice that for a complex one, with
underflow weight equal to the depth. Tests reconstruct the product of the
stored reflectors in higher precision and check the residual columnwise;
that product need not be exactly unitary. The theory derives a posteriori bounds from the stored reflector defects:
with `δ_j = abs(abs2(τ_j) * h_j - 2real(τ_j)) * h_j`,
`h_j = v_jᴴ v_j`, `P = prod(1 + δ_j)` and `d = P - 1`,
`‖QᴴQ - I‖_F² <= m d²`. For `e = Qᴴa - r`, the column residual satisfies
`‖Qr - a‖₂² <= 2P ‖e‖₂² + 2d² ‖a‖₂²`.
The `qr_certificate` test helper evaluates these bounds and independent
residuals with exact rational arithmetic on small matrices, including
subnormal trailing columns, real and complex types and different schedules.
Separate regression budgets require the defects and forward errors to be
small; a valid certificate alone does not establish accuracy. These bounds
require finite factors. Tiny columns can overflow the reciprocal used to
construct a reflector, and are tested as a range limitation. The
dimension-only constants remain empirical; they are not consequences of
the a posteriori theorem.
The blocked form,
`Blocked(nb, update, solve, panel)`, factors the panel of each block with
the algorithm `panel`, forms the triangular factor of the block's
reflectors by `gemv!('C')` and `trmv!` with the leading one of each
reflector as a separate term, the `larft` of LAPACK, and applies the
block to the columns to its right by `trmm!` with `solve` and `gemm!` with
`update` on views, the `larfb` of LAPACK, with the factor and the
products in the workspace; its bits are those of the composition with
the stated inner algorithms. Without a workspace the blocked form runs the
reference, so it is an explicit choice and not the default:
`blocked_geqrf(T)` gives blocks of `DEFAULT_QR_NB = 32` columns with the
vectorized panel and the crossover `DEFAULT_QR_CROSSOVER = 64`, LAPACK's
`nx`: once at most 64 reflectors remain, the panel factors the whole
trailing matrix, so a matrix of at most 64 rows or columns takes the
unblocked vectorized form, which is faster there than every block width.
`Blocked` takes the crossover as a keyword, for `geqrf!` alone. From order
256 the unblocked default is slower than the blocked form, since one pass per
reflector reads the trailing matrix from memory
([measurements](design_measurements.md#qr)).

POTRI, the inverse of a Hermitian positive definite matrix from its
Cholesky factor, composes TRTRI with the same algorithm and the product of
the inverse with its adjoint in the order of LAPACK's `lauum`: for the
upper triangle the columns in increasing order, the elements of a column
in increasing row order with the diagonal last, each the sum of
`X[i, p] conj(X[j, p])` over `p >= j` accumulated from zero from the
diagonal term on, the real part on the diagonal; the lower triangle takes
the adjoint order. A zero diagonal element of the factor returns its index
before any write. The blocked product is LAPACK's: per block column, TRMM
with the adjoint of the diagonal block and the algorithm `panel`, the
reference product of the diagonal block, and GEMM and HERK with `β = 1`
and the algorithm `update` for the columns beyond the block. For a BLAS
type with unit-stride columns the product of the diagonal block runs by
vectors with the operations of the reference, so its bits are the same:
the upper triangle by groups of 8 columns (4 for a complex type), each by
vectors of the rows that end at the group's last column, and the lower one
by groups of rows, each by vectors of columns, which read the rows of `X`
by transposed blocks and are transposed back into columns for the stores.
The vector whose lanes are the indices of the group is taken last, since
the others read those elements, and no vector reads the other triangle
([measurements](design_measurements.md#potri)). Its bits are
those of the composition: they depend on `nb`, on the `kc` of `update` and
for the lower triangle on `panel`, whose vectorized TRMM with the adjoint
from the left accumulates in lanes. That lane order is a limit of the
default for a real type: the inner products of length at most `nb` with
their lane reductions took 3.4 times the time of the same products by
`trmm!('L', 'U', 'N')` on the copied adjoint for Float64 and 6.3 to 6.5
times for Float32 at orders 128 and 256 on the Xeon, 44 to 58 percent of
the lower `potri!`, which took 1.6 times the upper one. The copied form has
other bits and needs a workspace, so `Fast` selects it (`TransposedLauum`,
section 14) and the default keeps the lane order. The bound is the forward bound of the
theory from the residual of TRTRI and the error of the product, whose
depth is that of the reference product of a block or its TRMM plus that of
GEMM over the columns beyond it.

## Cache-model provenance

Source: `doc/theory/chapters/gemm.tex` at the revision above. The manual
stated that the AVX-512 profile tiles were selected from complete-product
measurements on a Xeon W-2145 with a 32 KiB, eight-way L1. This historical
selection does not establish a universal cache-capacity requirement.

## Xeon precompile workload costs in November 2026

The workload comparison was documented in `2eab92d` and the canonical-operand
measurements in `eb97fac`. The commits identify the published account. The
original account does not identify a raw record for each build.

Each group of the workload was measured against the package image without
it, on a Xeon W-2145 with Julia 1.13.2 and one image thread
(`JULIA_IMAGE_THREADS=1`). First calls are the time of one call in a fresh
process at order 64, Float64 and ComplexF64. Image sizes of the excluded
groups come from probe packages that precompile only those calls.

| Group | Image | Build | First calls without → with |
|:--|--:|--:|:--|
| Level 1 on columns and rows, `sumsq`, `axpy_dot!`, `Fast()` ASUM and column `dotc`; GEMV on column ranges; `Fast()` SYMV and HEMV without a workspace | +23.9 MB (6.0%) | +55 s | 0.05–0.81 s → 0 |
| Real compositions: `sycong!`, `gemm3!`, `sygst!` 1 and 2, `potrf_pullback!` | +46.1 MB (11.6%) | +125 s | 30–32 s → 0 (`sycong!`), 4.3–12 s → 0 (the others) |
| Real compositions outside the group, with it | | | `sy2cong!` 0.23 s, `pocong!` 0.14 s, `syrkw!` 1.4 s, `gemmw!` 0.66 s, `Fast()` `sycong!` 0.46 s (Float64, order 48, canonical operands) |
| Not covered: Level 1 on views by step ranges | 7.5 MB | 13 s | 0.1–0.6 s; 0.1 s with the rows covered |
| Not covered: `Fast()` TRTRI with a workspace | | | 0.03–0.05 s |
| Not covered: complex compositions | | | `hecong!` 9.0 s, `gemm3!` 2.6 s, `hegst!` 5.2 s, `potrf_pullback!` 4.1 s, `pocong!` 4.7 s (ComplexF64, order 48, canonical operands) |

With both groups the image was 468.0 MB instead of 398.0 MB (+17.6%), its
build took 875 s instead of 695 s, and loading the package took 0.83 s
instead of 0.73 s (0.78 s with the first group alone). With the canonical
operands of the compositions and of views at the Level 3 entries, the image
with both groups is 449.4 MB and its build takes about 660 s, since the
compositions and views share the drivers of one operand type.
