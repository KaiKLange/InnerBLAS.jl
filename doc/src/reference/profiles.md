# Profiles

```@meta
CurrentModule = InnerBLAS
```

Profiles collect explicit algorithms for a named register file or a measured
workload. The supplied profiles share the default inner block size, so their
`BySize` products preserve the default arithmetic. Resolve a concrete profile
during setup for repeated, allocation-sensitive calls; `Tuned()` is a
convenience entry that can allocate during resolution.

```@docs
GemmProfile
gemm_profile
measure_gemm_profile
measure_structured_profile
Tuned
tuned_profile
PROFILE_KC
PACKED_A_BYTES
packed_blocks
triangle_orders
gemm_tiles
trsm_left_tile
gemm_row_block_bytes
gemm_thresholds
trsm_thresholds
GEMM_TILES
GEMM_ROW_BLOCK_BYTES
GEMM_THRESHOLDS
TRSM_LEFT_TILES
TRSM_THRESHOLDS
PACKED_BLOCKS
TRIANGLE_ORDERS
```
