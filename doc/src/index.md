# InnerBLAS.jl

```@meta
CurrentModule = InnerBLAS
```

InnerBLAS provides pure-Julia kernels for dense linear algebra. Each call
runs on the calling thread, so your application controls parallelism.
For example, multiply a matrix by a vector and write the result into `y`:

```@example home
using InnerBLAS
A = [1.0 2.0; 3.0 4.0]
x = [1.0, 1.0]
y = zeros(2)
InnerBLAS.gemv!('N', 1.0, A, x, 0.0, y)  # [3.0, 7.0]
```

Most calls use `Fast()` when you omit the algorithm. This lets the kernel
reorder operations, which can change the last bits. To fix the arithmetic
order, pass the algorithm returned by [`default_algorithm`](@ref).

For repeated calls, choose a concrete algorithm and allocate the required
[workspace](guide.md#Workspace) once. The numerical work then allocates
nothing when the element arithmetic itself does not allocate.

- The [User guide](@ref) explains the conventions, the kernels by family,
  workspace, algorithms, profiles, reproducibility, element types, threaded
  use, the accuracy queries and the errors.
- [Fast policy](fast_policy.md) describes schedule choices that permit
  reassociation, and [Compilation and startup](compilation.md) explains setup
  and first-call costs.
- The reference pages cover the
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
