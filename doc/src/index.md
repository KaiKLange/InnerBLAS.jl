# InnerBLAS.jl

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS is a pure-Julia package of dense linear-algebra kernels for code
that runs its own threads. Each kernel runs on the calling thread, allocates
nothing for element types whose arithmetic does not allocate, and keeps no
global mutable state. For fixed inputs, algorithm selection and floating-point
environment, algorithms without `Fast` return the same bits across supported
targets, except for arithmetic NaN signs and payloads. `Fast` permits
reassociation and trailing-bit differences while preserving precision,
exceptional-value handling and structure. Setup-time `Tuned()` caches profiles
outside the kernels; allocation-sensitive calls pass a resolved algorithm.

- The [User guide](@ref) explains the conventions, the kernels by family,
  workspace, algorithms, profiles, reproducibility, element types, threaded
  use, the accuracy queries and the errors.
- The reference pages hold the docstring of every public name: the
  [vector kernels](reference/level1.md), the
  [matrix–vector kernels](reference/level2.md), the
  [matrix kernels](reference/level3.md), the
  [factorizations](reference/factorizations.md), the
  [derivatives](reference/derivatives.md), the
  [algorithms](reference/algorithms.md), the
  [profiles](reference/profiles.md) and the
  [accuracy queries](reference/accuracy.md).

```@docs
InnerBLAS
```
