# Accuracy queries

```@meta
CurrentModule = InnerBLAS
```

These queries describe the error bound for a kernel's algorithm, element type
and dimensions. They report rounding depth, underflow weight and storage
roundings. `check_environment` checks the floating-point conditions that those
bounds require.

```@docs
rounding_depth
underflow_weight
storage_roundings
check_environment
```
