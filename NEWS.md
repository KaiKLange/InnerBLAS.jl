# Release notes

A release states the reproducible default schedules that it changes, and
every other change that a caller can observe. The [user guide](doc/src/guide.md)
describes the current behavior.

## 0.1.0

The first release. It is not yet tagged, and these notes follow the source
until it is.

### Contents

- Vector kernels and reductions, matrix–vector and matrix kernels, the
  Cholesky, LU and QR factorizations with their solves and inverses, fused
  and batched forms, triple products, and the reductions of the generalized
  eigenproblem. The [README](README.md#operations) lists the operations.
- Pullbacks for reverse mode of the matrix products, the factorizations,
  their solves and the inverses, and Enzyme rules in a package extension.
- Vectorized kernels for `Float32`, `Float64`, `ComplexF32` and `ComplexF64`.
  Other element types, such as `Float16`, `BigFloat`, integers and dual
  numbers, run the reference loops.
- Banded and packed-storage operations are not implemented.

### Requirements

- Julia 1.13 or later, on x86-64 or AArch64.
- The first load builds a package image with the kernels of the four BLAS
  element types: 16 minutes with a peak of 9.7 GB of memory on a Xeon
  W-2145, and 0.66 GB on disk. The preference `precompile_types` builds a
  smaller image for fewer types
  ([installation](README.md#installation), [compilation guide](doc/src/compilation.md)).
- A target without hardware fused multiply-add computes the same bits with
  the software routine, one call per product, which is slower by orders of
  magnitude ([reproducibility](doc/src/guide.md#reproducibility)).

### Reproducibility

For the same inputs, the same algorithm with the same parameters and the
same floating-point environment, an algorithm that does not contain `Fast`
returns the same bits on every call and on every machine, except the sign
and payload of a NaN that arithmetic produces. This holds within one
release.

A call without an algorithm runs `Fast()`, which permits reassociation and
differences in the last bits between targets, layouts, operand addresses,
workspace choices and package versions. It keeps the compute precision,
the handling of exceptional values and zero scalars, structure, pivot rules
and partial output. The direct pullbacks run their reproducible default
when the algorithm is omitted.

`default_algorithm(kernel, T)` returns the reproducible schedule of a
kernel for arrays of element type `T`. A later release may return another
schedule where measurements favor it, and its notes then state the change.
`repr` of an algorithm is a call of its constructors with every parameter:
store it, or write the algorithm out, to keep one schedule across releases.

```julia
using InnerBLAS
print(repr(InnerBLAS.default_algorithm(InnerBLAS.trsm!, Float64)))
```

Equal bits between two kernels, between a call with and without a
workspace, or between a profile and the default hold only where a docstring
states them.

### Reproducible defaults of this release

The defaults of the four BLAS element types, by kind. `W` counts lanes of
the compute type; the lists give `Float32`, `Float64`, `ComplexF32` and
`ComplexF64` in this order.

| Kernels | Default |
|:--|:--|
| The vector kernels and reductions except `copy!` and `fill!`; `gemv!`, `symv!`, `hemv!`, the rank-1 and rank-2 updates, `trsv!`, `trmv!` and `trmm!`; the batched forms | `Vectorized{W,U}()` with `W` and `U` per kernel and type. The algorithm has no size parameter. |
| `geqrf!` and its pullback | `Unblocked` of three `Vectorized` algorithms: one reflector per column at every size. |
| `copy!`, `fill!` | `Streaming{W,2}(16777216)`: the loop of `Vectorized{W,2}`, with non-temporal stores for unit-stride arrays of 16 MiB together or more. The bits are those of `Vectorized{W,2}` at every size. |
| `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, the triple products and reductions, and the pullbacks except that of `geqrf!` | `BySize(unpacked, packed, thresholds...)` |
| `trsm!`, `potrs!`, `getrs!` | `Sided(left, right)` of two `BySize` algorithms with the solve thresholds of each side |
| `potrf!`, `getrf!`, `trtri!`, `potri!` | `Blocked(64, update, solve, panel; crossover=0)`: block columns of 64 columns at every order, a `BySize` update and a `Sided` solve |

The schedules that depend on the dimensions are those of `BySize`, alone or
inside `Sided` and `Blocked`. With a workspace, `BySize` runs its packed
driver for a product or a solve that reaches a threshold of its flags, and
its unpacked driver otherwise. The thresholds are parameters of the
algorithm, and `repr` prints them. The register tiles and the blocks of
the matrix products:

| Type | Unpacked tile | Packed tile and blocks `(mc, kc, nc)` | `PackThreshold(rows, cols, k, work)` for `op(A) = A`; for `op(A)` transposed and `op(B) = B`; for both transposed |
|:--|:--|:--|:--|
| `Float32` | `Unpacked{16,1,6,1,16}` | `Packed{16,1,6,1}(384, 256, 2048)` | `(96, 6, 12, 2097152)`, `(48, 12, 0, 0)`, `(48, 96, 0, 0)` |
| `Float64` | `Unpacked{8,1,6,1,4}` | `Packed{8,1,6,1}(192, 256, 2048)` | `(96, 6, 12, 884736)`, `(48, 24, 0, 0)`, `(48, 64, 0, 0)` |
| `ComplexF32` | `Unpacked{8,1,6,1,8}` | `Packed{8,1,6,1}(192, 256, 2048)` | `(24, 12, 0, 13824)`, `(32, 24, 0, 64000)`, `(96, 16, 0, 0)` |
| `ComplexF64` | `Unpacked{4,1,6,1,4}` | `Packed{4,1,6,1}(96, 256, 2048)` | `(48, 12, 0, 64000)`, `(40, 40, 0, 0)`, `(48, 12, 0, 32768)` |

The thresholds of the solves (`TrsmThreshold`), of the products on a
triangle and of the column strides (`StrideThreshold`) differ by type, side
and flag; `repr` of the default of `trsm!` prints all of them.

### Calls without an algorithm

`Fast()` starts from these defaults and selects other schedules by
dimensions, element type, layout and workspace. The
[Fast policy](doc/src/fast_policy.md) describes the selection. Its
thresholds follow measurements on a Xeon W-2145 with AVX-512 and on an
Apple M1. Some rules that follow the Xeon alone apply to x86-64 only, some
that follow the M1 alone apply to AArch64 only, and the others apply on
every architecture. On x86-64, `gemm!` without an algorithm
has two register tiles that give the same bits. The first call without a
workspace times both, once per BLAS element type per process, and later
calls use the wide tile on eligible shapes when its time was below 90% of
the default tile's time.

### Workspace queries

Every kernel that takes a workspace has a query `<kernel>_workspace_size`;
the two pullbacks of a product share one query without the operand suffix,
such as `gemm_pullback_workspace_size` for `gemm_pullback_a!` and
`gemm_pullback_b!`. Kernels of one family share the query under several
names, such as `symv_workspace_size` and `hemv_workspace_size`. The queries of the factor
solves take the order before the number of right-hand sides, `(T, n, m)`.

### Known limits

- The default register tile is portable. On the Xeon W-2145, `syrk!`, left
  `trsm!` and left `trmm!` without an algorithm take 1.4 to 2.3 times the
  time of MKL for `Float64` and 2.1 to 2.7 times for `ComplexF64`; a
  profile of the `:avx512` register file takes 0.48 to 0.84 of the default
  time and compiles on first use
  ([profiles](doc/src/guide.md#profiles-tuned-to-a-machine)).
- The thresholds of `Fast` are not measured on AMD CPUs, on x86-64 CPUs
  without AVX-512 or on AArch64 CPUs other than the M1.
  The [open work](doc/implementation_plan.md) lists the measurements.
- CI runs the tests on Linux x86-64 and compares the reproducible output
  digests of x86-64 and AArch64 Linux weekly. Validation on the M1 is
  local.
