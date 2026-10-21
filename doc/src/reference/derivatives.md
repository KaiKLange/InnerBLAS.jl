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
symm_pullback_a!
hemm_pullback_a!
symm_pullback_b!
hemm_pullback_b!
symm_pullback_workspace_size
syrk_pullback!
herk_pullback!
syrk_pullback_workspace_size
trmm_pullback!
trmm_pullback_workspace_size
potrf_pullback!
potrf_pullback_workspace_size
potrs_pullback!
potrs_pullback_workspace_size
getrf_pullback!
getrf_pullback_workspace_size
getrs_pullback!
getrs_pullback_workspace_size
trtri_pullback!
trtri_pullback_workspace_size
potri_pullback!
potri_pullback_workspace_size
geqrf_pullback!
geqrf_pullback_workspace_size
```
