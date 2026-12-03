# Factorizations

```@meta
CurrentModule = InnerBLAS
```

These operations store Cholesky, LU and QR factors in LAPACK-compatible
layouts. The entries also cover inverses, factor solves, generalized reductions,
workspace queries and explicit blocked algorithms. Each operation defines its
status and partial-output behavior.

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
sygst_workspace_size
```
