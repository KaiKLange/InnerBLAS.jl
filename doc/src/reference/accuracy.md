# Accuracy queries

```@meta
CurrentModule = InnerBLAS
```

These queries describe the error bound for a kernel's algorithm, element type
and dimensions. They report rounding depth, underflow weight and storage
roundings. `check_environment` checks the floating-point conditions that those
bounds require.

For very large dimension-only queries, some composed depths can exceed the
range of `Int` even when each dimension passes validation. The QR,
factor-solve, three-matrix product and congruence queries compute the depth
in `Int128` and raise an `ArgumentError` when it exceeds `typemax(Int)`.

```@docs
rounding_depth
underflow_weight
storage_roundings
check_environment
```
