# Matrix–vector kernels

```@meta
CurrentModule = InnerBLAS
```

Matrix–vector kernels form products, update a matrix by one or two outer
products, or apply and solve with a triangle. Batch entries execute several
problems on the calling thread. Workspace queries are shared where listed.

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
syr!
her!
syr2!
her2!
syr_workspace_size
trmv!
trsv!
trsv_workspace_size
ger_batch!
gerc_batch!
trsv_batch!
gemv_batch!
nrm2_batch!
```
