# Kernel design

Use this document to trace a call through the implementation or to check a
proposed kernel change. The [user guide](src/guide.md) introduces the API,
and the docstrings define the call contracts. The [theory](theory/theory.tex)
derives the models and bounds. The [benchmark guide](../bench/README.md)
explains how to measure a workload.

Every operation has a reference implementation and numerical tests.
Optimized paths target four BLAS element types. The scalar rotation
constructor `rotg` uses reference arithmetic. Factorizations combine
vectorized kernels with partly scalar panels. Important numerical limits
include algorithm-dependent norm saturation, first-NaN IAMAX selection,
storage rounding in mixed-precision triangular solves and possible
intermediate overflow in complex division for extreme divisors.

Performance targets are acceptance criteria. To assess a particular
workload, measure the current source on the target machine. Dated reports
in [bench/results](../bench/results/) describe the revisions they measured.
Their data files live at the same paths on the `records` branch.

## From a call to arithmetic

A numerical call combines four independent choices: the mathematical operation,
the storage of its operands, the compute precision, and the order of arithmetic.
The public entry validates shapes, flags, element types and scalar conversions
before writing output. An algorithm argument supplies the schedule and any
blocking parameters; workspace availability and supported access patterns
select an implementation of that algorithm.

The implementation separates these responsibilities:

| Layer | Responsibility | Main definitions |
|:--|:--|:--|
| Precision and scalar arithmetic | Resolve compute types, conversions, fusion and robust division | `arithmetic.jl`, `widened.jl`, `integers.jl`, `simd/arithmetic.jl` |
| Storage access | Classify each operand, form addresses and perform masked loads/stores | `layout.jl`, `slices.jl`, `simd/addresses.jl`, `simd/loads.jl`, `simd/block_access.jl` |
| Structure | Interpret transpose, triangle and real or unit diagonal semantics | `flags.jl` and the family-specific access views |
| Arithmetic schedule | Visit reduction terms, register tiles, blocks or substitution steps | `reference/`, `level1/`, `level2/`, `level3/` |
| Policy resolution | Map defaults, Fast and inner roles to supported algorithms | `defaults.jl`, `fast*.jl`, `algorithm_roles.jl` |
| Scratch storage | Partition caller-owned bytes into aligned buffers and views | `workspace.jl` and family workspace queries |
| Machine-specific setup | Supply named tables or measured parameters outside kernels | `tuning.jl`, `tuned.jl` |

A layout label describes access, not precision or permission to reassociate.
`layout` gates native BLAS arithmetic paths; `storage_layout` also describes
narrow and integer storage for paths that convert on load. Kernel-specific
capability checks decide which combinations are supported. A generic fallback
uses indexing and preserves the selected arithmetic contract.

For some arrays, including views of reinterpreted storage, alignment is
known only at run time. Each operand may then have any of three layouts.
Dispatching directly on all combinations can allocate. Instead,
`common_layout` takes the minimum of integer ranks, from generic through
non-unit stride to unit stride.

Level 2 kernels that need each operand's layout separately use the common
layout to narrow the choices. If all operands are strided, `strided_layout`
checks each first stride. Otherwise, `settled_layout` uses generic access
for every operand whose type does not guarantee alignment. This limits
each operand type to at most two outcomes without changing the arithmetic.

Drivers own blocking and dependency order. Tiles own local arithmetic; access
helpers carry the stored triangle and diagonal rules to those tiles. A
composition passes explicit inner algorithms and partitions its workspace
before invoking kernels. Workspace and accuracy queries must cover the same
resolved choices as execution, including fallbacks that a type-only query
cannot distinguish. Derivative rules reuse these choices while applying their
own product, solve and structural projection formulas.

## Conventions and scope

Use **kernel** for the numerical operation, **driver** for the loops that
select and visit blocks, **microkernel** for the computation of a register tile,
and **profile** for an explicit collection of algorithm parameters. A **lane**
is one element of a SIMD vector. `W` counts elements; for a complex tile,
each real or imaginary component vector has `W` lanes. `R` is the number of
vectors of rows, `NR` the number of columns, `KU` the inner-loop unroll count,
and `KB` the row-load block size. Cache block sizes are `mc`, `kc`, and `nc`.
The row-load block `KB` changes data access; the inner block `kc` changes the
association of GEMM and rank-k updates.

`op(A)` denotes the stored matrix, its transpose, or its conjugate transpose,
selected by `'N'`, `'T'`, or `'C'`. Dimensions refer to `op(A)` unless stated
otherwise. Use bytes for storage, elements for dimensions, seconds per call
for latency, and a stated ratio of times for comparisons. A ratio below one
means that the numerator takes less time. KiB and MiB mean powers of two.

The imaginary-alpha contribution is evaluated first in complex `fma_axpy`.
This is a fixed arithmetic convention shared by its scalar and SIMD forms,
not a claim that the order is faster on every target.

Use **storage type** for an array's element type and **compute type** for the
resolved arithmetic type. **Native precision** means promotion of array element
types without an explicit widening policy. A **store** converts a computed
value to its destination type; it does not imply one store per final result.
Use **workspace** for caller-owned scratch bytes and **packed operand** for
reusable preprocessed input. `Packed` is a computation algorithm, not BLAS
packed-triangle storage. A **tangent** is a forward directional derivative;
a **cotangent** is a reverse contribution in the real inner-product convention.

The table lists **reproducible defaults** for matching BLAS element types.
Pass the result of `default_algorithm` to select one. Omitting the algorithm
selects [Fast](src/fast_policy.md) for ordinary primal calls. Direct
pullbacks use their reproducible defaults.

| Family | Operations | Reproducible default |
| --- | --- | --- |
| Vector movement and updates | `copy!`, `swap!`, `fill!`, `scal!`, `axpy!`, `axpby!`, `rot!` | `Vectorized`; `Streaming` for `copy!` and `fill!` |
| Vector reductions | `dot`, `dotc`, `dotu`, `asum`, `iamax`, `nrm2`, `sumsq`, `axpy_dot!` | `Vectorized` |
| Scalar rotation | `rotg` | `Reference` |
| Matrix–vector operations | `gemv!`, `symv!`, `hemv!`, `ger!`, `geru!`, `gerc!`, `syr!`, `her!`, `syr2!`, `her2!`, `trsv!`, `trmv!` | `Vectorized` |
| Matrix products | `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!` | `BySize` |
| Triangular matrix solve | `trsm!` | `Sided` containing two `BySize` algorithms |
| Triangular matrix product | `trmm!` | `Vectorized`, that of `trmv!`; `BySize` and `Tuned()` with its bits |
| Factorizations | `potrf!`, `getrf!`, `geqrf!` | `Blocked` composing the defaults of `herk!` or `gemm!` and `trsm!`; `Unblocked` composing the defaults of `nrm2`, `gemv!` and `gerc!` |
| Inverses and solves | `trtri!`, `potri!`, `potrs!`, `getrs!` | `Blocked` composing the defaults of `gemm!`, `trsm!` and `trmm!`; the default `Sided` of `trsm!` for the solves |
| Batches | `nrm2_batch!`, `gemv_batch!`, `ger_batch!`, `gerc_batch!`, `trsv_batch!` | the default of the kernel of one problem; `nrm2_batch!` with an `r` whose element type is not the real type of `X` takes `Reference()` |
| Triple products | `sycong!`, `hecong!`, `sy2cong!`, `he2cong!`, `pocong!`, `gemm3!`, `gemmw!`, `syrkw!`, `herkw!`, `sygst!`, `hegst!` | `BySize`, that of `gemm!`, for the composed kernels |
| Pullbacks | `gemm_pullback_a!`, `gemm_pullback_b!`, `trsm_pullback!`, `trmm_pullback!`, `symm_pullback_a!`, `symm_pullback_b!`, `hemm_pullback_a!`, `hemm_pullback_b!`, `syrk_pullback!`, `herk_pullback!`, `potrf_pullback!`, `potrs_pullback!`, `getrf_pullback!`, `getrs_pullback!`, `trtri_pullback!`, `potri_pullback!`, `geqrf_pullback!` | that of `gemm!`; `Unblocked`, that of `geqrf!`, for `geqrf_pullback!`, which also takes `Blocked` |

The BLAS element types are `Float32`, `Float64`, `ComplexF32`, and
`ComplexF64`. Other supported types and mixed element types use the generic
reference implementations by default. Public names are qualified, as in
`InnerBLAS.gemm!`, to avoid clashes with Base and LinearAlgebra.

## Rules

1. Kernels run on the calling thread. Given a concrete algorithm, enough
   caller-owned workspace and nonallocating element arithmetic, they
   allocate nothing. Compositions can require typed intermediates when
   the compute type cannot be stored in the byte workspace. The entry
   layer handles process state for `Tuned()` and the x86-64 GEMM tile
   choice of unprofiled Fast. Eligible Fast calls may borrow task-local storage, which
   can allocate on first use or growth.
2. Each operation has a reference implementation: a plain loop or a composition
   of reference kernels. Primitive loops live in `src/reference/`; compositions
   live with their public family. Explicit real operations fix complex
   arithmetic, fusion, and summation order.
3. Parameters that affect the arithmetic of a reproducible algorithm are
   explicit inputs. Its default parameters are machine-independent. Reproducibility assumes the same inputs, algorithm
   parameters, and floating-point environment; arithmetic NaN signs and
   payloads are unspecified. Fast, also inside wrappers and compositions,
   permits trailing-bit differences under the limits in section 14.

## 1. Common test requirements

Every kernel is tested as AGENTS.md requires: against the reference kernel and
`LinearAlgebra.BLAS`; for every size up to three times its unroll width, that is
every `n` from 0 to `3·U·W` elements for an unroll width of `U` vectors of `W`
lanes, and for larger random sizes; with strided inputs and with views,
including a view offset by one element so that the data does not start on an
aligned address; for every transpose and conjugation variant; with `beta == 0`
and a NaN-filled output; with an AllocCheck test (`check_allocs`) for element
types whose arithmetic does not allocate; and for identical results on repeated
calls with the same inputs and parameters. The rules below state the accuracy
check of each kind of operation, the degenerate cases, the workspace, and
concurrent calls.

For an element type that `LinearAlgebra.BLAS` does not support, the test
against the library takes a substitute. Float16 and ComplexF16 compare with
the library on Float32 or Float64 copies of the operands, allowing for the
error of each computation. Tests of widened products use `storage_bound`,
which combines `γ(D)` of the compute type with the storage roundings of the
output type. The derivation and its underflow limits are in the theory's
section "Compute precision and storage precision". Integer types compare
exactly with a reference in `Int128` for integers of at most 32 bits and in
`BigInt` for wider ones (`reference_type`). Dual numbers compare by value with
the library on the values and by tangent with the library's result for
`dA*B + A*dB`, in the same bound as the values. The output that a kernel must
not read is filled with `poison_value(T)`: NaN in every component of a
floating-point type, and in the value and every partial of a dual number, and
`typemin` of an integer type. `bits_equal` compares numbers component by
component (`components`), so the sign of a zero and the bits of a NaN count
in every component, including the partials of a dual number. The comparison
with the reference kernel is the same for every element type.

Use explicit local seeds for randomized regression cases. The main, tile,
packed and BySize GEMM, main and view GEMV, GER, rank-k and main triangular
suites use `StableRNG` and explicit component samplers; complex normal inputs
are built from alternating real-component draws. This fixes input generation
independently of Julia's complex sampler. Matrix stride, workspace and
concurrency tests, profile-edge sweeps and randomized Tuned checks use the
same convention. Scalar, Float16 arithmetic, SIMD, vectorized and tuning tests
also use stable seeds, with explicit real components for complex samples.
Contract regression inputs are pinned, and structural layout, wrapper and
argument-error fixtures are deterministic. The fixtures of the main harness
suites (`bench/kernels.jl` and the scripts that pass it a generator) also use
StableRNG and explicit real components. The study and budget scripts of the
harness, and the test items that drive them, use seeded Xoshiro or
MersenneTwister generators and Julia's samplers; their inputs are not fixed
across Julia versions. A local seed alone is not a cross-version
stability claim; the RNG and component sampling convention are part of the
fixture.

### Products and reductions

For a product with inner dimension `k`, the elementwise check is

    |Ĉ - C| <= K γ(D) S + (1 + γ(D))/2 · μ η,
    S = |α| |op(A)| |op(B)| + |β| |C₀|,
    γ(D) = D u / (1 - D u),   u = eps(real(T)) / 2,   η = nextfloat(zero(real(T))).

The depth `D`, factor `K` and underflow allowance `μ` follow the actual
operations, as derived in `doc/theory/chapters/error_analysis.tex`.

- Compute `C` and `S` in higher precision: Float64 for Float32 data, and
  BigFloat for Float64 data. Float64 reference calls pass no algorithm and
  run `Fast()`; BigFloat calls use the plain-loop reference of rule 2 on
  converted operands. The reference error must be negligible beside the bound.
  Computing `S` in the kernel's type can overflow or round to zero.
- Count every rounding on a path from an exact term to the output, including
  the final scaling and addition. A serial real inner product has depth `Dₛ =
  k`. A store `fma(α, s, β*C₀)` has depth `max(Dₛ + 1, 2)`; an unfused store
  has depth `max(Dₛ + 2, 2)`. Quick paths can have smaller depths. Each kernel
  comes with two functions, kept next to its implementation:
  `rounding_depth(kernel, alg, T, dims...)` returns `D`, including the store,
  for element type `T`, counted over real operations for a complex `T`; and
  `underflow_weight(kernel, alg, T, scalars..., dims...)` returns `μ`, with
  the scalars of the kernel: `α` for `axpy!`, `scal!` and `gemv!`, `α` and `β`
  for `axpby!`, `c` and `s` for `rot!`, none for the reductions. `K` depends
  only on `T`, `α` and `β` (below), so the test utilities compute it. The
  tests take `D` and `μ` from these functions, and the harness writes `D` into
  the `depth` field of the accuracy result of every row (`bench/check.jl`).
  The tests report the largest ratio of error to bound: a depth formula that
  is too loose shows as a small ratio, and one that is wrong as a ratio above
  one.
- Compare with `LinearAlgebra.BLAS` using `K (γ(D) + γ(D')) S` on inputs whose
  evaluation has no underflow or overflow. For classical arithmetic in the
  input precision, use `D' = k + 2` for a real product. A complex chain of
  `2k` real FMAs followed by complex scaling and addition is covered by `D' =
  2k + 3`, with `K = 2`. Each backend adapter states the arithmetic
  assumptions that justify its bound. These formulas do not cover arbitrary
  algorithms or reduced-precision accumulation. A comparison without a
  justified backend bound is diagnostic and cannot certify a benchmark's
  accuracy. The higher-precision check remains the primary test; subnormal
  data is checked against it directly. Kernels other than products state their
  own `D'` in their tests and in the backend adapters, the same value in both.
  `asum` uses `m` for a sum of `m` nonnegative terms in any order (`n` for a
  real and `2n` for a complex vector), with `K = 1`. `nrm2` uses `4m + 2`: at
  most four roundings per real component in a scaled sum of squares, then the
  square root and the scaling, an assumption about the library's algorithm
  that its adapter states. `rot!` uses the product bound with `k = 2`, each
  output being a sum of two products; `trsv!` and `trsm!` use residual bounds
  (section 12). For Float32 the library bound becomes loose near `k = 2^21`
  and undefined near `k = 2^24` (`2^23` for ComplexF32); such cases are
  flagged as in `bench/README.md`, section 1.3.
- For real products, `K = 1`. For complex products, `D` counts real operations:
  use `K = √2` when `α` and `β` are real, and `K = 2` otherwise. A real scalar
  keeps a real type after the conversion at entry (section 2), so the kernel
  omits the products with its imaginary part. A chain that
  adds both real products to one accumulator per component has depth `2k`
  before the store; the complex-product bound for a different arrangement
  cannot be reused without counting its depth.
- Count underflow errors where they occur and propagate them through later
  scalings. Each underflowing rounding adds at most `η/2`, carried through at
  most `D` later roundings, so the underflow term is `(1 + γ(D))/2 · μ η`,
  which is at most `μ η` when `D u <= 1/2`. For a real product that applies
  `α` after accumulation, `μ = |α| k + 2`. Blocked stores and complex
  arithmetic need their own counts. If `gemv!` first computes `α*x[j]`, its
  underflow error is amplified by the corresponding matrix entries.
- The bound assumes no overflow and `D u < 1`. Tests normally use `D u <=
  1/10` so the tolerance remains useful. At `D u >= 1`, `γ(D)` is undefined.
  Larger cases follow the accuracy policy of `bench/README.md`, section 1.3; a
  probabilistic estimate does not replace a deterministic correctness check.
- A level 1 reduction uses the same analysis: `dot` is one inner product, and
  `asum` is a sum of nonnegative terms (`2n` real terms for complex input).

The underflow weights of `axpy!`, `axpby!` and `scal!` are zero for empty
operations. Dimension and scalar validation still applies to these queries.

For a single final conversion to a narrower storage type, an arithmetic
error bound `E` and `|c| <= S` give a total error of at most
`(1 + u_s) E + u_s S + v η_s/2`, where `v = 1` for real storage and `√2`
for complex storage. For blocked products, `storage_roundings` bounds the
number of stores along a result's path. The `storage_bound` helper adds
`(1 + γ_c(D)) (1 + γ_s(r)) (μ_c η_c + r v η_s)/2` to the relative
bound, propagating both compute and storage underflow through later
roundings. It covers accumulated products with gradual underflow and no
overflow, provided `D u_c < 1` and `r u_s < 1`. A store count
alone does not bound triangular solves or compositions that multiply stored
intermediates by other operands.

### Reproducible test inputs

Randomized regression inputs use explicit seeds, in the kernel tests those of
StableRNGs. StableRNGs keeps real normal and uniform values, integer ranges
and index draws the same on every Julia version; a sample from a tuple and
Julia's complex samplers follow Julia's `Random`, as the streams of `Xoshiro`
(the harness tests, as the harness scripts that they run) and of
`MersenneTwister` do, and can change with the Julia version. A test that
draws through one of these asserts only what holds for every draw: a
comparison with a reference, a bound, or equal bits of two calls on the same
input. A test that needs the same values on every Julia version draws
through the stable samplers only; `TestUtils.test_randn` builds its complex
arrays from alternating real component draws in column-major order, divided
by `sqrt(real(T)(2))`. Error tests whose result does not depend on element
values use fixed inputs or unseeded draws.

### Floating-point environment

Accuracy and reproducibility checks use round-to-nearest, ties-to-even and
gradual underflow on every calling thread. The caller establishes this
environment; kernels neither inspect nor change it. Both settings are
per-thread hardware state: flush-to-zero is set by `set_zero_subnormals`, and
the rounding mode, which Julia's public interface does not change for
`Float32` and `Float64`, can still be changed through
`Base.Rounding.setrounding_raw`. The public `check_environment` checks
`get_zero_subnormals() == false` and `rounding(T) == RoundNearest` for both
types on the calling thread, on x86 also the rounding-control field of MXCSR,
which governs the vector instructions and which `rounding` does not read
there, and with `threads = true` on every thread of the default pool. The test utilities call it with `threads = true` before
the accuracy, reproducibility and concurrency tests, and the benchmark
harness before it measures. Reproducibility compares the
same element types, layouts, parameters and evaluation path. The sign and
payload of a NaN result of arithmetic are not part of the guarantee: they
depend on the instructions that the compiler selects, for example whether a
negation is applied to the NaN operand, and differ between the scalar and the
vector code of one kernel. A NaN that a kernel only moves, as in `copy!`,
keeps its bits.

### Exceptional values

The bound applies to finite results only. Tests with Inf and NaN place ±Inf
and NaN at chosen positions of the inputs and check that each output entry is
NaN where the reference kernel gives NaN, and ±Inf with the same sign where the
reference gives ±Inf. The finite entries of these tests are small enough that
no summation order overflows, so the expected class of each entry does not
depend on the order. Inputs near the overflow threshold are tested only for
kernels that promise not to overflow, such as `nrm2`.

A nonfinite scalar has a weaker rule. `α = NaN` gives NaN in every element
that a product writes, with every algorithm. For `α = ±Inf` the class of an
element depends on where the algorithm applies `α`. The reference kernels
scale the complete inner product and give ±Inf where it is nonzero. A blocked
product applies `α` to the sum of each block of the inner dimension, as the
packed drivers of `gemm!`, `symm!`, `hemm!` and the triangle and rank-k
products do for each `kc` terms, and adds the scaled block sums: block sums
of opposite sign give `Inf - Inf`, and a zero block sum gives `0 * Inf`, so
such an element is NaN. Every element is then ±Inf with the sign of the
reference, or NaN; none is finite where the reference is not. A product whose
inner dimension fits one block gives the class of the reference.

### Kernel-specific checks

- **Triangular solves** (`trsv!` and `trsm!`) are checked by a residual
  computed in higher precision. For real arithmetic without underflow, use
  `|b - T x̂| <= γ(d) |T| |x̂|`, with `d` derived for the evaluation order.
  Complex multiplication and division require separate local error bounds;
  underflow requires an additive allowance. The local-residual construction in
  the theory's triangular-solve section covers both cases. Each solver states
  these bounds before they are used in tests. Compare solutions with
  `LinearAlgebra.BLAS` on well-conditioned matrices, such as diagonally
  dominant ones; an ill-conditioned system can have a large forward error
  despite a small residual.
- **`nrm2`** is compared with a BigFloat result. The bound counts the square
  accumulation and the operations that combine the scaled accumulators.
  If the only inexact underflow is the final rescaling, use an absolute check
  `|r̂ - r| <= γ(D + c) r + η/2`, with `c` counted for the implementation.
  Any underflow in intermediate operations needs a separate propagated term.
  For a nonempty vector with `m` real components, the reference kernel's
  `rounding_depth` returns `m + 5 + t`, where `t` bounds the accumulator
  transfers, and its `underflow_weight` is 1. Both are zero for an empty
  vector. The derivation is in `src/reference/nrm2.jl`.
  A relative-only bound cannot cover subnormal norms: `[η, η]` has exact norm
  `√2η` and rounds to `η`. Tests include values near `floatmax(T)`, near
  `floatmin(T)` and in the subnormal range. The result must be nonzero
  whenever the correctly rounded norm is nonzero, and finite whenever the
  exact norm is at most `floatmax(T)` and `D u < 1`; a computed norm above
  `floatmax(T)` by no more than `γ(D)` is returned as `floatmax(T)`.
  Inf and NaN entries follow the rules of LAPACK 3.10.
- **`rotg`** is checked through identities of its outputs `(c, s, r)` for
  inputs `(a, b)`: `c² + |s|² = 1`, and the rotation applied to `(a, b)` gives
  `(r, 0)`. Real output, identity and residual bounds follow the scaling, sum
  of squares and divisions, including underflow (theory, real rotation
  bounds). Complex bounds cover zero inputs, common and separate input scales,
  and both core division branches. Error intervals determine which formulas
  can be selected at a boundary; the test uses the largest bound among them.
  Every finite accuracy-grid case must obtain a bound under its stated range
  conditions. Overflowing norms have separate checks. Cross-library
  comparisons use conditional bounds for safe-scaling and modulus/phase
  evaluations on moderate inputs (theory, library comparison bounds). Each
  implementation is checked against higher precision before comparing them
  with the sum of their bounds. Other library evaluations need their own
  derivation. All randomized rotation tests use stable streams and construct
  complex samples from real component draws. Trivial zero and axis-aligned
  cases and sign conventions follow LAPACK 3.10 `drotg` and `zrotg`, and are
  checked exactly. `rot!` uses the product check with `k = 2`.
- **`iamax`** is checked exactly. The result is the first index of the largest
  key, where the key is `|x[i]|` for real types and `|re(x[i])| + |im(x[i])|`
  for complex types, computed in `T` by the same formula as the reference. The
  inputs contain ties: a repeated maximum in different vector lanes, in
  different accumulators, in different unrolled blocks, and at both ends, so
  that a vectorized search that returns a later tie fails. `n == 0` returns 0,
  the index counts elements of the vector and not memory positions, and a
  vector with a NaN key returns the index of the first NaN key.

### Quick paths and degenerate operands

Each kernel's docstring lists its quick paths. They follow the reference BLAS
unless the docstring states otherwise:

- A dimension that makes the output empty returns without reading or writing
  anything.
- For products, `alpha == 0` or an empty inner dimension makes the result
  `beta*C`: with `beta == 0` the output is filled with zeros without being read,
  with `beta == 1` it is not written, and otherwise it is scaled. `A`, `B` and
  `x` are not read. This is the rule of the reference `DGEMM`. The reference
  `DGEMV` returns early when either dimension of `A` is zero, so with
  `trans = 'T'` and `m == 0` it leaves `y` unscaled; OpenBLAS does the same.
  InnerBLAS returns `beta*y` in that case, as `LinearAlgebra.mul!` does, and the
  test compares with that result.
- `axpy!` with `alpha == 0` returns without reading `x`, as in the reference
  `DAXPY`. `scal!` with `alpha == 0` sets `x` to zero without reading it, so
  NaN and Inf entries do not propagate, by the rule for `beta == 0`; the
  reference BLAS multiplies. `scal!` with `alpha == 1` neither reads nor
  writes `x`.

The tests fill every operand that a quick path must not read with NaN and check
the output exactly: NaN-filled `A`, `B` and `x` with `alpha == 0`, NaN-filled
`C` with `beta == 0`, and an empty inner dimension with `beta` in {0, 1, other}.

### Workspace

- A kernel that needs scratch memory takes a unit-stride vector of bytes, such
  as a `Vector{UInt8}` or a `Memory{UInt8}`, or a contiguous view of either,
  and has a companion
  function `<kernel>_workspace_size(T, dims..., params)` that returns a
  sufficient length in bytes. Some queries include optional buffers. Workspace axes must be one-based. The call writes
  this storage: it must not alias an operand or another active call's workspace,
  and the caller must not access it until the call returns.
- Kernels of one family share a query, defined under the name of one of
  them (`symv_workspace_size` for `symv!` and `hemv!`). Every other kernel
  of the family has the same function under its own name
  (`src/workspace_names.jl`), so `<kernel>_workspace_size` exists for every
  kernel with a workspace; the pullbacks `x_pullback_a!` and `x_pullback_b!`
  share `x_pullback_workspace_size`. The dimensions follow the order of the
  kernel's arguments, and a factor-solve query takes the order before the
  number of right-hand sides, `(T, n, m)`, as LAPACK orders `n` and `nrhs`.
- A query checks the algorithm as its kernel does for arrays of element type
  `T`, by the kernel's own check on an empty matrix type of that element type,
  and raises the kernel's `ArgumentError` for an algorithm that the kernel
  rejects, also when the kernel would need no workspace. `Sided` checks the
  types of its two algorithms when it is built; the element types are checked
  by the call and the query of the side.
- A query without dimensions, `<kernel>_workspace_size(T[, params])`, returns
  an upper bound across all dimensions. This lets a caller size one
  workspace per task. The queries of `gemm!`, `symm!`, `syrk!`, `gemmt!`,
  `trsm!`, `potrf!`, `getrf!`, `trtri!`, `potri!`, `potrs!` and `getrs!` have
  it (`src/level3/workspace_bounds.jl`), except those of a widened tiled
  `trsm!`; the queries of `gemv!`, `symv!`, `trsv!`, `syr!`, `trmm!`, `geqrf!`, the
  triple products, `hegst!` and the pullbacks grow with the dimensions or
  are not bounded this way and have none. A query with dimensions is not
  monotone in them for every algorithm: with a block rule `left_blocks`
  (section 10), a left `trmm!` of more columns can take smaller blocks and
  fewer bytes. A workspace for calls of several sizes takes the largest of
  their queries, and a query that bounds calls of several sizes by the
  largest one sizes the blocks of the packed algorithm
  (`trmm_shapes_bound`, in the blocked `hegst!`).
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
- For reproducible algorithms, check that changing the workspace address
  or adding extra capacity preserves the result bits. Exercise every
  offset from 0 through `align - 1` in a larger allocation and check the
  guard bytes before and after the buffer. A buffer one byte below the
  **mandatory minimum** must fail without changing the output. This
  minimum may be smaller than the recommended size.
  `test/workspace_tests.jl` applies this to `Packed` and forced-packed
  `BySize` GEMM, `Packed` SYRK and HERK and their default `BySize` forced to
  pack, `Packed` TRSM and its default `Sided` forced to pack on both sides,
  `Streaming` GEMV and the default GEMV column form. A zero-filled workspace
  holds data after each of these calls, which shows that the call took the
  path that uses it. With `alpha == 0` and NaN- and Inf-filled operands, the
  GEMM, SYRK, HERK and TRSM algorithms of this list check the workspace and
  return `beta*C`, or zero for TRSM.

### Concurrent callers

Every public kernel that reads arrays has a concurrency test; `rotg` reads only
its two scalars. `2 × Threads.nthreads()` tasks call the kernel repeatedly on
shared read-only inputs, each task with its own output and workspace. Each
result must be bitwise identical to the result of the same call made alone, and
the shared inputs must be unchanged afterwards. CI runs these tests with four
threads (`bench/README.md`, section 1.8).

### Seeded differential items

The items of `test/fuzz_tests.jl` run in the sweeps. A case fixes an element
type (a BLAS type, or Float16 or Int for the generic paths), a kernel and
the layouts of its operands (dense, offset, stepped and reversed views), and
draws shapes, flags and finite scalars for them. Each call runs with
`Reference()`, without an algorithm, with `Fast()` and with the default
algorithm, without a workspace and with one of exactly the queried size and
random contents. It is compared with a product in a wider or exact type
under the componentwise bound, or for a triangular solve by its
componentwise residual. The operands that the call reads, the storage around
a written view and the unreferenced triangle, which holds NaN, must be
unchanged, and a reproducible algorithm must give the same bits when the
call is repeated. The cases come from the seed in `INNERBLAS_FUZZ_SEED`,
which the weekly job sets to the number of its run; a failure prints the
seed, the case and the draw. The items cover the matrix products, the
products on a triangle, `symm!`, `hemm!`, `trmm!`, `trsm!` and the Level 2
kernels.

### Test coverage by tier

The default finite-difference checks for GEMM and TRSM exercise active
operands for Float64 and ComplexF64. Sweeps
cover the partially inactive calls and complex shared operands. Strided
tests compare dense and strided rule results and check padding in both
modes. The default suite calls Enzyme on strided DOT, GEMM and HEMV.
The sweep runs the remaining strided signatures through Enzyme.

For POTRF, GETRF and POTRI, the contract table covers allocation with
the explicit default algorithm and workspace, for Float64 in the default
suite and for the other three BLAS types in the sweep. The other entry signatures
use Float64 and ComplexF32 in the default suite and Float32 and ComplexF64
in the sweep. Concurrency and depth checks cover all four types by default.

### Rules generated from the contract table

The kernel contract table (`test/contracts_testsetup.jl`) has one entry per
public kernel: the arrays of a small call, its arguments with the scalars as
parameters, the output, the family of the default algorithm and the workspace
query. A meta-test fails when a public kernel has no entry. The items of
`test/contract_tests.jl` apply each rule below to every entry, for Float64
in the default suite and for a second element type in the sweeps, which
compile every entry point again.

- Entry: an array of an abstract or union element type, or with offset axes,
  raises an `ArgumentError` before any write.
- Default selection: the default algorithm has the documented family for the
  BLAS types and is the reference for other and mixed types, and the query by
  element types alone returns it. A call without an algorithm gives the bits
  of the call with `Fast()` on the same arrays and workspace, and its
  workspace query is that of `Fast()`. A pullback without an algorithm runs
  its own reproducible default. A caller who needs a particular primal
  schedule must choose a matching pullback algorithm.
- Workspace: a workspace of one byte less than the query of the default
  algorithm raises an `ArgumentError` before any write, and the call with the
  queried workspace gives the bits of the call without one. Some queries include optional buffers or cover several flags. A shorter
  workspace can suffice in those cases. A call that rejects it writes nothing.
- Allocation: AllocCheck finds no allocation in the call with the default
  algorithm and, where the kernel takes one, a workspace.
- GC frame: the entry point of each form of the call on dense arrays, without
  an algorithm, with the default algorithm, and with a workspace, sets up no
  GC frame, except the forms that the item lists, which pass views to
  kernels compiled out of line: a view holds a reference to its array, and
  the caller keeps that reference in a frame. `ger_batch!`, `gerc_batch!`,
  `trsv_batch!` and `nrm2_batch!` pass the columns of the batch, and
  `pocong!`, `gemm3!`, `gemmw!` and `geqrf_pullback!` the part of the
  workspace after their intermediates. An entry point that returns a tuple
  of its arrays takes from a call out of line only the integer `info`
  (`task_workspace_info`, `trtri_checked!`, `potri_checked!`) and builds the
  tuple itself, since a returned tuple with an array takes a slot in the
  frame of the caller; messages of errors are built out of line.
- Concurrent calls: tasks that share the arrays that the call reads and own
  the arrays that it writes and a workspace give the bits of the call alone.
- Exceptional values: with Inf, -Inf or NaN in the first, middle or last
  element of one array, in the real or the imaginary part, the default
  algorithm gives the class of the reference algorithm in every component of
  the result and of the arrays, and the same integers.
- Scalars: a scalar of another real or complex type gives the bits of the
  call with the scalar converted, to `real(T)` or to `T`, or both calls
  raise an `ArgumentError` before any write; for a real `T`, a complex scalar
  with a nonzero imaginary part raises it before any write. The pairs of
  calls run without an algorithm, with the default algorithm and with a
  workspace.
- Aliasing: two read-only arrays of one type and size may be one array.
- Operand catalogue: operands that are the reinterpretation of an array of
  the real type as complex numbers, the real parts of a complex array (a
  view of stride 2 of its reinterpretation), a `Memory` or its reshape, a
  view with the step -1 in every dimension, and, for the arrays that a call
  only reads, a view with the step 0, whose elements share memory, give the
  bits of the call on `Array`s of the same values. The default suite takes
  every third kernel with one kind; the sweeps take every kernel and kind,
  one array at a time as well, ComplexF64, and AllocCheck on the operands
  of every kind for Float64 and on the reinterpretations for ComplexF64.
- Written arrays: a view with the step 0 in a dimension of more than one
  element as an array that the call writes raises an `ArgumentError`, and
  the call writes nothing.
- Read-only operands: in a subprocess, the arrays that a call only reads lie
  on read-only pages, so that a store to one of them, also one that the
  kernel would undo, fails the process.


## 2. Common kernel contracts

Entry points check flags, dimensions, one-based axes, concrete element types,
algorithm compatibility, scalar conversion, and output representation before
computation. Arrays that a kernel only reads may alias each other, wholly or
in part: no kernel writes them, so a call gives the bits of separate copies
at the same addresses, and those of copies elsewhere for every algorithm
but `Fast`, whose selections can depend on the addresses. An array that a
kernel writes (its output, an operand updated in place or a workspace) must
not alias another argument unless the kernel documents it. The caller enforces
this condition between arguments. Within a writable array, `check_written`
uses `shares_elements` to reject repeated storage before computation.
Examples include a zero-step range, duplicate integer indices, and a
transpose or permutation of a view with repeated rows. Monotone integer
indices need one scan. Unsorted vectors of at least 64 machine-integer indices
use scratch on the stack of the call: 4 KiB for at most 1024 indices and
32 KiB otherwise. Each bitmap pass checks one occupied range of 32,768 or
262,144 values and finds the start of the next range. A shuffled permutation
fitting one range takes linear time and no heap scratch. When a range holds
few indices, a hash table in the same scratch checks the remaining `count`
indices in about `4count / W` passes for `W` scratch words, whatever their
spread. A nested view may
select distinct elements from a parent that repeats them. When ranges and
axis mappings leave that case ambiguous, the check compares the storage
locations of the selected elements. Reinterpreting those elements at the same
byte width preserves their storage locations. Matrix wrappers are accepted where an overload is documented; they
are not a universal replacement for every kernel's flag arguments. `gemv!`
and `gemm!` take `Transpose` and `Adjoint` in place of the flags, and
`trsv!`, `trmv!`, `trsm!` and `trmm!` take the triangular wrappers of
LinearAlgebra, of a matrix or of its transpose or adjoint, and their
transpose or adjoint, in place of `uplo`, `trans` and `diag`; each gives the
bits of the flag form on the stored matrix. A conjugate without
transposition raises an `ArgumentError`. `congruence!` takes the
`Symmetric` and `Hermitian` wrappers of `A` and `C` in place of the kernel
name and the triangles of `sycong!` and `hecong!`, and `transpose(V)` or
`adjoint(V)` in place of `trans = 'N'`, with the bits of the flag form.

Arithmetic uses the promotion `T` of array element types. Real scalars convert
to `real(T)` and complex scalars to `T`. A complex scalar with nonzero imaginary
part for real data is rejected. A complex result cannot be stored in a real
output. Mixed array types use the generic path and convert at the output store.
Copy and fill convert directly to the destination type. The explicit algorithm
`Widened{F}(inner)` is the one exception: it computes in
`promote_type(F, T)`, which keeps a complex `T` complex, converts the scalars
to that type, returns it from a reduction, and rounds each store of a result
once into the output. Storage rounding depends on the driver: reference
products store once per result, rank-2k products store once per constituent
product, and blocked products store once per inner block. Compositions can
also round intermediates. `storage_roundings` counts output roundings beside
`rounding_depth`. Value reductions return the compute type, complex for the
complex dot products and real for ASUM and NRM2. IAMAX returns an index whose
keys use the compute type, so widening can change an overflow or tie.

Widening is available over `Reference` for supported kernels, `Vectorized`
for dot products, GEMV and triangular vector and matrix products, `Streaming`
for GEMV, and tiled algorithms for matrix products and TRSM. `Fast` resolves
to one of these implementations or the widened reference. It does not extend
widening to `rotg`, primal factorizations and inverses, factor solves and their
pullbacks, or QR pullbacks. The `Widened` docstring lists the supported forms.
The tiled `gemm!`, `symm!`, `hemm!` and rank-k products take arrays of one
storage type and, beside them, arrays of the compute type: the packers and
converted panels convert each array from its own element type, and a store
into the compute type does not round. The pullbacks of these products, of
`trsm!` and of `trmm!` take the widened tiled algorithms on arrays of one
storage type and keep their intermediates in the compute type this way;
`trmm_pullback!` runs the widened vectorized `trmm!` of the compute type in
its workspace for the product of its second step. `Widened{F}(Fast())`
selects these pullbacks for arrays of one storage type of a BLAS compute
type, and the Enzyme rules of the products, TRSM and TRMM take them for a
widened primal other than the widened reference.
SIMD loads convert storage to the compute type before arithmetic, including
Float16 and ComplexF16 storage; no arithmetic runs on `Vec{N,Float16}`. The
packed `gemm!` converts while it packs `op(A)` and `op(B)`, one element at a
time, and its tiles convert the elements of `C` they read and round their
stores, so each block of `kc` steps is the widened reference on the block;
`BySize` runs the unpacked tiles on the same blocks when it does not pack,
which read `A` and `B` through panels whose loads convert the stored
elements (`ConvertedPanel`). The widened reference of `trsm!` reads each
unknown from `B`, rounded to its storage type; the unpacked and packed
`trsm!` solve copies of `A` and `B` in the compute type in their workspace,
and their tiles round each unknown as they solve it (`RoundingPanel`), so
the partial sums stay in the compute type, as in a register of the
reference, and the bits are those of the reference. `BySize` without a
workspace runs the widened reference. The widened vectorized `trmm!` copies
the triangle of `A` and all of `B` into its workspace in the compute type,
runs `Vectorized` on the copies and stores each element once. The widened
vectorized `trsv!`
and `trmv!` copy only `x` into their workspace and read `A` by loads that
convert its elements, since a copy of `A` costs as much as the product: the
column form of `trsv!` rounds each unknown to the element type of `x` as
it solves it, so that its bits are those of the widened reference. Column
forms with an `A` without unit stride use that reference. The transposed
solve reuses TRSM tiles on the compute-type vector copy. These drivers take
a small fraction of the time of the widened reference
([measurements](../bench/results/design_measurements.md#widening)). The
entry point then reads the storage of the arrays by `storage_layout`, which
classifies strided storage independently of its arithmetic. No default
algorithm widens.

Integer element types compute in the promoted machine integer type with its
wrapping arithmetic: the products and updates run the reference kernels,
except that `gemm!` with `op(A) = A` and `gemv!` with `'N'` read `A` along its
columns, adding the columns of `A` scaled by `α op(B)[p, j]` or `α x[j]` to
`β C` or `β y`; wrapping arithmetic is exact modulo `2^n`, so this order gives
the bits of the reference order and vectorizes along the columns. `asum` and
`iamax` run the
reference kernels too, and their keys are the absolute values of the promoted
type, where `abs(typemin)` wraps to a negative key; `nrm2` returns the
floating-point norm. The solves need floating-point components, the
widening algorithm takes a floating-point `F`, and a narrower integer output
is rejected at the entry, because its conversion could fail only after the
sum is known. `Rational` types run the reference with their checked
arithmetic: the errors of the entry checks precede every write, and an
`OverflowError` raised by the arithmetic can leave a partial output. The
explicit algorithms `Checked()` and `Saturating()` run the reference
kernels on machine integers in checked or saturating arithmetic: they are
members of the reference union whose compute type (`widened`) is
`CheckedInt` or `SaturatingInt` of the promoted integer type, number types
whose sums, differences, products, negation and absolute value raise an
`OverflowError` or saturate, the multiply-add of the kernels being the
product followed by the sum. The loads convert each element to the wrapper,
the stores and the reductions return the integers, and `check_result_type`
compares the stored integer type (`storage_of`). Each operation saturates
on its own and the later ones continue from the bound, so a saturated
result depends on the order, which is that of the reference, and can lie
between the bounds even where the exact result is in range. The kernels
that need floating-point components reject the wrappers by their support
predicates, and the solves and `Sided` reject `Checked` and `Saturating`
as algorithms. The algorithm checks of the other kernels, which their
workspace queries share, raise the error of `integer_arithmetic` for
element types other than machine integers and their complex types.
`Checked` and `Saturating` take the column order of `gemm!` and `gemv!` as
well, and the reference order in the other kernels; the order decides where
a checked product overflows and what a saturated one gives. On integers of
at most 32 bits a product and a sum of two of them are exact in the type of
twice the width, so the column operations compute each step in it and test
or clamp its range, which vectorizes across the rows; checked 64-bit
integers take the overflow flags of the machine operations, and the other
types the operations of `CheckedInt` and `SaturatingInt`. The
[measurements](../bench/results/design_measurements.md#integer-arithmetic)
give the cost of the column order and of the checks.

Dual numbers run the reference kernels, which apply their documented
operations to the dual type, with the scalar extension as the oracle; a
vectorized dual kernel would first need a stated register representation of
the value and the partials and its load and store conversions, and would keep
the quick-path tests of every component and the branches on the value; the
rounding of the partials is that of the scalar operations of the type, in the
order of the reference kernels. A kernel tests a scalar with `exact_zero` and
`exact_one`, which read every field of a dual, so that a scalar with a zero
value and nonzero partials takes no quick path, and `drops_components` rejects
a dual scalar whose partials the compute type cannot hold, before any write.
The value bits of a dual call are not promised equal to a separate value-only
call: a scalar with a zero value and nonzero partials computes `0 * y`, whose
zero can be negative where the value-only call writes a positive zero. The
package extension for ForwardDiff defines these three functions recursively
for nested tags, the solves and the factorizations of real duals on the
reference, whose branches read the value (`branch_value`), and the rejection
of `rotg`; `nrm2`, the QR factorization and the complex dual solves stay
rejected, and so do the vectorized algorithms.

Layout selection checks strides once and dispatches on a tag. `UnitStride`
requires matching BLAS element types, unit first stride, and component
alignment. Component-aligned BLAS storage with another first stride uses
`NonUnitStride`. Unsupported storage types, non-strided arrays and arrays
without component alignment use `GenericLayout`. Paths preserve the arithmetic of the selected algorithm.
Transposed vectorized TRMV, for example, loads other layouts into the same
reduction lanes; an explicit Reference call uses a different order.

Type parameters control generated code: vector width, tile shape, and unroll
count. Fields control loop bounds and thresholds. Constructors validate both.
SIMD parameters obey `MAX_VECTOR_LANES`, `MAX_UNROLL`, and
`MAX_ITERATION_LANES`; register tiles have their own bounds. These limits keep
specialization and generated tuples manageable. A parameter can change speed
without changing arithmetic; sections 6–12 identify these invariants.
Accumulator tuple maps and replacements expand fixed positions, including
tuples longer than 32 entries, to keep their result types inferred and avoid
allocations. Replacements preserve the element type and validate the index.

`src/precompile.jl` executes the catalogue in `src/precompile/workloads.jl`.
The same catalogue drives fresh-process reuse tests and optional budget probes.
Core coverage defaults to the four BLAS element types. The compile-time
preference `precompile_types` can select a subset. Each selected type covers
applicable default and Fast entries, selected views and bounded explicit
triangular choices. The real-type workloads also cover the main real compositions. Additional profiles, layouts, precision
combinations and the complex compositions can compile on first use.
[Compilation and startup](src/compilation.md) describes the covered signatures
and application preparation.

Fixture preparation stays outside compiled kernel calls. Private build scopes
release their fixture bindings before the package image is saved. Calls run at
top level under PrecompileTools so the catalogue does not create one large
specialized function. Retained compilation is a cost of every new signature;
add coverage only with a stated startup and image-size budget.

The package image is built with one image thread: `src/precompile.jl` sets
`JULIA_IMAGE_THREADS` to 1 in the process that precompiles the package,
whatever the environment holds. On Julia 1.13 this gives an image of one
partition. An image of several partitions keeps a copy of every inlined
`llvmcall` body of SIMD.jl as a function that nothing calls (882,307 at
`e2157bf`); its build takes 37 GB at its peak in place of 12.7 GB, for 2
partitions as for 8, and gives 966 MB in place of 857 MB, in 14 minutes in
place of 24 on 16 threads. One partition also gives every installation the
code that the records measure, which partitions can change (the rule on
conditional complex loads below). Julia 1.14 divides the module by its size,
not by the image threads: there the setting keeps the copies and lowers the
peak memory of the build. The
[image-size report](../bench/results/2026-11-26_image_size.md) holds the
measurements, the contents of the image and the options of a user.

`bench/budget.jl` separates image construction, loading, fixture setup, first
calls and warmed calls. The harness records specialization and inferred-code
inventories with their scope and representation limits; these counts are not
an attribution of all package-image bytes. Compare records with the same
scope, target and compilation settings. `bench/compilation_ad.jl` separately
measures Enzyme loading and differentiated calls. See the
[harness](../bench/README.md) for options and record interpretation, and the
[manual notes](../bench/results/prose_manual_notes.md#precompile-coverage-observations)
for earlier coverage measurements.

The helper `bench/profile_preparation.jl` allocates a private workspace, warms
the requested triangular entry on the caller's arrays and restores the output
in a `finally` block. Its register file, policy, flags, scalars and layouts are
explicit setup choices. Applications need equivalent preparation for every
signature whose first-call latency matters.

For an explicit non-default GEMM algorithm, run-time character flags can infer
all four real or nine complex operation pairs at the first call. Matrix wrappers
carry the operation in their types, so each pair compiles when used. Literal
flags in a specialized caller can also benefit from constant propagation;
first-call measurements must state the entry form. `Tuned()` parses flags before
dispatching dynamically to the resolved algorithm, limiting that kernel call to
the requested pair. Profile measurement still compiles its candidate workloads.

`Tuned` bound queries need no measurement. They take the larger bound of the
portable blocked profile and `Reference`, since the compute type alone does
not distinguish homogeneous inputs from the mixed-type reference fallback.
Pass the resolved explicit algorithm for its tighter bound.

The source map follows these contracts: `algorithms.jl`, `defaults.jl` and
`tuning.jl` define explicit parameter choices; `checks.jl`, `layout.jl`,
`flags.jl`, `slices.jl` and `workspace.jl` handle inputs and storage;
`arithmetic.jl`, `depth.jl` and `simd/` define arithmetic primitives and bounds.
`reference/` contains scalar specifications; `level1/`, `level2/` and
`level3/` contain public entries and optimized drivers.

`test/support/guard_pages.jl` provides Linux and macOS mappings with
inaccessible pages before and after the accessible storage. The subprocess in
`test/read_safety_tests.jl` places each tested operand or workspace against
either boundary, so a pointer overread or overwrite fails the test without
corrupting the test runner. It covers default level 1 kernels; GEMV and GER
matrix operands; HERK operands and outputs; GEMM operands for every pair of
flags with the default, the default forced to pack and its `Packed`
algorithm; TRSM operands on both sides for every flag with the default
`Sided` and the `Packed` algorithms of both sides; TRSV and TRMV operands for
every flag, with strided vectors and matrices with longer columns; and GEMV,
GEMM, rank-k and TRSM workspaces. It does not detect reads of interleaved
elements inside a strided operand's parent storage. Other algorithms, such as
explicit tiles and profiles, are not placed at the boundaries. The separate
realigned-dot subprocess covers default and non-default widths and accumulator
counts, all lane offsets, threshold and tail lengths, and protected storage
boundaries. Aligned copies use the same explicit algorithm as the operands.
Read-only mappings verify no-write quick paths for scaling, axpby!, GEMV and
GEMM: even a store of the existing value fails in the subprocess.
Matrix layout tests compare reversed rows, reversed columns and repeated input
columns with dense copies under the same algorithm. They cover GEMV, GER,
GEMM, rank-k updates and triangular kernels. Repeated-column outputs remain
unsupported because their entries alias.

The GEMM candidate items check GEMM against the scalar reference for
every distinct tuning tile, whole-vector row loads and every table-selected
row block. The sweeps cover all BLAS types and transpose flags, zero and
nonzero beta, tile remainders and packed block boundaries. Packed results
use the reference applied to successive reduction blocks.
`test/support/profile_catalogue.jl` lists the candidate and profile items,
`test/support/profile_checks.jl` holds their checks, and
`dev/generate_profile_items.jl` writes the items to
`test/profile_edges_tests.jl`.

The rank-k bitwise tests sweep each listed algorithm through three row and
column tiles and cross two reduction blocks. A deterministic candidate sweep
also covers every tuning tile and row-block setting, both triangles and all
valid transpose flags. It compares the entire output with the scalar rank-k
reference, applied block by block for packed algorithms, including the
untouched triangle and the real HERK diagonal. The tests call `Packed`
directly, so packing coverage does not depend on the `BySize` thresholds.

The TRSM profile tests cover both solve sides, every triangular flag and
all BLAS types. They sweep the table-selected `Sided` profiles and every
distinct unpacked and packed tuning candidate against the scalar reference,
including the separate left-solve tiles and solves spanning three diagonal
blocks. Candidate selection is deterministic and does not run timings.
Separate `Tuned()` wrapper checks cover all four BLAS types and valid level-3
flags, with and without workspace, and the congruences `sycong!` and
`hecong!` with both triangles, more than one panel and `Split(Tuned())`.
Allocation checks cover all four BLAS types, reversed vectors and GER views,
and the product and triangular-solve algorithms selected by each register-file
profile. `geru!` has its own public-entry check.

The default Level 3 allocation grid checks Float32 and ComplexF64 for GEMM,
GEMMT, SYMM/HEMM, SYRK/HERK, SYR2K/HER2K, TRMM and TRSM. These two types
exercise real and complex arithmetic and both component precisions. The
weekly sweep checks the same call forms for Float64 and ComplexF32. Both
tiers carry the `:allocation` tag. Concurrency and rounding-depth checks in
the same test items run in the default suite.

Direct GEMM tile checks compare full, edge and lane-masked calls with the
reference tile, including column, row-block and split-complex input panels,
both broadcast and output layouts, multiple row vectors, and `KU` in `1:8`.
Lane ranges include empty columns and ranges starting after the first row.
NaN padding and comparisons of the entire output owner check inactive lanes
and surrounding storage. Stable random inputs cover every inner size through
three unroll groups, row-block boundaries and a larger size.

Workspace tests apply the exact-size and guard protocol to packed GEMM,
rank-k updates, both TRSM sides and the GEMV column form for all four BLAS
types. GEMM `BySize` uses explicit thresholds that select packing at small
test sizes; every transpose pair runs with zero and nonzero beta at all 64
byte offsets. Invalid workspace axes, strides and lengths must leave the
output and workspace storage unchanged.

Level-2 layout sweeps cover full groups and their remainders with explicit
vector widths and accumulator counts. They compare strided, offset, reversed
and generic layouts with dense calls of the same algorithm, including all
BLAS types and transpose flags.

Source layout: `src/InnerBLAS.jl` holds the module contract and includes the
rest. `algorithms.jl` defines the algorithm types and their parameter limits,
`defaults.jl` the reference defaults, `tuning.jl` the tile and threshold tables
and profiles, `tuned.jl` the measured profile and `Tuned()`, and
`tuned_congruence.jl` its resolution in `sycong!` and `hecong!`. `checks.jl`,
`flags.jl`, `layout.jl`, `slices.jl` and `workspace.jl` validate arguments,
convert flags, classify strides, slice operands without copying indices, and
check workspaces; `arithmetic.jl` holds the fixed-evaluation scalar operations
and `depth.jl` the rounding depths and underflow weights. `simd.jl` and
`src/simd/` hold the vector primitives, the lane shuffles and the vector forms
of the scalar orders. `src/reference/` holds the reference
loops for primitive operations. The family directories `src/level1/`,
`src/level2/` and `src/level3/` hold the compositions,
the entry points (`<kernel>.jl`) and optimized kernels (`*_vectorized.jl` and
the `gemv/`, `gemm/`, `syrk/`, `trmm/` and `trsm/` drivers). In
`src/level3/congruence/`, `entry.jl` validates the ordinary update and
`driver.jl` runs the selected schedule. The small matrix loops and register
tiles live in `small.jl` and `tiles.jl`. The paired and inverse updates have
their own entry points in `paired.jl` and `inverse.jl`. Fast selects the
route in `src/fast_congruence.jl`. Mixed operands can require the workspace
of the requested policy even when they use reference arithmetic.

`src/level3/` also holds
the scalar kinds (`scalars.jl`), block schedules (`blocks.jl`) and packers
(`packing.jl`) that the GEMM, rank-k and TRSM drivers share. `precompile.jl`
holds the package workload.

`test/testutils_testsetup.jl` supplies reference calculations, tolerances,
layout fixtures and allocation helpers to the ReTestItems test files. Matrix
operation wrappers, blocked GEMM references and residual ratios share those
definitions. `dev/check_helpers.jl` supplies the reference precision and complex
scalar factor to both the tests and benchmark checks; a scalar with zero
imaginary part uses the real-scalar factor regardless of its storage type. For
development, the PrecompileTools preference `precompile_workload = false`
can disable the package workload; restore it before checking image reuse or
first-call performance. Julia 1.13 is the minimum supported compiler version:
earlier compilers spill in the complex `gemv!` loop of AVX2 code for znver2
and znver3 targets.

CI also checks scalar fused arithmetic, image reuse and the Aqua checks on
generic x86 with automatic bounds checks, covering the software-FMA path
(`bench/README.md`, section 1.8). Dependency
automation uses the repository token; its new commits do not trigger other
workflows automatically. CI limits the Julia cache to two compiled-image variants per package.
For each Julia version and bounds setting in the main test matrix, a
preparation job runs `--load-only` with `JULIA_CPU_TARGET=haswell`.
The corresponding test shards restore its depot and resolved manifest.
The generic-x86 checks and cross-architecture digests use separate jobs.

For conditional complex loads, select each real component against its scalar
constant before constructing the complex value. Selecting between a loaded
complex value and a composite constant can introduce address selections in
partitioned package images. Inspect the emitted code for the actual image
partition count when changing these paths. The stores of the GEMM tile and
of GEMV go through `finish` with its loader types
(`src/simd/arithmetic.jl`), which load the output only for a nonzero `β` and
select each component.

## 3. Vector primitives

`src/simd/` implements loads, stores, address wrappers, complex arithmetic, and
explicit reduction trees through SIMD.jl. Lane operations and explicit shuffles
preserve arithmetic when LLVM splits a wide vector into hardware vectors.
Reassociating floating-point reductions are not used.
The default tests inspect the LLVM IR of the horizontal and accumulator
reduction trees and of the real and complex vectorized dot loops. They check
that floating-point operations in these reductions carry neither the
`reassoc` flag nor the `fast` flag that implies it.
Every product that a kernel adds is an explicit fused multiply-add. For a
target without the instruction, LLVM splits a vector `fma` into one call of
the library routine `fma` per lane, which resolves to the software routine
of the math library that Julia loads (58 ns per `Float64` call on a Xeon
W-2145 against 2 ns for a routine that dispatches to the instruction, and
2.6 ns for `Float32`). The results are the correctly rounded ones of the
instruction; the kernels then run at the speed of that routine.

The portable vector width is `DEFAULT_VECTOR_BYTES = 64`; `narrow_width`
uses 32 bytes where register pressure requires it. Width counts use the real
component size. Complex interleaved loads can therefore hold twice as many
real components as the algorithm's element count. A widening algorithm
counts the bytes of the compute type: `Widened{F}(Vectorized{W,U}())` holds
`W` lanes of `real(F)` per vector, so its width at 64 bytes is
`default_width(F)`, 16 for `Float32`, and the default parameters of the
policy are those of the default algorithm of the compute type. Defaults and
accumulator counts are defined beside the kernel implementations, not
inferred from the host. Caller-supplied widths remain subject to
constructor limits.

The register model budgets 384 bytes, leaving one quarter of the 512-byte AVX2
or NEON register file for loop overhead and temporaries. This is a selection
heuristic, not a measured live-register ceiling. ComplexF64 dot uses a
recorded 512-byte exception. Complex GEMV and TRSV use two groups beyond the
nominal budget; TRSV's transposed register block also exceeds it. ComplexF64
IAMAX's search loop has an estimated 448-byte live set. Complex AXPY uses
128-byte interleaved data vectors at its 64-byte nominal width. With complex
alpha, x, y and two full logical broadcasts total 512 bytes, or 640 including
the swapped x. Complex SCAL uses 384 bytes for its input and two such
broadcasts, or 512 including the swapped input. These counts do not imply
simultaneous live registers: broadcasts can occupy one hardware register, and
temporaries can reuse dead values. Both defaults retain a 64-byte nominal
width; narrowing either requires performance evidence. GEMM counts its 384
bytes of accumulators separately from operand and broadcast registers. The
accumulators of a register tile of `Unpacked` or `Packed`, `R` vectors of
`W` lanes by `NR` columns and twice that for a complex type, take at most
three quarters of the register file of its table: 384 bytes for the
defaults and for the `:avx2` and `:neon` tables, and 1536 bytes for
`:avx512`. A test checks this for every tile of the tables, of the profiles
and of the default algorithm of every kernel; the one exception is the
right TRSM tile of the complex NEON profiles, 2 vectors by 4 columns, 512
bytes. The
complex TRMM tiles of the right groups and of the left side with
`op(A) = A` take 2 vectors of 64 bytes of each part by 4 columns, 1024 bytes
of accumulators, and the left groups with `op(A)` transposed 1 vector by 6
columns, 768 bytes (section 12).

Loads into reduction lanes preserve their grouping across supported layouts.
Elementwise kernels can use scalar loops for strided data without changing
association. Tail handling depends on the operation: halving vector widths,
masked loads, scalar tails, or overlapping vectors when repeated values cannot
change the result. Inspect both generated code and remainder tests when
changing one of these paths.

## 4. Level 1 kernels

Elementwise kernels use the scalar reference evaluation independently in each
lane. Complex updates keep components interleaved where possible, using explicit
products and FMAs in the reference order. `copy!(y, x)` takes the destination
first. `scal!(0, x)` fills without reading `x`; `axpy!(0, x, y)` leaves `y`
unchanged without reading `x`.

`dot` and `dotc` conjugate the first complex argument; `dotu` does not.
Vectorized reductions use `U` accumulators of `W` lanes, fixed trees over
accumulators and lanes, and their documented tail order. Changing `W` or `U`
can change the bits. Real dot products can reconstruct misaligned vectors from
aligned loads and shuffles without changing which values enter each lane.

For complex input, `asum` and `iamax` use `abs(real(x)) + abs(imag(x))`.
`iamax` returns the first maximum, the first NaN key if any, or zero for an
empty vector. Its overlapping final vector preserves the first-index rule.
The vectorized `iamax` takes its lane maxima in one of two forms, chosen at
compile time by `Sys.ARCH` (`IAMAX_FORM`), which give the same index: on
x86, `a > b ? a : b`, one instruction there, with a vector of sums of keys
that detects NaN; on AArch64, where that select takes a compare and a
bitwise select, the NaN-propagating `llvm.maximum` (one `FMAX`), which
detects NaN from the maxima, and complex keys from pairwise sums of the
absolute values of adjacent components (`FADDP`). The tests run both forms
on every machine.

`nrm2` uses separate small, medium, and large scaled accumulators, with
transfers that prevent intermediate overflow on long vectors. Its partial
final vector has zero-filled missing lanes. One element takes no vector
setup and gives the same bits: a real one its absolute value, and a complex
one whose parts are zero or in the medium range the square root of the sum of
the rounded squares of its parts, which is what the zero-filled vector of the
two parts gives; other complex elements, and `sumsq` of a complex element,
take the vector path. `Nrm2Sequential{W,U}` changes load scheduling, not the
arithmetic of `Vectorized{W,U}`. The reference also
supports types such as `Float16` and `BigFloat`; arithmetic allocation remains
type-dependent. `sumsq(x, alg)` returns the three accumulators of the kernel
before the combination, with the depth of the norm, as a `SumOfSquares`, and
`nrm2` of it gives the bits of `nrm2(x, alg)`. `sumsq(a, b)` combines the sums
of two parts of a vector: each operand first moves an accumulator above
`2^(e_max - 2)` into the next larger one by the exact power-of-two scaling of
the kernel, and the accumulators are then added. For finite data with a
representable combined norm under the bound's assumptions, these additions
do not overflow. The depth grows by three. The combination is commutative,
not associative; a
caller with parts on several threads fixes the order of the combinations.
`axpy_dot!(α, x, y, z)` runs the loop of `dotc` over `z` and `y` and updates
each vector of `y` by the operations of `axpy!` before it enters the
accumulators, so `y` has the bits of `axpy!` and the result those of `dotc` on
the updated `y` with the same algorithm, and its default is that of `dotc`.
Several dot products of one vector in one pass are the transposed forms of
`gemv!`, whose elements have the bits of `Vectorized{W,1}` dot products.
`rotg` constructs a safe scalar rotation; `rot!` applies it to vectors.

`Streaming{W,U}(min_bytes)` is accepted by copy and fill, by GEMV and its
batch, and by SYMV and HEMV, which run as with `Vectorized{W,U}()` and do
not use `min_bytes`. For copy
and fill it selects non-temporal stores when all relevant arrays are unit-stride
and their combined size reaches the threshold. The default is 16 MiB. Ordinary
stores handle the alignment head; a final store fence preserves ordinary caller
synchronization semantics. Cache bypass and write-allocation savings depend on
the target instruction set and its lowering of non-temporal stores.
Other kernels reject this algorithm. `Nrm2Sequential` is accepted by NRM2,
`sumsq` and `nrm2_batch!`.

Performance criteria distinguish short-call latency from sustained bandwidth.
Compare reduction throughput with the load-port limit as well as FMA peak.
Changes to reduction defaults require measurements across x86 and AArch64 and
an explicit acknowledgement that the default arithmetic changes.

## 5. Level 2 kernels

GEMV without transpose accumulates each output in reference order. Small and
medium matrices use register blocks of rows. For a unit-stride matrix, a
remainder whose row count is not a power of two uses one pass over the
columns, including remainders of three whole vectors; only a partial final
vector needs a mask. A strided or generic `y` takes the same pass and stores
the partial vector one element at a time.
The column-streaming path visits
groups of columns over output accumulators when the matrix reaches
`GEMV_COLUMNS_BYTES = 1 MiB` and `GEMV_COLUMNS_MIN = 32` columns. With beta zero
and an output of the compute type, `y` supplies the accumulators; otherwise
that path needs caller workspace. The accumulators never live in an output
narrower than the compute type: a widening call keeps them in the
workspace, which holds `m` elements of the compute type, and stores each
result once. Without workspace, the register-blocked path remains available
with the same bits. `Streaming` supplies an explicit size threshold
independent of column count. `gemv_workspace_size` states the buffer
requirement in the compute type. For large Float64 matrices with a short
output vector, AArch64 Fast can stream one column per pass. This trades
more accesses to the accumulator for a single contiguous read stream.
The [Fast policy](src/fast_policy.md) gives the size and layout limits.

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
The scalar tail of a transposed column uses unordered atomic loads for
component-aligned strided real storage. These prevent LLVM from combining
independent loads into hardware gathers. The opt-in codegen check
`Codegen: GEMV, GER, SYMV and batch kernels avoid gathers` checks this property.
The scalar tail of column-streaming GEMV, also used by SYMV and HEMV, retains
plain loads: its arithmetic is a chain across columns, and independent rows
can overlap their loads with that chain. Historical comparisons are in the
[manual notes](../bench/results/prose_manual_notes.md#additional-driver-observations).
Automatic column streaming
requires all three operands to have unit stride; explicit Streaming permits
strided x with contiguous A and y. Parameters and arithmetic order are
unchanged. The row tail is one masked pass: unmasked pieces dispatched at run
time would multiply the generated code for a small gain on isolated tails.

GER reads vector operands and updates columns; `geru!` leaves the
second complex operand unconjugated and `gerc!` conjugates it. Like GEMV, it
loads and stores the matrix by its own layout and loads `x` by its own, so a
contiguous matrix keeps vector access and column groups with a strided or
reversed `x` or `y`, and with a generic `y` of the element type of `A`, which
is read one element per column. For tall ComplexF64 updates with
`α = -1`, AArch64 Fast GERC can group four columns and keep one complex
number per vector. The [Fast policy](src/fast_policy.md) gives the
shape limits.

SYMV and HEMV multiply a symmetric or Hermitian matrix given by one stored
triangle with a vector: the reference is the GEMV reference with a symmetric
element access, the other triangle read from the stored one, conjugated for
HEMV after the conversion to the compute type, and the diagonal of HEMV its
real part with a zero imaginary part, the complex number of the dense matrix,
so Reference and Vectorized give the bits of `gemv!('N')` on the dense
matrix across layouts. The vectorized path takes the stored triangle column by column:
the rows of a column beside the diagonal update their accumulators as the
column form of GEMV does, and the column's own element sums the products of
the same rows one at a time, which keeps the order of the reference; a
lane-grouped sum of that half would be another algorithm. The columns run in
groups of `SYMV_COLUMNS = 8`, or of the width when it is smaller, whose own
sums are independent chains, each in its order, held in the lanes of one
vector, or a pair of vectors of parts, for unit-stride columns, the rows read
in blocks of the width transposed in registers; the group updates the other
rows column by column in order, and vectors of wider algorithms take 8 lanes.
The columns left after the last group take groups of halving size, except
in the upper triangle of a real type: there their sums over the rows before
them run in one pass as one chain fewer than the columns of a group, the
chains after the last column reading column `n` and discarded, and these
rows take their updates in groups of halving size. Each element keeps its
operations and their order.
For a real type with unit-stride columns and a dense matrix of at most
`SYMV_PAIR_BYTES = 2^21` bytes, two groups run at once over the rows that both
take, so that the passes hold two independent chains of sums; each element
keeps its operations and their order. The fixed byte threshold selects the
paired schedule; it is not a cache query. The
accumulators are `y` when `β == 0`, `y` has unit stride and holds the compute
type, and otherwise a `symv_workspace_size` buffer. Without one, an `A` of
unit stride takes blocks of `SYMV_ROW_VECTORS` vectors of rows (2 for Float64,
4 for the other types), whose sums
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
and 192 lower, Float64 160 and 64, ComplexF32 448, ComplexF64 224).
These cutoffs select between row blocks and column groups without changing
association. Other layouts run the reference
loops. The depth and the underflow weight are those of the reference
GEMV with `n` columns.

SYR and HER update one stored triangle of a square matrix with the rank-one
product of a vector with its transpose, or its conjugate transpose with a
real scalar: each column of the triangle is one column update of GER on
the rows of the column in the triangle, so the bits are those of `ger!`
(`gerc!` for `her!`) on those elements, for every algorithm and layout. The
diagonal of a complex `her!` takes the rule of `herk!`, the real part with
a positive-zero imaginary part, on the update path. An exactly zero `α`
returns after the entry checks without a read or a write, the diagonal
bits included, as the reference `zher` does. The vectorized path calls the
column update of `ger!` with the addresses offset to the first row of the
triangle; the columns are taken one at a time, since the update is bound by
the bandwidth of the triangle
([measurements](../bench/results/design_measurements.md#syr-and-syr2)). With a
workspace of `syr_workspace_size` bytes, a strided vector operand of the
element type of a unit-stride matrix is copied into it once, and the columns
load the copy with unit stride, with the same bits; without one, each column
loads the strided elements of its rows again. The depth and underflow
weight are those of `ger!` on an `n × n` matrix.

SYR2 and HER2 apply two GER updates in order to each stored element.
When `A` is narrower than the compute type, only the second result is
rounded to storage. The depth and underflow weight are twice those of
`ger!`. For small ComplexF64 matrices, AArch64 Fast HER2 can hold the
first result in registers and store each element once. Julia's BLAS
interface has no Level 2 rank-two update, so the tests compare with two
rank-one calls.

TRSV uses substitution in a fixed order, identical to a one-column left TRSM.
The untransposed SIMD path solves groups and applies their columns in order;
the transposed path loads contiguous blocks and transposes them in registers,
and below the orders `TRSV_REFERENCE_ORDERS` runs the loop of the reference
kernel, whose scalar chains cost less there than the fixed work and the
transposes of the blocks; the operations are the same. The orders depend on
the lanes and the direction more than on the precision: 40 for a real type
with 16 lanes or more and 32 with fewer; for a complex type 24 forward and
20 backward with 16 lanes or more, 16 and 14 with fewer.
Both take `x` by its stride when `A` has unit stride: the transposed path
loads and stores the elements of a strided `x` one at a time
([measurements](../bench/results/design_measurements.md#trsv)). The column
form loads and stores the elements of a strided `x` once per group of
columns, of at least 8 columns from order 40 (`STRIDED_GROUP_COLUMNS`), as
the bits do not depend on the group size; with a workspace of
`trsv_workspace_size` bytes, the vectorized column forms of TRSV and TRMV
and the transposed TRMV run on a copy of a strided `x` of the element type
of a unit-stride `A` in it from order 32, copied back once, with the same
bits. Calls below that order or without a
workspace keep the strided loads. The default TRSV parameters are an
exception to the nominal register-budget heuristic; narrower groups and tiles
remain explicit choices.
TRMV preserves input values while overwriting its vector. Its untransposed SIMD
path matches the reference; at 16 lanes or more (`TRMV_OVERLAP_LANES`), with
a unit-stride `x`, half a vector or more of elements of a group after its
last full vector take one vector that overlaps the one before and stores only
their lanes. Its transposed path reduces the off-diagonal inner
product in lanes and adds the diagonal term. The transposed vectorized path
uses that lane grouping for every layout, while an explicit Reference call
uses serial accumulation. TRMV starts accumulations from positive zero, so an
exact negative-zero product can become positive zero; its zero sign need not
match an external BLAS.

Triangular kernels read only the specified triangle and do not read a unit
diagonal. TRSV requires floating-point components and does not test singularity:
a read zero diagonal produces the result of division by zero. TRMV also accepts
integer components. Tests cover both triangles, all flags, unit diagonals,
strides, remainders, and exceptional values.

For large GEMV and GER, the target is bandwidth appropriate to the access
pattern and caller count. Triangular dependencies need a separate latency and
load model.

The serial batches `ger_batch!`, `gerc_batch!`, `trsv_batch!`,
`gemv_batch!` and `nrm2_batch!` put the batch index last, as in
`A[:, :, i]` and `X[:, i]`. GEMV shares one matrix across all columns of
`X`. NRM2 returns one norm per column. The batch validates its arguments
before writing any result and runs on the calling thread. To parallelize
it, give each caller a disjoint range of output slices.

With a reproducible algorithm, the batch preserves the operations of each
individual call. Vectorized GEMV on unit-stride operands can process two
columns together, sharing matrix loads. The untransposed column-streaming
path still handles one column at a time.

Fast can turn a shared-matrix batch into one GEMM, which can change the
order of summation. It tests `α` for finiteness **after** conversion to the
compute type. The minimum workspace remains one GEMV buffer. The
`gemv_batch_workspace_size` query also covers packing when GEMM is eligible.
See the [batch selection rules](src/fast_policy.md#shared-matrix-batches).

## 6. `gemm` microkernel

`src/level3/gemm/tile.jl` implements a register tile of `R W` rows by `NR`
columns. Each inner step loads the vector operand and broadcasts elements of
the other operand. Each output lane receives terms in increasing inner-index
order. `KU` unrolls consecutive steps without reassociation.

Real tiles use one accumulator per vector and column. Complex tiles use
separate real and imaginary accumulators and the explicit four-FMA product
order of `fma_dot`. `TileProduct` carries conjugation and operand order;
preserving factor order matters when the driver computes the transpose of a
complex output. `ScalarParts` shares compiled tile code between scalar kinds.
GEMM and rank-k entry points also pass these parts to the tiled drivers, so
real and complex scalar arguments share driver specializations. Generic
layouts restore the original scalar kinds before reference evaluation.

Accumulators start at zero. The store applies alpha and beta in the reference
order; beta zero never reads the output. Full, masked, and triangle stores
share this arithmetic. The tile and inner-loop unroll change speed only.
Full row tiles in a partial GEMM column group load without a row mask; column
ranges still restrict stores. Actual row edges retain masked loads. The
scalar-store fallback uses vector indexing.

The portable tile is one vector by six columns: 64-byte vectors for real types
and 32-byte component vectors for complex types. Profile tiles are explicit
inputs (section 10). Register pressure includes accumulators, operands,
broadcasts, and transpose temporaries. A useful performance target is 90% of
calibrated arithmetic peak for suitable panels; reaching it depends on the
compiled target, tile, and panel size and is not a correctness requirement.

## 7. Unpacked `gemm`

`Unpacked{W,R,NR,KU,KB}` applies register tiles directly to unit-stride matrix
columns. A strided `C` whose rows are not contiguous, with unit-stride columns
of `A` and `B`, takes the same tiles, which load and store its elements one at
a time. Other layouts use reference loops. It accumulates the entire inner
dimension before storing and gives the reference result for every tile. The
four-parameter constructor sets `KB = W`.

- With `op(A) = A`, vector loads read columns of A. B may be stored or
  transposed. A stored real B is broadcast from the addresses of its `NR`
  columns, computed once per tile and kept opaque to the compiler, which
  otherwise derives each from the one before at every step; the NN form then
  takes the instructions per step of NT
  ([measurements](../bench/results/design_measurements.md#unpacked-tiles)). A
  complex B keeps its stride. The tiles take the groups of `NR` columns over
  all rows while the columns of A in a block of steps span less than the
  `column_span` of the algorithm, and otherwise blocks of rows of A of at most
  its `row_span`, each for all the groups, which keeps the block in cache.
  The defaults, 1 MiB (`GEMM_COLUMN_BLOCK_SPAN`) and 256 KiB
  (`GEMM_ROW_BLOCK_SPAN`), fit the 1 MiB level 2 cache of the Xeon W-2145;
  the spans are fields of `Unpacked`, so a profile carries its own. The order
  changes the speed and not the bits.
  The first real tile of `:avx512`, 4 vectors of 64 bytes by 6 columns with
  2 steps (`first_avx512_tile`), has a second schedule for an output of
  exactly 8 columns and at most one vector of rows with a stored B and
  unit-stride columns of A, B and C: one pass of one vector of the tile of
  the route of the triangle orders, 8 columns with 1 step (`triangle_tile`,
  `gemm_few_rows!`), masked to the rows. The driver tests the shape once
  per call, in front of its loops over the blocks, and the pass is a
  function of its own, so that the loops of every other shape keep their
  code. A call of this driver with that tile outside the rule runs one
  more test. The groups of 6 columns leave 2 columns to a second pass over
  A, and one vector of rows holds 6 of the 24 accumulators of the tile.
  The tile of the pass follows from type parameters and layouts, so every
  other tile, a complex type, a transposed B and a C whose rows are not
  contiguous keep the groups of `NR` columns without the test; the rule
  follows the tile on every architecture, as the triangle orders do. On
  the Xeon W-2145 the pass takes 0.67 to 0.87 of the time of the groups
  with 1 and 8 callers, at 8 to 4,096 inner steps, on the routes of
  `BySize` and of `Fast` with the profile. With 2 and 3 whole vectors of
  rows a pass of that tile took 0.76 to 0.98 of the time and 1.14 in one
  cell of 8 callers, and with one and a half vectors 0.84 to 0.90 up to 64
  steps and 0.92 to 1.05 from 256 steps, so these rows keep the groups. A
  leading pass of 8 columns takes
  1.0 to 1.5 times the time for 9 to 11, 15 and 17 columns, gains less
  than 5% in part of the shapes with 16 columns, and for 13, 14 and 20
  columns takes 0.79 to 0.94 of the time with one vector of rows and 64 or
  more steps and 1.13 to 1.24 times with 8 steps as two calls, so these
  counts keep the groups
  ([measurements](../bench/results/2026-12-24_xeon_caller_remedies/README.md#thin-and-small-gemm-routes)).
- With A transposed and B stored, row panels supply A. `KB` consecutive elements
  of each row can be loaded and transposed in registers, retaining step order.
- With both operands transposed, the driver computes `transpose(C)` with swapped
  operands and stores into rows of C. Complex product forms retain the original
  arithmetic order and conjugation.

`KB` is a power of two no larger than `W`. The effective load block is clamped
for narrower edge tiles. Scalar row loads handle short inner tails and complex
tiles where block transposes would need too many registers: multiple vectors,
vectors of complex elements wider than 64 bytes, and ComplexF64. The portable
default uses 32-byte row blocks for Float64 and whole-vector settings for the
other types; scalar fallbacks still apply. The scalar loads of the default
ComplexF64 tile put elements l and l + 2 of its four rows into one 32-byte
vector and separate the parts by two-input shuffles: built in row order, the
AVX-512 code inserted halves into an undefined register that held an
accumulator, which made each step wait for the previous one; 'T','N' products
took 1.3 to 1.6 times as long. Block transposes of ComplexF64 took 1.07 to 1.39
times as long as these loads with AVX2 code. `GEMM_ROW_BLOCK_BYTES` defines
profile settings. KB does not alter association. ComplexF64 profiles use the
default's KB, clamped to W, because full and edge tiles both use scalar loads.
ComplexF32 keeps the requested KB: an edge tile can use block loads even when
the full tile falls back to scalar loads.

The entries of `:avx512` are 64 bytes, whole vectors of the real types. With
the first tiles of that register file on the Xeon W-2145, no block of 16, 32
or 64 bytes is the fastest for every shape of a real type
([measurements](../bench/results/2026-12-24_xeon_caller_remedies/README.md#blocks-of-the-rows-of-a-under-the-avx512-profile)).
A block longer than the inner dimension loads elements, as do the steps
after the last whole block: `transpose(A)*B` of 4,096 × 8 takes 2.1 to 2.3
times as long with blocks of 16 steps as with blocks of 4 for Float32 and 8
or 12 inner steps, and 1.6 to 1.7 times as long with blocks of 8 steps as
with blocks of 4 for Float64 and 4 inner steps. A block of 4 steps reads each
cache line of a row in two loads (Float64) or four (Float32). Where the rows of `A` are a multiple
of 4 KiB apart for Float64, or of 1 KiB for Float32, a product of 64 or more rows with a long inner dimension
takes up to 1.2 times as long with blocks of 4 steps as with 64-byte blocks
for Float64 and 1.2 to 1.8 times as long for Float32; a Float32 output of 8
rows with 250 or more inner steps takes 1.2 times as long at every spacing
of the rows. For products of order 64 to 500 with rows at other spacings,
blocks of 4 steps take 0.79 to 0.90 of the time. The table keeps the 64-byte
blocks, whose cost is confined to the element loads of short inner
dimensions and of the last steps. ComplexF32 edge tiles are fastest with
blocks of 8 steps, 64 bytes.

Column-panel row edges use a tile with a masked final vector. The complex
tile of 32-byte part vectors loads the 64 bytes of interleaved parts of that
vector by two masked 32-byte loads: as one masked 64-byte load, AVX-512 code
put 512-bit instructions into the loop of 256-bit vectors, and ComplexF64
products of 1 to 7 rows and 128 columns took 1.15 to 1.27 times as long. Row-panel edges
use smaller tiles and vector widths. Column edges use a full-width tile with
restricted stores when the input columns are available; narrow products use
specialized smaller column counts. With A by columns and a tile of one
vector, 1 and 2 columns left (`NARROW_TILE_COLUMNS`) first take tiles of
`NR ÷ w` vectors when that is more than one, at most 4 for a complex type
(`NARROW_COMPLEX_VECTORS`), which give each column more independent chains,
then tiles of one vector for the remaining rows. A complex accumulator takes
two dependent `fma` per step, so 4 vectors of one column give the chains of
the 6 columns of the default complex tile; on the Xeon W-2145 the complex
tiles took 0.52 to 0.65 of the time with one column and 0.76 to 0.96 with
two, with AVX-512 and with AVX2 code, and 6 vectors of one column took up to
1.28 times as long as 4. Three-column edges and tiles
that already contain several vectors retain their ordinary tile shape.
Edge loads must
stay within the input or allocated padded panel. Edge tests check all
remainders and guard regions.

A masked store covers the bytes of its whole vector. When the tile ends at
the last row of `C` they reach into the next columns, and x86-64 does not
forward a masked store to a load that overlaps it: stored column by column,
each column of an update (`β != 0`) waits for the store of the column
before it. On x86-64 the store of a tile with masked vectors on a column
panel therefore takes the value of a vector, which reads `C`, before the
stores that can cover its bytes (`masked_column_store`). A real tile of
several vectors stores a column after the values of the next one. A tile of
one vector, real or complex with real scalars, takes every value before its
first store, because its masked vector can cover several columns. The
elements and their operations do not change. On the Xeon W-2145 real
updates of 9 to 15 Float64 rows took 0.55 of the time before, and real
updates of order 4 took 39 to 45 ns in place of 54 to 64 ns
([record](../bench/results/2026-12-21_x86_masked_stores/README.md)). Complex
tiles of several vectors keep the order of the columns, because the tile of
2 vectors of 8 ComplexF64 elements by 6 columns does not fit 32 registers
with the values of two columns; so does the store with a complex scalar,
whose column stores are calls. Other architectures keep the order of the
columns.

A tile that stores a range of rows per column (`gemm_tile_lanes!`) can have
columns without a row. The packed drivers cover the last columns of `C` with
a tile of all `NR` columns that reads the zeros of a partial micro-panel:
`gemm!` for every tile without an exact edge (several vectors or steps, or
a column count other than 6, and on AArch64 outside its exact rules), and
the products of a triangle (`syrk!`, `herk!`, `syr2k!`, `her2k!`, `gemmt!`)
for every tile. The columns after the last column of `C` have no row, and
their addresses lie outside `C`: after its last element, or elsewhere in
the parent of a view whose columns are further apart or in reverse order.
A tile on the diagonal of a triangle has columns without a row inside `C`.
A masked load or store without a lane reads and writes nothing and raises
nothing at any address, but on x86-64 its time depends on the page at that
address: when no memory backs the page (memory never written, or released
to the system), when the page is inaccessible, or when it is marked free
(`MADV_FREE`), the operation is 5 to 40 times slower than on a page in use.
A store that executes these operations makes the time of a product of few
columns depend on what the allocator places after `C`. On x86-64 the store
into columns with unit stride therefore tests the last column of the tile
(`skips_dead_columns`, `column_store_code`). If it has a row, the store
executes every column: the columns of the tile without a row then lie
inside `C`. If it has none, a second store ends at the last column with a
row (`padded_column_store`): it executes the columns up to that one in the
order of the first store, and nothing at the addresses of the columns after
it. The second store tests once per column, before the values of the
column, whether that column or a later one has a row, and each branch of
the test holds the stores that are due there, so that the stores of a
column use the masks of its values. With a second test before the stores
of a column the masks are computed twice: `Float32` products with the tile
of 4 vectors of 16 lanes then take 2 to 5% longer than with the store of
every column when 4 of the 6 columns of the padded tile exist and 7 to 10%
when 5 exist. With the tests of the second store in the one store of a
tile, rank-k products of orders 6 to 100, most of whose tiles have a row in
the last column, take 2 to 6% longer. A complex tile of several vectors,
whose store is column by column, and the store with a complex scalar
execute nothing for a column without a row. The stored elements and their
operations do not change, so the bits are those of the store that executes
every column; the choice is an argument of the store, and the tests run both
on every architecture. Other architectures execute the masked operations of
every column: LLVM expands them into a test per lane there, and the choice
is not measured
([measurements](../bench/results/2026-12-24_xeon_caller_remedies/README.md#columns-without-lanes-in-padded-tiles)).
A limit remains for every masked edge of rows, in every
tile and driver: a masked vector that starts in the last rows of `C` covers
up to `W - 1` elements after them, in the last column of `C` elements after
its end. If those lie on such a page, the load and the store of that vector
take the longer time.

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
their elements. A combined tree (`hsums`) reduces the outputs of a block
with the same additions as a separate `hsum` for each output. GEMV retains
separate trees, and complex products gather their row elements. This schedule
reuses each vector of A across a small column group, so it is intended for
small outputs with long inner dimensions; repeated passes over a large A can
be bandwidth-limited. The
default keeps the blocks of the reference, which compositions state for their
updates; `getrf!` rejects `Vectorized` for its updates.

## 8. Packing and workspace

`Packed{W,R,NR,KU}(mc, kc, nc)` copies operands into caller-owned byte
workspace. A is stored as column-contiguous micro-panels of `R W` rows; B as
row-contiguous micro-panels of `NR` columns. Partial panels are zero-padded.
For a six-column tile with one row vector and no inner unrolling, the
last tile can compute only the remaining columns. This needs a column
panel of the compute type for C. Packed B keeps its six-column pitch.
Each stored element receives the same operations as in the full tile.
The [x86-64 driver](../bench/results/2026-12-20_x86_fast_gemm/README.md)
and the AArch64 Float64 driver with eight lanes use this rule for one
through five columns, including partial vectors of rows. Other AArch64
tiles of this form use it for four columns and full row vectors.

For a small transposed B, unprofiled Fast on AArch64 can skip both
copies and read the original columns of A and B directly. This Float64
route needs contiguous columns of A and C without padding between them.
It preserves the ordinary inner blocks and workspace checks.

For the [tall Float64 update](../bench/results/2026-12-20_m1_tall_update/README.md),
unprofiled Fast on AArch64 combines the copy of A with the first 10 × 4
tile. Columns of B already supply contiguous pairs of coefficients.
For 8 to 31 columns the scratch panel holds ten rows across at most
48 inner steps. For 32 to 52 columns the driver groups four panels so
each group of output columns receives 40 contiguous rows before moving
on. The buffers need at most 3,840 and 15,360 bytes plus alignment,
respectively. An exact tile of one to three columns finishes a partial
group without reading past B. A scalar tail handles up to nine rows.
Each sum starts at zero and is subtracted from C only after the last
product. At one inner step the update instead reuses each vector
of A across four output columns and needs no packed panel.

For a tall ComplexF64 update with an adjointed B and one or two inner
steps, three columns share each load of A. With two steps the kernel
forms the full inner product from zero before applying the scalars.
Two separate rank-one calls instead round the first update to C before
starting the second.

The whole micro-panels of an untransposed `A` with unit stride are packed one
micro-panel after the other, or, for an `A` of at least `PACK_A_COLUMN_BYTES`
(16 MiB), one column of `A` after the other: an `A` beyond the cache is then
read in address order. The packed bytes are the same.
Packing handles transpose, conjugation, and generic input layouts; complex A
uses split real and imaginary parts. A strided output whose rows are not
contiguous takes the same tiles, which load and store its elements one at a
time, so a `C` stored by rows or every second row runs within a few percent of
a contiguous one; an output of the generic layout uses reference loops over
the same inner blocks.

`pack_b(transB, B, buffer, alg)` packs the whole of `op(B)` once into
caller-owned bytes (`packed_b_size`): the `kc × nc` blocks of the driver in
its reading order, each laid out as `pack_b!` writes it into a call's
workspace, so `gemm!(transA, α, A, PB, β, C, ws)` runs the same loops
without packing `B` and gives the bits of the flag form with `alg`. Its
workspace holds the block of `op(A)` only (`gemm_workspace_size(PB, m)`).
The packed operand holds the bytes, not `B`; calls only read it, so tasks
can share one, and it is valid while the bytes are not written. A strided
`C` whose rows are not contiguous takes the tiles; a `C` of the generic
layout reads it element by element in the reference loops.

`pack_triangle(side, uplo, transA, diag, A, buffer, alg)` packs what the
packed `trsm!` driver copies from `A`, once (`packed_triangle_size`): for
each block of `kc` unknowns in the order of the substitution, the triangle of
`op(A)` of its diagonal block and the update operand of the later unknowns,
the rest of its columns of `op(A)` packed as `pack_a!` packs them (side `'L'`)
or the rest of its rows packed as `pack_b!` does (side `'R'`). Both sides
hold `op(A)`, so `trsm!(α, PA, B, ws)` runs the loops of the driver with the
plain form of the tiles and gives the bits of the reference solve. The workspace holds the blocks of `X` and `B` of the
solve (`trsm_workspace_size(PA, n)`). A non-unit-stride `B` runs the
reference kernel on an element view of the packed triangle.

`gemm_workspace_size(T, m, n, k, alg)` includes the packed A and B blocks,
rounded up to tile dimensions, plus 63 bytes of alignment slack for each.
The alignment is always 64 bytes, not the host cache-line size. The packed
blocks hold the compute representation, so the byte counts of every
workspace query are those of the compute type: a query with the storage type
and a widening algorithm (`Widened{F}(inner)`) counts the bytes of
`promote_type(F, T)` with `inner`. Dimensions and
sizes must fit the checked representation. A supplied buffer is validated before
output writes, including quick paths. `Packed` requires a workspace; `Unpacked`
and `Reference` accept but do not use one.

Workspace queries for `BySize` cover any supported flag combination that can
pack. A query can return zero when no combination packs. Rank-k and triangular
queries use their own selection rules; do not substitute the GEMM query for
them. Workspace address and unused extra bytes do not affect results.

## 9. Blocked `gemm`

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
keep `mc` rows. Under a widening algorithm each of these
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
([measurements](../bench/results/design_measurements.md#packing-rules-of-bysize)).
A product with `op(A)` transposed and a stored `B`, with at least 128 columns
of `C` and 4 per row, at least one 64-byte vector of the real type of rows, an
`op(A)` of at most 128 KiB (`GEMM_COPY_A_BYTES`) and no packing by
`a_columns`, copies `op(A)`, conjugated for `'C'`, into a workspace that holds
it, by blocks transposed in registers, and runs the unpacked driver of `op(A)
= A` on the copy: the packed driver copies all of `op(B)` for few rows of `C`
and the unpacked driver of `op(A)` transposed loads the rows of `A` by
transposes, while the copy costs the `m k` elements of `op(A)` and the
unpacked driver of `op(A) = A` streams the columns of `B`. The query covers
the copy, and the
least workspace that a call accepts is still that of the packed driver.
A `BySize` also holds a threshold `a_copy`, a keyword of its constructors
that no product reaches in any algorithm of the package
(`PackThreshold(typemax(Int), 0, 0, 0)`): a product with `op(A)` transposed
and a stored `B` whose rows and columns of `C` and inner dimension reach it
takes the copy as the wide products do, with the same limits of one vector
of rows, 128 KiB and no packing by `a_columns` (`copy_a_bytes`). For
`gemm!` the rule
is of the optional kind of the wide copy: the query with dimensions is the
larger of the packed blocks and the copy, the query without dimensions
already holds 128 KiB, the least workspace is unchanged, and a call whose
workspace does not hold the copy takes the packed or the unpacked driver by
the thresholds. It acts in every `gemm!` with the algorithm and a
workspace, so also in the products of a composition that passes its
workspace on. A composition that sizes an inner `gemm!` by
`gemm_workspace_size` with the dimensions of the product and checks its
workspace against its own query (`gemm3!`, the congruences, the blocked LU
and QR factorizations) requires the bytes of the copy: its query with
dimensions and its least workspace grow with `a_copy`, also where the flags
of the inner product take no copy, because the query does not see the
flags. `Fast` with a profile whose `BySize` holds the threshold
copies with a workspace, and without one from the work at which it takes
the workspace of the task (`TASK_WORKSPACE_WORK`), sized by the query;
below that work a call without a workspace does not copy.
With unit-stride columns, `BySize` also packs a product that reaches the
`StrideThreshold` of its flags (`strides`, `nn`, `nt` or `tt`; `op(A)`
transposed with a stored `B` packs by `a_rows`, from small sizes except for
ComplexF64, which packs from 40 rows and columns, and has none), the rule
of the stride thresholds of `trsm!`: `k` times the largest power of two
that divides the column stride in bytes of an operand that the
unpacked tiles read across the steps, `A` for `op(A) = A`, `B` for `op(B)`
transposed, reaches a span, or the columns of such an operand do not start
at multiples of 64 bytes, each from a size. The unpacked tiles read these
columns again for each group of `C`; columns a large power of two apart
share a few cache sets, and columns that start inside a cache line split
vectors. On the Xeon W-2145, blocks of a parent with columns 4 KiB apart ran
1.2 to 2.3 times faster packed for real `NT` and `TT` products of order 32 to
160 and up to 2 times for `NN`, while packed dense blocks of order 16 to 64
ran up to twice as slow. The default entries take the spans and sizes at
which no measured block lost more than 3 %, with at least 16 rows and
columns, the least of the fitted shapes: outputs of 1 to 8 rows or columns
ran up to 2.4 times slower packed, and a small call fails the first
comparisons before the strides are read.
On other shapes (order 20 to
112 and rectangles), the blocks that they pack took 0.71 (Float32), 0.74
(Float64) and 0.82 (ComplexF64) of the time of the unpacked driver in
geometric mean. The condition holds when the workspace
holds the packed blocks; the query does not see strides, so a product that
no shape threshold packs needs a workspace of the packed driver's size to
pack by its strides. `avx512` and `neon` have no stride thresholds.
Otherwise it applies the unpacked driver to the same blocks of `packed.kc`
steps. Workspace presence and thresholds change speed only. The default `kc`
is `PROFILE_KC = 256`; a product with `k <= 256` matches the single reference
accumulation.

A `PackThreshold(rows, cols, k, work)` requires all four lower bounds, including
`rows * cols * k >= work`. Its row and column coordinates follow the unpacked
tile orientation. For both-transposed GEMM they are the columns and rows of C,
respectively. `GEMM_THRESHOLDS` has separate entries for column A, row A,
both-transposed products, the three rank-k thresholds (`rank_k`,
`rank_k_transposed` and `rank_k_small`) and the stride thresholds.
Keep numerical values in that table and measurement records rather than
duplicating them in prose. `bench/fit_thresholds.jl` refits the entries of
one element type and profile on a host: it times the packed and unpacked
drivers of each family over a grid of shapes, holds out a third of them, and
prints candidate entries with their regret on the training and held-out
shapes (`bench/README.md`).

## 10. Profiles and setup-time tuning

`GemmProfile` supplies `unpacked`, `packed`, `bysize`, and `trsm` algorithms.
`gemm_profile(T, register_file)` uses the first tile in `GEMM_TILES` for
`:avx2`, `:avx512`, or `:neon`, and `gemm_profile(T, :default)` is the
profile of the default algorithms. These names describe register files, not a
run-time CPU detector. `default_algorithm(kernel, T...)` gives the default
from element types alone, by the kernel's method on empty arrays of those
element types. Row blocks come from `GEMM_ROW_BLOCK_BYTES`, packing
thresholds from `GEMM_THRESHOLDS`, and triangular choices from
`TRSM_LEFT_TILES` and `TRSM_THRESHOLDS`; `gemm_tiles`, `trsm_left_tile`,
`gemm_row_block_bytes`, `gemm_thresholds` and `trsm_thresholds` return the
entries of these tables for one element type and register file.

`measure_gemm_profile(T; register_files, rounds)` times candidate tiles on
packed panels, selects the first in table order whose time per multiply-add is
within `PROFILE_MARGIN = 0.03` of the fastest, so that noise does not replace
an earlier tile, then times distinct row-block settings with the same margin,
on rows of `A` `PROFILE_KC + 8` elements apart rather than a power of two. The
settings are a list by requested register file and for the portable default
(`ROW_BLOCK_CANDIDATE_BYTES`) that is kept apart from `GEMM_ROW_BLOCK_BYTES`,
so that an entry fitted for one register file changes no candidate of a
measurement. It does not sweep
every possible KB, tune cache blocks, or measure packing thresholds.
Equivalent ComplexF64 settings collapse to one candidate, which needs no
row-panel timing. A ComplexF32 tile of several vectors or of 64-byte vectors
loads elements from the panel for every setting, while its edge tiles read
blocks, so the panel does not rank its settings: the profile takes the entry
of `GEMM_ROW_BLOCK_BYTES` for the first requested register file that lists
the tile. These are the complex tiles of `:avx512`; first in the list of the
default register files, the 16-byte block of `:avx2` ran `transpose(A)*B`
with 8 output rows in 1.2 to 1.7 times the time of the 64-byte block of the
table on the Xeon W-2145. The optional `row_shapes`
argument supplies `(m, n, k, weight)` tuples: positive dimensions and relative
call frequencies for complete unpacked `transpose(A) * B` products. Row-block
selection minimizes their weighted least seconds per call. Weights are finite
positive Float64 values, normalized by their maximum; tiny relative weights
can round to zero. Shapes affect only KB, not packed-tile selection or
thresholds. The inputs are deterministic dense matrices reused between calls,
with alpha one and beta zero. They do not model cold data, other scalar
values, conjugation or non-unit strides. Caller records must retain shapes,
weights and the profile; the returned `seconds` vector still reports only
packed-tile timings. One smaller tile is not a reliable predictor: the KB that
it prefers can lose on actual transposed-A products. Caller-weighted shapes
can include short depths and narrow outputs. A profile still needs held-out
performance validation for its intended workload, with a setup-compilation
budget. Shape count and size add setup time and allocation; they do not add
work to later kernel calls. Thresholds and the left TRSM tile use the caller's `threshold_file` when
specified. Otherwise they use `:neon` on AArch64 and the first requested
register file containing the winning tile on other architectures. This setup
policy is independent of tile selection: duplicate tiles in different tables
do not select x86 thresholds on AArch64. All requested tile candidates remain
in the timing sweep. The returned profile is labeled `:measured`. A rule
that was measured with one tile reads the tile of the algorithm and not the
label (`first_avx512_tile`), so a measured profile that keeps the first
tile of `:avx512` takes it. By the unpacked tile: the default tile of a
complex left `trmm!` with `op(A) = A` under `Fast` (`keeps_default_tile`,
on x86-64; the label `:avx512` selects it on every architecture), the tile
of 8 columns on the route of the triangle orders (`triangle_tile`), the
triangle orders that a measured profile takes from the table
(`measured_triangle_orders`) and the pass of 8 columns of `gemm!` for
outputs of few rows (`few_rows_tile`). By the packed tile: the entries
`triangle` and `symmetric` of `PACKED_BLOCKS` that a measured profile takes
(`measured_blocks`), and on x86-64 the packing of complex left products
(`TRMM_LEFT_TILE_PACK`), the tile of the row form of left solves
(`TRSM_LEFT_ROWS`, `TRSM_PROFILE_ROWS`) and, under `Fast`, the diagonal
blocks of the packed solves and the orders and the tile of the profile in
the row form of complex left solves (`TRSM_FAST_DIAGONAL`,
`TRSM_FAST_ROWS`). One rule reads the threshold file instead: a measured
profile takes the entry `left` of `PACKED_BLOCKS` with every tile.

All profiles use `PROFILE_KC = 256`. Their unpacked algorithm matches Reference;
their packed and BySize algorithms match reference accumulation in those inner
blocks. Tile selection and row-block measurement therefore preserve results.
Packed A targets about 384 KiB (`PACKED_A_BYTES`) and `nc` is 2048; these
are table choices, not a measurement of each caller's available cache.
`gemm_profile` and `measure_gemm_profile` take `a_block_bytes`, `row_span`
and `column_span` keywords, which set `mc` and the spans of the unpacked
traversal of a profile for a cache of another size; they change the speed
only, and `kc` stays `PROFILE_KC`. `bench/tune_gemm.jl` sweeps them.

A `BySize` also holds block rules, one `PackedBlocks` per family of
products: `triangle_blocks` for the products on a triangle,
`symmetric_blocks` for the symmetric products and `left_blocks` for `trmm!`
on the left. A rule states a block of rows
of `op(A)` in bytes, equal blocks of columns of at most a stated count with
a stated least number of blocks, and the orders of the products that take
them. Where `BySize` selects its packed driver for a product of the family
whose dimensions lie in the orders, the driver runs with these blocks in
place of `mc` and `nc` of `packed` (`block_packed`). A call on another
route reads no rule: a `symm!` or `hemm!` that copies a small `A` to a dense
matrix and runs `gemm!`, and a thin product that the unpacked driver takes.
The rule changes
neither `kc`, nor the tile, nor a threshold, and no block exceeds that of
`packed`: the route and the bits of every call are those without the rule,
and the workspace queries of the products on a triangle and of the
symmetric products, which size the blocks of `packed`, stay sufficient and
unchanged. A left `trmm!` takes the rule wherever the package builds its
packed algorithm from a `BySize`: for `Vectorized`, from the default
algorithm of `gemm!`; for a `BySize`, `Tuned()` and `Fast` with a profile,
from that algorithm; and for the real transposed products that `Fast` packs
(`trmm_packed_algorithm`). `trmm_workspace_size` sizes the blocks of the
rule, so the query and the least workspace of a call agree with the blocks
that the call runs and shrink with a rule. The queries with dimensions of
the callers that size a left `trmm!` with a `BySize` at the dimensions of
each call shrink with it: `trtri!` and `potri!` with a `BySize` panel. The
pullbacks run the default `Vectorized` of `trmm!`, also under `Fast` with a
profile, so their queries do not change. The bound of `trtri!` and
`potri!` without dimensions keeps the blocks of `packed`
(`trmm_left_bound`). The rules are stated inputs: fields of the
algorithm that the caller passes, set by the keywords `triangle_blocks`,
`symmetric_blocks` and `left_blocks` of `BySize`, `GemmProfile`, `gemm_profile` and
`measure_gemm_profile`, with the entries of `PACKED_BLOCKS` for the register
file as defaults of the profiles. The table holds rules for `:avx512`
only.

The entries `triangle` and `symmetric` of `:avx512`:

| type       | `triangle`                              | `symmetric`                           |
|:-----------|:----------------------------------------|:--------------------------------------|
| Float32    | `PackedBlocks(131072, 0, 1, 256:768)`   | `PackedBlocks(131072, 0, 1, 384:512)` |
| Float64    | `PackedBlocks(131072, 258, 2, 288:480)` | `PackedBlocks(131072, 0, 1, 192:320)` |
| ComplexF32 | `PackedBlocks(131072, 0, 1, 192:512)`   | `PackedBlocks()`                      |
| ComplexF64 | `PackedBlocks(131072, 258, 2, 192:288)` | `PackedBlocks()`                      |

Each rule states blocks of `op(A)` of 128 KiB, a third of the rows that the
384 KiB of the packed algorithm give, and the rules of Float64 and
ComplexF64 on a triangle also state equal blocks of at most 258 columns, at
least two, so that every order in their ranges takes its columns in two
blocks. The range of a rule bounds the order of a product on a triangle from
both sides and its inner dimension from below, and both dimensions of the
output of a symmetric product: a product on a triangle with fewer steps than
the first order of the range, as in the update of a factorization, keeps the
blocks of `packed`, and one with more steps than its order takes the rule.
The entries were fitted on the Xeon W-2145 with the first tiles of `:avx512`
and 1, 8 and 16 callers at once, each against the same `BySize` without the
rule ([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#packed-blocks-of-the-triangle-and-symmetric-products)):
`syrk!` and `herk!` with both triangles and both flags, `gemmt!` with three
pairs of flags, `syr2k!` and `her2k!` with three forms, and `symm!` and
`hemm!` with both sides and both triangles, at the orders 192 to 1024, and
products with an inner dimension below and above the order and symmetric
products with a rectangular output between the orders 192 and 768. A range
holds the measured orders between which every product of the fit that reads
the rule met the bounds: with 8 callers at most 0.98 of the time in each of
two to six processes, and a median gain of the entry of at least 5%; with
one caller at most 1.02 times the time, by the least time over the
processes, or 1.05 where 8 callers gained 10% in every process; with 16
callers at most 1.03 times the time. Ratios of the time with the rule to the
time without it, for the products of the fit inside the ranges:

| entry                | products | 8 callers, median   | 16 callers   | one caller   |
|:---------------------|---------:|:--------------------|:-------------|:-------------|
| Float32 `triangle`   |       92 | 0.88 to 0.98, 0.93  | 0.81 to 0.96 | 0.95 to 1.01 |
| Float64 `triangle`   |       48 | 0.71 to 0.92, 0.84  | 0.70 to 0.86 | 0.93 to 1.01 |
| ComplexF32 `triangle`|      106 | 0.90 to 0.98, 0.94  | 0.82 to 0.98 | 0.95 to 1.01 |
| ComplexF64 `triangle`|       50 | 0.76 to 0.92, 0.86  | 0.69 to 0.93 | 0.95 to 1.04 |
| Float32 `symmetric`  |       20 | 0.92 to 0.98, 0.95  | 0.84 to 0.90 | 0.99 to 1.01 |
| Float64 `symmetric`  |       22 | 0.88 to 0.97, 0.93  | 0.79 to 0.96 | 0.93 to 1.01 |

The ranges end where a measured product left the bounds. For Float64 on a
triangle `syr2k!` on the upper triangle with `op(A) = A` took 1.023 times
the time with one caller at order 500, by the least of six processes, for
0.90 to 0.92 with 8, and from order 768 the products `syr2k!` and `gemmt!`
took 0.98 to 1.13 with one caller for 0.89 to 0.97 with 8. For ComplexF64
the products `her2k!` and `gemmt!` and `herk!` with three times as many
steps as the order took 1.02 to 1.04 with one caller at the orders 320 to
512 for 0.88 to 0.96 with 8. Without the blocks of columns the products of
the two types gained less than 2% with 8 callers from order 288 for
ComplexF64 and from order 768 for Float64. For Float32 eight of ten
products at order 960, and for ComplexF32 every product at order 768,
gained less than 2% with 8 callers in a process; blocks of columns took
1.02 to 1.08 times the time with one caller at the orders 256, 512 and 768
to 1024 for Float32 and at the orders 240, 256, 320 and 512 for
ComplexF32, so these rules state none. The ranges on a triangle start
above the triangle orders of the type, at the
first order that was measured there: in the triangle orders the products
with `op(A) = A` run the unpacked driver and read no rule. For Float64 the
rule took at most 1.02 times the time of an explicit `Packed` of 64 rows
and 126 or 252 columns, whose last block of columns is a short one, with 8
callers at every order of the range; with blocks of `op(A)` of 192 KiB the
rule took up to 1.07 times that time at order 320.
For the symmetric products of Float64 the left product of 192 × 384 took
0.97 to 0.98 of the time with 8 callers and 1.02 times the time with one,
and from order 480 a product gained less than 2% in one process; from
order 768 the smaller blocks took 1.02 to 1.10 times the time with 8
callers. For Float32 the squares of the orders 288 and 320 gained 4 to 7%
with 8 callers, but the left products of 288 × 480 and 288 × 512 and the
right product of 320 × 512 gained less than 2% in one of four processes, so
the range starts at 384; at order 768 one product gained 1.4% in one
process, and at the orders 192 to 256 the products with a workspace take the
dense copy and read no rule. For ComplexF32 at the orders 192 to 288 and for
ComplexF64 at 192 to 256 every `hemm!` gained with 8 callers, 2 to 9%, with
a median of 4.6%, below the bound of 5%, and from order 480 the ComplexF64
products took 1.04 to 1.17 times the time: their entries are
`PackedBlocks()`. A rule has one range and one form of blocks, so it cannot
state blocks of columns for the orders at which they pay and none
elsewhere.
A second measurement timed 359 products inside the ranges at orders
between those of the fit and with the forms of `gemmt!`, `syr2k!` and
`her2k!` that the fit left out. At order 272 of ComplexF64, between the
orders 256 and 288 of the fit, three products are above the bound of one
caller: `gemmt!` on the lower triangle with a conjugated second factor and
`her2k!` with `op(A) = A` on both triangles took 1.020 to 1.024 times the
time with one caller, by the least times of six processes, for 0.88 to
0.91 of the time with 8 callers, a gain below the 10% that allows 1.05.
The entry keeps the range 192 to 288: the excess is at most 0.0044,
products that run equal code with and without the rule differed by up to
0.005 by the least times of six processes, and the products at the orders
257 to 288 took 0.76 to 0.91 of the time with 8 callers. The orders 258 to
287 other than 272 were not timed. The other 356 products met the bounds,
one of them, `herk!` of ComplexF32 at order 255, in five of six processes.
A measured profile and `Tuned()` with the thresholds of
`:avx512` take the two entries only when the measured tile is the first
tile of `:avx512`, the tile that the entries were fitted with
(`measured_blocks`), and no rule of the two families for another tile.
The rules are measurements of one CPU and hold wherever the profile is
named, also on AArch64.

The entry `left` of Float64 for `:avx512` is
`PackedBlocks(0, 512, 1, 768:1000)`: a
left `trmm!` whose rows and columns both lie in 768 to 1000 takes its
columns in two equal blocks, in place of one block, whose band of
`kc = 256` rows exceeds the 1 MiB of L2 of a core from 512 columns. On the
Xeon W-2145 these products took 0.87 to 0.91 of the time with one block
with 8 callers, 0.90 to 0.93 with 16 and 0.96 to 1.03 with one, for
`op(A) = A` and for the transposed products that `Fast` packs
([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#left-trmm-under-the-avx512-profile)).
The range ends at the measured orders between which every measured product
met the bounds of the record. Blocks of at most 512 columns gained as much
with 8 callers at orders 1024 to 2048 and for products with twice as many
columns as rows from order 512, but at order 1024 the transposed upper
product that `Fast` packs took 1.02 times the time with one caller for
0.90 with 8, which the bounds do not admit, and a rule has one range. The
rule is a measurement of one CPU and holds wherever the profile is named,
also in a measured profile and `Tuned()` with the thresholds of `:avx512`,
with every tile, and on AArch64. No rule of `left` passed the bounds for Float32, whose transposed
products lost 5 to 10% with one caller from order 1024 and gained less
than 2% with 8 at order 768, nor for ComplexF64, and ComplexF32 was not
measured in full. Every other entry of
the table is `PackedBlocks()`, which applies to no product. An explicit `Packed` has no
rule, and `gemm!`, `trsm!`, `trmm!` on the right, the widened products and
the weighted products that pack the weighted elements read none. The positional constructors of
`BySize` hold no rule, and a copy with other drivers or thresholds
(`with_fields`, `with_trsm`, `with_drivers`) keeps the rules. A
[record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#block-rules-of-bysize)
compares the times of the products, the package image and the first calls
of the trees before and after the fields.

`tuned_profile(T)` caches one measured profile per element type and process.
A `Base.OncePerProcess` slot and lock serialize initialization; only success
fills the slot, so failed or interrupted measurements can be retried. Loading
the package does not measure a profile. `Tuned()` resolves the profile's
`BySize` or `Sided` algorithm for supported products, solves and inner roles.
Repeated calls reuse the stored algorithm boxes but can still allocate scalar
boxes and dispatch dynamically. Allocation-sensitive code passes a concrete
algorithm through a function boundary after resolving it at setup.

`Fast(p)` carries a concrete `GemmProfile` in its type. Supported matrix roles
use its tiles while the policy's fields continue to control schedule selection.
A tiled profile must use `BySize` algorithms with
`kc = PROFILE_KC` in `bysize` and both sides of `trsm`. This keeps the inner
blocking compatible with Fast's accuracy queries. An all-`Reference` profile,
which `gemm_profile` returns for an element type other than the BLAS types,
selects the portable defaults. `Fast(Tuned())` resolves the
cached profile through `with_tuned` before constructing inner algorithms;
`Fast(tuned_profile(T))` passed through a function boundary avoids that dynamic
resolution. See [Fast policy](src/fast_policy.md) for family-specific choices,
including small congruences and derivative rules.

Table parameters are starting choices for the named register files. They do
not establish optimality for all CPUs with that instruction set, or for every
layout, shape and caller count. Keep the profile and measurement configuration
with a performance record, and validate a selected profile on held-out
workloads. Earlier table and dispatch observations are retained in the
[manual notes](../bench/results/prose_manual_notes.md#profile-dispatch-observations)
and [design measurements](../bench/results/design_measurements.md).

## 11. `syrk`, `herk`, `gemmt`, `syr2k`, `her2k`, `symm` and `hemm`

These kernels update one triangle of C with a symmetric or Hermitian rank-k
product. They leave the other triangle untouched. For complex A, SYRK accepts
N/T and HERK N/C; for real A, both accept N/T/C. HERK takes real scalars.
HERK uses only the real part of an existing diagonal and writes zero imaginary
parts, including its scaling quick path.

The arithmetic on the selected triangle follows GEMM with the corresponding
operand flags and algorithm, except for HERK's real diagonal rule. The
unpacked driver visits groups of columns, using full GEMM tiles away from the
diagonal and restricted stores across it. Small triangles use smaller column
groups or one-column tiles according to panel layout. With `op(A)` transposed,
the rows of `A` are a row panel whose edges off the diagonal blocks take tiles
of halving width, each a pass over the steps with its own transposes; below
`rank_k_small_rows` (40 rows for Float64, 64 for ComplexF64, 128 for the
single-precision types) the triangle takes the one-vector column groups of a
small triangle instead. One-column tiles remain for row panels of
one row, of at most half a vector of rows (a quarter for a complex type) with
fewer than 32 steps in the block, of two real rows with fewer than 128 steps
and of two complex rows. The packed driver skips
tiles outside the triangle and uses padded panels for partial tiles. A
crossing takes the whole tile when its micro-panel has rows in its last
vector: a real tile of several vectors, and a complex tile of two; other
crossings use one-vector pieces and skip pieces wholly outside the triangle,
since a tile mostly of padded rows, and complex tiles of more vectors on NEON,
cost more than the pieces
([measurements](../bench/results/design_measurements.md#rank-k-crossings)).
Packed crossings and complete unpacked diagonal rows use plain input loads;
genuinely partial rows retain masks or row-panel edge handling. Output masks
always restrict stores to the requested triangle.

GEMM and rank-k share the `ProductBlocks` reduction schedule: identical block
extents, beta for the first block, and real one for later blocks. This includes
the generic reference fallback. HERK's quick scaling and product paths share
real-diagonal handling. Named-profile thresholds remain inputs. The row
floor of NEON's Float32 transposed rank-k threshold (`GEMM_THRESHOLDS`)
limits extrapolation to tiny triangles with long reductions.

`BySize` selects packing with `rank_k` or `rank_k_transposed`. Small
transposed triangles below `rank_k_small_rows` use `rank_k_small`, which
accounts for their one-vector column groups. The workspace query considers this
threshold only within the same order range. With sufficient workspace, the
ComplexF32 NEON profile packs these panels at orders 96 through 127. The
[Apple M1 measurements](../bench/results/2026-11-28_m1_neon_fit/other-types/rank-k-shared/README.md)
give the workspace cost per caller for five public products. Weighted and widened rank-k
products retain the ordinary two thresholds because their fallback schedules
differ: a weighted copy followed by GEMMT, or row panels that convert on load.
Both-transposed GEMMT also retains `rank_k_transposed` because its unpacked
schedule uses whole tiles on the transposed output.

An untransposed BLAS operand can also trigger packing when its column spacing
is a multiple of `RANK_K_CONFLICT_BYTES`, its order reaches
`rank_k_conflict_rows`, and its depth is at least 32. This is an explicit
stride-based cache-conflict heuristic. The thresholds are package constants,
the same for every profile; they do not inspect the host cache. Both drivers apply identical
inner blocks and output stores, including storage rounding under Widened.

A `BySize` also holds a range of orders, `triangle_orders`, a keyword of its
constructors that is `1:0` in the default algorithms. For
`op(A) = A` and an order in the range, at every inner dimension, `syrk!`,
`herk!`, `gemmt!`, `syr2k!` and `her2k!` run the unpacked driver in place
of the selection by `rank_k`
(`runs_triangle`), on the blocks of `packed.kc` steps, so the bits are those
of every other route. The driver runs the tile of `unpacked`, except for
the first tile of `:avx512` (`first_avx512_tile`): `triangle_tile` replaces
the real tile of 4 vectors by 6 columns with 2 steps by 3 vectors by 8
columns with 1 step, and the complex tile of 2 vectors by 6 columns by 1
vector by 8 columns, with the same vectors and the same row block. The test
reads type parameters, so the `:avx2` tile of 2 vectors of 32 bytes by 6
columns, a real tile used with a complex type and every other tile keep
their tile. In the range a call
whose workspace holds the packed blocks still packs an operand without
unit-stride columns, and the stored columns of the conflict rule that are
at least `RANK_K_TRIANGLE_CONFLICT_BYTES`, 3072 bytes, apart in either
order (`triangle_packs`). With columns 1024 and 2048 bytes apart the unpacked
driver with the narrow tile was faster than the packed one on the Xeon
W-2145 at 32, 64 and 128 steps; at 3072 bytes it was slower at 128 steps
for three of the four types, and at 4096 and 8192 bytes from 64 steps. The
packed calls take the blocks of `triangle_blocks`.

The profiles take the range from the table `TRIANGLE_ORDERS` by register
file and BLAS type (`triangle_orders(T, file)`), as they take the block
rules, and `GemmProfile`, `gemm_profile` and `measure_gemm_profile` take
another range as the keyword `triangle_orders`. The `:avx512` profiles hold
`128:240` for Float32, `120:264` for Float64, `24:48` for ComplexF32 and
`24:64` for ComplexF64; every other entry is `1:0`. The entries hold
wherever the profile is named, also on AArch64. They were fitted with the
first tile of `:avx512` on the Xeon W-2145, so a measured profile takes
those of its threshold file only when its tile is that tile
(`measured_triangle_orders`) and holds no order with every other tile; the
keyword applies with every tile. The ends of a
range are measured orders: inside it every measured product on a triangle
(both triangles, the three families, inner dimensions from 32 to three
times the order, dense and padded operands) met the following bounds by
the least time over the processes of the measurement: at least 2% faster
with 8 callers, at most 2% slower with one caller, or 5% where 8 callers
gained 10%, and at most 3% slower with 16 callers. Single processes show
products without a gain with 8 callers, which the record names. The route
with the tile of the profile itself gained nothing over the selection by
`rank_k`, so the ranges exist together with the narrow tiles.

The route is that of every caller of
the driver with a `BySize`: `Fast` with a profile, the trailing updates of
the blocked factorizations and the weighted products that run `gemmt!` on a
weighted copy. The widened products keep `rank_k`. The workspace queries
do not see the range: they size the packed blocks by the thresholds, which
holds every route. With a tile that `triangle_tile` leaves as it is, the
route runs the drivers of the products outside the range, so it adds no
specialization to the package image or to a first call. A kernel of a
`BySize` with the first tile of `:avx512` compiles the driver for both
tiles, whether or not the range holds an order: on the Xeon
W-2145 the first calls of the products on a triangle with `Fast` and the
`:avx512` profile take 3.2 to 3.7 s more per BLAS type (49.9 s against
36.3 s over the four types), and the package image is 0.18 MB larger,
0.28 MB together with the orders of the table. A
[record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#triangle-orders-and-copy-threshold-of-bysize)
compares the times of the products, the package image and the first calls
of the trees before and after this field and the threshold `a_copy`, and
[another](../bench/results/2026-12-24_xeon_caller_remedies/README.md#triangle-route)
holds the fit of the orders, of the narrow tiles and of the conflict
stride.

`syrk_workspace_size(T, n, k, alg)` sizes both SYRK and HERK. For Packed it
uses the GEMM buffer size; for BySize it follows the rank-k thresholds, which
can differ from GEMM's. Tests compare the promised GEMM entries bitwise,
check HERK's real diagonal separately and protect the unused triangle.
[Recorded comparisons](../bench/results/prose_manual_notes.md#additional-driver-observations)
explain the original threshold choices.

GEMMT, the `gemmt` extension of OpenBLAS and MKL, computes one triangle of
`α op(A) op(B) + β C` with independent flags for `A` and `B`. The rank-k
drivers take the second operand and its flag as arguments, and SYRK and
HERK pass `B = A` with the flag of the second factor, so the three kernels
share one compiled driver per flag pair. The contract is the bits of GEMM
with the same flags, algorithm and workspace on the triangle, without a
real diagonal. The unpacked driver takes the panels of the unpacked GEMM
for each flag pair; with both flags transposed it computes the other
triangle of `transpose(C) = op(B)ᵀ op(A)ᵀ` and stores into rows of C, as
GEMM does for the whole matrix. The packed driver packs `op(B)` from `B`.
`BySize` selects by the rank-k threshold of the flag of `op(A)`, and
`gemmt_workspace_size` equals `syrk_workspace_size`. A call with character
flags can compile every flag pair, as for GEMM. The precompile workload
covers these entries; specialization and image-size checks constrain changes
to their shared drivers and stores.

SYR2K and HER2K have the arithmetic of two GEMMT calls on the same
triangle with the same algorithm and workspace. The first stores
`α op(A) op(B)ᵀ + β C`. The second computes the update with
`α op(B) op(A)ᵀ` and `β = 1`, with `conj(α)` and adjoints for HER2K,
whose diagonal is then made real. The contract is the bits of that
composition. The terms of the first call pass through the store of the
second once per block of steps, so the rounding depth is that of GEMM plus
one rounding per block for a real type and two for a complex one, and the
underflow weight is twice that of GEMM. With one column per operand and
`β = 1`, the AArch64 Fast HER2K path can keep the first result in registers
and update the triangle in one pass. It preserves the two separate
roundings. Each product starts with a fused multiply-add from zero.
HER2 uses a different product order, even for the same vectors.

SYMM and HEMM multiply a symmetric or Hermitian matrix given by one stored
triangle with a dense matrix on either side. The contract is the bits of GEMM
on the dense matrix: the kernels call the drivers of GEMM on `SymmetricView`,
a read-only view of the stored triangle whose element access mirrors the other
triangle, conjugated with a real diagonal for HEMM, so that the same algorithm
with the same workspace gives the same bits as `gemm!('N', 'N')` on the dense
copy, and the other triangle of `A` is never read. The view has the generic
layout: the packed driver packs it with the structured packers of the view,
which split the steps of each micro-panel into the stored region, packed by
vectors as the stored matrix, the mirrored region, packed by vectors from the
transposed positions with the packer of `'T'`, or of `'C'` for a Hermitian
view, and the steps that cross the diagonal, packed through the view's element
access; a stored matrix without unit-stride columns and a partial last
micro-panel are packed through the view. The unpacked driver reads the view
through `SymmetricPanel`. A tile of the compute type splits its steps into
three ranges in their order: the steps entirely in the stored triangle, read
as a column panel of the stored matrix; those entirely in the other triangle,
read as a row panel of the stored matrix, its rows in blocks transposed in
registers (scalar row loads for complex elements of 16 bytes), conjugated for
a Hermitian view; and the few steps that cross the diagonal, read through the
view element by element. Each range continues the accumulators of the one
before it, so the bits are those of the tile on the view. A widened tile reads
the view through `SymmetricPanel` alone, whose loads of a piece of a column
take one vector in the stored triangle, one stored element per lane along a
row in the other triangle, and single elements across the diagonal. This holds
for a stored matrix with unit-stride columns, of the compute type or, for a
widened algorithm, of the storage type through a `ConvertedPanel`, whose loads
convert the stored elements exactly; other matrices take the reference loops.
`BySize` with workspace selects its packed algorithm at every eligible size,
except for a `B` of at most 3 columns (`A` on the left) or 4 rows (`A` on
the right, `SYMM_THIN`): when the tiles read its operands, a stored matrix
and a `B` with unit-stride columns, such a product takes the unpacked tiles;
with other layouts it packs, since the unpacked driver would run the
reference loops. On a Xeon
W-2145 products with 1 to 4 such columns beyond the dense orders took 0.39
to 0.94 of the time of the packed driver with the default tile, with 6 to 16
up to 1.5 times as long, and with the `:avx512` tile 4 columns on the left
of ComplexF32 took 1.2 to 1.3 times as long.
Both drivers use the same `kc` blocks, so this selection preserves bits.
The [recorded comparisons](../bench/results/design_measurements.md#symm-and-hemm)
motivate the rule without guaranteeing it is fastest for every workload. For a
small order, a `BySize` call whose workspace also holds the dense matrix, as
`symm_workspace_size` gives it, copies the stored triangle and the transposes
of its blocks into it and runs `gemm!` with the `BySize` on it, with the same
bits: the packers of the view take the steps that cross the diagonal one
element at a time, all of them for an order of at most the rows of the
micro-panel, while the copy takes blocks of 64 bytes per column, transposed in
registers, with loads masked to the stored triangle. It applies to an `A` of a
BLAS type equal to the compute type with unit-stride columns, up to 4 times
the rows of the micro-panel of the packed tile and up to 256 KiB of dense
matrix (`SYMM_DENSE_PANELS`). For a `B` with at most 16 columns (`A` on the
left) or rows, it also applies up to 8 times those rows and order 64
(`SYMM_DENSE_THIN`): such a product does not amortize the structured packing
of `A`, and a taller `B` does. On a Xeon W-2145 the copy takes 0.4 to 1.0 of
the time of the structured packing within these limits, about 1.02 to 1.07
in a few corners (an `A` of order 12 on the right of ComplexF64 with 192 or
more rows), and up to 1.14 beyond them; the limits need a refit on CPUs with
other caches and tiles. Each range is a function of
its own rather than inlined into every tile, limiting duplicate generated code. The default is the `BySize` of GEMM, and
`symm_workspace_size` is the query of GEMM for the product's shape with the
packed algorithm of a `BySize` or, for a small order of a BLAS type, the dense
matrix and the `gemm!` workspace on it when that is larger.

## 12. `trsm` and `trmm`

TRSM overwrites B with the solution of `op(A)*X = α*B` on the left or
`X*op(A) = α*B` on the right. It reads only the indicated triangle and skips a
unit diagonal. Alpha zero fills B without reading A or B. Components must be
floating-point; a read zero diagonal follows division-by-zero semantics.

Each element starts from alpha times its input, subtracts solved terms one at
a time in substitution order, and divides by its diagonal when required.
Complex division uses the explicit `divide` implementation. The reproducible
drivers retain this sequence, so tile and cache-block sizes preserve reference
bits. Fast can select block updates with a different association; its accuracy
queries cover that schedule separately.

TRSV and TRSM store each solved unknown in the output element type before
later unknowns read it, with every algorithm: a widening algorithm rounds
each unknown to the storage type at its store and reads the rounded value
for the later unknowns. The widened unpacked and packed drivers keep the
partial sums of `B` in a compute-type copy, so each element takes one
storage rounding, when it is solved (`storage_roundings` is 1). If the
output is narrower than the promoted compute type, those stores add rounding
that a compute-type-only error bound does not cover, and their propagation
through later unknowns is not counted. Use an output of the compute type
when that bound is required.
Smith complex division has no general rescaling for extreme divisors: its
denominator can overflow although the quotient is representable, and infinite
components can produce NaN. Its stated error bounds exclude intermediate
overflow and include only the documented underflow allowances.

Unpacked tiles load accumulators from B. Left solves transpose vectors into
rows of columns and solve those rows in order. One-column tiles and tiles
whose real-component vectors exceed 64 bytes solve by lanes; the loop avoids
quadratic growth of generated row-solve code for wide custom tiles.
The row solve transposes all `W` lanes of a tile whatever its rows, so a
left block of at most `W/2` or `W/4` rows of a tile of one vector takes the
tile of that width, at least 2 lanes, in the full groups of columns of a
`B` with unit-stride columns solved in its own type; other groups keep the
tile, which limits the compiled tiles (6.6 MB of the package image). On the
Xeon, a Float32 solve of 4 rows and 256 columns takes 0.30-0.38 of the time
of the 16-lane tile, one of 8 rows 0.48-0.62, and a Float64 solve of 2 or 4
rows 0.52-0.75 of the time of the 8-lane tile.
Right solves advance by columns, with independent vectors of rows. Exact-width
remainder groups are used except for Float32 NR=3 and complex NR>3, which
use single-column tails. Backward
substitution uses panels with negative strides. Transposed left TRSM reads
`W` steps of `W` rows as vectors along the columns of `A` and transposes them
in registers, in tiles of every width over a whole block of rows, as TRSV
does; the remaining steps and a partial last block read single elements.

A tile of `R` vectors whose block has at most `(R - 1) W` rows runs as the
tile of `R - 1` vectors, in the unpacked and packed TRSM tiles and in the
packed TRMM tiles. Every tile therefore has whole vectors before its last
one, whose loads and stores take no mask; NEON has no masked load or store,
and LLVM emulates one with a branch per lane. Each row takes the same
operations in either tile, so the bits do not change.

The unpacked driver specializes on `RegisterTile{W,R,NR,KU}`. It omits GEMM's
row-load parameter KB, which TRSM does not use, so algorithms differing only
in KB share the driver body. Public algorithm values and defaults retain their
parameters; small checked entries can still specialize on their concrete types.

Packed TRSM solves blocks of `kc` unknowns and updates the unsolved region
with packed operands. Partial column panels use one exact-width update tile
while retaining the full packed panel stride; row edges use masked stores. A
copy with `rows` rows has leading dimension `8*cld(rows, 8) + 8`: padding
breaks power-of-two strides for power-of-two row counts of at least 16, but
not for every row count. The
left side copies the triangle, the right side copies a block of B and reads
its diagonal triangle directly from A. Alpha is applied on each element's first read. An
output without unit-stride columns takes the unpacked tiles (below), and other
layouts the reference loops.

One right-hand side, a `B` of one column on the left or of one row on the
right, its elements `ldb` apart, takes the vectorized kernel of `trsv!` in the
unpacked driver: `trsv!` gives each element the operations of `trsm!` for one
column, and a row solves `op(A)^T x = α b` with the same terms in the same
order. The products of a complex row have the unknown as the first factor,
which orders the two products of the imaginary part the other way, so a
complex row runs the column form and the transposed tiles of `trsv!` with the
swapped product form (`TileProduct{CV,false,true}`, `CV` for `op(A) = Aᴴ`,
whose `op(A)^T` is `conj(A)`). A tile of `NR` columns solves its columns
together, and for one complex row fills one row of each vector, so it is
slower than `trsv!`
([measurements](../bench/results/design_measurements.md#trsm-right-hand-sides)).

A strided `B` without unit-stride columns takes the unpacked tiles when `A`
has unit-stride columns, with either driver: the tiles load, solve and store
its elements one at a time, by lanes, and read `A` as for a unit-stride `B`.
On the right they solve the rows of `B` as the columns of `transpose(B)`,
`op(A)^T X^T = α B^T`, with the swapped product form of a complex row. A
`PermutedDimsArray` is not a strided array and takes the reference loops.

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
([measurements](../bench/results/design_measurements.md#trsm-column-form)).
The columns left after the groups of `NR` columns of a left tile, `n mod NR`
with more than `NR` columns, take the column form as well: one column at
every order, by `trsv!`, and more columns from the order of the table for
that many columns. Below `TRSM_REMAINDER_ORDER` (64), remainder groups of more than one
column retain tiles for real data or a unit diagonal. A single real column
with a unit diagonal also retains its tile. These exceptions affect access
and grouping, not substitution order.

The default `Sided(left, right)` uses separate BySize algorithms: the portable
GEMM tile on the left and two vectors by three columns on the right. For a
complex type the unpacked right tile holds the rows of its two vectors of 32
bytes in one vector of 64 bytes from order `TRSM_RIGHT_WIDE_ORDER`, 48, and at
every order with a unit diagonal, and the packed right algorithm takes that
wide vector at every order. The divisions then use the wider vector; its
hardware-register demand remains that of the two component vectors.
A stored right solve with `op(A)` transposed and few rows of `B`, from the
orders of `TRSM_ROW_ORDERS` per element type and number of rows, runs the
left tiles on the rows of `B`, which read `A` by its columns; the right tile
loads each element of `op(A)` from a row of `A`. The bits are the same.
A left solve of `Float32` arrays with an order of `TRSM_LEFT_ROWS`, 9 to
448, and at least 32 right-hand sides runs the right tile on the rows of
`B`: a buffer on the stack takes the transpose of a chunk of its columns,
so that each lane holds a right-hand side, where the left tile solves the
rows of a block one after the other. The bits are the same.
The tile is the default right tile of the element type, and on x86-64 the
tile of a `BySize` whose packed driver has the first `:avx512` tile of
`GEMM_TILES`: 4 vectors of 16 right-hand sides by 6 columns, on chunks of
whole tiles of right-hand sides, from order 48 and from order 16 with at
least 48 right-hand sides (`TRSM_LEFT_ROWS.tile`). A `BySize` with another
tile, every algorithm on another architecture and the other shapes keep the
default tile and chunks of whole vectors. With the `:avx512` profile on the
Xeon W-2145 these solves took 0.57 to 0.71 of the time with the default
tile at square orders 120 to 256 and 0.84 to 0.88 at 16 × 512, with one and
with 8 callers, and at orders 16 to 48 with 32 to 64 columns inside the
shapes 0.81 to 0.94 with 8 callers and 0.83 to 1.01 with one; the measured
shapes left out (orders 9 to 32 with 32 columns, order 9 with 48 and 64)
took 0.88 to 1.03 with 8 callers and not less in every case
([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
On x86-64 a left solve of `Float64` arrays by such a `BySize` runs the same
form with its tile, 4 vectors of 8 right-hand sides by 6 columns, for the
shapes of `TRSM_PROFILE_ROWS`, from 32 right-hand sides: orders 96 to 320
with `op(A)` transposed, and orders 96 to 128 with `op(A) = A` and at most
as many columns as rows. The bits are the same. With one and with 8
callers these solves took 0.59 to 0.93 of the time of the tiles on the
columns of `B` with `op(A)` transposed and 0.72 to 0.89 with `op(A) = A`.
The other shapes keep those tiles: they did not take 0.93 of the time or
less in every operand placement
([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
On x86-64, `Fast` with a workspace runs the same form for left solves of
complex arrays with at least 32 right-hand sides, for the orders of
`TRSM_FAST_ROWS` per element type and flag of `op(A)`: with the first
`:avx512` tile, 2 vectors by 6 columns, for an algorithm that states it,
and with the default right tile for the default algorithm. The right tile
takes the element of `op(A)` as the first factor of each product and the
conjugate of `A` for `op(A) = A'`, so the bits are those of the reference
for every flag, and the workspace query does not change. With 8 callers
these solves took 0.40 to 0.93 of the time of the tiles on the columns of
`B` with the `:avx512` profile and 0.50 to 0.95 with `Fast()`
([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#trsm-row-form)).
On AArch64, unpacked left solves with unit row strides and 32 to 2,048
right-hand sides solve four columns at a time in registers for orders 8
and 16 of ComplexF32, order 8 of Float64 and order 16 of Float64 with a
transposed operand. The full row count removes partial-row masks. The
last one to three columns use single-column tiles. These solves keep
the substitution order and use no extra workspace.
A stored solve without a workspace, from the orders and counts of
right-hand sides of `TRSM_BLOCK_ORDERS`, runs by blocks in place: the tiles
solve `TRSM_BLOCK_KC` (64) unknowns, and the update tiles of the packed
driver subtract their products from the later elements, `TRSM_BLOCK_MC` (96)
rows at a time, on the operands themselves, so that a solve whose `A` exceeds
the caches reads each part of it once per block. Each element receives its
terms in the order of the reference, so the bits are the same. The left side
takes the blocks for `op(A) = A` of the real types.
A profile
uses `TRSM_LEFT_TILES` on the left and its GEMM tile on the right, except that
complex profiles with NEON thresholds use 2x4 on the right. A packed left
solve of a complex type solves its diagonal blocks with the left tile of the
BySize, and of a real type with its packed tile. With workspace, BySize packs
when the `TrsmThreshold` of the flag of `op(A)` matches, and above order `kc`
for right solves from the order, the rows and the elements of `B` of
`TRSM_RIGHT_ORDER_ELEMENTS`: order 448 for Float64, 384 for Float32 and
ComplexF32 and 320 for ComplexF64, with at least 128 rows of a real type or
32 of a complex type, and 1 MiB of Float64, 512 KiB of Float32 or 256 KiB
of a complex type. Below these orders the packed solve took 1.03 to 1.26
times the unpacked time on the Xeon W-2145, with the default tiles and
with those of the `:avx512` profile. The threshold `large` of a left solve
applies above order `kc`, where packed A serves several row blocks. Each
profile supplies this value through `TRSM_THRESHOLDS`. The left thresholds
follow timings on the Xeon W-2145 at orders 64 to 2048 and 8 to 1024
columns, of which the orders 384 to 2048 are above `kc`
(`bench/trsm_left_thresholds.jl`,
[record](../bench/results/2026-12-04_xeon_trsm_left/README.md)): with the
tiles of the `:avx512` profile and `op(A)` transposed, the packed solve of a
`B` of 8 to 32 columns took 1.0 to 5.9 times the unpacked time above `kc`,
so that profile packs such solves from 56 columns for Float64, from 64 for
Float32 and ComplexF64 and from 96 for ComplexF32, with a least work
`m² n` for the last three. On this grid the driver that the tables select
takes at most 1.25 times the time of the faster one, and at most 1.4 times
at the other orders and column counts of the record, except for a Float64
`B` of 8 columns with `op(A) = A` at orders 1664 to 1920 (up to 1.8
times), below the order 2048 from which the unpacked solve takes the
column form. Narrower solves need
a matching threshold; below `kc`, the packing rules select transposed A. A power-of-two column
stride of B still packs by the stride threshold. The threshold combines size,
a stride-based cache-span estimate, and a condition for columns not aligned to
64 bytes. This constant is a selection heuristic, not a machine query. Without
workspace the driver is unpacked.
The default right thresholds follow timings of the packed against the
unpacked solve on a Xeon W-2145 at orders 64 to 640 and 64 to 2048 rows. A
`B` with columns a power of two of bytes apart packs from a span of 640 KiB
and order 128 (768 KiB and order 160 for Float64 with `op(A) = A`; 1 MiB and
order 64 for Float32). A complex `B` of at least 256 rows packs from order
320. A `B` whose columns do not all start at a multiple of 64 bytes packs
from order 256 with at least 64 rows for Float64 with `op(A) = A`, from
order 128 with `op(A)` transposed, and for the complex types from orders 64
to 192. Below these sizes the unpacked solve took 0.84 to 0.97 of the
packed time. A `B` for which one to six times the distance of the columns is
within 16 bytes of a multiple of 4 KiB without being one (`near_page_stride`:
255, 257, 341 or 1023 rows of Float64) packs from order 96, or from order
64 in single precision: the unpacked
tiles load from one column what has, in the low 12 bits of the address, the
position of an element just stored to another column, the processor delays
the load, and the unpacked solve takes 1.1 to 1.45 times the packed time.
The workspace query does not know the stride, so it returns the bytes of
the packed solve from that order on the right. The `:avx512` profile packs
such a `B` from order 128 for `op(A) = A`, and for Float32 with `op(A)`
transposed, where the packed solve took 0.84 to 0.95 of the unpacked time;
for ComplexF32 the times did not separate. The unpacked left solves take
the same time at these strides.

With `Fast`, a workspace and a profile whose packed tile is the first
`:avx512` tile of the element type, a packed right solve on x86-64 runs
diagonal blocks of at most 128 unknowns, where the order of `A` is above
the `kc` of the profile, 256 in the profiles of the table
(`TRSM_FAST_DIAGONAL`): for a `B` of at least 448 rows and an `A` of order
448 to 896 for a complex type with `op(A)` transposed or conjugated, and,
for a `B` of at most as many rows as the order, of
order 448 to 640 for a complex type with `op(A) = A`, and of order 512 to
640 for a real type with `op(A) = A`. With `op(A) = A` a Float64 or complex
`B` of 2.3 and 4 times as many rows as the order took 0.96 to 1.06 of its
time with the smaller block and 8 callers. A packed left solve of a complex `B`
of fewer than 32 columns with an `A` of order 448 to 1536 runs diagonal
blocks of at most 64 unknowns. With these blocks, `Fast` also packs some
non-unit diagonal left solves that the profile solves unpacked. With
`op(A) = A`, it packs ComplexF64 at orders 448 to 512 with 8 columns and
ComplexF32 at orders 448 to 500 with 24 to 31 columns. With `op(A) = Aᴴ`,
it packs lower ComplexF64 at orders 480 to 512 with 31 columns. The size
query covers the optional buffers for every flag. A supplied workspace
below this size that meets the profile's minimum still runs the unpacked
solve. The solve of a diagonal block reads `A` in place, and a block of
256 unknowns takes longer where the columns of `A` are a multiple of 4 KiB
apart and with several callers. The packed solve gives the bits of the
reference with every `kc`. The entry of `trsm!` with `Fast` takes the architecture as an
argument, so that the tests run both selections on every machine. It
calls the out-of-line solve that selects the blocks only where the types
admit a rule (`fast_side_call`): on x86-64, for a resolved algorithm whose
packed tile is the first `:avx512` tile, and for `Tuned`, whose algorithm
has no static type. `Fast()` with the default tiles makes no out-of-line
call and compiles none; its entry runs the row form of the complex left
solves of `TRSM_FAST_ROWS` itself (`fast_rows_call`). The
ranges hold the orders at which every measured solve gained at least 2%
with 8 callers in two processes on the Xeon W-2145
([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#blocks-and-diagonal-blocks-of-trsm-with-fast)).

`trsm_workspace_size(T, side, m, n, alg)` covers the selected side and every
layout that could need packing. Negative dimensions, an invalid side or a
required byte count above `typemax(Int)` raise `ArgumentError`. Workspace
errors name the TRSM query; dimension errors report the caller's side, m and n.
A short buffer errors before output changes.
Tests check bitwise agreement with Reference for reproducible algorithms and flags,
higher-precision residuals, and BLAS solutions on well-conditioned matrices.
For the stated arithmetic, real and complex residual depths are `k + 1` and
`2k + 4`, with the local underflow allowances derived in the theory.
The BLAS comparison has a separate assumed residual depth: `k + 3` for real
and `2k + 6` for complex data, reserving two extra roundings for a reciprocal
and multiply. This model is conditional on the library evaluation and on no
underflow or overflow; it is not a bound for every BLAS implementation.
Tests first check each library residual directly, then carry both residual
bounds through `abs(inv(op(A)))` to compare solutions.

The generated TRSM row solves and the accumulator and store boundaries of the
GEMM tile remain inline: non-inline forms lower the first-call allocation but
enlarge the native image and slow warm calls. The GEMM column stores are
generated straight-line code. The inferred code of the inline helpers, with
`trsm_solve_left!` the largest group, is the larger part of the package image.

TRMM, the triangular matrix product `B = α op(A) B` or `α B op(A)`, is
the product of TRMV on each column of `B` for the left side. A real type
takes the reference order for `'N'`. For the transposed flags the vectorized
algorithm takes the reference order at the sizes of `TRMM_TRANSPOSED_TILES`
for Float32 and Float64, where the GEMM register tiles are faster, and the
inner products in lanes of TRMV elsewhere, so the bits depend on the
dimensions as that constant states, and not on the layout. A complex type
takes the reference order for every flag. The right side is
the reference order of TRMV on each row with the transposed flag, and for
the conjugate transpose the row conjugated before and after a product
with `'N'`, which gives the operations of the direct product with `A^H`,
for every algorithm. Then the scaling by `α`. In the reference order each
element is a sum from zero, the diagonal term first, then the terms from
the diagonal outward, the element of `op(A)` the first factor.

For arrays of unit stride the vectorized algorithms run these forms:

- Left with `op(A) = A`: blocks of steps in the order of the terms, of 16 to
  64 steps, limited to 768 KiB of column span (`trmm_tile_steps`). Block `K` adds its
  terms to the rows before it, in blocks of 256 rows across all columns, by
  register tiles that continue the sums `B` holds, and then the tiles of its
  diagonal block start each element from zero: in the first `R W` steps of a
  tile, each lane takes the steps from its own row on, its diagonal term
  first, which a mask selects, so that lanes before their row neither read `A`
  nor change (`trmm_tile!`). With unit-stride columns the steps run vector by
  vector: a step on the rows of one vector of the tile masks that vector only,
  takes the vectors on the side of the triangle whole and skips the others,
  which it would not change
  ([measurements](../bench/results/design_measurements.md#trmm)). The inputs
  of block `K` are read before it is written, so the product runs in place.
  The tile is that of the unpacked default `gemm!`, except for a complex
  type from order `2 default_width(T)`: 2 vectors of 64 bytes of each part
  by 4 columns (`trmm_left_tile`), which took 0.41-0.91 of the time of the
  32-byte GEMM tile at orders 16-768 on the Xeon. At smaller orders the
  GEMM tile, whose whole vectors cover more of the rows, takes less time.
- Left with `op(A)` transposed and a real type: the inner products of TRMV
  on groups of `trmm_columns(T)`, 4, columns, 2 elements at a time, in blocks
  of elements whose columns of `A` take 512 KiB, each block for all the
  groups. The elements after the last full vector of the 8 elements of a
  group are summed in the lanes of one chain: their parts are loaded by
  masked vectors, those of `A` padded with `-0.0`, whose products leave
  each sum unchanged, and transposed in registers, so that each step is one
  `fma` for all the elements in the order of the scalar loop of TRMV, in
  place of scalar loops whose lengths change from element to element.
- Left with `op(A)` transposed and a complex type, from order
  `4 default_width(T)`: groups of the rows of one vector of 64 bytes of each
  part by 6 columns (`trmm_left_groups!`), each with all its steps from its
  diagonal on in registers. The groups of rows run in the order of the
  terms, from the first rows for an upper `op(A)` and from the last for a
  lower one, each for every column group before the next rows, so that the
  rows of `op(A)` of a group stay in cache; the rows of `B` that a group
  reads are written only by the groups after it, so the product runs in
  place. On the Xeon they took 0.47-1.02 of the time of the blocks of the
  GEMM tile at orders 32-768, and tiles of two vectors up to 1.4 times as
  long. Smaller orders, where the rows after the last whole vector are a
  larger part, take the blocks and tiles of `op(A) = A` with the GEMM tile.
  Both read `op(A)` from `A` (`TransposedA`), with the bits of the reference
  order. The triangle of a full tile loads the elements of
  each row of `op(A)` from a column of `A` by vectors masked to the stored
  triangle, without a unit diagonal, and transposes them in registers; that
  of a partial tile loads one element per lane. The other steps read `op(A)`
  by the transposed blocks of the TRSM tiles.
- Right: blocks of 4 vectors of rows (2 for a complex type) of 4 output
  columns accumulated in registers over all their terms in the order of
  the column form, the first 3 steps with the terms of only some columns of
  the group, in blocks of 256 rows across the groups. The full vectors after
  these blocks form one block of fewer vectors, which loads each element of
  `op(A)` once for all of them, and the rows after the last full vector one
  vector by masked loads and stores.

With a workspace of `trmm_workspace_size`, the vectorized algorithm runs
the packed driver with the blocks and the tile of the default `gemm!` on
the left with `op(A) = A` for an order above 64 for a real type and from
order 2048 for a complex type (`TRMM_LEFT_PACK_ORDER`), and on the right from the
sizes of `TRMM_RIGHT_PACK` for the type and the flag of `op(A)`: an order of
`A`, a number of rows of `B` and a number of bytes of `B`, for Float64
order 512 and 1 MiB in at least 192 rows, or order 384 and 640 KiB in at
least 192 rows with `op(A)` transposed. A right product also packs from
smaller sizes at the layouts at which its unpacked groups take longer.
A real `B` whose columns are nearly a multiple of 4 KiB apart
(`near_page_stride`) packs from 192 rows and order 192 for Float64 or 320
for Float32 (`trmm_near_packs`): the unpacked groups take 1.2 to 1.6 times
their time at other strides, and the packed driver took 0.77 to 0.97 of
that time. A `B` whose columns are a multiple of 4 KiB apart, as a matrix
of Float64 with 512 rows, packs from order 320 with 64 rows for a real type
and from order 400 with 128 rows for a complex type (`trmm_page_packs`):
the unpacked groups take 1.5 to 2.5 times their time at other strides. With
`op(A)` transposed, an `A` whose columns are a multiple of 4 KiB apart packs
from order 320 with 64 rows for a real type and from order 640 with 96 rows
for ComplexF64 (`trmm_a_page_packs`): the unpacked groups, which load across
the rows of `A`, take 1.4 to 1.6 times their time at other strides. A real
`B` whose columns do not all start at a multiple of 64 bytes packs from
order 200 with 300 rows or order 320 with 200 rows with `op(A)` transposed
and from order 320 with 520 rows with `op(A) = A` (`trmm_unaligned_packs`): the unpacked groups load and
store across cache lines, and the packed driver took 0.6 to 0.97 of their
time. The workspace query does not know the layout and returns the packed
bytes from the smallest of these sizes. `gemm!` and the
left products take the same time at these strides. Smaller right products retain
the unpacked schedule: while the rows of `B` that its groups share stay in
cache, its wider register blocks take less time than the portable packed
tile, by up to 1.9 times on the Xeon in cache. The complex left products
with `op(A) = A` and tiles of 64-byte vectors took 0.52-0.72 of the packed
time at orders 65-768 and 0.67-1.1 at 1024-1536; at order 2048, a column
stride of `A` of 32 KiB, they took up to 1.5 times the packed time. The
complex left groups with `op(A)` transposed took 0.3-0.85 of the packed time
at orders 65-1536 and 0.96-1.03 at 2048, and do not pack with that tile.

On x86-64 a complex left product also packs by the tile of the packed
algorithm of its `BySize` (`trmm_tile_packs`): when that tile is the first
of the register file `:avx512` (`first_avx512_tile`), as in
`gemm_profile(T, :avx512)`, in a measured profile that keeps the tile, and
in `Tuned()` and `Fast` with such a profile, a product with a workspace
packs from the orders of `TRMM_LEFT_TILE_PACK`, by the rows `m` and the
columns `n` of `B`: with `op(A) = A` from order 960 when `4n >= m`; with
`op(A)` transposed or conjugated from order 192 for ComplexF32 and 512 for
ComplexF64 when `4n >= m`, and for ComplexF64 from order 480 when
`n >= m`. On the Xeon W-2145, at the measured shapes that the rule packs,
the packed driver took 0.43 to 0.91 of the time of the unpacked groups
with 8 callers and 0.48 to 0.82 with one for a transposed ComplexF64
product, and 0.59 to 0.90 and 0.54 to 0.88 for ComplexF32; with
`op(A) = A` at orders 960 to 1536 it took 0.59 to 0.86 and 0.63 to 0.78 of
the time of the default tile for ComplexF64 and 0.75 to 0.82 and 0.69 to
0.81 for ComplexF32
([record](../bench/results/2026-12-24_xeon_caller_remedies/README.md#left-trmm-under-the-avx512-profile)).
The shapes with fewer columns and the smaller orders keep the unpacked
groups. The rule is a measurement of one CPU, so it holds on x86-64 only:
the architecture is an argument of the internal entry and of the internal
query (`trmm_checked!`, `trmm_workspace_bytes`), by which the tests take
both branches on any host, and the public call and `trmm_workspace_size`
pass that of the host. The workspace is of the mandatory kind: the query
of the `BySize`, of `Tuned()` and of `Fast` with the profile returns the
packed bytes from these sizes for every flag, a shorter workspace raises
an `ArgumentError`, and a call without a workspace runs the unpacked
groups. `Fast` with the profile takes the workspace of the task at these
sizes. Where the rule packs a product with `op(A) = A`, `Fast` with the
profile runs the profile's `BySize` in place of the default tile
(`fast_tile_packs`). Every route of a complex left product gives the bits
of `Reference`. The query has no flag of `op(A)`, so `trmm!` requires the
packed bytes for a product with `op(A) = A` at a size at which only the
transposed one packs (ComplexF64, 512 × 512: 2580669 bytes). A caller
whose left products all have one flag sizes them by the internal query with
the flag (`trmm_workspace_bytes` with `fa`: 0 where no product with the
flag packs, and the bytes of the query otherwise) and runs a product that
does not pack without the workspace, which is the same route
(`trmm_takes_workspace`). These callers are `trtri!`, and with it `potri!`,
whose products with a `BySize` panel have `op(A) = A` on block columns of
`nb` columns, and the split congruence, whose product from the left has
`op(A) = A`. Their queries with dimensions, which they require, therefore
grow only where a product with `op(A) = A` packs. For `trtri!` and `potri!`
that is a block column of at least 240 columns beside at least 960 rows,
where its packed bytes exceed those of the solve, and not the default
blocks of 64 columns, which `Fast` keeps (ComplexF32, order 1000, `Fast`
with the profile: 234685 bytes with and without the rule). For `sycong!`
and `hecong!` it is the split route of `Fast` with the profile with a
transposed or conjugated `trans`, from `A` of order 960 when `4n >= m`
(ComplexF64, `A` of order 1000 and `C` of order 500: 26531643 bytes,
26457852 without the rule; orders 520 and 260: 7964412 with and without the rule). The bound
of `trtri!` and `potri!` without dimensions (`trmm_left_bound`) already
holds the packed blocks of every size. `hegst!`, whose products have both
flags, the other routes of the congruences and the pullbacks run the
default `Vectorized` of `trmm!`, whose packed tile is not that tile, also
under `Fast` with a profile, so their queries do not change. The
explicit algorithm `Packed{W,R,NR,KU}(mc, kc, nc)` runs the packed driver
for every side and flag, with the bits of `Reference`, and the reference
loops for other layouts. The packed driver (`src/level3/trmm/packed.jl`)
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
workspace; the complex left products with `op(A)` transposed keep the
groups and tiles of the default where they do not pack by the tile.
`Tuned()` stands
for the `BySize` of the profile.

## 13. Factorizations

The factorizations follow LAPACK's names and conventions: the status of
POTRF and GETRF is an index as LAPACK's `info`, GETRF records its
interchanges in `ipiv` as LAPACK does, and GEQRF stores its reflectors and
their scalars as LAPACK does. A blocked factorization composes the kernels of
the package with a stated block width `nb` and stated inner algorithms
(`Blocked(nb, update, solve[, panel])`), and its reference reproduces the
blocks and the stores: the association of the blocks changes the values and
can change the pivots of LU and the failure of Cholesky near a boundary, so
`nb` and the inner algorithms are inputs that a record states. The
term-by-term rule of TRSM (section 12) does not bind the factorizations.
The composed kernels run on disjoint views of the matrix, which do not
alias. The kernel contract table of the tests (`test/contracts_testsetup.jl`)
lists every public kernel, and the generated items of
`test/contract_tests.jl` apply the cross-cutting rules of section 1 to
every entry.

POTRF, the Cholesky factorization of one triangle, takes the triangle column
by column in a stated order: the pivot of a column is the real part of its
diagonal less the sum of the squared moduli of the factor's row, accumulated
from zero with `fma_dot` and subtracted as one term, the store of the
reference HERK; the pivot is tested before the square root, and a value that
is not positive, zero, negative or NaN, returns the column's index as the
status; the elements of the column below the diagonal take the operations of
the reference TRSM, the start at the element, one `fma_dot` per term of the
factor's rows in increasing order, and the division by the conjugate of the
pivot. The upper triangle exchanges rows and columns. The `Blocked` algorithm
factors the triangle by block columns of `nb` columns: the diagonal block in
that order, by scalar loops except that, for a BLAS type with unit-stride
columns, the elements below each pivot (lower) or to its right (upper) run by
vectors with the same operations, by blocks of `block_width` rows (upper) or
columns (lower), 8. The terms of the earlier blocks enter the pivot sums and
the elements of the diagonal block as vectors along the block, in registers,
and the terms of the block itself one element at a time. Once the pivots of
the block are positive, the lower panel takes the rows below the block by
vectors of rows, with a chain of `fma` per column of the block through the
earlier columns, then the terms of the block and the division; the upper panel
takes the rows of the block to the right of its diagonal block, the terms of
each earlier block in place by vectors along the columns, with that block
transposed in registers once, and their own terms and division by transposed
squares of columns, with the columns left after the squares by blocks of 4
and 2 columns. A lower panel of fewer than `LOWER_BLOCK_ORDER` columns,
32, and the last block of fewer than 8 columns take the columns one at a time,
by 4 vectors of rows at once and masked vectors for the rows left; the last
rows of fewer than 8 of an upper panel of at least 8 rows take a block of 4
rows and, for a complex type, one of 2 rows in the same way, and the rows
left by scalar operations. The blocks
transpose the earlier rows once, where a panel by rows would transpose them
again for each row
([measurements](../bench/results/design_measurements.md#lu-panels)). Each
block stores its elements only after its pivots, completing the rows or
columns before a pivot that fails, so a pivot that fails leaves the later
elements as the reference does. The `Blocked` panel argument may be
`Vectorized{W,1}()` with W equal to 2, 4 or 8 to select a register block
explicitly; other panel arguments keep the default selection. These widths
retain the same arithmetic order, and non-unit-stride arrays and non-BLAS
types still use the scalar panel. The `Blocked` algorithm then takes the rows
below the diagonal block (the columns to its right for the upper triangle) by
`trsm!` and the trailing triangle by `herk!` with `α = -1` and `β = 1`, which
subtracts each block's `nb` products as one term, so the association is that
of the blocks; with `nb` within the `kc` of a packed update, the reproducible
inner algorithms give the bits of the reference kernels on the same blocks,
which the scalar `potrf_reference!` with the same `nb` reproduces, and `nb >=
n` gives the bits of the reference. The element types are the four BLAS types,
Float16 and ComplexF16 (`factorization_supported`). A Float16 matrix is
factored in Float16 in the same order: every intermediate store rounds to the
storage type, and the inner algorithms are the reference, since the tiled and
vectorized algorithms take only the four BLAS types and widening inner
algorithms are rejected; the bounds hold with the unit roundoff of Float16
while `D u < 1`. Real dual numbers of ForwardDiff over these types are
factored with the reference inner algorithms, and every data-dependent branch,
the pivot tests and the pivot search of `iamax`, reads the value
(`branch_value`), since the comparisons and `iszero` of ForwardDiff also read
the partials; the values are then those of the value-only call. `geqrf!`
rejects duals, whose norms `nrm2` does not compute. Integer and rational types
are rejected, since a factorization needs values outside their storage. The
workspace is the maximum over the block columns of the queries of the composed
kernels. The default is `Blocked` with `DEFAULT_FACTORIZATION_NB = 64`
columns, within `PROFILE_KC`, and the defaults of `herk!` and `trsm!`. The
depth is that of the reference TRSM of the order plus two for the square root,
and one per group store of the blocked form beyond the first.

GETRF, the LU factorization with partial pivoting by rows, takes the columns
in increasing order: the elements of `U` above the diagonal and the candidates
on and below it start at the element and subtract the products of the earlier
columns one at a time with `fma_dot`, the operations of the reference TRSM
with a unit diagonal; the pivot row is the first row with the largest key of
`iamax`, the first NaN included; rows are interchanged over all columns,
recorded in `ipiv` as LAPACK records them, the blocked form interchanging the
columns outside the panel after it, column by column, as LAPACK's `laswp`,
since the panel does not read them; and the elements below the pivot are
divided by it with `divide`. A zero pivot sets the status to its column, the
first one, and the factorization completes with that column unscaled, as
LAPACK does. The `Blocked` algorithm shares its form with POTRF: the panel of
each column block by scalar loops over all its rows, except that, for a BLAS
type with unit-stride columns, the elements on and below the diagonal of each
column and their division by the pivot run by vectors of rows with the same
operations, 4 vectors at once and masked vectors for the rows left, and the
elements above the diagonal by blocks of vectors of rows from the panel's
first row, each block subtracting the terms of the final rows before it by
vectors and then those of its own rows from registers, each final lane
broadcast to the lanes after it, which gives each element its terms in the
same order. The panel takes its columns in blocks of one vector width: before
the columns of a block after the first, it applies the deferred interchanges
of the earlier pivots to the block, solves the rows of the block above it, and
subtracts the terms of the earlier columns of the panel from its rows below,
by register tiles of several columns and vectors of rows that load each
element of an earlier column once for the tile. Each element keeps its terms
in increasing order, since a later pivot interchanges whole rows of the
partial sums, so the bits are those of one column at a time. A matrix of at
most 8 rows and columns (`GETRF_SCALAR_ORDER`) keeps the scalar panel, which
takes 0.45 to 0.85 of the time of the vector panel there. With the vector
panel the `Blocked` algorithm interchanges the rows of the columns to the
left of a panel, which no later step reads, in one pass over those columns
after the last panel: each column takes the pivots of the later blocks in
their order, the same moves, while it is in cache. The `Blocked`
algorithm takes the rows of the block to
the right by `trsm!` with the unit lower block, and the trailing matrix by
`gemm!` with `α = -1` and `β = 1`, one term per block; the scalar
`getrf_reference!` with the same `nb` reproduces the bits of the reproducible
inner algorithms, and `nb >= min(m, n)` gives the bits of the reference. The
element types, the workspace rule, the default block width and the depth are
those of POTRF without the square root.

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
as many columns as `QR_SWEEP_REFLECTOR_BYTES` (512 KiB) hold of the rows of
the sweep, between `QR_SWEEP_REFLECTORS` (8) and `QR_SWEEP_MAX_REFLECTORS`
(48): each reflector updates the later columns
of its sweep when it is formed, and the columns after the sweep then take
the sweep's reflectors in order, a group of columns at a time, so the group
stays in cache while the reflectors stream past it; a trailing matrix of at
most `QR_SWEEP_MIN_BYTES` (16 KiB) takes each reflector at once. A column
receives its reflectors in the order of the column-by-column form and its
operations read only that column and the reflector, so the schedule changes
the speed and not the bits. A unit-stride matrix takes groups of at most 8
real or 4 complex or Float32 columns whose rows below the reflector fit
`QR_SWEEP_BYTES` (16 KiB), whose products' independent chains overlap, and
their updates by the group kernel of the vectorized `ger!`. The group reads the row of the
reflector, and for a real type its products read the scalar tails of the
columns, by unordered atomic loads, which LLVM does not combine into a
hardware gather; the complex tails keep plain loads, which compile to no
gather. The opt-in codegen check `Codegen: geqrf! column reflections avoid
gathers` counts the gathers of the unit-stride instances. The default, `vectorized_geqrf(T)`, is
the vectorized composition: it uses no workspace, so a call with it gives
the same bits with or without one.
The reflector scalars use the matrix element type. For `k = min(m, n)`, the
accuracy query returns the empirical depth `4 k (m + 4)` for real data and
twice that for complex data. The underflow weight equals the depth. The
[QR analysis](theory/chapters/factorizations.tex) gives input-dependent
reconstruction and orthogonality bounds for reference and unblocked panels.
The sufficient conditions constrain the magnitudes and signs of successive
nonidentity pivots in exact QR. An exact active column with a real head
and zero tail contributes no error, including when the pivot is zero.
Full-panel bounds cover up to 65 rows and allow an uncertain head sign at the
last active real pivot. For a single reflector, the binary32 and binary64
bounds cover up to 1024 nonzero tail entries with comparable component
magnitudes. The theory gives the allowed exponents, including cases that use
the small and large norm accumulators. It also bounds a compact block update
relative to the product of its stored reflectors, including tiled updates
that store once per inner block.

For any schedule with finite stored factors, let `h_j = v_jᴴ v_j`,
`δ_j = abs(abs2(τ_j) * h_j - 2real(τ_j)) * h_j`, `P = prod(1 + δ_j)`
and `d = P - 1`. The Gram defect satisfies `‖QᴴQ - I‖_F <= d`. For
`e = Qᴴa - r`, the column residual satisfies
`‖Qr - a‖₂² <= 2P ‖e‖₂² + 2d² ‖a‖₂²`. The `qr_certificate` test helper
checks the stored factors, reconstruction and Gram defect with exact rational
arithmetic. Separate regression budgets check the size of the errors.
Tiny columns can overflow the reciprocal used to construct a reflector.
A large complex column can have finite factors and a zero stored tail when
the internal denominator of the reciprocal overflows. Its reconstruction
error can exceed half the column norm.
The blocked form,
`Blocked(nb, update, solve, panel)`, factors the panel of each block with
the algorithm `panel`, forms the triangular factor of the block's
reflectors by `gemv!('C')` and `trmv!` with the leading one of each
reflector as a separate term, the `larft` of LAPACK, and applies the
block to the columns to its right by `trmm!` with `solve` and `gemm!` with
`update` on views, the `larfb` of LAPACK, with the factor and the
products in the workspace; its bits are those of the composition with
the stated inner algorithms. Explicit blocked QR requires a caller-supplied workspace.

`blocked_geqrf(T)` gives blocks of `DEFAULT_QR_NB = 32` columns with the
vectorized panel and the crossover `DEFAULT_QR_CROSSOVER = 64`, LAPACK's
`nx`: once at most 64 reflectors remain, the panel factors the whole
trailing matrix, so a matrix of at most 64 rows or columns takes the
unblocked vectorized form, which is faster there than every block width.
`Blocked` takes the crossover as a keyword, for `geqrf!` alone. From order
256 the unblocked default is slower than the blocked form, since one pass per
reflector reads the trailing matrix from memory
([measurements](../bench/results/design_measurements.md#qr)).

TRTRI, the inverse of a triangular matrix, takes the order of LAPACK's
`trti2`: for an upper triangle the columns in increasing order, the reciprocal
of the diagonal element with `divide`, and each element above it, in
increasing row order, the product of the row of the inverse of the leading
block with the column above the diagonal, accumulated from zero in the order
of the reference TRMV, scaled by the negated reciprocal with `scale`; a unit
diagonal is neither read nor written, and the lower triangle takes the columns
in decreasing order. A zero diagonal element returns its index as the status
before any write, as LAPACK does. The vectorized algorithm computes the
products with the vectorized TRMV and the scaling with SCAL, which keep these
bits; for a BLAS type with unit-stride columns, by groups of 4 columns with
the same operations, a unit diagonal element as the real 1 of the reference,
one product per component of a complex type: the rows beyond a group by
vectors in registers for all its columns, which take the terms of the earlier
columns, then for each column in turn those of the group's columns before it
and the scaling, and the rows of the group one element at a time
([measurements](../bench/results/design_measurements.md#trtri)). The
`Blocked(nb, update, solve, panel)` algorithm is LAPACK's `trtri`: the block
column beside the diagonal block is multiplied by the inverse of the blocks
before it with TRMM and the algorithm `panel`, solved from the right with the
diagonal block by TRSM with `α = -1` and the algorithm `solve`, and the
diagonal block is then inverted with `panel`; `update` is the algorithm of the
product of POTRI. Since TRSM gives the bits of its reference and TRMM and TRMV
with `'N'` the reference order, the bits depend on `nb` only, and the default
is `Blocked` with `DEFAULT_FACTORIZATION_NB` and the defaults of GEMM, TRSM
and TRMM, with the same bits with and without a workspace. The query
`trtri_workspace_size` includes the packed blocks of the products by TRMM,
and a supplied workspace must cover that query. Packing preserves the result bits. The
bound is that of the theory, chapter "Factorizations, inverses and solves":
the left residual `X A - I` at the depth `max(Dy, 2)` for a real and `Dy + 6`
for a complex type, `Dy` that of the TRMV of order `n - 1`, and for a block
column the sum of the depths of its TRMM and TRSM. The tests add the error of
the scaling to the underflow weight, multiplied by the largest diagonal
element. A `panel` that is a `BySize` of GEMM, or `Tuned()` for that of the
profile, takes its tile in the products of TRMM, with the bits of the default,
and inverts the diagonal blocks with the default `Vectorized`.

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
The rows of `X` beyond the last block of 8 are read one element at a time
when the order is at most 2 above a multiple of 8, with one group for each
row after the last full group, and otherwise as one transposed block under
a mask, with those rows as one group (`LAUUM_GATHERED_ROWS`); on the Xeon
W-2145 the block takes 0.5 to 1.0 of the time of the elements from three
rows on, at orders 11 to 63 (0.5 to 0.8 from five), and 1.1 to 1.7 times
for one and two. With a
workspace, a lower diagonal block of Float32 from order 59 and of
ComplexF32 from order 27 is copied as its transpose, takes the upper
product there by vectors of 64 bytes, each term with its factors
exchanged, and is copied back (`lauum_lower_transposed!`,
`LAUUM_TRANSPOSED_BLOCK`): 0.89 to 0.90 and 0.77 to 1.01 of the time on
the block up to order 64, whose vectors have 8 lanes; for Float64 and
ComplexF64 the copies cost more than they save (1.05 to 1.5).
The vector whose lanes are the indices of the group is taken last, since
the others read those elements, and no vector reads the other triangle
([measurements](../bench/results/design_measurements.md#potri)). Its bits are
those of the composition: they depend on `nb`, on the `kc` of `update` and
for the lower triangle on `panel`, whose vectorized TRMM with the adjoint
from the left takes the sums of a real type in the reference order through
order 384 and in lanes beyond it (`TRMM_TRANSPOSED_TILES`); a complex type
takes them in the reference order at every order. That product takes one
short sum per element of the block row, whose 64 rows hold few whole
vectors. In the reference order, element `(i, j)` is the sum of
`conj(D[p, i]) B[p, j]` for increasing `p >= i`, and the product of the
transpose of the row with the conjugate of the block from the right,
`trmm!('R', 'L', 'N')`, has the same terms in the same order and so the
same bits, by vectors down the columns of the transpose. The lower product of a
BLAS type with a workspace, a vectorized panel, unit-stride columns and, for
a real type, blocks of at most 384 columns (`lauum_copies`) therefore takes
64 columns of the block row at a time as their transpose in the workspace,
transposed in registers, multiplies them from the right, and copies them
back (`lauum_row_product!`, `LAUUM_ROW_PRODUCT`). For a complex type the
row is not conjugated: the block is copied as its conjugate, so that the
product has the terms themselves, since the conjugate of a sum of
conjugated terms has the other sign of a zero imaginary part. The copies
are taken from a block of 8
(Float32), 24 (Float64), 2 (ComplexF32) and 4 (ComplexF64) columns; a
smaller block of a real type takes the product from the left on a copy of
its adjoint, which reads the adjoint by columns, and one of a complex type
the product on the block. Below 24 columns, with 64 and 128 columns before
the block, the copies took 0.41 to 0.75 (ComplexF32) and 0.65 to 0.91
(ComplexF64) of the time on the block and 0.83 to 0.99 (Float32, from 8
columns) of the time on the copy of the adjoint. The workspace query
uses the largest trailing block size `b = min(nb, n - nb)` when `n > nb`.
On the row-copy path it allows `b * min(n - b, 64)` elements for the row
and another `b^2` for a complex conjugate block. Below the threshold
only a real block needs a copy. The diagonal copy reuses this workspace.
On the Xeon W-2145 at orders 100 to 1024 the product of the block
rows takes 0.56 to 0.81 (Float32), 0.61 to 0.78 (Float64, 0.98 at order
1024, whose columns are 8 KiB apart), 0.42 to 0.51 (ComplexF32) and 0.68 to
0.85 (ComplexF64) of the time of the product on a copy of the adjoint of
the block for a real type and on the block for a complex one, and the call
0.91 to 0.98, 0.91 to 1.00, 0.88 to 0.95 and 0.96 to 0.99 of its former
time; copies of 64 columns took up to 0.24 less than copies of 256 at
leading dimensions that are a power of two. Without a workspace, and for
other panels and
block sizes, the product runs on the block. With a profile, Fast takes the
copies for every such panel and block size of a real type
(`TransposedLauum`, section 14), which can change the association. The bound is the forward bound of the
theory from the residual of TRTRI and the error of the product, whose
depth is that of the reference product of a block or its TRMM plus that of
GEMM over the columns beyond it.

POTRS and GETRS solve with the factors of POTRF and GETRF for a matrix of
right-hand sides, as LAPACK does: POTRS by two TRSM calls with the factor
and its adjoint, GETRS by the interchanges of the rows of `B` in the order
of `ipiv`, TRSM with the unit lower and the upper triangle, and for the
transposed flags the transposed solves in the other order followed by the
interchanges in reverse. Their reproducible TRSM algorithms share substitution
order and therefore preserve bits. Pivots that are not row indices raise an error before
any write; a zero diagonal element of a factor gives infinite or NaN
elements, as in TRSM. The bound is the residual of the theory against the
factors at the sum of the depths of the two solves, with the result of the
first solve, which a test computes by that solve alone; with the residual
of the factorization it bounds the residual against the matrix.

The interchanges of GETRS, and those of the pullbacks of GETRF and GETRS,
run row by row over all columns for a `B` of at most 16 KiB
(`SWAP_GROUP_BYTES`), column by column when one column has at least a quarter
of that, and otherwise in groups of columns of about 16 KiB, so that a large
`B` is not crossed once per pivot. Each column takes the moves of the whole
order, so the result does not depend on the grouping.

## 14. Rules for changing a kernel

### Policy resolution

`Fast` covers the kernel families, supported wrappers, compositions and
derivatives by selecting implementations. The guide and the Fast
and Widened docstrings list the public combinations. Implementation lives in
`src/fast.jl`, `src/fast_peel.jl`, `src/fast_level1.jl`, `src/fast_level2.jl`,
`src/fast_level3.jl`, `src/fast_congruence.jl`, `src/fast_packed.jl` and
`src/fast_pullback.jl`;
`src/fast_widened.jl` and `src/fast_wrappers.jl` resolve precision and inner
roles.

Selection must agree across execution, workspace sizing and accuracy queries.
TRSM execution, workspace sizing, storage-rounding queries and Enzyme rules
share `trsm_side_algorithm`, which resolves nested `Sided` choices and
preserves widening on the selected side. The side remains a type at execution
boundaries to avoid boxing heterogeneous algorithm choices. A factorization,
inverse or solve called without a workspace checks, through the same function,
only the side of a `Sided` solve that it uses: `getrf!`, `getrs!`, `potrs!`
and the upper `potrf!` solve from the left, `trtri!`, `potri!` and the lower
`potrf!` from the right. An unused side that needs a workspace, such as
`Packed`, does not reject the call.

A type-only query cannot distinguish homogeneous operands from mixed operands
with the same promoted type, so it bounds both the optimized driver and the
reference fallback. A supplied workspace must hold the mandatory scratch even
if a fallback uses fewer bytes. GEMM and SYMM size queries also include
optional copies used for speed; a smaller buffer that holds their mandatory
packed blocks is accepted. Dimension-free queries are sufficient upper bounds,
not necessarily exact maxima. Batches resolve their constituent policy once
outside the loop; batched norms include the output type in that decision.

Fast permits reassociation and trailing-bit differences across targets,
layouts, operand addresses, workspaces and package versions. This permission
also applies inside wrappers and inner roles. Compute precision, robust
arithmetic, exceptional values, zero-scalar access, structure, pivot rules and
partial-output behavior remain required. Integer overflow and dual-number
branches retain their separate contracts. Fast itself does not detect the
host and does not enable compiler fast math. `Fast(Tuned())` measures a
profile on first use, and an eligible Level 3 call without a workspace
borrows the workspace of the task, which allocates on first use or growth.

The [Fast policy reference](src/fast_policy.md) lists current selections,
threshold fields, profile behavior and workspace requirements. The main
arithmetic mechanisms are:

- **Reduction grouping.** Alignment heads assign elements to lanes by address;
  masked tails put the final elements into a vector with inactive lanes zero.
  Interleaved complex dot products accumulate real-component products before
  combining real and imaginary sums. These choices change association, so
  Fast's depth and underflow queries bound the selected schedule. Elementwise
  updates still apply the required scalar operation to each active element.
- **Matrix–vector accumulation.** Fused symmetric and Hermitian products reuse
  column loads for row updates and lane accumulators. For `Float32` and
  `Float64` on x86-64 the row vectors of every group of columns are the same
  blocks of one vector of rows, counted from row 1 for the upper triangle and
  back from row `n` for the lower one. The block in which the stored rows of
  a group end loads the matrix under a mask and keeps the other rows of the
  accumulators. A load of the accumulators then reads the bytes of one
  earlier store; a vector that starts at the first row of a group overlaps
  two stores of the group before it and waits for both
  ([measurements](../bench/results/2026-12-03_xeon_symv_blocks/README.md)).
  Blocked transposed
  triangular solves update a block with GEMV before solving it. Narrower
  vectors change reduction depth at selected small orders. Every path retains
  stored-triangle, real-diagonal and unit-diagonal access rules.
- **Matrix schedules.** Small-output products can use independent inner
  products. Eligible GEMV batches can become GEMM, and triangular solves can
  alternate block solves with GEMM updates. These schedules add intermediate
  output stores or change grouping; their accuracy queries account for both.
  Batch conversion requires finite alpha because applying a nonfinite alpha
  to a zero block sum can introduce NaN that the original batch does not.
- **Factorizations and compositions.** Cholesky inversion
  can multiply its block rows on copies in the workspace. QR can use blocked reflector
  applications and alignment heads in panel products. Small congruences use
  direct reference loops, register tiles or the composition; larger ones can
  use a split form or wider panels. Generalized reductions can use the blocked
  reduction. Each selection preserves its public branch and partial-output
  rules, and its workspace and accuracy queries cover the chosen composition.

The blocked triangular inverse retains its solve formulation. Replacing its
second solve by multiplication with an inverse would introduce a residual
term `|X11| |A12| |X22| |A22|`. When `X12` contains cancellation, `|X| |A|`
does not bound that term; the existing residual contract therefore does not
justify this replacement. Historical experiments and selection measurements
are retained in the [manual notes](../bench/results/prose_manual_notes.md#fast-implementation-observations)
and [design measurements](../bench/results/design_measurements.md#fast-selections).

Compositions resolve inner Fast roles before validation and sizing. Explicit
outer block sizes, crossovers and GEMM3 association remain caller inputs.
`Split(Fast())` retains the split composition. Prepacking resolves a concrete
algorithm once and stores it with the packed operand. Triangle packing takes
a `Val` side to keep the returned plan concrete; its size query also accepts
a character.

Widened Fast first resolves compute precision and then selects a supported
vector or tiled schedule, with widened reference fallbacks. Queries reserve
compute-type intermediates where needed. TRSM matrix copies require a
dimensioned workspace query. When TRSM or TRMM operands already have the
compute type, the native Fast selection avoids unnecessary copies; workspace
queries cover both cases. Widening remains unsupported for `rotg`, primal
factorizations and inverses, factor solves and their pullbacks, and QR
pullbacks. Native factorization inner roles cannot widen.

Derivative products select their own supported algorithms while retaining
primal compute precision. The pullbacks of the factorizations, inverses and
factor solves run every step with `Fast` on arrays of one BLAS type, the
products of `trmm!` included, and without the profile of the policy; their
workspace queries with `Fast` cover the workspace of those products. With
another algorithm, the products of `trmm!` run that algorithm when it is the
reference or a `Vectorized` algorithm and the default algorithm of `trmm!`
when it is a tiled algorithm, and those from the left with `op(A) = A` (the product with `U` of
`getrs_pullback!` and the upper factor of `potrs_pullback!`) take the
workspace, which packs a large triangle with the same bits; the other
products gain nothing from it. QR reverse reconstructs the primal's blocked,
unblocked or reference schedule, including workspace availability and the
crossover. A direct Fast QR pullback therefore requires `primal_workspace`;
its factors and cotangents must have the same element type. Packed operands
retain their type restrictions and have no Enzyme rules.

### Generalized eigenproblem reductions

The full `hegst!` schedule expands the stored triangle into an n × n
workspace matrix. For type 1 it solves from the left and then the right
with `trsm!`. Types 2 and 3 multiply from the right and then the left with
`trmm!`. Only the requested triangle rounds back to storage. The depth
query follows the two operations.

For homogeneous BLAS arrays from order 96, Fast uses blocks of 64.
`Blocked(nb, update, solve)` visits lower block columns or upper block rows
in increasing order. Each diagonal block uses the full schedule with
`solve` and an intermediate of at most nb × nb elements. The panel field
is unused. For type 1 the adjacent block first undergoes a triangular
solve. Two `hemm!` updates with coefficient −½ surround a `her2k!` update
of the trailing triangle with coefficient −1. A solve with the trailing
factor completes the block. Types 2 and 3 update the preceding blocks
with triangular products and positive half steps before reducing the
diagonal block. Each in-place store rounds to the precision of A.
The symmetric reduction substitutes transposes, `symm!` and `syr2k!`.
Integer arithmetic cannot represent the half steps.

### Internal factorization roles

The public `Blocked` value records all caller parameters. Execution discards
roles that the selected kernel does not use: `getrf!`, `sygst!` and `hegst!`
discard `panel`, and `trtri!` discards `update`. Native factorization validation
still rejects a widened argument in the discarded role of `getrf!` and
`trtri!`; `sygst!` and `hegst!` accept any panel. Normalization precedes tuning
and the internal execution boundary, so an ignored `Tuned()` argument does not
start a measurement or multiply the internal algorithm types. Workspace and
accuracy queries use the same normalization. Roles used by other factorizations
retain their normal behavior. Each default resolves to itself: the entries
pass it on without rebuilding or copying it. The
discarded `update` of `trtri!` is replaced only when it is `Tuned` or holds a
`Fast` role; the discarded `panel` of `getrf!`, `sygst!` and `hegst!` is
replaced by `Reference()` unless it is the reference. Dimension errors are built out of line, so the checked entries set up
no GC frame.

### Shared implementation layers

`src/workspace.jl` owns scratch-matrix views and buffer partitioning.
A matrix in the byte workspace is a `CanonicalMatrix` (`src/layout.jl`):
the view by `Base.OneTo(m)` and `Base.OneTo(n)` of a `PointerMatrix`, a
dense matrix of bits that holds an address and a leading dimension, so that
its address and size cost the drivers what those of a `Matrix` cost, and a
view of it by unit ranges or whole dimensions is a canonical matrix again.
The compositions convert the operands that they pass to the composed
kernels to this type once at entry (`canonical_matrix`): a `Matrix` or a
view of one by unit ranges of a BLAS element type becomes the canonical
matrix with its address, strides and elements, and other arrays keep their
types. The composed kernels then compile once per element type and flags
for every array type of the caller and for the matrices in the workspace,
and give the bits of the same calls on the original arrays, since only the
addressing changes. The Level 3 entries (`gemm!`, `gemmt!`, `syrk!`,
`herk!`, `syr2k!`, `her2k!`, `symm!`, `hemm!`, `trmm!` and `trsm!`) convert
their operands after the checks in the same way when one of them is a view
by unit ranges or a canonical matrix (`runs_canonical`): views, wrappers
after their flags are taken, matrices in a workspace and mixtures of these
with matrices then run the drivers of the compositions. A call on plain
matrices, or on matrices and arrays that do not convert, such as the
symmetric view that `symm!` passes to `gemm!`, keeps its own drivers,
because converting every call cost the calls of order 1 to 4 on matrices
2 ns (4%) in the median and up to 6 ns. At orders 2 to 4 the complex
products on views take about 6 to 17 ns (10 to 17%) longer on canonical
matrices than on the views themselves. The caller of `canonical_matrix`
keeps the arrays alive with `GC.@preserve` while the canonical matrices are
used. The loops of a composition over the elements of an operand that only
they read keep the caller's array.
`src/algorithm_roles.jl` resolves the triangular-product role shared by
congruences and pullbacks. `src/simd/block_access.jl` groups masked block
loads, stores, transposes and conjugation beside the matrix access types.
Drivers retain blocking and substitution order; access carries triangle and
diagonal semantics into arithmetic.

Direct pullbacks are grouped by family in `src/level3/pullbacks/`, with
common precision and capability helpers in `common.jl`. Enzyme rules are
grouped in `ext/enzyme/`; their `common.jl` resolves primal compute types,
derivative precision, scalar tangents and return values. The extension entry
file loads these families and the wrapper and batch-direction adapters.
The strided Enzyme tests check directional derivatives against dense finite
differences. Reverse mode uses the same direction in an adjoint identity.
Unused entries of the primal and shadow parents must retain their values.

Triple-product rules retain diagonal weights and inverse triangular factors
as structured operands. Weighting uses the primal weighted-copy primitive;
inverse factors act through `trsm!`. Endpoint inverse derivatives reuse the
full chain product, and diagonal cotangents compute only the needed row dots.
Repeated factors share a snapshot within one rule invocation. Dense products,
finite differences and adjoint identities provide independent test oracles.

### Change requirements

The design uses explicit algorithms, fixed portable defaults, caller-owned
workspace and separate setup-time tuning. A change keeps these boundaries and
the following rules.

1. Within one release, an algorithm that does not contain Fast gives the same
   bits for the same inputs and parameters on every call and every machine,
   except the sign and payload of NaN results. This is the reproducibility
   contract, and tests check it against a reference implementation where one
   computes the same schedule.
   Ordinary primal calls without an algorithm run `Fast()` (`plain_algorithm`),
   which is outside this contract, and a workspace query without an algorithm sizes
   that call. `default_algorithm` returns the reproducible algorithm of a
   kernel, which a caller passes for portable bits and which `Fast` starts
   from.
   On x86-64, a public GEMM call with unprofiled Fast reads the process
   tile choice: a call with `Fast()`, with any thresholds, or without an
   algorithm, which passes `Fast()`. Fast with a profile, every other
   algorithm, and the GEMM calls inside other kernels and compositions do
   not read it. The call can select the `:avx512` tile if its minimum time
   is below 90% of the default tile's minimum. The shape rule
   (`plain_wide_shape`) requires output columns longer than 64 bytes
   when `op(A) = A`. With both operands transposed, output rows must
   exceed 64 bytes and ComplexF32 needs at least eight inner steps.
   With A alone transposed, the columns must contain at least 128 bytes,
   and Float32 needs at least 12 columns.
   The state is one atomic integer per
   BLAS element type, which the package image holds unset; the entry point
   reads it and passes an ordinary algorithm, Fast with the profile of the
   wide tile and the thresholds of the caller, so the kernels keep no state.
   The call with the wide tile is a separate function (`gemm_wide!`), so
   the entry point sets up no GC frame.
   Both tiles give the same bits. The timing runs in a call without a
   workspace only, so a call with a workspace allocates nothing. The
   workspace query of unprofiled Fast covers both tiles, and a call whose
   workspace holds the blocks of the default tile only keeps that tile
   (`fast_gemm_wide`), so the size that a call accepts does not depend on
   the choice of the process. On the Xeon W-2145 a call with `Fast()` took
   0.64 of the time with the default tile for thin outputs of tall products
   with more than one inner step and 0.62 for square products of orders 16
   to 256, and the test of the choice added 5 ns to a product of order 4
   ([record](../bench/results/2026-12-21_x86_fast_tile/README.md)). The tile is
   precompiled for the forms of `gemm!` in the workload (about 133 MB of the
   image).
   Other kernels accept a tuned profile explicitly.
   The plain entry points share the following decisions in `src/plain.jl`.
   `plain_algorithm` selects the policy. `takes_task_workspace` compares the
   kernel's work with its threshold. Its array overloads also recognize SYMM
   and HEMM calls with unprofiled Fast. `Matrix` operands follow a shape rule
   (`symm_task_shape`): on x86-64, the other dimension must reach the order
   from order 8 (12 for Float32 on the right), or half the order from
   order 12. Other targets use square products from an order that depends
   on the side and the element type. AArch64 adds two cases from order 16
   with unprofiled Fast. The other dimension must reach twice the order
   for dense matrices or half the order for three strided matrices with
   row stride two. `task_algorithm` gives the algorithm of
   the decision: `Fast` for a `Widened{F}(Fast())` on arrays of one BLAS
   type that it keeps, in the kernels where that call takes the selection
   of `Fast` (`symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`,
   `gemmt!`, `trmm!` and `trsm!`), and the algorithm itself otherwise. The
   flag methods, triangular
   wrappers, Fast GEMM driver and Enzyme QR rule use the same workspace rules.
   `plain_scalar` converts machine scalars for BLAS array types before the
   checked method, including calls with workspace.
   A real-only scalar role validates the imaginary part in its original
   precision. A rotation's cosine and the two scalars of a Hermitian rank-k
   update are examples. For `axpy_dot!` the update uses the types of `x` and
   `y`; `z` enters the subsequent dot product.
   A minor release may change the schedule that a default algorithm selects,
   and with it the default bits, when measurements favor another schedule;
   the release notes state the change. An explicit algorithm with stated
   parameters keeps its schedule within a major version.
   Equal bits between different kernels (a `trmm!` column and `trmv!`, a
   triangle of `syrk!` and `gemm!`), between a call with and without a
   workspace, and between a profile and the default are properties of the
   current schedules. They are a contract only where a docstring states them;
   elsewhere a faster schedule replaces them, and the tests then compare with
   error bounds.
   Fast schedules may change bits at any time; validate them with error
   bounds, residuals, derivative identities, access guards and allocation
   checks.
2. `default_algorithm` and `Tuned()` never return a widening algorithm.
3. The `β == 0` decision precedes every load of the output, and a complex
   store selects each real component against its constant (`finish`), never
   a composite constant against a loaded value.
4. No type parameter is added to `Unpacked`, `Packed`, `BySize`, `Sided` or
   `RegisterTile`, and matrix structure stays a run-time value below the
   entry points: further type parameters multiply the specializations of
   the largest compiled groups. Inside a kernel, composed kernels are called
   through their internal entries with flag objects, so that each call
   compiles only the flags it uses.
5. The package image and the first-call compilation do not grow without a
   measured gain. `test/specialization_tests.jl` bounds the specializations
   of the product drivers and tiles, and `bench/budget.jl` measures the
   image, the loading and the first calls. Before adding tile
   specializations, record a baseline of the parent tree for first-call
   time, image and code size and peak compilation memory, and state an
   incremental budget; validate selected thresholds on held-out shapes, all
   four BLAS types, the relevant flags and independent callers, with a
   bounded worst-case regression.
6. Internal names that `test/`, `dev/` or `bench/` use keep their names and
   signatures, or change in the same commit as every user.
7. Per-operand access selection keeps triangle selection and real or unit
   diagonal information in the structural access, the arithmetic in the
   tile primitives and the substitution order in the drivers. A new access
   path follows a measurement that shows its gain.

A mechanical refactor preserves the affected arithmetic and dispatch.
Compare outputs on affected paths, run their correctness and allocation
checks, and inspect representative normalized code with
`dev/asm.jl --normalize`. Review any instruction changes for altered
association, accesses, allocation or runtime dispatch; symbol names, source
locations and register numbering need not match. A pure move can additionally
be checked by comparing the moved definitions byte for byte. Broad output
hashes (`dev/hash_outputs.jl`) and cross-target code checks belong at
milestones and before changing shared arithmetic, rather than blocking every
file move on identical whole-repository assembly.
A new kernel joins the listing tool (`KERNELS` and `kernel_code` in
`dev/asm.jl`), the precompile workload and its test, the kernel contract
table, a harness suite, and the tables of this document, the README and the
docstrings, in the same commit.

Use `src/algorithms.jl` and kernel default methods as the source of truth for
parameters, and `src/tuning.jl` for profile tables. Documentation explains
units, selection rules and arithmetic consequences without duplicating every
threshold. The README introduces the API; docstrings define call contracts;
this document describes the implementation, `bench/README.md` the
measurement and `doc/implementation_plan.md` the open work; the theory
derives models and bounds, independently of machine-specific timings. A
change that completes an item of the plan deletes the item and describes the
result here, in the guide or in the docstrings. A documentation change checks
API signatures, algorithm defaults, workspace queries, harness options, CI
coverage and theory assumptions against their implementations, and describes
the current system without its history.

## References

- E. Anderson, Algorithm 978: Safe scaling in the Level 1 BLAS, ACM Trans. Math.
  Softw. 44(1), Article 12 (2017), doi:10.1145/3061665.
- K. Goto and R. A. van de Geijn, Anatomy of high-performance matrix
  multiplication, ACM Trans. Math. Softw. 34(3) (2008).
- N. J. Higham, Accuracy and Stability of Numerical Algorithms, 2nd ed., SIAM
  (2002), chapters 3 and 8.
- N. J. Higham and T. Mary, A new approach to probabilistic rounding error
  analysis, SIAM J. Sci. Comput. 41(5), A2815–A2835 (2019).
- T. M. Low, F. D. Igual, T. M. Smith and E. S. Quintana-Ortí, Analytical
  modeling is enough for high-performance BLIS, ACM Trans. Math. Softw. 43(2)
  (2016).
- Reference BLAS, `dgemm.f`, `dgemv.f` and `daxpy.f`,
  https://www.netlib.org/blas/.
- F. G. Van Zee and R. A. van de Geijn, BLIS: A framework for rapidly
  instantiating BLAS functionality, ACM Trans. Math. Softw. 41(3) (2015).
- D. Viswanath and L. N. Trefethen, Condition numbers of random triangular
  matrices, SIAM J. Matrix Anal. Appl. 19(2), 564–581 (1998).
- S. Williams, A. Waterman and D. Patterson, Roofline: an insightful visual
  performance model for multicore architectures, Commun. ACM 52(4), 65–76
  (2009).
- R. Xu, F. G. Van Zee and R. A. van de Geijn, GEMMFIP: unifying GEMM in BLIS,
  arXiv:2302.08417 (2023).
