# Matrix derivatives

```@meta
CurrentModule = InnerBLAS
```

A pullback maps a result cotangent to input cotangents. These entries define
the in-place updates, required primal values, workspace and supported
algorithms. The [guide](../guide.md#derivatives) explains the real inner-product
convention and the Enzyme extension. Pullbacks of factorizations, inverses
and factor solves are listed under
[factorization derivatives](factorization_derivatives.md).

```@docs
gemm_pullback_a!
gemm_pullback_b!
gemm_pullback_workspace_size
trsm_pullback!
trsm_pullback_workspace_size
symm_pullback_a!
hemm_pullback_a!
symm_pullback_b!
hemm_pullback_b!
symm_pullback_workspace_size
hemm_pullback_workspace_size
syrk_pullback!
herk_pullback!
syrk_pullback_workspace_size
herk_pullback_workspace_size
trmm_pullback!
trmm_pullback_workspace_size
```
