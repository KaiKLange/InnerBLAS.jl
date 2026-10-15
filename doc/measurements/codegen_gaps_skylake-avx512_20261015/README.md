# Codegen allowances of the tiles, packers and triangular kernels

Step A6 of the [refactoring plan](../../refactor_plan.md) adds the opt-in
codegen item `Codegen: tiles, packers and triangular kernels`, which checks
the main loop of every case of `tile_cases` in `dev/asm.jl`: the edge and
lane tiles of `gemm!`, the tile with `A` read by rows in blocks of `KB`
steps, the tile that stores `C` by rows, the left, transposed-left and right
tiles of `trsm!`, the one-vector transposed tile of `trsv!`, the column forms
of `trsv!` and `trmv!` and the transposed `trmv!`, and the vector loops of
the packers for each flag, for the four BLAS element types. The same step
extends `Codegen: default kernels vectorize` to Float32 and ComplexF32, whose
loops pass with the allowances of the Float64 and ComplexF64 cases.

Each case passes when its main loop, the innermost loop with the most vector
FMAs (vector stores for a packer), has at least one, has no scalar
floating-point instruction, and has at most the recorded number of stack
accesses. The allowances are inspection thresholds from the listings of this
host, not a contract: a change that lowers them is a gain to record, and one
that raises them needs a reason.

## Procedure

From the repository root, with Julia 1.13.0 on the host named in the file:

```
julia --project=. doc/measurements/codegen_gaps_skylake-avx512_20261015/inspect.jl
```

`skylake-avx512.txt` is the output on an Intel Xeon W-2145 (AVX-512 code, LLVM
20.1.8). The M1 listing is pending; on an architecture without a recorded
listing the item checks the instructions, prints the counts of each case and
does not check the stack.

## Result

Every case has vector FMAs or stores and no scalar arithmetic in its main
loop. The cases with stack accesses on this host, which the item allows:

| Type | Case | Stack accesses |
| --- | --- | ---: |
| Float32 | `trsm_tile_transposed` | 3 |
| Float32 | `trsv_tile_T`, `trsv_tile_C` | 13 |
| Float64 | `trsm_tile_transposed` | 3 |
| Float64 | `trsv_tile_T`, `trsv_tile_C` | 4 |
| ComplexF32 | `gemm_tile_rows` | 2 |
| ComplexF32 | `trsv_tile_T`, `trsv_tile_C` | 125 |
| ComplexF32 | `pack_b_vectors_N` | 36 |
| ComplexF32 | `pack_a_split_vectors_T` | 46 |
| ComplexF32 | `pack_a_split_vectors_C` | 16 |
| ComplexF64 | `trsv_tile_T`, `trsv_tile_C` | 5 |

The transposed tiles keep the register transposes of `W` rows on the stack,
most for ComplexF32, whose one-vector tile transposes 16 real lanes and
spills heavily; the ComplexF32 packers of split parts with a transposed flag
and of `B` by rows spill their shuffles. These counts are a baseline for the
steps that touch these loops (B3, B5, C5); they are not measured costs.
