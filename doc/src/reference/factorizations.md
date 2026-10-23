# Factorizations

```@meta
CurrentModule = InnerBLAS
```

The Cholesky, LU and QR factorizations and the inverses and solves in the layout of LAPACK, their workspace queries and their blocked algorithms.

```@docs
potrf!
potrf_workspace_size
getrf!
getrf_workspace_size
DEFAULT_FACTORIZATION_NB
geqrf!
geqrf_workspace_size
vectorized_geqrf
blocked_geqrf
DEFAULT_QR_NB
DEFAULT_QR_CROSSOVER
trtri!
trtri_workspace_size
potri!
potri_workspace_size
potrs!
potrs_workspace_size
getrs!
getrs_workspace_size
hegst!
sygst!
hegst_workspace_size
```
