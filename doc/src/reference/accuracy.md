# Accuracy queries

```@meta
CurrentModule = InnerBLAS
```

These queries describe the error bound for a kernel's algorithm, element type
and dimensions. They report rounding depth, underflow weight and storage
roundings. `check_environment` checks the floating-point conditions that those
bounds require.

For very large dimension-only queries, some composed depths can exceed the
range of `Int` even when each dimension passes validation. The current QR and
factor-solve queries can wrap in that case. A wrapped depth cannot be used
in an error bound.

```@docs
rounding_depth
underflow_weight
storage_roundings
check_environment
```
