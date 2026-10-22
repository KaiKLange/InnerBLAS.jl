# Open work

This document lists the open work. `doc/design.md` describes the current
kernels and `bench/README.md` the harness. When an item is done, it is
deleted here and its description goes into those documents, the docstrings
or the guide; the document is empty when no work is open.

Each item keeps the bits of the existing algorithms unless it says otherwise;
an item that changes association is a new explicit algorithm with its own
reference, depth bound and tests (`doc/design.md`, section 14). Performance
items are measured with the harness before and after the change.

## Measurements to repeat

- Compare every kernel with OpenBLAS and MKL on an x86 host and with OpenBLAS
  on an Apple M1, at one thread and with several callers, and restate the
  results in the README; no current record exists.
- Re-measure the profile tables of `src/tuning.jl` (tiles, row blocks, GEMM,
  rank-k and TRSM thresholds) on the current kernels. `TRSM_COLUMN_ORDERS`,
  `TRSM_LEFT_ORDER_THRESHOLDS` and the portable left entries of
  `TRSM_THRESHOLDS` come from one Xeon with the default tiles and depend on
  the cache sizes; they need a check on AArch64 and with the tiles of the
  AVX-512 and NEON profiles, which share `TRSM_LEFT_ORDER_THRESHOLDS`, and
  could be fields of a profile. Extend the NEON
  sweeps to strides, alignments, scalars and transpose variants, to a second
  AArch64 CPU and to concurrent callers. Validate caller-weighted ComplexF32
  row blocks on held-out shapes. A profile needs held-out shapes, numerical
  checks and a bounded worst-case slowdown.
- Implement the reserved cache-block sweep of `bench/tune_gemm.jl` for `mc`,
  `kc`, `nc` and the thresholds, with several caller counts; `kc` stays
  explicit because it changes the association. Report image size and
  first-call compilation alongside throughput.

## Performance

- **Factorization panels.** The upper panel of a complex `potrf!` takes 1.3
  to 1.9 times as long as OpenBLAS at orders 32 to 512 (Float64 and Float32
  0.6 to 1.0), and a complex `getrf!` 1.1 to 1.6 times, mostly in the
  updates by the default complex tile; the pivot sums of `potrf!` are
  scalar chains.
- **QR.** The blocked form is slower than the unblocked vectorized form below
  order 96; a size rule between them is an explicit algorithm, since their
  bits differ.
- **TRMM.** The vectorized left product with `op(A)` transposed keeps the
  inner products in lanes of TRMV, one reduction per element: 1.8 to 6
  times OpenBLAS for Float64 and up to 8 times for complex types at order
  1024, where `Packed`, with the bits of the reference, takes 1.2 to 1.9
  times. The default tile packs at 0.4 of the peak of the Xeon against
  0.75 for the tile of the AVX-512 profile; `Tuned` does not cover `trmm!`.
  TRTRI, POTRI and SYGST call `trmm!` without a workspace, so they do not
  pack.
- **SYMM and HEMM.** The unpacked tiles load the other triangle of `A` one
  element at a time, and its broadcast elements on the right take the branch
  of the view one at a time: about 2.5 times the packed time on the left
  and 5 times on the right at order 200. A loader that transposes blocks of
  the stored rows in registers, as the transposed TRSM tiles do, would load
  it by vectors.
- **SYMV and HEMV.** Real `symv!` takes 1.15 to 1.9 times as long as
  OpenBLAS (Float64, orders 32 to 2048), most at small orders; the column
  updates load and store the accumulators once per group of 8 columns.
- **Level 2 remainders.** The leftover columns of column-streaming GEMV
  run one at a time; groups of halving width, as the transposed form takes,
  were up to 1.3 times slower for ComplexF64 through a closure.
  TRSV with `op(A)` transposed and a strided `x` runs the reference loops,
  since the tiles of `trsm!` store `x` by its address.
- **Strided operands of products.** `trsm!` on the right with a strided `A`
  and every solve with a `B` without unit-stride columns run the reference
  loops, since the packed driver reads `A` on the right and solves `B` in
  place by their addresses; a copy in the workspace would serve them.
- **Small outputs with long inner dimensions.** One fused chain per element
  of `C` limits products whose output is smaller than a tile; overlapping the
  `kc` blocks would change the association and is a new algorithm.
- **Rank-k diagonal tiles.** Packed crossings use one lane tile only for
  complex tiles of two vectors; real tiles and other row counts still run
  one-vector pieces. Re-measure the x86 rank-k thresholds afterwards.
- **GEMM NN form.** With the default tile the NN form takes longer than NT at
  small and medium orders on x86 and AArch64; the cause is not isolated.
- **TRSM.** Multi-column transposed left tiles read `op(A)` one element at a
  time; a W×W register transpose, as TRSV uses, and a check of the AVX-512
  left row-solve spills.
- **Packing selection.** Both-transposed GEMM shapes are poorly modeled by one
  set of lower bounds; compare a small shape rule, and partial packing only
  where it removes measured excess copying.
- **Profile measurement.** `measure_gemm_profile` has no stability margin
  that favors the earlier tile, and times row blocks at power-of-two strides.
- **Smaller candidates, measured first.** The GEMV column form over row panels
  for tall `A`; lane-width masks in `rget_partial`; single loads in complex
  gathers; a bound on the `nrm2_has_small` scan; the complex IAMAX shuffles;
  shared B broadcasts for row-block tiles of several vectors; vectorized
  tails of the TRSV and TRMV column forms.
- **Compile cost and image size.** The inferred code of the inline helpers,
  with `trsm_solve_left!` the largest group, dominates the image; candidates
  are fewer inline forwarders in the tile code, one generated substitution
  direction, fewer narrow column tiles, and type parameters only for the
  costly forms. Profile first-call latency is open, and `bench/budget.jl` has
  no case per flag pair of a profile, no committed baseline and no failure on
  growth. Preferences that select the image contents are an option. The tiled `trmm!` and the
  factorization panels added 9.7 MB (241.7 to 251.4 MB) and 19 s of
  precompilation.

## Kernels and interfaces

- Banded and packed-storage BLAS, each with its own storage mapping and a
  name without "Packed", when a caller needs them.
- Derivatives.
  - Pullback kernels of the triple products, with stated compositions,
    when a caller needs one outside Enzyme; the Enzyme rules differentiate
    their chains of factors by the product rule with `gemm!`.
  - Pullbacks of the level 1 and level 2 kernels, short compositions, when
    a caller needs them outside Enzyme.
  - A rule for `sumsq`, which returns scaled accumulators whose derivative
    depends on the accumulator that takes each element, when a caller needs
    it.
  - Derivatives of eigendecompositions need an eigensolver, which the
    package does not have.

## Tests

- Generate from the kernel contract table the remaining cross-cutting checks:
  the default call against the call with `default_algorithm`, allocation, GC
  frames, concurrent calls, the workspace offset and guard protocol, the
  exceptional values and the scalar rules. Until then, add the symmetric,
  triangular-product and factorization kernels to the guard-page reads, the
  workspace tests, the exceptional-value tests and the GC-frame items.
- Static checks: JET reports of method errors and runtime dispatch on the
  entry points, a lint of `src/` for `muladd`, `@fastmath`, `@simd` and
  reassociating sums, and IR checks of every reduction.
- A seeded differential fuzzing item behind a test argument, run weekly, over
  shapes, layouts, odd tiles, small blocks and scalars, with the NRM2
  group-kind oracle and `Nrm2Sequential` at other parameters.
- Committed digests of `dev/hash_outputs.jl`, checked in CI on x86 and on
  AArch64 and tied to a version of the arithmetic contract, so that the
  cross-machine promise has a test.
- More layouts in the test catalogue: complex reinterpretations of real
  matrices, `Memory`, read-only arrays, reversed and zero strides, with an
  allocation check per kernel over the variants.
- Projection checks of large products in the tests and the harness.
- A static check that default and table tiles fit the register budget or are
  listed exceptions.
- One table of precompiled calls that the workload and its reuse test share;
  a check of documentation links.
- A shorter push suite: a pinned profile in the per-push `Tuned` items and
  reduced tile grids on push, the full grids weekly.

## Harness and CI

- Suites for `trsm!`, `trsv!` and `trmv!`: both sides, all flags, narrow and
  wide `B`, power-of-two and odd leading dimensions.
- The weekly smoke run of the `symm`, `triangular` and `factorization`
  suites, uploaded records and reports, and a budget gate.
- One declared output per benchmark kernel instead of per-method overloads
  of `output_bytes`; a record schema version with a validator and an
  end-to-end test of `bench/run.jl`; the stream kernels of
  `bench/calibration.jl` take pointers inside `GC.@preserve`; the library
  backend scales a complex vector by a real scalar with `zdscal`/`csscal`.
- Cold-cache operand rings, and further backends (Accelerate, BLIS,
  Octavian, StaticArrays) in isolated processes with verified one-thread
  operation.
- CI jobs for the codegen items with named targets, an AArch64 tier, and a
  weekly run against the lower compatibility bounds of the dependencies.

## Documentation and release

- The README states the supported platforms, the CI coverage and the
  floating-point environment rule.
- Deployment of the Documenter site: the Docs workflow deploys to the
  gh-pages branch on a manual trigger, which needs GitHub Pages enabled for
  that branch.
- Registration: a version, a NEWS file and citation metadata.

## Research directions

Distinct arithmetic contracts (dot-form GEMM, compensated and binned sums,
an optional relaxed algorithm), each with its association, depth bound and
reproducibility limits stated and without changing the defaults; a
deterministic threading layer as a separate package; a per-caller
cache-blocking planner; machine-checked depth counts; a scaled complex
division option; matrix hardware such as Arm SME; small fixed-size products
with a portable contract; and package images without inlining-only IR in
Julia itself.

## Design questions

These questions need evidence:

- Which workloads justify additional specializations or precompiled profiles?
  Measure first-call and package-image costs as well as steady-state gains.
- Can one portable register budget account for scalar broadcasts and compiler
  splitting consistently across x86 and AArch64? Use generated code and the
  multi-machine default sweep before changing reduction defaults.
- Can additional layout-specific fast paths preserve the same arithmetic?
  Require bitwise comparison with the selected algorithm across layouts,
  including transposed TRMV's lane grouping.
- Which additional element types justify optimized paths? Preserve generic
  correctness and the arithmetic-dependent allocation contract.
