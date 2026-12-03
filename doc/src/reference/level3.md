# Matrix kernels

```@meta
CurrentModule = InnerBLAS
```

Matrix kernels form dense or structured products and apply or solve with a
triangle. Packed operands hold reusable read-only input; workspace holds
scratch memory for one active call. See [matrix compositions](compositions.md)
for weighted products, triple products and congruences.

```@docs
gemm!
gemm_workspace_size
PackedB
pack_b
packed_b_size
symm!
hemm!
symm_workspace_size
hemm_workspace_size
gemmt!
gemmt_workspace_size
syrk!
herk!
syrk_workspace_size
herk_workspace_size
syr2k!
her2k!
syr2k_workspace_size
her2k_workspace_size
trmm!
trmm_workspace_size
trsm!
trsm_workspace_size
PackedTriangle
pack_triangle
packed_triangle_size
```
