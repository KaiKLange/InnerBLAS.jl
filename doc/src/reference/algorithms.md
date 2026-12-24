# Algorithms

```@meta
CurrentModule = InnerBLAS
```

Algorithms select arithmetic schedules and carry their parameters. These
docstrings define the constructors, supported combinations and default vector
widths. The [guide](../guide.md#Algorithms) explains how to choose an algorithm;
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
PackedBlocks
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

Eligible Level 3 calls with `Fast()` can borrow scratch space from the
calling task when you omit the workspace. The task can allocate on first
use or when the buffer needs to grow.

```@docs
task_workspace
TASK_WORKSPACE_WORK
```

On x86-64, `gemm!` with unprofiled Fast, with `Fast()` or without an
algorithm, can time two register tiles once per process and BLAS element
type. Only a call without a workspace starts the timing.

```@docs
PLAIN_WIDE_TILE
```
