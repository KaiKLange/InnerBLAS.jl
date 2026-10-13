# Compilation-budget accounting on Apple M1

`bench/budget.jl` records the observed partition count from a fresh child that
loads the temporary InnerBLAS image. `image_threads_requested` preserves the
request; `image_threads` is the observation, and `image_threads_verified` is true
only for a nonzero observation equal to the request. Zero means unavailable,
not a successful verification.

The specialization census walks Julia 1.13's global method table. It includes
package-defined methods, constructors, callable types and closures, together
with external methods whose retained signatures contain package-owned types.
MethodInstances are deduplicated by identity. The row reports package-defined
and external counts separately, plus the number with a retained CodeInstance.
The scope identifier is `global_method_table_package_methods_and_signatures_v1`.

These counts are not comparable to earlier globally-bound-function counts.
They include instances loaded from the package image, not just compilation
caused by the selected calls. They do not count native bytes, discarded compiler
instances, or attribute external scalar-only signatures to InnerBLAS. The
CodeInstance count does not establish that every instance has native code.
Compiled-file sizes cover regular files and exclude debug-symbol bundle directories;
`image_size_scope` identifies this policy.

## Reproduction and scope

Run from the repository root on the current source tree:

```sh
JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --project=bench bench/budget.jl \
  --repeats=1 --eltypes=Float64 '--kernels=^dot$' \
  --out=doc/measurements/budget_accounting_apple-m1_20261013
```

The M1 smoke run selects one Float64 dot case. The package is still fully
precompiled into a temporary depot, and the census still includes its loaded
instances. Filters reduce the first-call/census workload, not the precompile
workload. The record identifies the selected element types and case names.
The temporary depot is removed after the run. Installed dependencies are reused;
the user's InnerBLAS compile cache is not rebuilt by the budget harness.

`--kernels` is a regular expression over the case names; an empty match is an
error. Element types must be a nonempty, unique list of BLAS types. Nonpositive
repeat and image-thread counts fail before precompilation. Including the script
as a module defines its helpers without starting a budget run.

## Validation and remaining work

The final end-to-end record is
[`budget_apple-m1_20261013_innerblas_c1_d701cfc3.toml`](budget_apple-m1_20261013_innerblas_c1_d701cfc3.toml).
It verifies one requested and one observed image partition, records only the
Float64 dot first-call workload, and reports these quantities:

| Quantity | Value |
|---|---:|
| Native package image | 113,715,280 bytes |
| Julia cache file | 606,116 bytes |
| Retained instances | 19,062 |
| Defined in InnerBLAS | 14,566 |
| External signatures involving InnerBLAS types | 4,496 |
| Instances with a CodeInstance | 18,814 |

Precompilation takes 116.21 seconds and the measured load takes 148.37 ms in
this smoke run. These are single observations, not a before/after performance
claim. The earlier `6236c750` record also verifies the census and image
partition count, but its `.dSYM` row is the directory entry's size, not debug
contents; use the final record's explicit regular-file scope for image sizes.

The focused local tests pass 21 assertions with bounds checks enabled. Fixtures
verify constructor, callable-object and anonymous-closure instances, external
Base.ntuple specializations, nested/vararg type ownership, count partitions,
workload filtering, invalid options and exclusion of debug-bundle directories from compiled-file sizes. No timing claim is drawn from these tests.

This record covers accounting and a filtered end-to-end smoke run, not
comprehensive first-call latency or the full test suite. The separate
[order-64 workload validation](../budget_workload_apple-m1_20261013/README.md)
covers geru!, rank-k and triangular-vector calls, forced workspace paths,
explicit profiles and cold Tuned entries.
