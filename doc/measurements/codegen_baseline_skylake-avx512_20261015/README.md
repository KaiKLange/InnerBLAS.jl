# Codegen baseline on skylake-avx512

Step A1 of the [refactoring plan](../../refactor_plan.md) records which opt-in
native-code items pass on each host, so that the pure moves of group B can be
checked against a known baseline. This record covers the x86 host. The M1
record is pending.

The GER helpers of `Codegen: default kernels vectorize` called
`ger_group_rows!` and `ger_column!` without the `xlay` argument that c38d6a0
added, so eight checks of that item errored with "reducing over an empty
collection" (no loops were listed). The fix passes `UnitStride()` for `xlay`.

## Procedure

From a clean checkout of the tree with the fix, run

```
julia --project=. -e 'using Pkg; Pkg.instantiate();
    Pkg.test(test_args=["--codegen"], julia_args=["--check-bounds=auto"])'
```

with Julia 1.13.0 (LLVM 20.1.8), one Julia thread, on an Intel Xeon W-2145
(`Sys.CPU_NAME == "skylake-avx512"`). `codegen.log` is the test output with the
checkout and temporary paths replaced.

## Result

All four codegen items pass, 94 checks in 20 s.

| Item | Result |
| --- | --- |
| `Codegen: realigned dot loops` | pass |
| `Codegen: default kernels vectorize` | pass |
| `Codegen: strided reductions avoid gathers` | pass |
| `Codegen: primitive loops vectorize` | pass |

The stack allowances in the items are those of the source at this revision;
the items depend on the CPU target and the LLVM version (plan decision 13).
