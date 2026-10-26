# InnerBLAS.jl

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS is a pure-Julia package of dense linear-algebra kernels for code
that runs its own threads. Each kernel runs on the calling thread, allocates
nothing for element types whose arithmetic does not allocate, and keeps no
global mutable state. For fixed inputs, algorithm selection and floating-point
environment, kernels return the same bits across supported targets, except
for the sign and payload of arithmetic NaNs. `Fast()` selection can depend
on layout and workspace availability; setup-time `Tuned()` caches profiles
outside the kernels.

- The [User guide](@ref) explains the conventions, the kernels by family,
  workspace, algorithms, profiles, reproducibility, element types, threaded
  use, the accuracy queries and the errors.
- The reference pages hold the docstring of every public name: the
  [vector kernels](reference/level1.md), the
  [matrix–vector kernels](reference/level2.md), the
  [matrix kernels](reference/level3.md), the
  [factorizations](reference/factorizations.md), the
  [algorithms](reference/algorithms.md), the
  [profiles](reference/profiles.md) and the
  [accuracy queries](reference/accuracy.md).

```@docs
InnerBLAS
```
