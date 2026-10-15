# Refactoring plan: access, representation, arithmetic and structure

This plan describes a reorganization of the source that prepares InnerBLAS.jl
for new element types (Float16 storage, machine integers and dual numbers)
and for the structured kernels proposed in section 4, item 6 of the
[implementation plan](implementation_plan.md). It evaluates a proposed
separation of the kernels into storage access, register representation,
arithmetic and traversal against the current source. It then orders the steps
so that every existing algorithm keeps its bits, and it lists the decisions
that new element types and structured kernels need before their code is
written. No step is implemented.

The implementation plan remains the statement of the current contracts. The
[2026-10-12 proposals](reviews/2026-10-12_improvements.md) give candidate
contracts for new kernels (I1 to I11), mixed precision by exact conversion
(J5) and a kernel contract table (B17); this plan cites them by label.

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
   algorithm or parameter with a reference, a depth bound and tests, as
   section 4, item 7 of the implementation plan requires.
2. Defaults do not change. `default_algorithm` and `Tuned()` never return a
   new policy algorithm.
3. The `β == 0` decision precedes every load of the output. A complex
   constant is selected per real component, not as a composite constant
   against a loaded value (implementation plan, section 3.2).
4. No type parameter is added to `Unpacked`, `Packed`, `BySize`, `Sided` or
   `RegisterTile`, and structure stays a run-time value below the entry
   points. Tests compare these types with `===`, and further type parameters
   multiply the specializations of the largest compiled groups
   (`trsm_solve_left!`, `gemm_tile_accumulate`, `gemm_tile_store!`).
5. The package image and first-call compilation do not grow without a
   measured gain. Generated GEMM column stores were adopted with paired warm
   medians of 1.000 to 1.002 and a 2.2% smaller native image
   ([record](measurements/gemm_column_codegen_apple-m1_20261014/README.md));
   non-inline TRSM row solves were rejected for a 41% larger image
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
  only when the combined layout is `NonUnitStride`. Packed GEMM, SYRK and TRSM
  classify `A`, `B` and views of them inside a gate on `C`. Unpacked GEMM,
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
  valid row, TRSM element panels fill zeros without reading, and level-1 tails
  halve the width because NEON has no masked loads. A shared `active`
  argument must allow each of these forms.
- Two complex representations are used on purpose. Level-1 updates, GER and
  GEMM row stores with real scalars use interleaved components (`raw_axpy`,
  `raw_scale`). Dot, GEMV, the GEMM tile, TRSM and TRSV use split parts. The
  level-1 split forms were replaced by interleaved ones after a paired M1
  measurement with speedups of 1.12 to 1.97 and identical bits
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
  and TRSM-12). It is therefore not an early step of this plan.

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
  doubled the tile time at `kc = 16`.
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
  `nrm2_lane_threshold` raises from 8 lanes and `nrm2_lane_block` from 2.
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
  arrays raises a conversion error before any write, not an `ArgumentError`.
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
- The guards of solves, norms, `rotg` and rounding stores
  (`check_result_type`) have the same body, `real(X) <: AbstractFloat`. They
  need separate names, so that support for dual solves does not also admit
  dual norms, whose constants require `R <: AbstractFloat`.

### 2.7 Structure and the proposed structured kernels

- Structure is separate from storage. Public entry points take BLAS
  characters; `op_flag` and `uplo_flag` return singleton types; TRSM, TRSV,
  TRMV and the rank-k drivers turn the triangle and the unit diagonal into
  run-time Bools, so that one compiled driver serves both triangles and both
  diagonal kinds. Type-level descriptors such as `Lower()` and
  `UnitDiagonal()` below the entry points would reverse that choice.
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
  `fma(0, x, -0.0)` gives `+0.0`, `0 * Inf` gives NaN, and a synthesized
  `1 + 0i` adds a `-0 * xi` term. A packer may synthesize such entries only
  where the reference performs the same terms.
- Blocked Cholesky and LU composed from `herk!`, `trsm!` and `gemm!` on views
  need no new descriptor. A trailing update by `herk!` or `gemm!` sums a block
  and then subtracts it, so the block size `nb` changes the association; the
  theory and section 3.12 of the implementation plan reject that form for TRSV
  and TRSM. In LU the bits select the pivots, so `nb` can change the pivot
  sequence. Blocked QR needs `trmm!` (I4), and LU needs a row interchange over
  column blocks (LAPACK `laswp`); neither exists, and `swap!` takes vectors.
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
  division (`written_divide`) and the complex scaling of `scale_output!`;
  `fma_axpy` has none.
- Native-code checks are opt-in (`--codegen`), and CI does not run them. They
  cover the main loops of the level-1 and level-2 defaults and one GEMM tile
  for Float64 and ComplexF64. TRSM tiles, TRSV and TRMV, the rank-k crossing
  tiles, edge and lane tiles, row panels with `KB > 1`, the packers and all
  Float32 and ComplexF32 kernel loops have no automated check. The GER helpers
  of `Codegen: default kernels vectorize` call `ger_group_rows!` and
  `ger_column!` without the `xlay` argument that these functions take now, so
  that item fails until the helpers are repaired.
- `bench/budget.jl` records image size, compilation time and first calls, but
  no threshold is defined, and no test counts specializations (remediation
  SYRK-5). `bench/cli.jl` accepts only the four BLAS element types, and the
  `dev/asm.jl` patterns recognize floating-point FMAs only.
- `precompiled kernels run without compiling` detects a default call whose
  specialization is missing from the package image; AllocCheck detects
  dynamic dispatch. The weekly allocation job with automatic bounds checks
  selects the items whose names contain `allocat`.
- CI runs a push on its head commit only, and a newer push cancels a running
  push run. Evidence for each commit of a series therefore needs one push per
  commit, or local runs on each tree.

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
| `src/flags.jl` | Flags and structure: `TrsmFlags`, `is_left`, `triangle_rows` for a Bool; later `real_diagonal!` (step E2) |
| `src/level3/scalars.jl` (new) | `ScalarParts`, `DriverScalar`, `tile_scalar`, `driver_scalar`, `with_kinds`, `alpha_one` |
| `src/level3/blocks.jl` (new) | `ProductBlocks`, `reference_blocks!`, `gemm_blocks_reference!`, `k_block`, with a header that states the accumulator lifetime of section 2.5 |
| `src/level3/packing.jl` (new) | Packers and pads, `packed_panel`, `packed_buffers`; later the micro-panel descriptors and the workspace buffer list (step C5) |

`GemvMatrix` and its load rule stay in `level2/gemv/address.jl`. Refinements
that serve one kernel stay with it: `Realigned` and `StrideTwo` with `dot`,
`TransposedPanel`, `ElementPanel` and `TrsmPanel` with TRSM. A type must be
defined before the first method signature that names it; calls inside
function bodies impose no include order.

## 4. Steps

Groups A to C reorganize the source without changing any result. Groups D and
E add element types and kernels; each of their steps names the earlier steps
it needs. Structured kernels (group E) do not depend on group D.

### A. Gates and baselines

These steps change tests and tools only.

- **A1. Repair the codegen baseline.** Pass the `xlay` argument in the GER
  helpers of `test/native_codegen_tests.jl`. Run
  `Pkg.test(test_args=["--codegen"], julia_args=["--check-bounds=auto"])` on
  an x86 host and on the M1, and record which items pass.
- **A2. Compare listings of two trees.** Add an `--outdir` option to
  `dev/asm.jl` and a normalizer that removes the numeric suffixes of `julia_`
  function names, labels and globals, so that the listings of two checkouts
  can be compared with `diff`. Extend the fixture of
  `assembly instruction counts` to the new option.
- **A3. Hash the outputs.** Add a script under `dev/` that runs a fixed
  `StableRNG` grid of every public kernel, algorithm, flag, layout and scalar
  kind, with Inf and NaN inputs, and writes a hash of the output bits. A pure
  move compares the hashes of the two trees. The probe of the
  [GEMM column-store record](measurements/gemm_column_codegen_apple-m1_20261014/README.md)
  is the pattern.
- **A4. Write independent arithmetic models.** Add `fma_axpy_written` and
  `scale_written` to `test/testutils_testsetup.jl` from the docstring
  formulas, as `fma_dot_written` is written, and move `written_divide` from
  the TRSM test setup to TestUtils. Use these models for the expected values
  that call `IB.fma_axpy` and `IB.scale` now. Add lane tests with signed
  zeros, Inf, NaN and subnormals for `split_scale`, `split_axpy`,
  `split_fma`, the eight `TileProduct` forms of `tile_fma`, and
  `divide_parts` (both branches of Smith's algorithm and `|ar| == |ai|`). The
  Float16 forms of the models call `InnerBLAS.fma`.
- **A5. Pin the workspace formulas.** Test exact `trsm_workspace_size` values
  for both sides, and add `typemax` overflow tests for `syrk_workspace_size`
  and `trsm_workspace_size`, as `gemm_workspace_size` has.
- **A6. Close the codegen gaps.** Extend `Codegen: default kernels vectorize`
  to Float32 and ComplexF32. Add codegen items for the TRSM tiles, TRSV and
  TRMV, the rank-k crossing tile, the GEMM edge and lane tiles, row panels
  with `KB > 1` and the packers, with stack allowances measured in A1 and the
  record named beside each allowance.
- **A7. Count specializations.** Add a fresh-process test that counts the
  specializations of `gemm_tile!`, `gemm_tile_edge!`, `gemm_tile_lanes!` and
  `gemm_tile_store!` after a fixed workload (SYRK-5), so that a lost
  canonicalization such as `ScalarParts` fails a test.

### B. Pure moves

Each step moves definitions without a change of name, signature, body,
`@inline` annotation or generated code, in one commit per step.

- **B1. Shuffles** to `src/simd/shuffles.jl`, including `transpose_square`
  from `level3/gemm/packed.jl`. `simd_tests.jl` checks the inline hint of
  five of them by name.
- **B2. Vector arithmetic** to `src/simd/arithmetic.jl`, as listed in
  section 3. Update the `divide` docstring, which names the file of
  `divide_parts`, and the source map in section 3.2 of the implementation
  plan.
- **B3. Matrix addresses and panel loaders** to `src/simd/matrices.jl`. In a
  separate documentation commit, state in the `ColumnPanel` docstring that
  TRSM uses negative column strides.
- **B4. Scalar kinds and block schedules.** `ScalarParts` and its helpers to
  `src/level3/scalars.jl`; `ProductBlocks` and the block references to
  `src/level3/blocks.jl`, with the header of section 2.5.
- **B5. Packing** to `src/level3/packing.jl`.
- **B6. Structure flags.** `TrsmFlags` and `is_left` to `src/flags.jl`, and a
  method `triangle_rows(lower::Bool, j, n)` beside the `UpLo` methods.

Acceptance for each step: the normalized listings of every `dev/asm.jl`
kernel for the four BLAS types are identical (A2); the output hashes are
identical (A3); and the test items of the moved code, `assembly instruction
counts`, `precompiled kernels run without compiling`, the GC-frame items and
Aqua pass locally with `--check-bounds=yes` on the exact tree. If a listing
differs, which a move can cause through package-image partitioning, the
products group and the codegen group run as well. A move with identical
listings needs no timing or budget record.

### C. Deduplication with the same bits

These steps change code but not the operations of any element.

- **C1. One statement of the `fma_dot` order.** Define `split_fma(Val(C),
  ...)` as `tile_fma(TileProduct{C,false,false}(), ...)`, and add
  `exchanged(::TileProduct)` for the row form of TRSM. Evidence: the A4 lane
  tests and the listings of `vdot` and the GEMV row blocks for ComplexF64.
- **C2. One matrix address type.** Merge `ColumnAddress` and `StridedPanel`,
  keeping one name as a constant alias of the other, since tests and
  `dev/asm.jl` use both. `RowPanel` stays separate from TRSM's
  `StridedPanel(b, NR, 1)`, whose column stride is a run-time value. Reading
  TRSM's packed `B` through `RowPanel` is a separate change that needs paired
  timings.
- **C3. Real scalar forms in level 1** (optional). Replace the real methods
  of `axpby_step!`, the real branch of `rot_step!` and the real `scale_step!`
  by `raw_axpy` and `raw_scale`, which perform the same operations. Compare
  the native code of the real-scalar loops.
- **C4. One output finish.** Add immutable loader types for layout, masked
  and pointer loads, and finish functions that call the loader only for a
  nonzero `β`, with a scalar form that selects each real component. Use them
  at the store sites of section 2.4. Keep `ScalarParts` resolved once per
  tile, and create no closures in generated code. Evidence: the `β == 0`
  tests with NaN outputs, the guard-page tests, the allocation tests, the
  codegen items of the tile and GEMV stores, inspection of the complex
  `β == 0` starts at the image partition count, and paired timings of the
  GEMM tile with `kc = 16` and the four scalar kinds.
- **C5. Micro-panel descriptors and one buffer list.** Singleton descriptors
  of the A and B micro-panel layouts give the bytes of a micro-panel of `kb`
  steps, the component count and offset (`MR` for split A), the element counts
  of a block and the panel at an index. `gemm_macro!`, `rank_k_macro!`,
  `trsm_update_macro!`, `packed_panel` and `packed_lengths` use them for
  addressing; each driver keeps its traversal. Workspace sizes and offsets
  come from one buffer list per kernel, in bytes: the A and B blocks of GEMM
  and SYRK, and the diagonal copy of TRSM. Keep the documented formulas, the
  order of the overflow checks (each Int128 element count is compared with
  `typemax(Int)` before it is multiplied by the element size), and the
  selection of each kernel (`packs_some`, `rank_k_packs_some`,
  `trsm_packs_some`). Build the tuning tile cases with `P == 0` from the
  descriptors. Evidence: the exact workspace tests and A5, guard pages,
  `gemm!: Packed vector packing equals packing by elements`, and the SYRK and
  TRSM bit tests.
- **C6. Support predicates per family.** Add `solve_supported`,
  `norm_supported`, `rotg_supported` and `rounding_store` with the current
  bodies, one `throw_solve_type` for `trsv!` and `trsm!` (which give the same
  message), and shared helpers for the entry checks that the `Tuned`
  overloads repeat. Error types and messages stay the same; the GC-frame tests
  check that the predicates are resolved at compile time.
- **C7. Exact zero and one tests.** Add `exact_zero`, `exact_one` and
  `exact_real`, documented as "every component is exactly zero (one)", and use
  them at every quick path of section 2.6, at the entry points and in the
  reference kernels together, and in `convert_scalar` and `convert_cosine`.
  Add a type-level `drops_components(S, R)`, `false` by default, with which
  `convert_scalar` raises an `ArgumentError` before any write for a scalar
  whose conversion would drop components. For Base types the generated code is
  unchanged.
- **C8. Per-operand access** (optional, for a measured case). Generalize
  `GemvMatrix` into an operand wrapper that carries its own layout, and use it
  in GEMV and GER only where the drivers already compute per-operand layouts.
  Keep the current choices, and make the `Strided` address of stride 1 under a
  `UnitStride` loop explicit (section 2.2). Candidates for a gain are a
  contiguous `x` with a strided `y` in GEMV `'T'` and a contiguous `A` with a
  generic `y` in GER. Each needs a measurement under the rules of the
  implementation plan.

### D. New element types

- **D1. Test utilities and tools.** Per-type poison values (for a dual
  number, NaN in the value and in every partial), a componentwise
  `bits_equal`, a bound helper that composes `γ(D)` of the compute type with
  the storage roundings of the output type, and `reference_type` for integers
  (Int128 or BigInt). `--eltypes=Float16` in `bench/cli.jl`; integer
  multiply-add and half-precision conversion patterns in `dev/asm.jl`. State
  in section 3.1 of the implementation plan the substitute for the comparison
  with BLAS: Float16 against BLAS on Float32 or Float64 copies with a bound
  for two precisions; integers exactly against Int128 or BigInt; dual numbers
  by value against BLAS and by tangent against BLAS of `dA*B + A*dB`.
- **D2. Float16 coverage of `Reference`.** Float16 and ComplexF16 tests of
  every kernel: sizes 0 to 3UW, layouts, flags, `β == 0` with a NaN output,
  one overflow-threshold case per FMA-based kernel to show that
  `InnerBLAS.fma` runs on every path, and inner dimensions with `D u` well
  below 1 (`k` up to about 200). Tests only.
- **D3. Dual semantics with a local test type.** A `TestDual <: Real` defined
  in a test item, with `==`, `iszero` and `isone` that read the value only, as
  Base's fallbacks do, and `exact_zero` and `exact_one` methods that read
  every field. Test that tangents propagate for `α` and `β` equal to `(0, 1)`
  and `(1, 1)` in `axpy!`, `axpby!`, `scal!`, `gemv!`, `ger!`, `gemm!`,
  `syrk!` and `herk!`; that an exactly zero `β` does not read a NaN output;
  that the values equal the Float64 `Reference` results bit for bit; and that
  a dual scalar with primal arrays, and `trsv!`, `trsm!`, `nrm2` and `rotg`,
  raise an `ArgumentError` before any write. Needs C6 and C7.
- **D4. Explicit widening for `Reference`.** A wrapper algorithm, for example
  `Widened{F}(inner)`, that `default_algorithm` never returns.
  `compute_type(alg, arrays...)` and the reference kernels take the widened
  type; the plain method keeps the current rule. Oracle:
  `Widened{Float32}(Reference())` on Float16 arrays equals `Reference()` on
  Float32 copies of the read-only operands with the original output, bit for
  bit. `rounding_depth` stays the depth in the compute type, and a count of
  storage roundings accompanies it. CLAUDE.md and section 3.2 of the
  implementation plan state this exception to the promotion rule.
- **D5. Accumulator lifetime under the policy**, for each family before any
  optimized path: the GEMV column form accumulates in a compute-type
  workspace, never in a narrower `y`; TRSV and TRSM round each reused unknown
  to the storage type, as the stated rule requires; packed TRSM and blocked
  GEMM and SYRK either round to the storage type at each block, as a stated
  consequence of `kc`, or keep the sums in a compute-type workspace that the
  workspace size counts (section 5).
- **D6. Compute type through the vectorized bodies.** Family by family,
  replace the register type derived from storage by a real compute type passed
  from the entry point, equal to `real(T)` for every current call. Pointer
  loads and stores get conversion methods that are selected only when the
  compute type differs from the storage type. Add `storage_layout(A)`: the
  `UnitStride` or `NonUnitStride` of a strided array whose element type is in
  a closed set (`Base.IEEEFloat`, `Base.BitInteger` and their complex types)
  and whose first element is aligned to its component size, and
  `GenericLayout` otherwise; `layout` keeps its rules. Evidence: identical
  listings for the four BLAS types per family, and compilation records.
- **D7. Float16 storage with Float32 computation**, first on `dot`, then on
  GEMV, where J5 expects half the memory traffic. Loads convert Float16
  exactly to Float32, vector lanes and scalar tails compute in Float32, and
  the store rounds once. No arithmetic uses `Vec{N,Float16}`. The default
  width of the policy is fixed in compute bytes and stated. The tests are
  named `arithmetic: ...` so that the generic-x86 CI job runs them, and they
  run on the M1 as well. GEMM converts during packing; its packed element type
  then differs from `T`, which the byte-based buffer list of C5 allows.
  Needs D4 to D6.
- **D8. Integers.** Products and updates stay on `Reference`. An integer SIMD
  path is an option for products only, with a measurement; `iamax` and
  `nrm2` stay on `Reference`, and solves stay rejected. `Rational{Int}`
  either stays accepted with a stated exception (an `OverflowError` can follow
  partial writes) or is rejected by a support predicate.
- **D9. Dual numbers through a package extension.** ForwardDiff in
  `[weakdeps]` and `[extensions]` and in the test targets, with compat entries
  that Aqua checks. The extension defines `exact_zero` and `exact_one` from
  the value and all partials, recursively for nested tags, and
  `drops_components`. Solves need a `solve_supported` method; `nrm2` and
  `rotg` stay rejected. A dual vector packet needs three things first: a typed
  packet for split values (section 2.3), an order of the partial updates
  fixed in this source if tangent bits must be the same on every machine, and
  a separation in `accumulator_type` of precision from components. Needs D3.

### E. Structured kernels

Each kernel meets the entry conditions of section 4, item 6 of the
implementation plan: a reference, explicit arithmetic and workspace
contracts, residual or backward-error tests and a representative workload.

- **E0. Contracts first.** Fill the contract table of B17 for each new kernel
  and settle the decisions of section 5 before its code.
- **E1. Fixtures.** Add `symmetric_matrix` beside `triangular_matrix`: NaN in
  the unused triangle and complex diagonals with a nonzero imaginary part.
- **E2. `syr!` and `her!`, then `syr2!` and `her2!`.** The reference applies
  the GER element formula over `triangle_rows`. `her!` uses the diagonal rule
  of HERK (the real part, imaginary part +0), because GER arithmetic leaves
  the rounding error of `a*b` in the imaginary part of `conj(x_j) x_j`. The
  vectorized path calls `ger_column!` with addresses offset to the first row
  of the triangle; column groups follow with a measurement (in the upper
  triangle with GER's offsets, in the lower triangle with the scalar in-group
  triangle of TRMV). `real_diagonal!` moves to `flags.jl` when `her!` uses it.
  Needs B6 and E1.
- **E3. `symv!` and `hemv!`.** The reference is the GEMV reference with a
  symmetric getindex: a real diagonal for HEMV, conjugation after widening.
  The `Symmetric` and `Hermitian` wrappers with `Reference` are an
  independent oracle. Crossing blocks use load masks. `y` holds the
  accumulators when `β == 0`; otherwise a `symv_workspace_size` buffer does,
  as for the GEMV column form. A narrow width is expected; the codegen items
  check spills, and timings compare with `gemv!` on a dense copy. Needs B1
  and E1.
- **E4. `potrf!`.** A reference with a stated order and a real diagonal; a
  status result for a nonpositive, zero or NaN pivot, tested before `sqrt`;
  and a blocked algorithm with an explicit `nb`. Its trailing update is either
  `herk!` with `nb <= kc` and a reference with the same blocks, or a
  triangle-masked update term by term, whose bits do not depend on `nb`. The
  contract states that disjoint views of one array do not alias. The
  workspace size is the maximum of the composed queries. Needs E1.
- **E5. Pivoted LU.** A row interchange over column blocks with a pivot
  vector contract; pivots by the first-maximum and first-NaN rules of
  `iamax`; the association of the trailing update decides whether the pivots
  depend on `nb`.
- **E6. QR.** The unblocked form uses `nrm2`, `scal!`, `gemv!('C')` and
  `gerc!`, and handles the implicit leading one of each reflector by a
  separate term in a stated order or by a copy in caller workspace, never by
  a write into the reflector storage. The blocked form follows `trmm!` (I4).
- **E7. Structured packing.** A shared structured packer, as a struct of
  run-time fields, follows only when a second consumer of the
  `copy_triangle!` pattern exists, such as `symm!` and `hemm!` (I6) or the
  triangular block of a blocked QR update. BLAS packed storage follows a
  concrete caller, under a name without "Packed".

## 5. Decisions

Each decision is an input of the steps that name it. A recommendation states
the choice that the evidence of section 2 favors.

1. **The gate of `layout`.** Keep it for the vector paths, and add
   `storage_layout` only with a consumer (D6). Recommended: keep.
2. **Form of the widening policy (D4).** A wrapper algorithm leaves every
   existing algorithm type and its tests unchanged, but `check_algorithm`,
   `loop_algorithm`, `scale_output!`, `BySize`, `Sided` and `Tuned` must
   unwrap it. A type parameter on existing algorithms breaks invariant 4.
   Recommended: wrapper.
3. **Float16 default width (D7).** Counting storage bytes gives 32 lanes and
   128-byte Float32 vectors; counting compute bytes gives 16 lanes within the
   register budget. Recommended: compute bytes, stated as a parameter.
4. **Narrow outputs of blocked products (D5).** `cld(k, kc)` storage
   roundings keep the workspace formulas; a compute-type scratch gives one
   rounding but makes `gemm_workspace_size` depend on `m` in the current loop
   order. Recommended: storage roundings first, stated in the depth.
5. **Result type of reductions under the policy.** The compute type, or the
   storage type after one rounding. `iamax` with keys in the compute type can
   return another index than with Float16 keys.
6. **Rounding of tangents.** Either the contract covers the values only and
   the tangents follow the dual type's arithmetic, or this source fixes the
   order of the partial updates. Recommended: values only until a dual vector
   path exists (D9).
7. **Dual solves.** Smith's division branches on the value part. Enabling
   them is a separate decision through `solve_supported`.
8. **Checked integer types.** Document the partial-write exception of
   `Rational{Int}`, or reject it.
9. **Order of SYMV and HEMV (E3).** The bits of `gemv!('N')`, testable
   against a dense copy, or a lane-grouped dot whose bits depend on `W`.
   Recommended: the bits of `gemv!('N')`, as I3 proposes, if the register
   transposes fit the register budget at a narrow width.
10. **Trailing updates of factorizations (E4, E5).** `nb` as a stated
    association parameter, or updates term by term, which section 3.12 of the
    implementation plan requires of TRSM.
11. **`her!` with `α == 0`.** GER's rule (no read, no write, as the
    reference BLAS `zher`) or HERK's rule (the diagonal is written).
12. **Codegen in CI.** Whether the `--codegen` items run on a pinned target,
    such as `--cpu-target=haswell`, given that their allowances depend on the
    host and the LLVM version.
13. **Compile budget.** Whether section 5 of the implementation plan states
    a threshold, from the precedents of invariant 5, before step C4 or any
    group D step that touches tiles.
14. **The order of `fma_axpy`.** Record its reason, or state it as a fixed
    convention.

Facts that this repository does not establish, and that a step must check
before it depends on them:

- How LLVM lowers a `Vec{N,Float16}` FMA and the Float16 conversions on x86
  with and without F16C or AVX512-FP16, and on AArch64 with FP16.
- The semantics of the targeted ForwardDiff version for `iszero`, `isone`,
  `==`, `isreal`, `fma`, `*`, `/` and `convert(Float64, ::Dual)`, and whether
  its partials use `muladd`, which would make tangent bits depend on the
  machine.
- Whether unordered atomic loads work for element sizes that are not a power
  of two.
- The conditions under which the local Julia 1.13.0 ReTestItems runner
  stalled during inference (records of 2026-10-12 and 2026-10-13; later
  records ran ReTestItems items on 1.13.0).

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
contracts) governs D4 to D9. The open questions of section 5 on element types
and on layout-specific fast paths are answered by the evidence that groups C
and D require.
