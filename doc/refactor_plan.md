# Refactoring plan: access, representation, arithmetic and structure

This plan describes a reorganization of the source that prepares InnerBLAS.jl
for new element types (Float16 storage, machine integers and dual numbers)
and for the structured kernels proposed in section 4, item 6 of the
[implementation plan](implementation_plan.md). It evaluates a proposed
separation of the kernels into storage access, register representation,
arithmetic and traversal against the current source. It then orders the steps
so that every existing algorithm keeps its bits, and it lists the decisions
that new element types and structured kernels need before their code is
written. A step that is done says so in its entry.

The implementation plan remains the statement of the current contracts. The
[2026-10-12 proposals](reviews/2026-10-12_improvements.md) give candidate
contracts for new kernels (I1 to I11), mixed precision by exact conversion
(J5) and a kernel contract table (B17); this plan cites them by label.
Labels such as GEMM-5 refer to the [remediation ledger](reviews/remediation.md).

## 1. Concerns and invariants

| Concern | Owns | Current location |
| --- | --- | --- |
| Storage access | Addresses, strides, alignment, masks, `GC.@preserve` lifetime | `layout.jl`, `simd/addresses.jl`, `simd/loads.jl`, `simd/realigned.jl`; matrix addresses in `level2/gemv/address.jl`, `level3/gemm/tile.jl`, `level3/gemm/unpacked.jl` and `level3/trsm/tile.jl` |
| Representation | Interleaved or split complex parts, packing, conversion into register values | Shuffles in `simd/complex.jl`, `simd/reductions.jl`, `simd/loads.jl` and `level3/gemm/packed.jl` (`transpose_square`); packers in `level3/gemm/packed.jl` |
| Arithmetic | Orders of products, scaling, division and the output store; accumulation type | Scalar orders in `arithmetic.jl`; vector forms of them in `simd/complex.jl`, `level2/gemv/address.jl`, `level3/gemm/tile.jl` and `level3/trsm/tile.jl` |
| Traversal | Blocking, unrolling, reduction trees, accumulator lifetime | Drivers in `level1/` to `level3/`; the GEMM and rank-k block schedule `ProductBlocks` in `level3/gemm/unpacked.jl` |

Matrix structure, which entries exist logically (the stored triangle, an
implicit unit diagonal, a real Hermitian diagonal), is a fifth concern. It is
separate from storage already: `Layout` describes strides only, and flags
describe structure (section 2.7).

Every step keeps these invariants:

1. Every existing algorithm gives the same bits for every input, except the
   sign and payload of NaN results. A change of bits is a new explicit
   algorithm or parameter that states its association, depth bound and
   reproducibility limits, as section 4, item 7 of the implementation plan
   requires, with a reference implementation and tests, as CLAUDE.md
   requires.
2. Defaults do not change. `default_algorithm` and `Tuned()` never return a
   widening algorithm (step D4) or another new algorithm that changes bits.
3. The `β == 0` decision precedes every load of the output. New and shared
   store code selects a complex constant per real component, not a composite
   constant against a loaded value (implementation plan, section 3.2). The
   complex scalar stores of the GEMM tile (`store_rows!`, `element_store!`)
   and of `gemv/dot.jl` and `gemv/columns.jl` still select a composite
   constant; a move keeps them, and step C4 replaces them.
4. No type parameter is added to `Unpacked`, `Packed`, `BySize`, `Sided` or
   `RegisterTile`, and structure stays a run-time value below the entry
   points. Tests compare these types with `===`, and further type parameters
   multiply the specializations of the largest compiled groups
   (`trsm_solve_left!`, `gemm_tile_accumulate`, `gemm_tile_store!`).
5. The package image and first-call compilation do not grow without a
   measured gain. Precedents: generated GEMM column stores give paired warm
   medians of 1.000 to 1.002 and a 2.2% smaller native image
   ([record](measurements/gemm_column_codegen_apple-m1_20261014/README.md));
   non-inline TRSM row solves give a 41% larger image and warm slowdowns of
   up to 1.26, so the row solves stay inline
   ([record](measurements/trsm_inline_budget_apple-m1_20261014/README.md)).
6. Internal names that `test/`, `dev/` or `bench/` use keep their names and
   signatures, or change in the same commit as every user. About 160
   non-public names are used outside `src/`, and the codegen tests include
   `dev/asm.jl`. Measurement scripts under `doc/measurements/` run at their
   recorded revisions and need no change.

## 2. Assessment against the current source

### 2.1 Layout and element-type support

- `layout(A)` returns `UnitStride` or `NonUnitStride` only for a concrete
  `BlasFloat` element type with aligned components. `layout(A, B[, C])`
  returns `GenericLayout` for operands with different element types.
  `test/layout_tests.jl` pins both rules.
- `layout` does not decide which arithmetic runs; the algorithm argument
  does. `Reference` ignores the layout. Each optimized path checks the element
  type again: `check_vectorized`, the `BlasFloat` methods of
  `default_algorithm`, `tuned_algorithm` and `tuned_trsm`, and the
  `T <: BlasFloat` guards of the level-3 and TRSV drivers. Broadening `layout`
  alone therefore changes no path. For a non-BLAS type it would only compile
  up to three identical `Reference` specializations in place of one, because
  the gate makes the layout of such a call a constant.
- Pointer access for a new element type needs more than a broader type test.
  `components_aligned` divides by `sizeof(real(T))`, which is the size of the
  whole struct for a dual number. Unordered atomic lane loads (`gather_vec`)
  are used only for the four BLAS types. `iamax_lane_type` gives 2-byte keys
  8-byte offsets. The realigned `dot` compiles one loop per lane offset, 31
  for Float16 and 63 for Int8 at 64-byte vectors.
- Consequence: `layout` stays the classifier of the vector paths. A storage
  classifier that is independent of the element type (step D6) is useful only
  together with a representation that loads the type, and the support checks
  of each kernel family stay separate (section 2.6).

### 2.2 Per-operand access

- `GemvMatrix` loads the GEMV matrix by its own layout, so a strided vector
  keeps contiguous real matrix loads. Elsewhere per-operand access is partial.
  GEMV builds the `x` and `y` addresses from the combined layout, so in the
  `'T'` form a strided `y` gathers a contiguous `x`. GER splits the operands
  only when the combined layout is `NonUnitStride`. Packed GEMM and SYRK
  classify `A`, `B` and views of them inside a gate on `C`. Packed TRSM gates
  on the combined layout of `A` and `B` and classifies the views that it
  packs. Unpacked GEMM,
  Unpacked TRSM, TRSV, TRMV and level 1 use the combined layout.
- The combined layout also selects the traversal: scalar steps in
  `element_loop`, the masked rest pass and the column form of GEMV, streaming
  stores and aligned heads are taken only for `UnitStride`.
- One invariant is implicit. In GEMV `'N'` with only `x` strided, `y` is
  addressed as `Strided(y)` with stride 1 under a `UnitStride` loop, and its
  vector loads and stores go through `pointer(::Strided, i)`. A per-operand
  refactor keeps this or replaces it explicitly.
- Some load choices need the context of several operands: the complex loads
  of `GemvMatrix` depend on the loop layout and the real type, and `dot` takes
  `Realigned` only when both operands have the same lane offset and
  `StrideTwo` only for real data with both strides ±2. Per-operand
  descriptors must allow these refinements.

### 2.3 Register values and representation

- The primitives of a packet interface exist: `vget`, `sget`, `rget` and
  `rput!` for vectors, `aget` and `asget` for GEMV columns, and
  `panel_column` and `panel_parts` for tile panels. Partial loads differ by
  operand. Column and split panels use masked loads, row panels repeat the last
  valid row, TRSM element panels fill zeros without reading, elementwise
  level-1 tails halve the width because NEON has no masked loads, and the
  nrm2 tail and the partial GEMV row block use masked loads (`rget_partial`). A shared `active`
  argument must allow each of these forms.
- Two complex representations are used on purpose. Level-1 updates and GER
  use interleaved components (`raw_axpy`, `raw_scale`), and so do the GEMM row
  stores with real scalars (`store_masked!` on interleaved pieces). Dot,
  GEMV, the GEMM tile, TRSM and TRSV use split parts. Level 1 uses the
  interleaved forms because a paired M1 measurement gave them speedups over
  split forms of 1.12 to 1.97 at 4096 elements and about 1.08 to 1.25 at
  65536 elements, with identical bits
  ([record](measurements/level1_m1_20260930/IMPLEMENTATION.md)).
- Split values are untyped tuples of vectors, and only the called function
  gives their algebra. A dual number with one tangent has the same shape and
  would match the complex signatures without an error. A typed packet must
  exist before a second algebra with two vectors is added (step D9).
- The complex GEMM tile already loads interleaved columns, gathered rows and
  split packed panels into the same `(re, im)` pair and applies one
  `tile_fma`. The item `gemm tile: panel layouts, lane masks and unrolls` and
  the Packed and BySize tests pin these bits. A packet refactor of the complex
  tile adds evidence only for the broadcast operand (a scalar `b[p, j]` split
  into two broadcasts), the interleaved store of `C` and a named accumulator
  type. Its tiles also hold the largest compiled payloads (remediation GEMM-5
  and TRSM-12). The plan therefore has no packet refactor of the complex tile;
  a named packet type enters with the first second algebra (step D9).
- A uniform `load_packet`, `store_packet!` and `product_update` interface is
  not adopted as one API. The partial loads differ per operand, and a shared
  form would have to carry each of them. Step C4 introduces loader types where
  a duplication exists, the output finish, so that its arithmetic sees
  register values; the loads of other operands keep their current functions.

### 2.4 Arithmetic

- `arithmetic.jl` defines each scalar order once: `fma` (with a correctly
  rounded Float16 method), `fma_dot`, `fma_axpy`, `scale` and `divide`. The
  complex orders of `fma_dot` (real parts first) and `fma_axpy` (the product
  with `imag(α)` first) differ; no argument order makes them equal, and the
  reference bits of every kernel depend on both. No source states the reason
  for the order of `fma_axpy`.
- Vector forms of the scalar orders: `fma_dot` twice, as `split_fma` and as
  `tile_fma` with `TileProduct` (`split_fma(Val(C), ...)` performs the
  operations of `tile_fma(TileProduct{C,false,false}(), ...)`); `fma_axpy`
  twice (`raw_axpy`, `split_axpy`); `scale` twice (`raw_scale`,
  `split_scale`); `divide` once (`divide_parts`, which must change together
  with `divide`). TRSM writes the exchanged product form
  `TileProduct{CU,CV,!SWAP}` by hand.
- The largest duplication is the output finish
  `fma_axpy(α, acc, β == 0 ? -0.0 : scale(β, y))`. It is written, together
  with loads, masks and stores, in `store_block!`, in the stores of
  `gemv/blocks.jl`, `gemv/columns.jl` and `gemv/dot.jl`, and in `store_rows!`,
  `element_store!` and `store_masked!` of the GEMM tile: about 18 methods in
  five files. A shared form must take a loader that runs only for a nonzero
  `β`, must not create closures in generated store code, and must keep the
  choice of scalar kinds once per tile (`ScalarParts`); a choice per vector
  took 460 ns against 206 ns at `kc = 16`
  ([record](measurements/gemm_complex_tile_skylake-avx512_20261004/REPORT.md)).
- `product_type`, `accumulator_type` and `widen_to` are used only by the
  reference kernels and the `dot` result type. They already implement a
  widening rule: with Float32 operands and a Float16 output, `Reference`
  accumulates in Float32 and rounds once at the store, and
  `check_result_type` accepts that store. A policy "compute in at least `F`"
  therefore equals `Reference` on exactly widened copies of the read-only
  operands. This is a bitwise oracle that needs no new reference code.
- The vectorized code takes its register type from the storage type
  (`Vec{W,T}` from the operand, `raw_type`, `tile_eltype`), and
  `default_width` and `narrow_width` count storage bytes. Both width
  functions are public, with documented values. Generic-layout loaders already
  convert each element (`T(x[i])`); pointer loaders do not.

### 2.5 Store timing and accumulator lifetime

The time at which a value is stored is part of the arithmetic contract in
four places:

- `ProductBlocks` stores the sum of each `kc` block into `C` with
  `fma(α, s, β*C)`, with `β` for the first block and a real 1 for later ones.
  Packed and BySize GEMM, both SYRK drivers and their generic-layout
  references use it: six call sites. `α` multiplies each block sum. Only
  `Unpacked`, which passes `kc = k`, stores once. HERK makes the diagonal real
  after all blocks.
- Packed TRSM stores partial substitutions and `α*b` in `B` between blocks.
- The TRSM tiles and the TRSV column groups reuse solved unknowns from
  registers, while `Reference` reads them back from the output. The bits
  agree because the output has the compute type. Section 3.12 of the
  implementation plan states that each solved unknown is stored in the output
  type before later unknowns read it.
- The GEMV column form with `β == 0` accumulates in `y`.

With an output narrower than the compute type, each of these stores rounds to
the storage type. A GEMM contract of Float32 accumulation with one Float16
rounding needs `kc >= k` or a wide scratch across blocks. In the current loop
order (blocks of `nc` columns, then `kc` steps, then `mc` rows) that scratch
covers `m × nc`, so `gemm_workspace_size` would depend on `m`. Bounding it by
`mc × nc` requires packing `B` again for each block of rows.

### 2.6 Element types

- Float16. The scalar `fma` is correctly rounded through Float64.
  `InnerBLAS.fma` on a `Vec{N,Float16}` takes the untyped method and SIMD.jl's
  vector `fma`, whose result depends on how LLVM lowers it for the target; a
  lowering through Float32 rounds twice. No test in this repository checks
  that lowering. Float16 `+`, `-`, `*` and `/` give the same bits natively and
  through Float32 (24 ≥ 2·11 + 2); `fma` does not. The lane constants of the
  vectorized nrm2 do not exist for Float16 at the default widths:
  `nrm2_lane_threshold` raises from 5 lanes and `nrm2_lane_block` from 2.
  Reference tests cover Float16 for `fma`, `dot`, `axpy!`, `axpby!`, `nrm2`
  and `rotg` only.
- Integers. Products and updates run `Reference` in the promoted type with
  wrapping arithmetic. Wrapping `+` and `*` are associative, so `W` and `U`
  cannot change integer bits. Solves reject integer compute types. The vector
  `iamax` assumes nonnegative keys and orders floating-point bit patterns;
  `abs(typemin(T))` is negative. `Rational{Int}` is accepted by the products
  and updates, and its checked arithmetic can raise an `OverflowError` after
  some elements were written.
- Dual numbers. `real(Dual)` is `Dual`, so the guards of `trsv!`, `trsm!`
  (and its `Tuned` overload), `rotg` and the result type of `nrm2` reject
  them, and every SIMD algorithm rejects them. The `Reference` products and
  updates accept them. For a real type, `fma_dot`, `fma_axpy`, `scale` and
  `divide` reduce to the type's own `fma`, `*` and `/`, so the rounding of the
  tangents is set by the dual type, not by this source. A dual `α` with primal
  arrays reaches `convert(real(T), α)` in `convert_scalar` before any write;
  whether that raises, and which error, depends on the dual type (section 5),
  and this source raises no `ArgumentError` for it.
  `accumulator_type` gives tangent accumulators that stay zero when only the
  output is dual.
- Quick paths test `iszero` and `isone` on the converted scalars at the entry
  points (`axpy!`, `scal!`, `axpby!`, `scale_output!`, `gemv!`, `ger!`,
  `gemm!`, `syrk!`, `herk!`, `trsm!`) and again in the reference kernels of
  `gemv`, `gemm`, `syrk` and `trsm`. If the zero test reads only the primal
  value, a scalar with a zero value and a nonzero tangent drops a tangent
  term. `convert_scalar` and `convert_cosine` accept a complex scalar for real
  data through `isreal`, which is also a zero test; with a test of the value
  only, a `Complex{Dual}` scalar loses its imaginary tangent without an error.
  This repository does not check whether ForwardDiff's `iszero` examines the
  partials, and the kernels should not depend on it.
- The guards of solves and `rotg` test `real(T) <: AbstractFloat`, the guard
  of nrm2 tests its result type, `R <: AbstractFloat`, and
  `check_result_type` admits a rounding store when `real(T)` and `real(S)`
  are both `AbstractFloat`. All four reject dual numbers for the same reason.
  They need separate names, so that support for dual solves does not also
  admit dual norms, whose constants require `R <: AbstractFloat`.

### 2.7 Structure and the proposed structured kernels

- Structure is separate from storage. Public entry points take BLAS
  characters; `op_flag` and `uplo_flag` return singleton types. `Upper()` and
  `Lower()` reach `rank_k_kernel!`, `scale_triangle!` and the reference
  kernels, while the tiled rank-k drivers, TRSM, TRSV and TRMV take the
  triangle and the unit diagonal as run-time Bools, so that one compiled
  driver serves both triangles and both diagonal kinds. Type-level
  descriptors such as `Lower()` and `UnitDiagonal()` in the tiled drivers
  would reverse that choice.
- A unit diagonal is synthesized in registers or skipped; it is never read or
  written, and the NaN fixtures of `test/support/triangular_fixtures.jl` check
  this. The `L` and `U` of an LU factorization in one array are the flag pairs
  `('L', 'U')` and `('U', 'N')` on the same matrix. Writing ones into a
  diagonal around a kernel call is the method of LAPACK's unblocked QR
  (`dgeqr2` around `dlarf`); it would break the concurrency contract when the
  reflectors are a shared read-only input.
- SYRK separates off-diagonal tiles from tiles that cross the diagonal in both
  drivers, but its masks restrict only the output. Its input is a dense
  matrix, so crossing tiles read whole rows and discard the results outside
  the triangle. SYMV and HEMV have the structure on the input, so their
  crossing blocks need load masks or unread lanes; the precedents are
  `later_lanes` and `later_parts` of TRSM and the scalar triangle in a TRMV
  column group.
- The main decision for SYMV and HEMV is the order of operations, not storage
  access: the bits of `gemv!('N')` (I3), which need W×W register transposes
  for the dot half, or a lane-grouped dot like transposed TRMV, whose bits
  depend on `W`. `LinearAlgebra.Symmetric` and `Hermitian` wrappers passed to
  `gemv!` with `Reference` evaluate the gemv reference through a getindex
  that reads only the stored triangle; this is an oracle for the first form.
- Read and write regions exist per kernel as run-time ranges and masks
  (`triangle_rows`, `triangle_lanes`, `later_range`, the row ranges of
  `copy_triangle!`). Tests enforce them with NaN fixtures, guard pages at the
  storage boundaries and bitwise checks of the untouched triangle.
  `copy_triangle!` is the one structured packer: it writes only the stored
  triangle and relies on the tiles not reading the rest. Zeros or ones
  synthesized inside the reduction dimension change results:
  `fma(0, x, -0.0)` gives `+0.0` for `x > 0`, where the sum without the term
  stays `-0.0`, `0 * Inf` gives NaN, and a synthesized
  `1 + 0i` adds a `-0 * xi` term. A packer may synthesize such entries only
  where the reference performs the same terms.
- Blocked Cholesky and LU composed from `herk!`, `trsm!` and `gemm!` on views
  need no new descriptor. A trailing update by `herk!` or `gemm!` sums a block
  and then subtracts it, so the block size `nb` changes the association; the
  theory and sections 3.5 and 3.12 of the implementation plan reject that form
  for TRSV and TRSM. In LU the bits select the pivots, so `nb` can change the pivot
  sequence. Blocked QR needs `trmm!` (I4), which now exists as the product
  of `trmv!` on each column or row (implementation plan, section 3.12), and
  LU needs a row interchange over column blocks (LAPACK `laswp`), which
  `getrf!` does with a scalar loop over the row (E5).
- "Packed" already names the public algorithm that copies operands into
  micro-panels, the reusable packed operands of section 4, item 5 (I7), and
  BLAS packed triangular storage in section 4, item 6. A storage type for the
  BLAS packed format needs a name without "Packed".

### 2.8 Evidence

- Bitwise tests compare every algorithm with `Reference` or a written model,
  and every layout with dense copies. The reference kernels share `fma_dot`,
  `fma_axpy`, `scale` and the `β` rule with the optimized kernels, so a change
  to these helpers moves the reference and the kernels together. Written
  test-side models exist for `fma_dot` (`fma_dot_written`), scalar Smith
  division (`written_divide`) and the complex scaling of `scale_output!`.
  `axpy!: evaluation and layouts` and `scal!: evaluation and layouts` write
  the complex orders of `fma_axpy` and `scale` for one element only; the other
  expected values call `IB.fma_axpy` and `IB.scale`.
- Native-code checks are opt-in (`--codegen`), and CI does not run them. They
  cover the main loops of the level-1 defaults, GEMV, GER and one GEMM tile
  for Float64 and ComplexF64, and the realigned real `dot` loop for Float64
  and Float32. TRSM tiles, TRSV and TRMV, the rank-k crossing tiles, edge and
  lane tiles, row panels with `KB > 1`, the packers and the other Float32 and
  ComplexF32 kernel loops have no automated check. The GER helpers of
  `Codegen: default kernels vectorize` call `ger_group_rows!` and
  `ger_column!` without their `xlay` argument, so that item fails (step A1).
- `dev/asm.jl` compiles each listed method in the running session with
  `code_llvm` and `code_native`; it does not read the package image. No tool
  in the repository inspects the native code of a partitioned package image,
  which section 3.2 of the implementation plan asks for when the complex
  `β == 0` stores change.
- `bench/budget.jl` records image size, compilation time, first calls and
  retained specializations (`bench/budget_specializations.jl`), but no
  threshold is defined, and no test counts the specializations of a kernel
  (remediation SYRK-5). `bench/cli.jl` accepts only the four BLAS element types, and the
  `dev/asm.jl` patterns recognize floating-point FMAs only.
- `precompiled kernels run without compiling` detects a default call whose
  specialization is missing from the package image; AllocCheck detects
  dynamic dispatch. The weekly allocation job with automatic bounds checks
  selects the items whose names contain `allocat`.
- CI runs a push on its head commit only, and a newer push cancels a running
  push run. Evidence for each commit of a series therefore needs one push per
  commit, or local runs on each tree.

### 2.9 Disposition of the proposal

| Proposal | Position | Reason | Steps |
| --- | --- | --- | --- |
| Element-type-independent access descriptor | Modified: `layout` keeps its gate; `storage_layout` comes with its first consumer | 2.1 | D6, decision 1 |
| Per-operand access | Kept where drivers compute it; extended only for a measured case | 2.2 | C8 |
| Uniform packet interface | Not adopted as one API; loader types for the output finish; a typed packet with the second algebra | 2.3 | C4, D9 |
| Separate representations per kernel | Adopted | 2.3 | none |
| Arithmetic policy (storage, compute, accumulation, output) | Adopted as an explicit wrapper algorithm, first for `Reference` | 2.4, 2.5 | D4, D5, decision 2 |
| Store timing in the contract | Adopted; stated per family | 2.5 | D5, decision 4 |
| Move panels, shuffles, `split_scale`, `split_axpy`, packing | Adopted with a wider scope (block schedules, scalar kinds, `transpose_square`) | 2.3, 2.4 | B1 to B5, C5 |
| Distinct `fma_dot` and `fma_axpy` orders; `β == 0` before loads | Adopted; the duplicate statement of `fma_dot` is merged | 2.4 | C1, C4 |
| Support per kernel family | Adopted as named predicates | 2.6 | C6, C7 |
| Complex GEMM as first proof | Not adopted: the tile already loads all three panel kinds into one register pair | 2.3 | none |
| Register budget by accumulator components | Adopted for new representations; public widths unchanged | 2.4 | D7, D9, decision 3 |
| Structure separate from storage | Present in the code as run-time flags | 2.7 | none |
| Structured descriptors and packer | Deferred to a second consumer, as structs of run-time fields | 2.7 | E7 |
| SYMV/HEMV two-sided traversal | Adopted with the order of decision 9 | 2.7 | E3, decision 9 |
| First consumers SYMV/HEMV and Cholesky | Modified: `syr!` and `her!` first | 4.E | E2 to E4 |
| New element types in factorizations | Stated per factorization | 2.6, 2.7 | E0, decision 12 |
| Name for BLAS packed storage; banded storage | Adopted; both wait for a caller | 2.7 | E7 |

## 3. Target organization

The steps of section 4 lead to this map of the source. Names stay unchanged
unless a step says otherwise.

| File | Contents |
| --- | --- |
| `src/layout.jl` | `Layout` tokens and `layout`, with its current rules; later `storage_layout` (step D6) |
| `src/simd/addresses.jl` | Vector addresses: `Contiguous`, `Strided`, `StrideTwo` |
| `src/simd/matrices.jl` (new) | Matrix addresses and their loads and stores: `ColumnAddress` (one type with `StridedPanel`), `matrix_address`, `aget`, `asget` and their partial forms, `yput!`, `ysput!`, `ColumnPanel`, `RowPanel`, `Panel`, `SplitPanel`, `tile_eltype`, `panel_at`, `transposed`, `panel_column`, `panel_parts`, `lane_mask`, `tile_column` |
| `src/simd/shuffles.jl` (new) | `deinterleave`, `interleave`, `swap_components`, `split_halves`, `concat2`, `transpose_square` |
| `src/simd/arithmetic.jl` (new) | Vector forms of the scalar orders: `TileProduct`, `tile_fma`, `signed_fma`, `split_fma`, `raw_axpy`, `raw_scale`, `raw_imaginary`, `scale_broadcasts`, `split_scale`, `split_axpy`, `vector_conj`, `broadcast_conj`, `left_divide`, `divide_parts`; later the shared output finish (step C4) |
| `src/arithmetic.jl` | Scalar orders and type rules; later `exact_zero`, `exact_one`, `exact_real` (step C7) |
| `src/checks.jl` | Entry checks and the support predicates of each kernel family (step C6) |
| `src/flags.jl` | Flags and structure: `TrsmFlags`, `is_left`; later `triangle_rows` for a Bool and `real_diagonal!` (step E2) |
| `src/level3/scalars.jl` (new) | `ScalarParts`, `DriverScalar`, `tile_scalar`, `driver_scalar`, `with_kinds`, `alpha_one` |
| `src/level3/blocks.jl` (new) | `ProductBlocks`, `reference_blocks!`, `gemm_blocks_reference!`, `rank_k_blocks_reference!`, `k_block`, with a header that states the accumulator lifetime of section 2.5 |
| `src/level3/packing.jl` (new) | Packers and pads, `packed_panel`, `packed_buffers`; later the micro-panel descriptors and the workspace buffer list (step C5) |

`GemvMatrix`, `store_block!` (until step C4) and the GEMV load rule stay in
`level2/gemv/address.jl`. Refinements that serve one kernel stay where they
are: `Realigned` in `simd/realigned.jl` and `StrideTwo` in
`simd/addresses.jl`, which `VecLike` and `gather_vec` name in signatures;
`TransposedPanel`, `ElementPanel` and `TrsmPanel` in `level3/trsm/tile.jl`.
`src/simd/complex.jl` is empty after steps B1 and B2 and is deleted.

A type must be defined before the first method signature that names it;
calls inside function bodies impose no include order. The new files in
`src/simd/` may take any place in `src/simd.jl`. `level3/scalars.jl` and then
`level3/blocks.jl` precede `level3/gemm/tile.jl`, whose tile methods name
`ScalarParts`. `level3/packing.jl` follows `workspace.jl` and precedes
`level3/gemm/packed.jl`.

## 4. Steps

Groups A to C reorganize the source without changing any result. Groups D and
E add element types and kernels; each of their steps names the earlier steps
it needs. Structured kernels (group E) do not depend on group D.

### A. Gates and baselines

These steps change tests and tools only.

- **A1. Repair the codegen baseline.** Pass the `xlay` argument in the GER
  helpers of `test/native_codegen_tests.jl`. Run
  `Pkg.test(test_args=["--codegen"], julia_args=["--check-bounds=auto"])` on
  an x86 host and on the M1, and record which items pass. Done on x86: all
  four items pass
  ([record](measurements/codegen_baseline_skylake-avx512_20261015/README.md));
  the M1 run is pending.
- **A2. Compare listings of two trees.** Add an `--outdir` option to
  `dev/asm.jl` and a normalizer that removes the numeric suffixes of `julia_`
  function names, labels and globals, so that the listings of two checkouts
  can be compared with `diff`. Besides the kernels of the entry points, list a
  fixed set of internal functions that hold the code of group B:
  `gemm_unpacked_blocks!`, the `Packed` methods of `gemm_kernel!`,
  `rank_k_kernel!` and `trsm_kernel!`, `pack_a!` and `pack_b!` for each flag,
  `gemm_tile!` with a `RowPanel{T,4}` vector operand and with a `RowPanel`
  output, `trsm_tile_left!` with a `TransposedPanel` operand, and
  `gemv_layout_kernel!` with `Trans` and `ConjTrans`. Extend the fixture of
  `assembly instruction counts` to the new option.
  Add a procedure, recorded in a measurement README, that builds the package
  image with a stated `JULIA_IMAGE_THREADS` (1 and the CI value),
  disassembles the complex store methods of `gemm_tile!` from the image and
  searches each `β == 0` start for a select between two addresses. Done:
  `dev/asm.jl` takes `--outdir`, `--normalize` and `all`, lists the internal
  functions above, and two sessions give identical normalized listings of
  every kernel; the image procedure and its x86 baseline (no address
  selection at 1, 2 or 8 partitions) are in the
  [record](measurements/gemm_store_image_skylake-avx512_20261015/README.md).
- **A3. Hash the outputs.** Add a script under `dev/` that runs a fixed
  `StableRNG` grid of every public kernel, algorithm, flag, layout and scalar
  kind, with Inf and NaN inputs, and writes a hash of the output bits, with
  every NaN mapped to one value, since invariant 1 leaves NaN bits open. It
  runs with `--project=bench`, whose environment has StableRNGs and loads
  InnerBLAS from the checkout. A pure move compares the hashes of the two
  trees. The probe of the
  [GEMM column-store record](measurements/gemm_column_codegen_apple-m1_20261014/README.md)
  is the pattern. Done: `dev/hash_outputs.jl` hashes 95,322 cases in about
  seven minutes on one core, and two processes give identical lines; patterns
  select subsets, which can run in parallel.
- **A4. Write independent arithmetic models.** Add `fma_axpy_written` and
  `scale_written` to `test/testutils_testsetup.jl` from the docstring
  formulas, as `fma_dot_written` is written, and move `written_divide` from
  the TRSM test setup to TestUtils. Use these models for the expected values
  that call `IB.fma_axpy` and `IB.scale`, and in place of the one-element
  written checks of `axpy_tests.jl` and `scal_tests.jl`. Add lane tests with
  signed
  zeros, Inf, NaN and subnormals for `split_scale`, `split_axpy`,
  `split_fma`, the eight `TileProduct` forms of `tile_fma`, and
  `divide_parts` (both branches of Smith's algorithm and `|ar| == |ai|`). The
  Float16 forms of the models call `InnerBLAS.fma`. Done: the models are in
  `TestUtils`, every expected value of the tests uses them, and
  `test/vector_arithmetic_tests.jl` holds the lane tests.
- **A5. Pin the workspace formula of TRSM.** Test exact `trsm_workspace_size`
  values for both sides, including the diagonal copy, as `gemm!: Packed
  workspace` does for `gemm_workspace_size`. The `typemax` overflow tests of
  the three size functions exist (`matrix diagnostics name the public caller
  and algorithm`, `TRSM workspace diagnostics preserve caller dimensions`).
  Done: `trsm!: Packed workspace`.
- **A6. Close the codegen gaps.** Extend `Codegen: default kernels vectorize`
  to Float32 and ComplexF32. Add codegen items for the TRSM tiles, TRSV and
  TRMV, the rank-k crossing tile, the GEMM edge and lane tiles, row panels
  with `KB > 1` and the packers, with stack allowances from `dev/asm.jl`
  listings of each new item on an x86 host and the M1, recorded under
  `doc/measurements/` and named beside each allowance. Done on x86:
  `Codegen: tiles, packers and triangular kernels` over `tile_cases` of
  `dev/asm.jl`, with the allowances of the
  [record](measurements/codegen_gaps_skylake-avx512_20261015/README.md); the
  M1 listing is pending, and the item prints the counts there.
- **A7. Count specializations.** Add a fresh-process test that uses
  `bench/budget_specializations.jl` to count, after a fixed workload, the
  specializations of the drivers that SYRK-5 concerns (`gemm_unpacked_blocks!`,
  the `Packed` method of `gemm_kernel!`, `rank_k_blocks!` and the packed
  rank-k driver) and of `gemm_tile!`, `gemm_tile_edge!`, `gemm_tile_lanes!` and
  `gemm_tile_store!`, so that a lost `driver_scalar` or `ScalarParts`
  canonicalization fails a test. Done: `specializations: product drivers and
  tiles take canonical scalars` (`test/specialization_tests.jl`) checks the
  scalar types of every specialization and bounds their counts.

### B. Pure moves

Each step moves definitions without a change of name, signature, body,
`@inline` annotation or generated code, in one commit per step.

- **B1. Shuffles** to `src/simd/shuffles.jl`, including `transpose_square`
  from `level3/gemm/packed.jl`. `simd_tests.jl` checks the inline hint of
  five of them by name. Done: identical listings and hashes.
- **B2. Vector arithmetic** to `src/simd/arithmetic.jl`, as listed in
  section 3. Update the `divide` docstring, which names the file of
  `divide_parts`, and the source map in section 3.2 of the implementation
  plan. Done: identical listings and hashes.
- **B3. Matrix addresses and panel loaders** to `src/simd/matrices.jl`. In a
  separate documentation commit, state in the `ColumnPanel` docstring that
  TRSM uses negative column strides. Update the header of
  `level2/gemv/address.jl`. Done: identical listings and hashes.
- **B4. Scalar kinds and block schedules.** `ScalarParts` and its helpers to
  `src/level3/scalars.jl`; `ProductBlocks` and the block references to
  `src/level3/blocks.jl`, with the header of section 2.5, at the include
  positions of section 3. Done: identical listings and hashes.
- **B5. Packing** to `src/level3/packing.jl`, at its include position. With
  B4, update the source layout in section 3.2 of the implementation plan:
  `src/level3/` also holds the scalar kinds, block schedules and packers that
  the GEMM, rank-k and TRSM drivers share. Done: identical listings and
  hashes.
- **B6. Structure flags.** `TrsmFlags` and `is_left` to `src/flags.jl`.
  Done: identical listings and hashes.

Acceptance for each step: the normalized A2 listings for the four BLAS
types are identical, including the internal functions that hold the moved
code; the A3 hashes are identical; and the test items of the moved code,
`assembly instruction counts`, `precompiled kernels run without compiling`,
the GC-frame items and Aqua pass locally with `--check-bounds=yes` on the
exact tree. A listing that differs means that the step changed more than
locations; the cause is found before the commit. A move with identical
listings needs no timing or budget record.

### C. Deduplication with the same bits

These steps change code but not the operations of any element. Each gives
identical A3 hashes and identical A2 listings of the functions it does not
change; the products group runs with `--check-bounds=yes` and the codegen
group with `test_args=["--codegen"]` and `julia_args=["--check-bounds=auto"]`.
C4, C5 and C7 add a `bench/budget.jl` record of the step and of its parent
commit (invariant 5), and C4 runs the A7 count.

- **C1. One statement of the `fma_dot` order.** Define `split_fma(Val(C),
  ...)` as `tile_fma(TileProduct{C,false,false}(), ...)`, and add
  `exchanged(::TileProduct)` for the row form of TRSM. Evidence: the A4 lane
  tests and identical ComplexF32 and ComplexF64 listings of `dot`, `dotc`,
  `gemv!` (all flags), `trsv!`, `trmv!` and `trsm!`. Done: identical native
  listings and hashes; the IR of the split products places one negation
  differently.
- **C2. One matrix address type.** Merge `ColumnAddress` and `StridedPanel`,
  keeping one name as a constant alias of the other, since tests and
  `dev/asm.jl` use both. `RowPanel` stays separate from TRSM's
  `StridedPanel(b, NR, 1)`, whose column stride is a run-time value. Reading
  TRSM's packed `B` through `RowPanel` is a separate change that needs paired
  timings. Evidence: identical listings of `trsm!`, `trsv!`, `trmv!`, `gemv!`
  and `ger!`, and `Test.detect_ambiguities(InnerBLAS)` empty. Done:
  `StridedPanel` is a constant alias of `ColumnAddress`; the listings differ
  only in the signature comment that names the type, and the hashes are
  identical.
- **C3. Real scalar forms in level 1** (optional). Replace the real methods
  of `axpby_step!`, the real branch of `rot_step!` and the real `scale_step!`
  by `raw_axpy` and `raw_scale`, which perform the same operations. Compare
  the native code of the real-scalar loops. Done: the loops of `axpby!` and
  `rot!` have the same instructions with two register names exchanged, and
  the hashes are identical.
- **C4. One output finish.** Add immutable loader types for layout, masked
  and pointer loads, and finish functions that call the loader only for a
  nonzero `β`, with a scalar form that selects each real component. Use them
  at the store sites of section 2.4. Keep `ScalarParts` resolved once per
  tile, and create no closures in generated code. Evidence: the `β == 0`
  tests with NaN outputs, the guard-page tests, the allocation tests, the
  codegen items of the tile and GEMV stores, the A2 image procedure for the
  complex `β == 0` store starts, and paired timings of the GEMM tile with
  `kc = 16` and the four scalar kinds. Done: `finish` with `LayoutLoad`,
  `MaskedLoad`, `PointerLoad` and `ElementLoad` in `src/simd/arithmetic.jl`;
  identical hashes, identical tile listings, no address selection in the
  image, tile timings within noise, image +0.54%
  ([record](measurements/gemm_finish_skylake-avx512_20261016/README.md)).
- **C5. Micro-panel descriptors and one buffer list.** Singleton descriptors
  of the A and B micro-panel layouts give the bytes of a micro-panel of `kb`
  steps, the component count and offset (`MR` for split A), the element counts
  of a block and the panel at an index. `gemm_macro!`, `rank_k_macro!`,
  `trsm_update_macro!`, `packed_panel` and `packed_lengths` use them for
  addressing; each driver keeps its traversal. Workspace sizes and offsets
  come from one buffer list per kernel, in bytes: the A and B blocks of GEMM
  and SYRK, and the diagonal copy of TRSM. Keep the documented formulas, the
  order of the overflow checks (`product_workspace_size` compares each Int128
  element count of the A and B blocks with `typemax(Int)` before it
  multiplies by the element size; `trsm_workspace_size` multiplies the Int128
  count of the diagonal copy and compares the total), and the
  selection of each kernel (`packs_some`, `rank_k_packs_some`,
  `trsm_packs_some`). Build the tuning tile cases with `P == 0` from the
  descriptors. Evidence: the exact workspace tests and A5, guard pages,
  `gemm!: Packed vector packing equals packing by elements`, and the SYRK and
  TRSM bit tests. Done: `AColumns`, `ASplit`, `BRows`, `micro_panel`,
  `packed_block_bytes` and `workspace_buffers` in `src/level3/packing.jl`;
  identical hashes, identical kernel listings, the packed driver entries
  reordered with the same instructions.
- **C6. Support predicates per family.** Add `solve_supported`,
  `norm_supported`, `rotg_supported` and `rounding_store` with the current
  bodies, one `throw_solve_type` for `trsv!` and `trsm!` (which give the same
  message), and shared helpers for the entry checks that the `Tuned`
  overloads repeat. Error types and messages stay the same; the GC-frame tests
  check that the predicates are resolved at compile time. Done: the
  predicates and `throw_solve_type` in `checks.jl`, `gemm_entry`,
  `rank_k_entry` and `trsm_entry` beside their kernels; identical listings
  and hashes.
- **C7. Exact zero and one tests.** Add `exact_zero`, `exact_one` and
  `exact_real`, documented as "every component is exactly zero (one)", and use
  them at every quick path of section 2.6, at the entry points and in the
  reference kernels together, and in `convert_scalar` and `convert_cosine`.
  Add a type-level `drops_components(S, R)`, `false` by default, with which
  `convert_scalar` raises an `ArgumentError` before any write for a scalar
  whose conversion would drop components. For Base types the generated code is
  unchanged. Evidence: the GC-frame items, the scalar conversion items and
  identical listings of the entry points of section 2.6. Done: `exact_zero`,
  `exact_one`, `exact_real` and `drops_components` in `arithmetic.jl`, used
  at every quick path, in the reference kernels, in the output finish and in
  the scalar conversions; identical listings and hashes;
  `arithmetic: exact zero, one and real tests` checks a type whose
  conversion drops a component.
- **C8. Per-operand access** (optional, for a measured case). Generalize
  `GemvMatrix` into an operand wrapper that carries its own layout, and use it
  in GEMV and GER only where the drivers already compute per-operand layouts.
  Keep the current choices, and make the `Strided` address of stride 1 under a
  `UnitStride` loop explicit (section 2.2). Candidates for a gain are a
  contiguous `x` with a strided `y` in GEMV `'T'` and a contiguous `A` with a
  generic `y` in GER. Each needs a measurement under the rules of the
  implementation plan; the step waits until the two public-call benchmarks
  show a repeatable gain.

### D. New element types

- **D1. Test utilities and tools.** Per-type poison values (for a dual
  number, NaN in the value and in every partial), a componentwise
  `bits_equal`, a bound helper that composes `γ(D)` of the compute type with
  the storage roundings of the output type, and `reference_type` for integers
  (Int128 or BigInt). `--eltypes=Float16` in `bench/cli.jl`; integer
  multiply-add and half-precision conversion patterns in `dev/asm.jl`. State
  in CLAUDE.md 'Tests' and in section 3.1 of the implementation plan the
  substitute for the comparison with BLAS for element types that BLAS does
  not support: Float16 against BLAS on Float32 or Float64 copies with a bound
  for two precisions; integers exactly against Int128 or BigInt; dual numbers
  by value against BLAS and by tangent against BLAS of `dA*B + A*dB`. Done:
  `poison_value`, `poison_filled`, `components` (used by `bits_equal`),
  `storage_bound` and the integer and rational `reference_type` in the test
  utilities, with their items in `test/testutils_tests.jl`; `Float16` and
  `ComplexF16` in `--eltypes` of `bench/run.jl` and `bench/cli.jl`, timed
  against the Float32 peak, with an error recorded for a library backend;
  `integer_fma` and `half_convert` patterns in `dev/asm.jl`; CLAUDE.md
  'Tests' and section 3.1 of the implementation plan state the substitutes.
- **D2. Float16 coverage of `Reference`.** Float16 and ComplexF16 tests of
  every kernel: sizes 0 to 3UW, layouts, flags, `β == 0` with a NaN output,
  one overflow-threshold case per FMA-based kernel to show that
  `InnerBLAS.fma` runs on every path, and inner dimensions with `D u` well
  below 1 (`k` up to about 200). Tests only. Done: `test/float16_tests.jl`, items
  `Float16: reference level 1`, `level 2`, `level 3` and `the fused rounding
  on every reference path`; the library comparison takes Float32 copies with
  `mixed_library_bound`.
- **D3. Dual semantics with a local test type.** A `TestDual <: Real` defined
  in a test item, with `==`, `iszero` and `isone` that read the value only, as
  Base's fallbacks do, and `exact_zero` and `exact_one` methods that read
  every field, and `drops_components(TestDual, R)` that is true for a real
  compute type `R` other than `TestDual`. Test that tangents propagate for `α` and `β` equal to `(0, 1)`
  and `(1, 1)` in `axpy!`, `axpby!`, `scal!`, `gemv!`, `ger!`, `gemm!`,
  `syrk!` and `herk!`; that an exactly zero `β` does not read a NaN output;
  that the values equal the Float64 `Reference` results bit for bit; and that
  a dual scalar with primal arrays, and `trsv!`, `trsm!`, `nrm2` and `rotg`,
  raise an `ArgumentError` before any write. The item states the contract
  of decision 6: the tangent order of the scalar arithmetic, and the dual
  execution's own reproducibility rather than equality with a value-only
  call. Needs D1, C6, C7 and decision 6. Done: `test/dual_tests.jl` with
  the `DualType` setup (`TestDual`) and the items `dual: tangents propagate
  through the reference kernels` (tangents against the exact derivative in
  BigFloat with depth `2D + 2`; values bit for bit, or as numbers where a
  zero-valued scalar makes the sign of a zero differ) and `dual: rejections
  before any write`; `norm_supported` decides on the element type before
  the result type is formed, so `nrm2` of a dual raises an `ArgumentError`.
- **D4. Explicit widening for `Reference`.** A wrapper algorithm, for example
  `Widened{F}(inner)`, that `default_algorithm` never returns.
  `compute_type(alg, arrays...)` and the reference kernels take the widened
  type; the plain method keeps the current rule. The entry point resolves
  the policy once and passes it through dispatch, the workspace queries and
  the output handling (decision 2). Oracle:
  `Widened{Float32}(Reference())` on Float16 arrays equals `Reference()` on
  Float32 copies of the read-only operands with the original output, bit for
  bit, for the kernels whose output is not also an operand; `scal!`, `rot!`
  and every intermediate store take an oracle that models the arithmetic
  and the storage roundings explicitly. `rounding_depth` stays the depth in
  the compute type, and a count of storage roundings accompanies it.
  CLAUDE.md and section 3.2 of the implementation plan state this exception
  to the promotion rule. Done: `Widened{F}(inner)` in `src/algorithms.jl`,
  `compute_type(alg, arrays...)` and `widened(alg, T)` in `src/checks.jl`,
  the reference kernels dispatching on `ReferenceAlgorithm` and taking their
  accumulator types from the algorithm, `src/widened.jl` with the workspace
  sizes, depths, weights and `storage_roundings`; `test/widened_tests.jl`
  checks the oracle on every kernel, the bound with the storage rounding,
  the rejections and the allocation-free call. The normalized listings of
  the four BLAS types and the output hashes of the grid are identical to
  the parent commit.
- **D5. Accumulator lifetime under the policy**, for each family before any
  optimized path: the GEMV column form accumulates in a compute-type
  workspace, never in a narrower `y`; TRSV and TRSM round each reused unknown
  to the storage type, as the stated rule requires; packed TRSM and blocked
  GEMM and SYRK round to the storage type after each `kc` block, with `α`
  applied to each block sum, as decision 4 states, and the packed buffers
  count their bytes in the compute representation. Needs D4 and C5. Done:
  the column form of `gemv!` takes `y` as its accumulators only when
  `widened(alg, T) === T`; the workspace queries of `gemv!`, `gemm!`,
  `syrk!` and `trsm!` with `Widened` count the bytes of the compute type
  with the inner algorithm; `storage_roundings` counts one store per block
  of `kc` steps for `Packed` and `BySize` and one for `Reference` and
  `Unpacked`, with the side of `trsm!`; sections 3.5, 3.8, 3.9, 3.11 and
  3.12 of the implementation plan state the lifetime of each family. The
  test item of the widened algorithm checks the queries and the counts.
  The listings of the four BLAS types are identical to the parent commit,
  except that the added condition shifts the statement numbers of the
  block labels of `gemv!`, with the same instructions; the output hashes
  are identical.
- **D6. Compute type through the vectorized bodies.** Family by family,
  replace the register type derived from storage by a real compute type passed
  from the entry point, equal to `real(T)` for every current call. Pointer
  loads and stores get conversion methods that are selected only when the
  compute type differs from the storage type. Needs B3 and C4. Add
  `storage_layout(A)`: the
  `UnitStride` or `NonUnitStride` of a strided array whose element type is in
  a closed set (`Base.IEEEFloat`, `Base.BitInteger` and their complex types)
  and whose first element is aligned to its component size, and
  `GenericLayout` otherwise; `layout` keeps its rules. Evidence: identical
  listings for the four BLAS types per family, and compilation records.
  The compute element type `compute_type(alg, arrays...)` is what the
  bodies take, which carries the complex structure; its real part is the
  lane type. Done for `dot`: `storage_layout` and `StorageType` in
  `src/layout.jl`, with `layout` composed of it; `lanes` and the converting
  loads and stores of `src/simd/loads.jl`; `vdot` with the compute type
  after the flag, the realigned path for the element type only. The dot
  listings differ from the parent in the signature comment only; identical
  hashes. Done for the elementwise level-1 kernels (`axpy!`, `axpby!`,
  `scal!`, `rot!`, `copy!`, `swap!`): `rget` with the compute element
  type, `rput!`, `rput_streamed!` and `element_store!` converting to the
  storage type, the compute type through the loops and steps, the scalar
  steps converting each element; `fill!` stores its converted scalar and
  takes no compute type. Identical listings and hashes. Done for `ger!`:
  the elements of `y` converted where they are read (`ger_scalar`), the
  compute type through the groups, columns and steps. Identical listings.
  Done for `gemv!`: the matrix loads `aget`, `asget` and the partial loads
  by the vector type with converted lanes, the loaders of `finish` and its
  scalar form converting, the workspace of the column form in the compute
  type, and the compute type through the row blocks, the column form and
  the transposed form. Identical listings. Done for the column and dot
  forms of `trsv!` and `trmv!`: the compute type through the groups, each
  element read one at a time converted, a solved unknown rounded to the
  type of `x` before the later unknowns use it. The column forms store the
  partial sums of the later elements into `x` between the groups of
  columns, so a storage type narrower than the compute type would round
  them where the reference rounds once per unknown: a widened vectorized
  solve needs a compute-type workspace for them first, and the widened
  algorithm keeps the reference kernels. The transposed `trsv!` runs the
  tiles of `trsm!`. Identical listings. Done for `asum`, `iamax` and
  `nrm2`: the raw loads by the vector type of the accumulators (`rget`,
  `rget_partial`), the keys of `iamax` in the real part of the compute type
  (decision 5), the constants of `nrm2` in it, the compute type through the
  loops. Identical listings and the values of the three reductions on a
  seeded grid of sizes, layouts and parameters. Done for the level-3
  tiles: the register type of a tile is the element type of its panels,
  which is the compute type, since a packed micro-panel holds the compute
  representation and the unpacked drivers read the arrays; the stores into
  `C` of `gemm!` and of the `trsm!` tiles convert the lanes to its element
  type, and the loaders of `finish` convert the loaded lanes. The TRSM
  tiles solve in the register type and store each unknown unrounded for
  the later ones, as the column forms do; a widened solve is not part of
  this step. Identical listings and the outputs of `gemm!`, `syrk!`,
  `herk!` and `trsm!` on a seeded grid. The evidence of the whole step and
  its compilation record: image 0.10% smaller, first calls equal
  ([record](measurements/compute_type_skylake-avx512_20261016/README.md)).
- **D7. Float16 storage with Float32 computation**, first on `dot`, then on
  GEMV, where J5 expects half the memory traffic. Loads convert Float16
  exactly to Float32, vector lanes and scalar tails compute in Float32, and
  the store rounds once. No arithmetic uses `Vec{N,Float16}`. The default
  width of the policy is fixed in compute bytes and stated. The tests are
  named `arithmetic: ...` so that the generic-x86 CI job runs them, and they
  run on the M1 as well. GEMM converts during packing; its packed element type
  then differs from `T`, which the byte-based buffer list of C5 allows.
  CLAUDE.md 'Design requirements' and section 3.3 of the implementation plan
  state that the width of a widening algorithm counts the bytes of the
  compute type. Needs C5, D1 and D4 to D6. Done for `dot` and `gemv!`:
  `Widened{F}(Vectorized{W,U}())`, and the same over `Streaming` for
  `gemv!`, run the vectorized bodies in `promote_type(F, T)` on Float16,
  ComplexF16 and BLAS storage (`check_algorithm`, `check_vectorized` with the compute type,
  `WIDENED_VECTORIZED_KERNELS`); the entry points take the storage layout
  of the arrays (`kernel_layout`), and the quick paths scale the output
  with the widened reference (`quick_algorithm`). The width of the policy
  is `default_width(F)`, stated in CLAUDE.md and section 3.3. The tests
  check the bits of the vectorized algorithm on Float32 copies in every
  layout, the bounds with the storage rounding, the checks and the
  allocation-free calls (`test/half_vectorized_tests.jl`). The listings of
  the BLAS types are identical to the parent except the signature comment
  of `gemv_layout_kernel!`, whose compute type is now an argument; the
  hashes are identical. GEMM and the other kernels keep the reference
  under `Widened`.
- **D8. Integers.** Products and updates stay on `Reference`. An integer SIMD
  path is an option for products only, with a measurement; `iamax` and
  `nrm2` stay on `Reference`, and solves stay rejected. `Rational{Int}`
  stays accepted on `Reference` under the rule of decision 8: entry errors
  precede every write, and an `OverflowError` of the arithmetic can follow
  partial writes. Integer policies
  other than wrapping in the promoted type are not part of this plan: the
  widening algorithm of D4 takes only `F <: AbstractFloat`, and
  `check_result_type` rejects a narrower integer output, whose conversion
  could fail only after the sum is known. Checked and saturating arithmetic
  would be new algorithms with their own references; saturating sums also make
  the accumulation order a stated parameter. Needs D1. Done: section 3.2 of
  the implementation plan states the integer and rational policy;
  `test/integer_tests.jl` checks the products and updates of seven integer
  types against the exact result wrapped to the type, the reference
  defaults, `iamax`, `nrm2` and `rotg` on integers, the rejections of the
  solves, of the widening algorithm, of narrower integer outputs and of the
  vectorized algorithms, and the partial writes of a rational overflow.
- **D9. Dual numbers through a package extension.** ForwardDiff in
  `[weakdeps]` and `[extensions]` and in the test targets, with compat entries
  that Aqua checks. The extension defines `exact_zero` and `exact_one` from
  the value and all partials, recursively for nested tags, and
  `drops_components`. Solves need a `solve_supported` method; `nrm2` and
  `rotg` stay rejected. A dual vector packet needs three things first: a typed
  packet for split values (section 2.3), the order of the partial updates
  that decision 6 fixes in this source, reused from the scalar form, and
  a separation in `accumulator_type` of precision from components. A dual
  packet carries the tag and the partial count as type parameters and never
  converts between tags; a nested dual is a packet whose value and partials
  are packets of the inner dual type, with the order of decision 6 at each
  level; `drops_components` and `exact_zero` recurse through the value and
  the partials. The register budget of a dual path counts `1 + N` vectors per
  accumulator for `N` partials, and the path states its width and accumulator
  count as parameters. Tests use two tags and one nested level. Needs D3.
  Done: `ext/InnerBLASForwardDiffExt.jl` with `exact_zero`, `exact_one` and
  `drops_components` recursive through nested tags, `solve_supported` for
  real duals and the rejection of `rotg`; ForwardDiff in `[weakdeps]`,
  `[extensions]`, `[compat]` and the test target;
  `test/forwarddiff_tests.jl` checks the values and partials of `dot`,
  `axpy!`, `gemv!` and `gemm!` for two tags, one nested level, the real
  solves against `A dX = dB - dA X`, and the rejections. The dual vector
  packet is not part of this step.

### E. Structured kernels

Each kernel meets the entry conditions of section 4, item 6 of the
implementation plan: a reference, explicit arithmetic and workspace
contracts, residual or backward-error tests and a representative workload.
A step that adds a public kernel adds it, in the same commit, to `KERNELS`
and `kernel_code` of `dev/asm.jl`, which `assembly instruction counts`
compares with the public names, and gives it a docstring, which Aqua checks.

`syr!` and `her!` come first, before the SYMV, HEMV and Cholesky consumers of
the proposal: they reuse `ger_column!` with offset addresses, their contract
is the bits of `ger!` on the triangle, and they need no load masks.

- **E0. Contracts first.** Fill the contract table of B17 for each new kernel
  and settle the decision of section 5 that names the kernel before its
  code. Each factorization states its element types through a support
  predicate (C6), staged as decision 12 says: the four BLAS types first.
  Integer types are rejected. Float16 factorizations follow decision 4 for every
  intermediate store of a panel. Dual numbers branch on the value part (pivot
  by the key of the value, positivity and reflector sign of the value), a
  stated rule that tests check with tangents that would branch otherwise.
  Done: the kernel contract table of B17 as `KernelContracts`
  (`test/contracts_testsetup.jl`), one entry per public kernel with the
  builders of a small call, the output, the default and its family, and
  the workspace query, with the planned kernels listed; the generated
  items of `test/contract_tests.jl` check the entries against the public
  names and docstrings, the rejection of abstract and union element types
  and of offset axes before any write, the family of the default
  algorithm, the workspace contract and the support predicates;
  `factorization_supported` in `src/checks.jl` with the staging of
  decision 12; section 3.13 of the implementation plan states the
  contracts of the six planned kernels.
- **E1. Fixtures.** Add `symmetric_matrix` beside `triangular_matrix`: NaN in
  the unused triangle and complex diagonals with a nonzero imaginary part.
  Done: `symmetric_matrix` and the dense form `op_symmetric` in
  `test/support/triangular_fixtures.jl`, exported by `TriangularCases`;
  `test/symmetric_fixture_tests.jl` checks the stored triangle, the NaN
  triangle, the complex diagonal and the dense forms against the
  `Symmetric` and `Hermitian` wrappers.
- **E2. `syr!` and `her!`, then `syr2!` and `her2!`.** The reference applies
  the GER element formula over `triangle_rows`. `her!` uses the diagonal rule
  of HERK (the real part, imaginary part +0) on its update path, because GER
  arithmetic leaves the rounding error of `a*b` in the imaginary part of
  `conj(x_j) x_j`; an exactly zero `α` returns after the entry checks without
  a write (decision 11). The
  vectorized path calls `ger_column!` with addresses offset to the first row
  of the triangle; column groups follow with a measurement (in the upper
  triangle with GER's offsets, in the lower triangle with the scalar in-group
  triangle of TRMV). `real_diagonal!` moves to `flags.jl`, beside a new method
  `triangle_rows(lower::Bool, j, n)`, when `her!` uses them. Needs B6 and E1.
  Done for `syr!` and `her!`: `src/level2/syr.jl`, `src/reference/syr.jl`
  and `src/level2/syr_vectorized.jl`, whose column loop calls
  `ger_column!` with the addresses offset to the first row of the triangle;
  `real_diagonal!` and `triangle_rows(lower::Bool, j, n)` in
  `src/flags.jl`; the entries in `KERNELS` and `kernel_code`, the
  precompile workload, the contract table and the level-2 suite of the
  harness; `test/syr_tests.jl` checks the bits of `ger!` on the triangle
  with the fixture of E1, accuracy against BigFloat and the BLAS, the quick
  paths, layouts, errors, allocation, concurrent calls and the depths. Done
  for `syr2!` and `her2!`: the two rank-one updates one after the other,
  each a column update of `ger!`, with twice the depth and weight of
  `ger!`; the same wiring and tests, with two rank-one updates of the BLAS
  as the library comparison, since Julia wraps no rank-two update.
- **E3. `symv!` and `hemv!`.** The reference is the GEMV reference with a
  symmetric getindex: a real diagonal for HEMV, conjugation after widening.
  The `Symmetric` and `Hermitian` wrappers with `Reference` are an
  independent oracle. The vectorized path traverses the stored triangle once:
  each off-diagonal block feeds the update of its rows by columns (the axpy
  half) and a dot into the rows of its columns (the dot half) from the same
  loaded vectors; only blocks that cross the diagonal use load masks and the
  diagonal rule. Decision 9 fixes the order of the dot half. `y` holds the
  accumulators when `β == 0`; otherwise a `symv_workspace_size` buffer does,
  as for the GEMV column form. A narrow width is expected; the codegen items
  check spills, and timings compare with `gemv!` on a dense copy. Needs B1
  and E1. Done: `src/level2/symv.jl`, `src/reference/symv.jl` and
  `src/level2/symv_vectorized.jl`, whose column loop updates the rows
  beside the diagonal with the column form of `gemv!` and sums the
  column's own element one term at a time, keeping the order of decision
  9; the accumulators are `y` when `β == 0` and `y` holds the compute type
  with unit stride, and otherwise a `symv_workspace_size` buffer, without
  which the reference runs; the entries in `KERNELS` and `kernel_code`,
  the precompile workload, the contract table and the level-2 suite;
  `test/symv_tests.jl` checks the bits of `gemv!('N')` on the dense matrix
  for every algorithm and layout with the fixture of E1, accuracy against
  BigFloat, the BLAS and the wrappers, the workspace contract, the quick
  paths, errors, allocation, concurrent calls and the depths. A quick run
  of the level-2 suite on a Xeon W-2145 puts this first version at 3.9
  times the time of OpenBLAS for `symv!` in Float64 at order 64 and 2.0
  times for `ComplexF64`: the sequential sum of each column, which keeps
  the order of decision 9, runs one element at a time. The timing
  comparison with `gemv!` on a dense copy, the spill check and a faster
  form of the sequential half follow with the measurement of the column
  groups.
- **E4. `potrf!`.** A reference with a stated order and a real diagonal; a
  status result for a nonpositive, zero or NaN pivot, tested before `sqrt`;
  and a blocked algorithm with an explicit `nb`. Its trailing update is
  `herk!` with `nb <= kc` and a reference with the same blocks (decision
  10); the record stores `nb` and the inner algorithms. The contract states
  that disjoint views of one array do not alias. The workspace size is the
  maximum of the composed queries. Needs E1. Done: `src/level3/potrf.jl`
  (entry, checks, `potrf_workspace_size`), `src/reference/potrf.jl` (the
  stated order, the scalar blocked form `potrf_reference!` and the shared
  panel `potrf_panel!`) and `src/level3/potrf_blocked.jl` (the `Blocked`
  kernel composing `trsm!` and `herk!` on views); `Blocked(nb, update,
  solve)` in `src/algorithms.jl`, with `Tuned` inner algorithms resolved at
  the entry; the default `Blocked(64, default herk!, default trsm!)`. The
  status is the second element of the result, as in LAPACK.
  `test/potrf_tests.jl` checks the stated order against an elementwise
  oracle with groups of `nb`, the bits of the blocked reference for every
  `nb` and inner algorithm, the pivot status and the state of the earlier
  columns, the residual bound, LAPACK and `cholesky`, layouts, errors,
  allocation, concurrent calls and the depths; the harness suite
  `factorization` times `potrf!` against LAPACK with a residual check. A
  quick run on a Xeon W-2145 puts this first version at 5.5 times the time
  of OpenBLAS for Float64 at order 64, where the whole factorization is the
  scalar panel of one block, and at 1.2 times at order 256; the panel's
  scalar substitution and a smaller block width for small orders are the
  open performance items, measured before a change.
- **E5. Pivoted LU.** A row interchange over column blocks with a pivot
  vector contract; pivots by the first-maximum and first-NaN rules of
  `iamax`; the trailing update composes `trsm!` and `gemm!` with a stated
  `nb`, so the pivots can depend on `nb` and on the inner algorithms, which
  the record stores (decision 10). Done: `src/level3/getrf.jl`,
  `src/reference/getrf.jl` (the stated order, the scalar blocked form
  `getrf_reference!` and the panel `getrf_panel!` with `iamax` pivots and
  interchanges over all columns) and `src/level3/getrf_blocked.jl` (the
  `Blocked` kernel composing `trsm!` with a unit diagonal and `gemm!` on
  views); the result `(A, ipiv, info)` as in LAPACK, with a zero pivot
  reported and the factorization completed. `test/getrf_tests.jl` checks
  the stated order against an elementwise oracle with groups of `nb` and
  its own pivot rule, the bits of the blocked reference for every `nb` and
  inner algorithm on square and rectangular shapes, the zero and NaN
  pivots, the residual bound, LAPACK and `lu`, layouts, errors,
  allocation, concurrent calls and the depths; the harness suite
  `factorization` times `getrf!` against LAPACK with a residual check. A
  quick run on a Xeon W-2145 puts this first version at 2.4 times the time
  of OpenBLAS for Float64 at orders 64 and 256: the panel runs scalar
  loops over all the rows of its block, column by column, so it costs
  more than the Cholesky panel of the diagonal block; a vectorized panel
  update is the open performance item, measured before a change.
- **E6. QR.** The unblocked form uses `nrm2`, `scal!`, `gemv!('C')` and
  `gerc!`, and handles the implicit leading one of each reflector by a
  separate term in a stated order or by a copy in caller workspace, never by
  a write into the reflector storage. The blocked form follows `trmm!` (I4).
  Done: `src/level3/geqrf.jl`, `src/reference/geqrf.jl` (the stated
  order, with the shared reflector `householder` and the scalar
  `geqrf_reference!`) and `src/level3/geqrf_unblocked.jl` (the
  `Unblocked(norm, product, update)` kernel composing `nrm2`, `scal!`,
  `gemv!('C')` and `gerc!` on views, the products of a reflector in the
  workspace of `geqrf_workspace_size`); the leading one of a reflector is
  a separate term of the product and of the update. With reference inner
  algorithms the bits are those of the reference; the vectorized `nrm2`
  and `gemv!('C')` give their own bits, so the inner algorithms are stated
  inputs, and the default takes the reference ones with the default
  `gerc!`, so that the workspace changes no bits (the cross-cutting rule
  of the contract tests); `vectorized_geqrf(T)` is the vectorized
  composition, which the harness backend passes and records. The blocked
  form (`src/level3/geqrf_blocked.jl`, `Blocked(nb, update, solve,
  panel)`) composes the panel, `gemv!` and `trmv!` for the triangular
  factor of a block and `trmm!` and `gemm!` for its application, the
  `larft` and `larfb` of LAPACK, on views and the workspace; it is the
  default with the reference panel and `DEFAULT_QR_NB = 16` columns, from
  a sweep recorded in the implementation plan, and the harness passes
  the blocks with the vectorized panel. `test/geqrf_tests.jl` checks the stated order against an
  elementwise oracle, the bits of the composition with reference inner
  kernels, the columnwise residual bound with the exact product of the
  computed reflectors, LAPACK and `qr`, the zero tails, layouts, errors,
  allocation, concurrent calls and the depths; the harness suite
  `factorization` times `geqrf!` against LAPACK with a columnwise residual
  check; the library backend calls LAPACK's `geqrf` directly on a held
  work array, since the Julia wrapper allocates one per call. A quick run
  on a Xeon W-2145 puts the vectorized composition at 0.7 times the time
  of OpenBLAS for Float64 at orders 64 and 96, where the unblocked form
  avoids the overheads of the library's blocked one, and at 1.7 times at
  order 256, where the blocked form's products win; the default, with
  the reference `gemv!`, is slower. The blocked form waits for
  `trmm!`.
- **E7. Structured packing.** A shared structured packer, as a struct of
  run-time fields, follows only when a second consumer of the
  `copy_triangle!` pattern exists, such as `symm!` and `hemm!` (I6) or the
  triangular block of a blocked QR update. Needs B5 and C5. `symm!` and
  `hemm!` exist (implementation plan, section 3.11a) on a symmetric view,
  `SymmetricView`, the struct of run-time fields of this step: the stored
  matrix, the triangle and, as a type parameter, the Hermitian rule. Done:
  the structured packers `pack_a!` and `pack_b!` on the view
  (`src/level3/symm.jl`) pack the stored and the mirrored regions of each
  micro-panel by the vector packers of `'N'` and `'T'` or `'C'`, and the
  steps across the diagonal through the view's element access, so the
  packed driver of `gemm!` reads the triangle by vectors; the bits are
  those of the dense matrix, which the tests of `symm!` and `hemm!` check
  for every algorithm and layout. Banded and BLAS packed storage still
  wait for a caller. Banded storage
  and BLAS packed triangular storage follow a concrete caller, each with its
  own storage mapping and traversal, and the packed format under a name
  without "Packed"; they reuse the vector arithmetic of section 3, not the
  panel loaders.

## 5. Decisions

Each decision is an input of the steps that name it. The decisions are
settled as stated here; a step that finds its decision wrong in practice says
so in its entry and stops. A decision blocks only the steps that name it:
D1 and D2 need none of them, the dual contract (6) must stand before D3 and
D9, decision 11 blocks HER, decision 9 blocks SYMV and HEMV, and decisions
10 and 12 block the factorization that each names. Fixtures and the
floating-point rank updates do not wait for the element types of later
steps.

1. **The gate of `layout`.** Keep it for the vector paths. `storage_layout`
   arrives with its first consumer (D6). Whether a type's storage is
   eligible for a vector path and whether its arithmetic has an optimized
   form stay two separate questions.
2. **Form of the widening policy (D4).** A wrapper algorithm. The entry
   point resolves the arithmetic policy once and carries it through
   dispatch, the workspace queries and the output handling, so that no
   intermediate layer unwraps the policy and loses it. A type parameter on
   the existing algorithms would break invariant 4; it would not by itself
   change any bits. Widening means computing in at least `F` while keeping
   the complex or dual structure of the element type, not converting every
   value to `F`. The test oracle models the arithmetic roundings and the
   storage roundings explicitly. Widening the read-only operands alone does
   not cover `scal!`, `rot!` or an intermediate store, whose outputs are
   also operands.
3. **Float16 default width (D7).** Count compute bytes: at 64 bytes, Float32
   gives 16 lanes per real-component vector. The register estimate counts
   components (2 for split complex, `1 + N` for a dual with `N` partials)
   times accumulators times the compute width in bytes. The public width
   defaults stay as they are; the widening algorithm states its own width.
4. **Narrow outputs of blocked products (D5).** Round to the storage type
   after each `kc` block, with `α` applied to each block sum, and state both.
   This keeps the dimensional structure of the workspace; the byte counts of
   the packed buffers use the compute representation. One final storage
   rounding is a separate policy, stated when it is added.
5. **Result type of reductions under the policy.** Value reductions return
   the compute type: complex for the complex dot products, real for ASUM and
   NRM2. IAMAX returns an index as before; the precision of its keys is a
   separate choice: under an explicit widening policy the keys are computed
   in the widened type, with the first-maximum and first-NaN rules kept. The
   concern is the complex keys: widening a real Float16 value exactly does
   not reorder absolute values, but `abs(re) + abs(im)` in Float32 removes a
   Float16 overflow or a rounded tie and can select another index.
6. **Rounding of tangents (D3, D9).** The scalar arithmetic of the tangents
   has a fixed order in this source before any reproducible dual result is
   promised; the SIMD form reuses that order later. Delegating the tangent
   arithmetic to the dependency is possible only under a stated weaker
   contract for tangent bits. The contract covers the dual execution itself:
   the value bits of a dual call are not promised equal to a separate
   value-only call, because a scalar with a zero value and a nonzero
   tangent is not exactly zero, takes no quick return, and can change the
   sign of a zero or an exceptional value.
7. **Dual solves (D9).** Real dual `Reference` solves first, after the scalar
   contract of decision 6 exists. Complex dual solves follow separately, with
   Smith's branch chosen from the value parts, extracted recursively through
   nested duals. The tests check the tangents through `A*dX = dB - dA*X`,
   with the documented rounding of each stored unknown.
8. **Checked integer types (D8).** `Rational{Int}` stays accepted on
   `Reference`. The general rule, stated in the contracts: errors of the
   entry checks precede every write; an exception raised by the arithmetic
   can leave a partial output. Machine integers keep wrapping arithmetic in
   the promoted type; a narrower integer output waits for an explicit
   conversion policy. Checked and saturating arithmetic depend on the
   association and would be algorithms of their own.
9. **Order of SYMV and HEMV (E3).** The bits of `gemv!('N')` by default; the
   register pressure decides the implementation or the fallback. A
   lane-grouped reduction can be another explicit algorithm. Under a
   widening policy a narrow `y` cannot hold the accumulators, even when
   `β == 0`.
10. **Trailing updates of factorizations (E4, E5, E6).** The block
    association is explicit: a blocked factorization composes `gemm!`,
    `herk!` and `trsm!` with a stated `nb`, and its reference reproduces the
    blocks and the stores. Records store the inner algorithms as well as
    `nb`, because the association can change the pivots of LU and the
    failure of Cholesky near a boundary. The term-by-term requirement of
    TRSM (implementation plan, section 3.12) does not bind every new
    factorization.
11. **`her!` with `α == 0` (E2).** An exactly zero `α` is a complete no-op
    after the entry checks, with the diagonal bits untouched, as the
    reference `zher` does. The active update path normalizes the diagonal.
    A dual `α` with a zero value and nonzero tangents is not exactly zero.
12. **Element types of factorizations (E0).** Decided per factorization,
    with staged support: the four BLAS types first, with a generic
    floating-point reference that serves higher-precision tests; Float16 and
    dual numbers under explicit contracts; integers rejected. A rational LU
    can be considered on its own; Cholesky and QR need values outside
    rational storage.
13. **Codegen in CI.** A separate pinned job, manual or scheduled while CI
    cost matters, which pins the Julia and LLVM version, the target and the
    flags together, with allowances baselined for that target; a CPU target
    alone is not enough. The portable correctness checks stay separate.
14. **Compile budget.** Section 5 of the implementation plan states a budget
    before further tile work: image size, specialization counts and
    first-call compilation, with the affected kernels counted separately.
    Pure moves, new capabilities and correctness fixes are tracked apart. A
    threshold starts an investigation and asks for a justification; it does
    not block a correctness fix.
15. **The order of `fma_axpy`.** The current order is a fixed convention. A
    rationale is added where evidence exists. Its distinction from `fma_dot`
    stays, and independent tests protect each.

Facts that this repository does not establish. Each is an acceptance
criterion of the first step that depends on it, named in parentheses, and
that step checks it before it depends on it:

- How LLVM lowers a `Vec{N,Float16}` FMA and the Float16 conversions on x86
  with and without F16C or AVX512-FP16, and on AArch64 with FP16 (D7).
- The semantics of the targeted ForwardDiff version for `iszero`, `isone`,
  `==`, `isreal`, `fma`, `*`, `/` and `convert(Float64, ::Dual)`, and whether
  its partials use `muladd`, which would make tangent bits depend on the
  machine (D9).
- ForwardDiff's promotion and conversion between dual types of different
  tags, and of nested duals (D9).
- Whether unordered atomic loads work for element sizes that are not a power
  of two (the first step that loads such an element atomically; none of the
  steps above does).
- The conditions under which the Julia 1.13.0 ReTestItems runner stalls
  during inference on the M1 host of the
  [2026-10-12](measurements/compile_alloc_apple-m1_20261012/README.md) and
  [2026-10-13](measurements/gemm_compile_apple-m1_20261013/README.md) records;
  the records of 2026-10-14 ran ReTestItems items on 1.13.0 (the pending M1
  runs: the division lane test first, then the A1 and A6 baselines and the
  A2 image evidence, before those steps count as validated on the M1).

## 6. Related work

Open remediation items interact with these steps. GEMM-5 (profile first-call
latency and image size) and TRSM-12 (inferred code of inlined helpers) grow
with each inlined layer, and invariant 5 applies to them. GEMM-7 (the cost of
the NN and NT broadcast panels) lies in the panel code that B3 moves; the move
keeps the code identical, so it neither resolves nor hides the cause. DOC-12
(archive size) grows with each new measurement directory; pure moves need no
record.

In the implementation plan, item 5 of section 4 (reusable packed operands)
uses the descriptors of C5, item 6 is group E, and item 7 (distinct arithmetic
contracts) governs D4 to D9. The decisions of section 5 on element types
and on layout-specific fast paths are settled; the evidence that groups C
and D require checks them.
