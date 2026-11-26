# Algorithms

```@meta
CurrentModule = InnerBLAS
```

Algorithms select arithmetic schedules and carry their parameters. These
docstrings define the constructors, supported combinations and default vector
widths. The [guide](../guide.md#algorithms) explains how to choose an algorithm;
[Fast policy](../fast_policy.md) lists Fast's schedule selections.

```@docs
Algorithm
Reference
Fast
Vectorized
Nrm2Sequential
Streaming
DEFAULT_STREAMING_BYTES
Unpacked
GEMM_ROW_BLOCK_SPAN
GEMM_COLUMN_BLOCK_SPAN
Packed
BySize
PackThreshold
Sided
TrsmThreshold
StrideThreshold
GEMM_NO_STRIDES
Blocked
Unblocked
Widened
Split
Checked
Saturating
CheckedInt
SaturatingInt
default_algorithm
DEFAULT_VECTOR_BYTES
default_width
narrow_width
```

## Task workspace

A call without an algorithm and without a workspace can take the workspace of
its task.

```@docs
task_workspace
TASK_WORKSPACE_WORK
```

On x86-64, the Level 3 kernels without an algorithm choose between two
register tiles once per process.

```@docs
PLAIN_WIDE_TILE
PLAIN_WIDE_ORDERS
```
