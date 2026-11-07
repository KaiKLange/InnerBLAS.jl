# Factorization derivatives

```@meta
CurrentModule = InnerBLAS
```

These pullbacks use saved factors to update cotangents of the original
inputs. Each entry states its factor conventions, pivot or reflector rules,
workspace requirements and treatment of unused storage. See
[matrix derivatives](derivatives.md) for the product and triangular-operation
pullbacks used within these compositions.

```@docs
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
