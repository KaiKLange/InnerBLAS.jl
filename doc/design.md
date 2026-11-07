# Kernel design

This document describes the kernels of InnerBLAS: the conventions, the test
requirements, the common contracts, the drivers of each family, the profiles,
the factorizations, and the rules for changing a kernel. The docstrings define
the call contracts, the user guide (`doc/src/guide.md`) introduces the API,
the theory (`doc/theory/`) derives the models and bounds, and
`bench/README.md` describes the measurement harness. Performance targets are
acceptance criteria, not claims that every kernel meets them.

The package implements the operations listed below, with optimized paths for
four BLAS types and generic reference paths. Every operation has a reference
implementation and numerical tests. SIMD implementations cover the four BLAS
element types, except scalar `rotg`; the factorizations compose the vectorized
kernels around panels that are partly scalar. Numerical guarantees follow the
arithmetic; performance criteria require measurements on the relevant machine
and workload. Accepted numerical limits include algorithm-dependent norm
saturation bounds, first-NaN IAMAX selection, and storage rounding in
mixed-precision triangular solves. Complex triangular division can overflow
internally for extreme divisors. A statement about speed needs a measurement
of the current source with the harness; records describe the revision they
measured. Raw records are ignored by Git; selected dated summaries are
kept under `bench/results/`. The structural limits of the
defaults are the portable register tile of large GEMM, SYRK and TRSM
products, the generic matrix layouts, the NEON edge masks, and the scalar
parts of the factorization panels.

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

The public operations are:

| Family | Operations | Default for matching BLAS element types |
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

1. Kernels run on the calling thread, allocate nothing beyond element
   arithmetic and, for a compute type that is not a bits type, the arrays of
   the intermediates of a composition, which the byte workspace cannot hold,
   and read no mutable process state. Scratch memory belongs to
   the caller. The `Tuned()` convenience layer resolves process state before
   entering a kernel; allocation-sensitive callers pass its resolved algorithm.
2. Each operation has a reference implementation: a plain loop or a composition
   of reference kernels. Primitive loops live in `src/reference/`; compositions
   live with their public family. Explicit real operations fix complex
   arithmetic, fusion, and summation order.
3. Parameters that affect arithmetic are explicit inputs. Defaults are the
   same on every machine. Reproducibility assumes the same inputs, algorithm
   parameters, and floating-point environment; arithmetic NaN signs and
   payloads are unspecified. Fast, also inside wrappers and compositions,
   permits trailing-bit differences under the limits in section 14.

## 1. Common test requirements

Every kernel is tested as CLAUDE.md requires: against the reference kernel and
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
argument-error fixtures are deterministic. Harness fixtures also use StableRNG
and explicit real components. A local seed alone is not a cross-version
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
  BigFloat for Float64 data. Float64 reference calls use the default
  algorithm; BigFloat calls use the plain-loop reference of rule 2 on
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

Randomized regression inputs use explicit StableRNGs seeds and draw only
through samplers that StableRNGs keeps stable: real normal and uniform values,
integer ranges and index draws, never Julia's complex samplers or samples from
a tuple. `TestUtils.test_randn` builds complex arrays from alternating real
component draws in column-major order, normalized by `sqrt(real(T)(2))`.
Error tests whose result does not depend on element values use fixed inputs.

### Floating-point environment

Accuracy and reproducibility checks use round-to-nearest, ties-to-even and
gradual underflow on every calling thread. The caller establishes this
environment; kernels neither inspect nor change it. Both settings are
per-thread hardware state: flush-to-zero is set by `set_zero_subnormals`, and
the rounding mode, which Julia's public interface does not change for
`Float32` and `Float64`, can still be changed through
`Base.Rounding.setrounding_raw`. The public `check_environment` checks
`get_zero_subnormals() == false` and `rounding(T) == RoundNearest` for both
types on the calling thread, and with `threads = true` on every thread of
the default pool. The test utilities call it with `threads = true` before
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

### Concurrent callers

Every public kernel that reads arrays has a concurrency test; `rotg` reads only
its two scalars. `2 × Threads.nthreads()` tasks call the kernel repeatedly on
shared read-only inputs, each task with its own output and workspace. Each
result must be bitwise identical to the result of the same call made alone, and
the shared inputs must be unchanged afterwards. CI runs these tests with four
threads (`bench/README.md`, section 1.8).


## 2. Common kernel contracts

Entry points check flags, dimensions, one-based axes, concrete element types,
algorithm compatibility, scalar conversion, and output representation before
computation. Arrays that a kernel only reads may alias each other, wholly or
in part: no kernel writes them, so a call gives the bits of separate copies
at the same addresses, and those of copies elsewhere for every algorithm
but `Fast`, whose selections can depend on the addresses. An array that a
kernel writes (its output, an operand updated in place or a workspace) must
not alias another argument unless the kernel documents it. Aliasing is not
checked. Matrix wrappers are accepted where an overload is documented; they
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
alignment. Other strided arrays use `NonUnitStride`; other arrays use
`GenericLayout`. Paths preserve the arithmetic of the selected algorithm.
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

`bench/profile_preparation.jl` prepares the measured explicit triangular
choices on the caller's exact arrays, flags and scalar types. Each call
allocates its own workspace, warms the public entry and restores the output
in a `finally` block. The caller names the TRSM register file or supplies a
TRMM Fast policy. Its fresh-process probe measures preparation separately
from subsequent top-level calls; warming views or additional profiles belongs
in application setup.

The budget harness accepts `--eltypes` and a `--kernels` regular expression
for its first-call and retained-instance workload. These filters do not reduce
the package's precompile workload. Records identify the selected cases and
distinguish requested image partitions from the count read from a loaded child
image; zero means the count could not be read. Image-byte totals include
regular compiled files and exclude debug-symbol bundle directories. Its
versioned specialization scope includes package-defined methods, constructors
and closures, plus external methods whose retained signatures contain
package-owned types, deduplicated by instance. The nested `inferred_code`
inventory follows retained CodeInstance cache chains and reports compressed
inferred-code payload bytes, deduplicated by Julia object identity.
Method-name groups count payload references, which can share objects and
therefore are not additive unique bytes. Absent, uncompressed and unknown
payload representations have separate counts. This diagnostic excludes method
source, object headers, referenced constants/types, other compiler caches,
native code and unreachable instances; it is not an image-size breakdown. This
is not a native-code census or an attribution of external scalar-only
instances. The count includes image-loaded instances; compare counts only
between records with the same `scope` value. The small-call probes use
order-eight default cases and order-64 geru!, triangular-vector, GEMV
column-form workspace, and level-3 cases. Each of GEMM, SYRK, HERK and TRSM
has separate default, explicit `:neon` profile, forced-packed workspace and
cold `Tuned()` cases. The order-64 level-3 cases use character flags with no
transpose. GEMV uses `Streaming` with a zero threshold so the small matrix
exercises the column form. Setup allocates operands and workspaces and
constructs explicit profiles before timing; cold `Tuned()` cases resolve their
profile inside the first call. The second call reuses that profile. These are
top-level call timings, including dynamic dispatch, rather than steady-state
kernel benchmarks. Records separate setup, first and second calls and their
Julia compilation counters, and label profile resolution and combined
selection/execution. Explicit time and image-byte limits can fail a run after
it saves its record. `doc/src/compilation.md` describes the lifecycle and
application preparation. The retained-instance workload shares a process and
therefore resolves each tuned type only once.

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
kernel of every operation, and `src/level1/`, `src/level2/` and `src/level3/`
the entry points (`<kernel>.jl`) and optimized kernels (`*_vectorized.jl` and
the `gemv/`, `gemm/`, `syrk/` and `trsm/` drivers); `src/level3/` also holds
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
workflows automatically. CI retains at most two compiled-image variants per
package and saves its dependency cache only after successful jobs.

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
bytes of accumulators separately from operand and broadcast registers.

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

`nrm2` uses separate small, medium, and large scaled accumulators, with
transfers that prevent intermediate overflow on long vectors. Its partial
final vector has zero-filled missing lanes. `Nrm2Sequential{W,U}` changes load
scheduling, not the arithmetic of `Vectorized{W,U}`. The reference also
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
requirement in the compute type.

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

GER reads vector operands and updates columns; `geru!` leaves the
second complex operand unconjugated and `gerc!` conjugates it. Like GEMV, it
loads and stores the matrix by its own layout and loads `x` by its own, so a
contiguous matrix keeps vector access and column groups with a strided or
reversed `x` or `y`, and with a generic `y` of the element type of `A`, which
is read one element per column.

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
([measurements](../bench/results/design_measurements.md#symv-and-hemv)). The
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
loads the strided elements of its rows again. The
depth and
the underflow weight are those of `ger!` on an `n × n` matrix. SYR2 and
HER2 apply the two rank-one updates of
the rank-two product one after the other, each the column update of GER,
so each element of the triangle receives the operations of two calls of
`ger!`; the depth and the underflow weight are twice those of `ger!`. The
BLAS of Julia wraps no rank-two level-2 update, so the tests compare with
two of its rank-one updates.

TRSV uses substitution in a fixed order, identical to a one-column left TRSM.
The untransposed SIMD path solves groups and applies their columns in order;
the transposed path loads contiguous blocks and transposes them in registers.
Both take `x` by its stride when `A` has unit stride: the transposed path
loads and stores the elements of a strided `x` one at a time
([measurements](../bench/results/design_measurements.md#trsv)). The column
form loads and stores the elements of a strided `x` once per group of
columns, of at least 8 columns from order 40 (`STRIDED_GROUP_COLUMNS`), as
the bits do not depend on the group size; with a workspace of
`trsv_workspace_size` bytes, the vectorized column forms of TRSV and TRMV
and the transposed TRMV run on a copy of a strided `x` of the element type
of a unit-stride `A` in it from order 32, copied back once, with the same
bits; below it the two copies cost more than they save. Calls without a
workspace keep the strided loads.
The defaults remain an exception to the nominal register budget: narrower
column groups slow the untransposed solves, and narrower complex transposed
tiles are an explicit option rather than a default.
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
`gemv_batch!` and `nrm2_batch!` take the problems as slices of strided
arrays with the batch index last (`A[:, :, i]`, `X[:, i]`); `gemv_batch!`
multiplies one matrix by the columns of `X`, and `nrm2_batch!` gives the
norms of the columns of `X`. One call checks the arrays, the dimensions, the
algorithm, the compute type, the scalars and the workspace once and then runs
the kernel of the single call on the views of each problem in the order of
the batch index, so every problem gives the bits of the single call, with
its quick paths. For small problems the checks and the dispatch dominate a
single call; a batch pays them once. With a `Vectorized` algorithm and
unit-stride `A`, `X` and `Y`, `gemv_batch!` takes the columns in pairs: the
blocks of `'N'` and the groups of `U` columns of `'T'` and `'C'` run for
both columns, loading each vector of `A` once, and the rows and columns
after them run the loops of the single call for each column; `'N'` takes
single columns where `gemv!` takes its column form. Each element keeps the
operations of the single call. The batch runs on the calling thread;
a caller splits a batch into ranges of views to spread it over threads.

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
scalar-store fallback uses vector indexing; tuple indexing showed no gain on
complete products.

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

`KB` is a power of two no larger than `W`. The effective load block is clamped
for narrower edge tiles. Scalar row loads handle short inner tails and complex
tiles where block transposes would need too many registers: multiple vectors,
vectors of complex elements wider than 64 bytes, and ComplexF64. The portable
default uses 32-byte row blocks for Float64 and whole-vector settings for the
other types; scalar fallbacks still apply. `GEMM_ROW_BLOCK_BYTES` defines
profile settings. KB does not alter association. ComplexF64 profiles use the
default's KB, clamped to W, because full and edge tiles both use scalar loads.
ComplexF32 keeps the requested KB: an edge tile can use block loads even when
the full tile falls back to scalar loads.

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
([measurements](../bench/results/design_measurements.md#vectorized-gemm)). The
default keeps the blocks of the reference, which compositions state for their
updates; `getrf!` rejects `Vectorized` for its updates.

## 8. Packing and workspace

`Packed{W,R,NR,KU}(mc, kc, nc)` copies operands into caller-owned byte
workspace. A is stored as column-contiguous micro-panels of `R W` rows; B as
row-contiguous micro-panels of `NR` columns. Partial panels are zero-padded.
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
plain form of the tiles and gives the bits of the reference, as every
`trsm!` algorithm does. The workspace holds the blocks of `X` and `B` of the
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
([measurements](../bench/results/design_measurements.md#packing-rules-of-bysize)).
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

A `PackThreshold(rows, cols, k, work)` requires all four lower bounds, including
`rows * cols * k >= work`. Its row and column coordinates follow the unpacked
tile orientation. For both-transposed GEMM they are the columns and rows of C,
respectively. `GEMM_THRESHOLDS` has separate entries for column A, row A,
both-transposed products, and the two rank-k forms. Keep numerical values in
that table and measurement records rather than duplicating them in prose.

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
an earlier tile, then times distinct row-block settings from the requested
register files and the portable default with the same margin, on rows of `A`
`PROFILE_KC + 8` elements apart rather than a power of two. It does not sweep
every possible KB, tune cache blocks, or measure packing thresholds.
Equivalent ComplexF64 settings collapse to one candidate, which needs no
row-panel timing. Full-tile timing does not distinguish the cost of ComplexF32
edge loads when the full tile uses scalar loads. The optional `row_shapes`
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
budget; supplying many or large shapes costs seconds of setup and gigabytes of
allocation at the first use, an optional setup cost rather than a per-kernel
cost. Thresholds and the left TRSM tile use the caller's `threshold_file` when
specified. Otherwise they use `:neon` on AArch64 and the first requested
register file containing the winning tile on other architectures. This setup
policy is independent of tile selection: duplicate tiles in different tables
do not select x86 thresholds on AArch64. All requested tile candidates remain
in the timing sweep. The returned profile is labeled `:measured`.

All profiles use `PROFILE_KC = 256`. Their unpacked algorithm matches Reference;
their packed and BySize algorithms match reference accumulation in those inner
blocks. Tile selection and row-block measurement therefore preserve results.
Packed A targets about 384 KiB and `nc` is 2048; these are table choices,
not a measurement of each caller's available cache.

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
([measurements](../bench/results/design_measurements.md#fasttuned)). On the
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
flags compiles the drivers of every flag pair, as for GEMM, so the precompile
workload holds them all: the 18 rank-k drivers, 140 masked tiles and 80 tile
stores of GEMMT, SYR2K and HER2K take about 7% of the package image.

SYR2K and HER2K are two GEMMT calls on the same triangle with the same
algorithm and workspace: `α op(A) op(B)ᵀ + β C`, stored, and then
`α op(B) op(A)ᵀ` added with `β = 1`, with `conj(α)` and adjoints for HER2K,
whose diagonal is then made real. The contract is the bits of that
composition. The terms of the first call pass through the store of the
second once per block of steps, so the rounding depth is that of GEMM plus
one rounding per block for a real type and two for a complex one, and the
underflow weight is twice that of GEMM. A single pass over the `2k` terms
would round less but needs both operand pairs in one driver.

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
The packed driver is faster at every size, so `BySize` with a workspace runs
its packed algorithm at every size: both drivers of `BySize` run the same
blocks of `kc` steps, so the bits do not change
([measurements](../bench/results/design_measurements.md#symm-and-hemm)). For a
small order, a `BySize` call whose workspace also holds the dense matrix, as
`symm_workspace_size` gives it, copies the stored triangle and the transposes
of its blocks into it and runs `gemm!` with the `BySize` on it, with the same
bits: the packers of the view take the steps that cross the diagonal one
element at a time, all of them for an order of at most the rows of the
micro-panel, while the copy takes blocks of 64 bytes per column, transposed in
registers, with loads masked to the stored triangle. It applies to an `A` of a
BLAS type equal to the compute type with unit-stride columns, up to 4 times
the rows of the micro-panel of the packed tile for a real type and 2 times for
a complex one and up to 256 KiB of dense matrix. Each range is a function of
its own, not inlined into the tile: inlined, the ranges of both triangles in
every tile cost about a seventh of the package image for a gain of a tenth to
a quarter of the time. The default is the `BySize` of GEMM, and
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
Complex division uses the explicit `divide` implementation. All drivers retain
this sequence, so tile and cache-block sizes preserve the reference bits.
An update that first sums a block and then subtracts it would violate this rule.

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
Right solves advance by columns, with independent vectors of rows. Exact-width
remainder groups are used except for Float32 NR=3 and complex NR>3, where
single-column tails are faster on an Apple M1. Backward
substitution uses panels with negative strides. Transposed left TRSM reads
`W` steps of `W` rows as vectors along the columns of `A` and transposes them
in registers, in tiles of every width over a whole block of rows, as TRSV
does; the remaining steps and a partial last block read single elements.

The unpacked driver specializes on `RegisterTile{W,R,NR,KU}`. It omits GEMM's
row-load parameter KB, which TRSM does not use, so algorithms differing only
in KB share the driver body. Public algorithm values and defaults retain their
parameters; small checked entries can still specialize on their concrete types.

Packed TRSM solves blocks of `kc` unknowns and updates the unsolved region
with packed operands. Partial column panels use one exact-width update tile
while retaining the full packed panel stride; row edges use masked stores. A
copy with `rows` rows has leading dimension `8*cld(rows, 8) + 8`: padding
breaks power-of-two strides for power-of-two row counts of at least 16, but
not for every row count. The remaining cases cost nothing measurable
([measurements](../bench/results/design_measurements.md#trsm-copies)). The
left side copies the triangle, the right side copies a block of B and reads
its diagonal triangle directly from A; a transposed copy of the diagonal
triangle gave no gain. Alpha is applied on each element's first read. An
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
([measurements](../bench/results/design_measurements.md#trsm-packing)); below
order `kc` packing pays only with `op(A)` transposed. A power-of-two column
stride of B still packs by the stride threshold. The threshold combines size,
a stride-based cache-span estimate, and a condition for columns not aligned to
64 bytes. This constant is a selection heuristic, not a machine query. Without
workspace the driver is unpacked.

`trsm_workspace_size(T, side, m, n, alg)` covers the selected side and every
layout that could need packing. Negative dimensions, an invalid side or a
required byte count above `typemax(Int)` raise `ArgumentError`. Workspace
errors name the TRSM query; dimension errors report the caller's side, m and n.
A short buffer errors before output changes.
Tests check bitwise agreement with Reference across algorithms and flags,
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
the product of TRMV on each column of `B` for the left side, with the
bits of TRMV with the same algorithm for a real type: the reference order
for `'N'` and the inner products in lanes for the transposed flags; a
complex type takes the reference order for every flag. The right side is
the reference order of TRMV on each row with the transposed flag, and for
the conjugate transpose the row conjugated before and after a product
with `'N'`, which gives the operations of the direct product with `A^H`,
for every algorithm. Then the scaling by `α`. In the reference order each
element is a sum from zero, the diagonal term first, then the terms from
the diagonal outward, the element of `op(A)` the first factor.

For arrays of unit stride the vectorized algorithms run these forms:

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
  ([measurements](../bench/results/design_measurements.md#trmm)). The inputs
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
of the blocks; with `nb` within the `kc` of a packed update, every accepted
inner algorithm gives the bits of the reference kernels on the same blocks,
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
same order; the rows of the block to
the right by `trsm!` with the unit lower block, and the trailing matrix by
`gemm!` with `α = -1` and `β = 1`, one term per block; the scalar
`getrf_reference!` with the same `nb` reproduces the bits of every accepted
inner algorithm, and `nb >= min(m, n)` gives the bits of the reference. The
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
which a call takes when its workspace holds them, with the same bits. The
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
The vector whose lanes are the indices of the group is taken last, since
the others read those elements, and no vector reads the other triangle
([measurements](../bench/results/design_measurements.md#potri)). Its bits are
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

POTRS and GETRS solve with the factors of POTRF and GETRF for a matrix of
right-hand sides, as LAPACK does: POTRS by two TRSM calls with the factor
and its adjoint, GETRS by the interchanges of the rows of `B` in the order
of `ipiv`, TRSM with the unit lower and the upper triangle, and for the
transposed flags the transposed solves in the other order followed by the
interchanges in reverse. Their algorithm is that of TRSM, so the bits do
not depend on it. Pivots that are not row indices raise an error before
any write; a zero diagonal element of a factor gives infinite or NaN
elements, as in TRSM. The bound is the residual of the theory against the
factors at the sum of the depths of the two solves, with the result of the
first solve, which a test computes by that solve alone; with the residual
of the factorization it bounds the residual against the matrix.

## 14. Rules for changing a kernel

### Policy resolution

`Fast` covers the kernel families, supported wrappers, compositions and
derivatives by selecting implementations. The guide and the Fast
and Widened docstrings list the public combinations. Implementation lives in
`src/fast.jl`, `src/fast_level2.jl`, `src/fast_level3.jl`,
`src/fast_congruence.jl`, `src/fast_packed.jl` and `src/fast_pullback.jl`;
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
measurements](../bench/results/2026-11-01_xeon_alignment_peeling.md),
`bench/alignment_peeling.jl`); the calibrated Float32 Level 1 [M1
study](../bench/results/2026-11-03_m1_level1.md) bounds individual peeling
costs and finds gains for fused AXPY_DOT. `trsv!` takes no head, since its
diagonal blocks keep the reference order of the transposed tiles; `symv!` and
`hemv!` take none, since their aligned operands gained little; and `iamax`
gives the same index in any grouping.

The other Fast selections follow. Each is selected by fixed thresholds on the
element type, flags, layout, shape and workspace; the measurements behind them
are in the
[results](../bench/results/design_measurements.md#14-fast-selections).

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

### Shared implementation layers

`src/workspace.jl` owns scratch-matrix views and buffer partitioning.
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

1. Every existing algorithm that does not contain Fast gives the same bits for
   every input, except the sign and payload of NaN results. A change of bits
   is a new explicit algorithm or parameter that states its association, its
   depth bound and its reproducibility limits, with a reference implementation
   and tests. Fast schedules may change bits within the contract above;
   validate them with error bounds, residuals, derivative identities, access
   guards and allocation checks. Exact comparisons apply only where the
   selected path explicitly promises the same schedule.
2. `default_algorithm` and `Tuned()` never return a widening algorithm or
   another algorithm whose bits differ from the documented default, and a
   call with the queried workspace gives the bits of the call without one.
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


### Internal factorization roles

The public `Blocked` value records all caller parameters. Execution discards
roles that the selected kernel does not use: `getrf!`, `sygst!` and `hegst!`
discard `panel`, and `trtri!` discards `update`. Native factorization validation
still rejects widened arguments in those roles. Normalization precedes tuning
and the internal execution boundary, so an ignored `Tuned()` argument does not
start a measurement or multiply the internal algorithm types. Workspace and
accuracy queries use the same normalization. Roles used by other factorizations
retain their normal behavior.
