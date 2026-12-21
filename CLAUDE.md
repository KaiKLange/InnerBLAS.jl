# Repository guide

This file defines repository-wide rules for InnerBLAS.jl.

## Package scope

InnerBLAS.jl is a pure-Julia package of dense linear-algebra kernels for use
inside threaded code. Kernels run on the calling thread and use Julia
arithmetic. External BLAS and LAPACK libraries serve as test references
and benchmark backends. The workspace and algorithm rules below specify
when an entry point can allocate or consult process state.

## Commands

- Instantiate with `Pkg.instantiate()` and run the suite with `Pkg.test()`.
  Run a subset with `Pkg.test(test_args=["gemv", "SIMD"])`: each argument is a
  regular expression matched against test item names.
- Parameter sweeps (every tuning candidate tile, the shipped profiles, the
  remaining element types of the stride and contract checks) are opt-in with
  `test_args=["--sweep"]` and run weekly on CI; run them after changing a
  tile, a driver or a profile. `--shard=k/n` keeps the items of the
  selection that a hash of the name puts in shard `k` of `n`; CI runs the
  sweeps in twelve such jobs. The sweeps include seeded differential items
  (`test_args=["--sweep", "fuzz"]`), whose cases follow the environment
  variable `INNERBLAS_FUZZ_SEED`.
- CI domains use explicit test tags, selected with `--group=products`,
  `--group=structured`, `--group=compositions`, `--group=enzyme`,
  `--group=enzyme_factorizations`, `--group=contracts` or `--group=other`.
  Every test item has exactly one domain tag. Allocation checks also carry
  `:allocation`, including `@allocated` checks, and `--tag=allocation` selects
  them independently of their names. Exhaustive tile, profile and guard-page
  grids carry `:sweep`; bounded guard regressions remain in the default suite.
- `test_args=["--workers=N"]` runs the items in N worker processes of two
  threads each (`RETESTITEMS_NWORKER_THREADS` sets another count), which
  compile in parallel: 8 on a 16-core machine with 128 GB, 2 on an M1
  laptop. The default, 0, runs them serially in the test process;
  profiling and timing use it. CI runs one worker per job, which restarts
  when memory runs low. One CI job per Julia version and bounds-check
  setting builds the package image for the CPU target `haswell`
  (`test_args=["--load-only"]`), and the test jobs restore it from a cache
  of the run.
- Native-code quality checks are opt-in: use `test_args=["--codegen"]` and
  `julia_args=["--check-bounds=auto"]`. Other test arguments filter names in
  the selected group. Default runs retain correctness and allocation checks.
- CI runs the tests with bounds checks forced on, except the generic-x86
  job and the weekly allocation jobs for the default and sweep tiers, which
  use automatic bounds checks.
  `Pkg.test` inherits the
  setting of the session; pass `julia_args=["--check-bounds=yes"]` to run the
  tests as CI does.
- The package image is built with one image thread, which
  `src/precompile.jl` sets for the precompilation of the package whatever
  `JULIA_IMAGE_THREADS` holds. For timings and memory use by source revision,
  build flags and partition count, see [the Xeon image measurements](bench/results/2026-11-26_image_size.md).
- Tests use ReTestItems. Test files must end in `_tests.jl` and contain
  `@testitem` definitions.
- The repository uses BlueStyle, but CI has no separate formatting check.

## Git policy

Commit finished work locally to `main`. Push only when the user explicitly
asks for a push in the current message. Push once for that request. A
follow-up commit, including a CI fix, needs a new request. Report a failing
run and the local fix. Changes confined to `doc/`, Markdown, `LICENSE` or
`bench/results/` skip the push and pull-request test jobs. Other pushes
to `main` run the default suite on the current Julia release with four
threads. Weekly and manual runs replace that configuration with the ones
listed below.
Before a commit, run the test items relevant to the change locally, on the
exact tree to be committed.
Weekly Linux jobs cover the minimum Julia version, one thread, allocation
checks with automatic bounds checks, parameter sweeps, cross-architecture
arithmetic digests and the harness smoke run. A separate weekly workflow
measures the line coverage of the default suite. Fix a failing CI run
locally before further changes, and leave the push to the user. Keep separate changes in separate commits, and
do not commit when a check fails.

## Design requirements

- A kernel runs on the calling thread. It never starts tasks or threads.
- With a concrete resolved algorithm and sufficient caller-owned workspace,
  the numerical kernel allocates nothing for non-allocating element arithmetic.
  Every public kernel has an AllocCheck test (`check_allocs`) of an
  allocation-free form. Level 3 calls with an optional workspace can borrow
  task-local scratch under the conditions in `task_workspace`. First use and
  growth can allocate. Products on a triangle use eight times the usual
  work threshold. For types such as `BigFloat`, element arithmetic allocates
  and compositions can require typed intermediates outside the byte workspace.
  Workspace queries return sufficient sizes. Document mandatory minima and
  any optional buffers or fallback schedules, and reject insufficient storage
  for the selected method.
- Pass blocking parameters and register tiles to the arithmetic kernels as
  arguments or fields. The convenience layer can cache explicit `Tuned()`
  selection and the plain GEMM tile described below. Element types such as
  `BigFloat` can depend on their own precision and rounding settings.
- A choice that changes floating-point association, such as a block edge, an
  unroll width or an accumulator count, is a stated input. For fixed inputs and
  parameters and floating-point environment, a kernel returns bitwise identical
  results on every call and on every machine, except that the sign and payload
  of an arithmetic NaN are unspecified. Fast, including inside a wrapper or
  composition, is an explicit exception: it permits reassociation and trailing-bit
  differences across targets, layouts, workspace choices and package versions.
  It preserves compute precision, robust arithmetic, exceptional-value and
  zero-scalar handling, structure, pivot rules and partial-output behavior.
  Integer overflow and dual-number branch rules remain separate contracts.
- Reproducibility holds within one release. A minor release may change the
  schedule that a default algorithm selects when measurements favor another,
  and states the change. Equal bits between different kernels, between a call
  with and without a workspace, or between a profile and the default are a
  contract only where a docstring states them; a faster schedule replaces
  them otherwise, and tests then compare with error bounds.
- Ordinary primal entry points use `Fast()` when the caller omits the
  algorithm. Direct pullbacks have their own documented defaults. Use
  `default_algorithm(kernel, ...)` for the portable reproducible schedule.
  On x86-64, GEMM with unprofiled Fast, with `Fast()` or without an
  algorithm, can time two bitwise-equivalent tiles once per BLAS element
  type per process. Only a call without a workspace initiates timing. The
  wide tile applies to eligible shapes if its time is below 90% of the
  default tile's time. Other algorithms, including Fast with a profile,
  bypass this choice. The vector
  width is fixed in bytes, 64 (`DEFAULT_VECTOR_BYTES`), or 32 (`narrow_width`)
  for a kernel whose operands and scalar broadcasts of one vector exceed the
  nominal register budget of 384 bytes at 64. This is a design heuristic,
  not a strict live-register ceiling: measured exceptions include complex
  dot, GEMV, TRSV and IAMAX; broadcasts can occupy one hardware register
  rather than one logical vector. Complex AXPY and SCAL retain 64-byte
  nominal widths (128-byte interleaved vectors); full-logical-vector counts
  can exceed the budget. `doc/design.md`, section 3, records these
  qualifications.
- Parameters tuned to a machine are an input, never a default, except the
  timed tile of `gemm!` with unprofiled Fast (`PLAIN_WIDE_TILE`). A caller
  obtains them once, from the table keyed by a register file that the caller
  names or a setup-time detector outside the kernels selects, or from a
  measurement on the host (doc/design.md, section 10), and passes them as the
  algorithm argument, as it passes a workspace. Records store the parameters
  of every call, and a reproducible algorithm with the same parameters on another machine
  gives the same bits, because LLVM splits wide vectors into the hardware's without
  changing any lane's arithmetic. Tuning measures the host rather than
  detecting it: a value read from the host at compile time is captured once in
  the package image, which a multi-target image carries to other CPUs, and a
  value read at run time describes the host, not the code variant that Julia
  loaded, which can be narrower than the host supports. The kernels keep no
  process state; a convenience layer above them may resolve a tuned profile
  once per process, where measurements show a gain that a default call would
  notice.
- Kernels mutate their output in place and follow BLAS conventions: products
  take `alpha` and `beta`, and `beta == 0` overwrites the output without reading
  it, so NaN or uninitialized values in the output do not propagate.
- A kernel computes in `T`, the promotion of the element types of its array
  arguments. Scalars are converted at entry: a real scalar to `real(T)`, so it
  stays real, and a complex scalar to `T`. The kernel computes with the
  converted value. A complex scalar with a nonzero imaginary part for a real
  `T`, or a complex `T` with a real output, raises an `ArgumentError`. The
  one exception is the explicit algorithm `Widened{F}(inner)`, which
  computes in `promote_type(F, T)` and rounds each output store to its
  storage type. Rank-2k products store twice and blocked products store once
  per inner block; compositions can also round intermediates. Widening is
  supported over `Reference()` where the kernel accepts it; it is not
  supported by `rotg`, primal factorizations and inverses, factor solves and
  their pullbacks, or the QR pullback. It is also supported
  over `Vectorized{W,U}()` for the dot products, `gemv!`, `trsv!`, `trmv!`
  and `trmm!`, whose width `W` counts lanes of the resolved compute type,
  with kernel-specific default widths; and over the tiled algorithms
  for `gemm!`, `symm!`, `hemm!`, triangle and rank-k products and `trsm!`.
  `Widened{F}(Fast())` selects existing widened implementations where
  supported. No default algorithm widens.
- Arrays that a kernel only reads may alias each other, wholly or in part,
  and give the bits of separate copies (with `Fast`, of copies at the same
  addresses). An array that a kernel writes, its output, an operand updated
  in place or a workspace, must not alias another argument unless the
  kernel's docstring states otherwise, as in BLAS. A written array whose own
  elements share memory, such as a view with a step of 0, raises an
  `ArgumentError`.
- Kernels are generic over element type. Real and complex element types are
  both supported; a kernel for real numbers only must say so and raise an
  explicit error otherwise.
- A fast path for unit-stride arrays is selected by dispatch. Other strided
  arrays take a correct generic path.
- Unsupported inputs raise an explicit error. Correct general behavior is kept
  even when no current caller uses it.
- Measure performance before optimizing, and keep a simple reference
  implementation for every optimized kernel.
- Do not depend on LoopVectorization.jl. Explicit SIMD goes through SIMD.jl.

## Tests

- Compare each kernel with `LinearAlgebra.BLAS` or `LinearAlgebra.LAPACK` at one
  BLAS thread, using a tolerance scaled by the problem size and the element
  type's epsilon. Summation order differs from the reference, so bitwise
  equality with the reference is not expected.
- Cover every size from zero up to at least three times the kernel's unroll
  width, as well as larger random sizes, because most defects are in remainder
  handling.
- Cover non-unit strides, views, and every transpose and conjugation variant.
- Check `beta == 0` with a NaN-filled output.
- For an element type that BLAS does not support, the comparison with BLAS
  is replaced: Float16 against BLAS on Float32 or Float64 copies, with a
  bound for the two precisions (`storage_bound`); integers exactly against
  Int128 or BigInt; dual numbers by value against BLAS and by tangent against
  BLAS of `dA*B + A*dB`. The reference kernel comparison stays.

## Design documents

- `doc/src/`: the Documenter site. `guide.md` is the guide for users:
  conventions, the kernels by family, workspace, algorithms, profiles,
  reproducibility, element types, threaded use, accuracy queries and errors.
  The pages in `reference/` collect the docstrings of every public name by
  family. Build it with `julia --project=doc doc/make.jl` after
  `Pkg.instantiate()` in that environment; the build runs the guide's
  examples and fails on a public name missing from the pages, on a broken
  cross-reference and on an example that raises. The Docs workflow builds
  and deploys it on a manual trigger only.
- `doc/design.md`: the current kernel contracts, the test requirements, the
  drivers of each family, profiles, factorizations, and the rules for
  changing a kernel.
- `bench/README.md`: the measurement harness, CI, and the comparisons with
  other BLAS libraries. `bench/results/` holds the report, scripts and
  environment files of each measurement record; the data files of the
  records are on the branch `records` under the same paths, and
  `dev/records.sh` fetches and archives them.
- `doc/implementation_plan.md`: the open work, and nothing else.
- `doc/theory/theory.tex`: the theory behind the kernels: floating-point
  rounding-error analysis and the test tolerances derived from it, the
  residual bounds of the factorizations, inverses and solves, the machine
  and roofline models, and the design of vector, matrix-vector and blocked
  matrix kernels. Build it with `latexmk` in `doc/theory`; the PDF is written
  to `doc/theory/build/`. The README links to the built PDF on the branch
  `records`: after a change of the theory, run `dev/records.sh theory`, which
  builds it and adds it to that branch.

## Prose

Use simple technical English in documentation, comments, docstrings, errors,
and test names. State the current behavior, assumptions, limits, and reason for
a constraint. Describe the current system without development narrative. When
implementing features from plan documents, delete all stale references in
that document afterwards and move description into relevant documentation. Plan
documents should shrink down to zero bytes when the plan is complete. Keep
comments for information that the code does not state directly. Examples,
benchmark inputs and validation procedures must be reproducible from this
repository without data or infrastructure from another project.
