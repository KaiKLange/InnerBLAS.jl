# Derivatives

```@meta
CurrentModule = InnerBLAS
```

The pullbacks of reverse-mode differentiation, which map the cotangent of a kernel's result to the cotangents of its inputs.

```@docs
gemm_pullback_a!
gemm_pullback_b!
gemm_pullback_workspace_size
trsm_pullback!
trsm_pullback_workspace_size
```
