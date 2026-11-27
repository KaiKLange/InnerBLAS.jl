# InnerBLAS.jl

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS is a pure-Julia package of dense linear-algebra kernels for code
that runs its own threads. Each kernel runs on the calling thread. A concrete
algorithm with sufficient caller-owned workspace allocates nothing for
non-allocating element arithmetic. Large plain Level 3 calls can allocate
when their task first borrows scratch or needs a larger buffer. For fixed inputs, algorithm selection and floating-point
environment, algorithms without `Fast` return the same bits across supported
targets, except for arithmetic NaN signs and payloads. `Fast` permits
reassociation and trailing-bit differences while preserving precision,
exceptional-value handling and structure. Setup-time `Tuned()` caches profiles
outside the kernels; allocation-sensitive calls pass a resolved algorithm.

- The [User guide](@ref) explains the conventions, the kernels by family,
  workspace, algorithms, profiles, reproducibility, element types, threaded
  use, the accuracy queries and the errors.
- [Fast policy](fast_policy.md) describes schedule choices that permit
  reassociation, and [Compilation and startup](compilation.md) explains setup
  and first-call costs.
- The reference pages collect the docstrings of public names: the
  [vector kernels](reference/level1.md), the
  [matrix–vector kernels](reference/level2.md), the
  [matrix kernels](reference/level3.md),
  [matrix compositions](reference/compositions.md), the
  [factorizations](reference/factorizations.md), the
  [matrix derivatives](reference/derivatives.md),
  [factorization derivatives](reference/factorization_derivatives.md), the
  [algorithms](reference/algorithms.md), the
  [profiles](reference/profiles.md) and the
  [accuracy queries](reference/accuracy.md).

```@docs
InnerBLAS
```
