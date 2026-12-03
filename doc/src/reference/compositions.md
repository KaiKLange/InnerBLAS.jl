# Matrix compositions

```@meta
CurrentModule = InnerBLAS
```

These operations combine products and solves for weighted matrices, changes
of basis and congruences. Their docstrings specify factor order, triangle
access, intermediates and workspace. The underlying
[matrix kernels](level3.md) define each constituent operation.

```@docs
sycong!
hecong!
congruence!
sycong_workspace_size
hecong_workspace_size
congruence_workspace_size
pocong!
pocong_workspace_size
sy2cong!
he2cong!
sy2cong_workspace_size
he2cong_workspace_size
gemm3!
gemm3_order
gemm3_workspace_size
gemmw!
syrkw!
herkw!
gemmw_workspace_size
syrkw_workspace_size
herkw_workspace_size
```
