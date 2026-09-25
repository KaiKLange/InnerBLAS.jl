# Repository guide

This file defines repository-wide rules for InnerBLAS.jl.

## Package scope

InnerBLAS.jl is a pure-Julia package of dense linear-algebra kernels for use
inside threaded code. Each kernel is single-threaded, non-allocating, and free
of global state. The package does not wrap or call an external BLAS or LAPACK
library, except as a test reference.

## Commands

- Instantiate with `Pkg.instantiate()` and run the suite with `Pkg.test()`.
- Tests use ReTestItems. Test files must end in `_tests.jl` and contain
  `@testitem` definitions.
- The repository uses BlueStyle, but CI has no separate formatting check.

## Git policy

Finished work may be committed and pushed directly to `main`. Run the suite on
the exact tree to be committed, keep separate changes in separate commits, and
do not commit when a check fails.

## Design requirements

- A kernel runs on the calling thread. It never starts tasks or threads.
- A kernel allocates nothing. Every exported kernel has an AllocCheck
  `@check_allocs` test. A kernel that needs scratch memory takes a workspace
  argument, and a companion function returns the required workspace size for
  given dimensions and parameters. The kernel checks that the workspace is
  large enough and raises an explicit error when it is not.
- No global mutable state. Blocking parameters, register-tile sizes and similar
  choices are arguments or fields of an argument, never module-level mutable
  values and never read from the environment.
- A choice that changes floating-point association, such as a block edge, an
  unroll width or an accumulator count, is a stated input. For fixed inputs and
  parameters a kernel returns bitwise identical results on every call.
- Kernels mutate their output in place and follow BLAS conventions: products
  take `alpha` and `beta`, and `beta == 0` overwrites the output without reading
  it, so NaN or uninitialized values in the output do not propagate.
- Arguments that alias each other are unsupported unless a kernel's docstring
  states otherwise, as in BLAS.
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

## Prose

Use simple technical English in documentation, comments, docstrings, errors,
and test names. State the current behavior, assumptions, limits, and reason for
a constraint. Describe the current system without development narrative. Keep
comments for information that the code does not state directly.
