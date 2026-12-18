# Matrix–vector kernels

```@meta
CurrentModule = InnerBLAS
```

Matrix–vector kernels form products, update a matrix by one or two outer
products, or apply and solve with a triangle. Batch entries execute several
problems on the calling thread. Use [`gemv_batch_workspace_size`](@ref)
to include space for optional GEMM packing in a shared-matrix batch.

```@docs
gemv!
gemv_workspace_size
gemv_batch_workspace_size
ger!
geru!
gerc!
symv!
hemv!
symv_workspace_size
hemv_workspace_size
syr!
her!
syr2!
her2!
syr_workspace_size
her_workspace_size
syr2_workspace_size
her2_workspace_size
trmv!
trsv!
trsv_workspace_size
trmv_workspace_size
ger_batch!
gerc_batch!
trsv_batch!
gemv_batch!
nrm2_batch!
```
