# InnerBLAS

[![Build Status](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Documentation](https://img.shields.io/badge/docs-dev-blue.svg)](https://kaiklange.github.io/InnerBLAS.jl/dev/)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)

InnerBLAS provides dense linear algebra in pure Julia. Use it when your
application already distributes work across threads and each task needs a
matrix product, solve or factorization. Each kernel runs on the calling
thread. You can reuse scratch space across calls and choose an explicit
arithmetic order for reproducible results.

[User guide](https://kaiklange.github.io/InnerBLAS.jl/dev/guide/) · [Operations](#operations) ·
[Performance measurements](bench/results/README.md) · [Release notes](NEWS.md)

## Installation

Use Julia 1.13 or later. InnerBLAS is under development and has no registered
release yet. To install from GitHub in the active Julia project, run

```julia
using Pkg
Pkg.add(url="https://github.com/KaiKLange/InnerBLAS.jl")
```

**Allow time for the first build.** Julia precompiles selected calls for
`Float32`, `Float64`, `ComplexF32` and `ComplexF64`. On a Xeon W-2145 this
build took about 17 minutes, used up to 9.7 GB of memory and wrote a
library of 0.67 GB ([record](bench/results/2026-12-20_x86_fast_gemm/README.md#builds)).
If you mainly use `Float64`, you can reduce build time and memory use.
Before installing, add the following to `LocalPreferences.toml` beside your
application's `Project.toml` and start a new Julia process.

```toml
[InnerBLAS]
precompile_types = ["Float64"]
```

All types remain available. Julia compiles other calls as needed.
See [Compilation and startup](doc/src/compilation.md) for measurements and
other ways to control first-call costs.

## Quick start

Multiply two matrices and store the result in `C`. InnerBLAS keeps its
kernel names qualified so you can use it alongside `LinearAlgebra`.

```julia
import InnerBLAS as IB

A = [1.0 2.0; 3.0 4.0]
B = [2.0 0.0; 1.0 2.0]
C = similar(A)
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C)
@assert C == [4.0 4.0; 10.0 8.0]
```

The two flags select how to read `A` and `B`. Use `'N'` for the stored
matrix, `'T'` for its transpose and `'C'` for its conjugate transpose.
The operation is `C ← α op(A) op(B) + β C`. Here `α = 1` and `β = 0`, so
the kernel never reads the uninitialized entries of `C`. Set `β = 1` to
add the product to an existing result.

## Choosing an algorithm

| If you need… | Use |
| --- | --- |
| An ordinary call | Omit the algorithm. The primal kernel uses the `Fast` policy. |
| Reproducible arithmetic | Pass the result of `IB.default_algorithm(kernel, T)` for a supported kernel and element type `T`. |
| A simple numerical reference | Pass `IB.Reference()` where supported. |
| Higher compute precision | Use [`Widened`](doc/src/guide.md#algorithms) with a supported inner algorithm. Stores still round to the destination type. |
| Machine-specific parameters | Choose a [profile](doc/src/guide.md#profiles-tuned-to-a-machine) once during setup and pass its algorithm to repeated calls. |

**Omitting the algorithm and calling `default_algorithm` are different choices.**
`Fast` can change the order of operations with the machine, layout, workspace
or package version. It preserves compute precision, zero-scalar handling and
matrix structure. On x86-64, a plain GEMM without a workspace can also time
two equivalent register tiles once per process and BLAS element type.

Within one release, the same reproducible algorithm with the same inputs,
parameters and floating-point environment gives the same bits across
supported targets, except for the sign and payload of arithmetic NaNs.
Use round-to-nearest, ties-to-even with gradual underflow on each calling
thread. See [Reproducibility](doc/src/guide.md#reproducibility) for the
scope of this guarantee, including wrappers and workspace choices.

## Repeated and concurrent calls

For the matrices above, choose the reproducible GEMM algorithm and allocate
its workspace once. If `op(A)` is `m × k` and `op(B)` is `k × n`, the
workspace query takes the dimensions in the order `m, n, k`.

```julia
m, k = size(A)
n = size(B, 2)
alg = IB.default_algorithm(IB.gemm!, Float64)
bytes = IB.gemm_workspace_size(Float64, m, n, k, alg)
ws = Vector{UInt8}(undef, bytes)
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, alg)
@assert C == A * B
```

- Reuse `ws` for sequential calls. Give each concurrent call its own
  workspace and output. Calls can share read-only inputs.
- Keep the output separate from both inputs unless the kernel explicitly
  permits aliasing. Arrays need one-based axes and concrete element types.
- With a concrete algorithm, enough caller-owned workspace and non-allocating
  element arithmetic, the numerical kernel allocates nothing. Some operations
  require a workspace. Eligible `Fast` calls can borrow task-local scratch
  when you omit it. Creating or growing that buffer can allocate.
- Profile measurement, resolving `Tuned()` and compiling new signatures can
  also cost time or memory. Warm the calls you plan to repeat.

See [Workspace](doc/src/guide.md#workspace) for the size queries, required
buffers and reusable packed operands, and [Threaded code](doc/src/guide.md#threaded-code)
for a complete example with concurrent callers.

## Operations

| Family | Kernels |
| --- | --- |
| [Vector updates and reductions](doc/src/guide.md#vector-kernels) | `copy!`, `swap!`, `fill!`, `scal!`, `axpy!`, `axpby!`, `rot!`, `rotg`, `dot`, `dotc`, `dotu`, `asum`, `iamax`, `nrm2`, `sumsq`, `axpy_dot!` |
| [Matrix–vector operations](doc/src/guide.md#matrixvector-kernels) | `gemv!`, `symv!`, `hemv!`, `ger!`, `geru!`, `gerc!`, `syr!`, `her!`, `syr2!`, `her2!`, `trsv!`, `trmv!` |
| Batched operations | `nrm2_batch!`, `gemv_batch!`, `ger_batch!`, `gerc_batch!`, `trsv_batch!` |
| [Matrix products and triangular solves](doc/src/guide.md#matrix-kernels) | `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trsm!`, `trmm!` |
| [Factorizations, solves and inverses](doc/src/guide.md#factorizations) | Cholesky (`potrf!`, `potrs!`, `potri!`), LU (`getrf!`, `getrs!`), QR (`geqrf!`) and triangular inversion (`trtri!`) |
| Congruences and generalized eigenproblem reductions | `congruence!`, `sycong!`, `hecong!`, `sy2cong!`, `he2cong!`, `pocong!`, `sygst!`, `hegst!` |
| Other triple products | `gemm3!`, `gemmw!`, `syrkw!`, `herkw!` |
| [Derivatives](doc/src/guide.md#derivatives) | Direct pullbacks for selected kernels, Enzyme rules and support for ForwardDiff dual numbers |

The optimized paths target the four BLAS floating-point types. See
[Element types](doc/src/guide.md#element-types) for mixed inputs, integer
arithmetic and precision limits. InnerBLAS supports dense arrays and
structured views. Its reusable packed operands use an internal layout
distinct from the BLAS packed-storage format. Banded and BLAS packed-storage
routines are outside the package's scope.

## Tests and performance

From a checkout, run the tests with bounds checks enabled.

```sh
julia --startup-file=no --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test(julia_args=["--check-bounds=yes"])'
```

The [coverage workflow](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/Coverage.yml)
runs the default test suite weekly and on request. Each successful run
reports line coverage for the package and its extensions in the job summary.
Download the `line-coverage` artifact for the merged LCOV report.

To compare ordinary GEMM calls with single-threaded OpenBLAS, try a short
run from the repository root. This checks the setup. Omit `--quick` for
a full grid and check calibration before interpreting timings.

```sh
julia --startup-file=no --project=bench -e 'using Pkg; Pkg.instantiate()'
out=$(mktemp -d)
julia --startup-file=no --project=bench bench/compare.jl gemm --quick --backends=innerblas-plain,openblas --callers=1 --out="$out"
julia --startup-file=no --project=bench bench/report.jl "$out"
```

The [benchmark guide](bench/README.md) explains the backends, calibration
and accuracy checks. The [reports](bench/results/README.md) describe specific
revisions and machines. Performance depends on the processor, shape, layout,
element type, workspace and number of simultaneous callers.

## Further reading

- [Fast policy](doc/src/fast_policy.md) explains how kernels choose a schedule.
- [Kernel design](doc/design.md) documents the implementation and test contracts.
- [Theory (PDF)](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/doc/theory/theory.pdf)
  covers rounding errors, machine models and kernel design. Build it from
  [the sources](doc/theory/theory.tex) with `cd doc/theory && latexmk`.
- [Open work](doc/implementation_plan.md) lists remaining research and validation.
- [MIT license](LICENSE)

Build the API reference and run the guide examples locally with

```sh
julia --project=doc -e 'using Pkg; Pkg.instantiate()'
julia --project=doc doc/make.jl
```

Open `doc/build/index.html` to browse the result.

## AI-assisted development

OpenAI and Anthropic models contributed substantially to the implementation
of numerical kernels, error analysis, tests, performance experiments,
documentation and code review. The maintainer is responsible for design
decisions, correctness and maintenance.

The [test suite](test/) checks numerical results against BLAS, LAPACK and
independent reference calculations. The [benchmark reports](bench/results/README.md)
record the hardware, methods and limitations of the performance measurements.
