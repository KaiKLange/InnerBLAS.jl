# InnerBLAS

[![CI](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Documentation](https://img.shields.io/badge/docs-dev-blue.svg)](https://kaiklange.github.io/InnerBLAS.jl/dev/)
[![Julia 1.13 or later](https://img.shields.io/badge/Julia-1.13%2B-9558B2.svg)](Project.toml)
[![Codecov](https://codecov.io/gh/KaiKLange/InnerBLAS.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/KaiKLange/InnerBLAS.jl)
[![JET](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/JET.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/JET.yml)
[![Tested with AllocCheck.jl](https://img.shields.io/badge/tested_with-AllocCheck.jl-4063D8.svg)](test/contract_tests.jl)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)
[![MIT license](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

InnerBLAS provides dense linear algebra in pure Julia for applications
that already divide work among threads. For example, a batch of independent
matrix factorizations can be distributed across tasks by the application.
Each factorization then runs on the CPU thread that called it.

Kernels deliberately leave parallelism to the caller. They use CPU vector
instructions where appropriate, but never start worker threads, create
tasks or offload work to a GPU or other accelerator. External BLAS and
LAPACK libraries are used only for testing and benchmarking.

After setup, repeated calls can run **without heap allocations**. This
requires a concrete, resolved algorithm, preallocated outputs, sufficient
caller-owned workspace and element arithmetic that allocates no memory.
Ordinary calls use the `Fast` policy. Tests that need bitwise agreement
across machines can opt into a fixed arithmetic order.

[User guide](https://kaiklange.github.io/InnerBLAS.jl/dev/guide/) · [Operations](#operations) ·
[Performance measurements](bench/results/README.md) · [Release notes](NEWS.md)

## Installation

InnerBLAS requires Julia 1.13 or later. Until the first registered release,
the package is available from GitHub.

```julia
using Pkg
Pkg.add(url="https://github.com/KaiKLange/InnerBLAS.jl")
```

**First build.** Julia precompiles selected calls for `Float32`, `Float64`,
`ComplexF32` and `ComplexF64`. On a Xeon W-2145 this took about 17 minutes,
used up to 9.7 GB of memory and produced a 0.67 GB library
([measurements](bench/results/2026-12-20_x86_fast_gemm/README.md#builds)).

For applications that mainly use `Float64`, precompilation can be limited
to that type to reduce build time and memory use. The following setting
belongs in `LocalPreferences.toml` beside the application's `Project.toml`
before installation. It takes effect in a new Julia process.

```toml
[InnerBLAS]
precompile_types = ["Float64"]
```

All types remain available. Julia compiles other calls as needed.
[Compilation and startup](doc/src/compilation.md) describes other ways to
control first-call costs and includes build measurements.

## Quick start

In this example, `gemm!` stores the matrix product `A * B` in `C`. InnerBLAS
exports no names. The prefix `IB` distinguishes its kernels from functions
in `Base` and `LinearAlgebra`.

```julia
import InnerBLAS as IB

A = [1.0 2.0; 3.0 4.0]
B = [2.0 0.0; 1.0 2.0]
C = similar(A)
IB.gemm!('N', 'N', 1.0, A, B, 0.0, C)
@assert C == [4.0 4.0; 10.0 8.0]
```

The operation is `C ← α op(A) op(B) + β C`. The flags select the stored
matrix (`'N'`), its transpose (`'T'`) or its conjugate transpose (`'C'`).
Here `α = 1` and `β = 0`, so the uninitialized entries of `C` are never
read. With `β = 1`, the product is added to the existing entries.

## Choosing an algorithm

For ordinary use, the algorithm can be omitted. Primal kernels then use
`IB.Fast()`, as in the example above. Fast preserves compute precision,
zero-scalar handling and matrix structure. The order of arithmetic can
vary with the machine, layout, workspace or package version, so the last
bits of a result may differ.

| Goal | Algorithm |
| --- | --- |
| General use | The algorithm is omitted or set to `IB.Fast()`. |
| Repeated matrix products | `IB.Fast(IB.tuned_profile(T))` combines Fast with a [profile measured during setup](doc/src/guide.md#profiles-tuned-to-a-machine). |
| Higher compute precision | [`IB.Widened{F}(alg)`](doc/src/guide.md#algorithms) computes in the promoted type. Stores round to the destination type. |
| Bitwise regression tests | An explicit `IB.default_algorithm(kernel, T)` fixes the arithmetic order, for example `IB.default_algorithm(IB.gemm!, Float64)`. |
| Numerical reference tests | `IB.Reference()` provides a simple implementation where supported. |

Bitwise reproducibility is opt-in. For tests that require it, the
[reproducibility guarantee](doc/src/guide.md#reproducibility) applies within
one release for the same inputs, parameters and floating-point environment.
The sign and payload of arithmetic NaNs may differ.

## Repeated and concurrent calls

In a batch of products `Cs[i] = A * Bs[i]`, the application can run
independent products in parallel. Each call reads the same `A` and has
its own output and workspace. The example runs in parallel when Julia
starts with multiple worker threads, for example with `julia --threads=4`.

```julia
import InnerBLAS as IB
using Random: Xoshiro

function products!(Cs, A, Bs, workspaces, alg)
    Threads.@threads for i in eachindex(Bs)
        IB.gemm!('N', 'N', 1.0, A, Bs[i], 0.0, Cs[i], workspaces[i], alg)
    end
    return Cs
end

rng = Xoshiro(42)
m, n, k = 256, 96, 128
A = rand(rng, m, k)
Bs = [rand(rng, k, n) for _ in 1:8]
Cs = [Matrix{Float64}(undef, m, n) for _ in eachindex(Bs)]

alg = IB.Fast(IB.tuned_profile(Float64))
bytes = IB.gemm_workspace_size(Float64, m, n, k, alg)
workspaces = [Vector{UInt8}(undef, bytes) for _ in eachindex(Bs)]

products!(Cs, A, Bs, workspaces, alg)
@assert all(i -> Cs[i] ≈ A * Bs[i], eachindex(Bs))
```

The first `tuned_profile(Float64)` call measures candidate tiles and caches
the profile for the process. Passing the resolved policy into `products!`
keeps profile selection outside the loop. The same `alg` is used for the
workspace query and the product.

For shorter workloads, `alg = IB.Fast()` skips profile measurement.
On x86-64, an unprofiled Fast GEMM without a workspace can still time two
equivalent register tiles once per process and BLAS element type.

The same outputs and workspaces can be reused for later batches of the
same shape. Indexing them by product keeps them separate even if a task
moves to another thread. The allocation-free guarantee applies to the
warmed kernel calls. Julia may allocate when scheduling the loop.

Sequential calls can share one workspace. When it is omitted, eligible
calls can borrow task-local storage, which may allocate on first use or
when it grows. The guide covers [workspace requirements](doc/src/guide.md#workspace)
and [threaded calls](doc/src/guide.md#threaded-code).

## Operations

Each kernel links to its API reference. The [derivatives guide](doc/src/guide.md#derivatives)
also describes Enzyme rules and support for ForwardDiff dual numbers.

| Family | Kernels |
| --- | --- |
| Vector updates and rotations | [`copy!`][copy!], [`swap!`][swap!], [`fill!`][fill!], [`scal!`][scal!], [`axpy!`][axpy!], [`axpby!`][axpby!], [`rot!`][rot!], [`rotg`][rotg] |
| Reductions and norms | [`dot`][dot], [`dotc`][dotc], [`dotu`][dotu], [`asum`][asum], [`iamax`][iamax], [`nrm2`][nrm2], [`sumsq`][sumsq], [`axpy_dot!`][axpy_dot!] |
| Matrix–vector products and triangular solves | [`gemv!`][gemv!], [`symv!`][symv!], [`hemv!`][hemv!], [`trmv!`][trmv!], [`trsv!`][trsv!] |
| Rank-one and rank-two updates | [`ger!`][ger!], [`geru!`][geru!], [`gerc!`][gerc!], [`syr!`][syr!], [`her!`][her!], [`syr2!`][syr2!], [`her2!`][her2!] |
| Batched operations | [`nrm2_batch!`][nrm2_batch!], [`gemv_batch!`][gemv_batch!], [`ger_batch!`][ger_batch!], [`gerc_batch!`][gerc_batch!], [`trsv_batch!`][trsv_batch!] |
| Matrix products and triangular solves | [`gemm!`][gemm!], [`gemmt!`][gemmt!], [`symm!`][symm!], [`hemm!`][hemm!], [`trmm!`][trmm!], [`trsm!`][trsm!] |
| Rank-k and rank-2k updates | [`syrk!`][syrk!], [`herk!`][herk!], [`syr2k!`][syr2k!], [`her2k!`][her2k!] |
| Cholesky factorization, solve and inverse | [`potrf!`][potrf!], [`potrs!`][potrs!], [`potri!`][potri!] |
| LU factorization and solve | [`getrf!`][getrf!], [`getrs!`][getrs!] |
| QR factorization and triangular inversion | [`geqrf!`][geqrf!], [`trtri!`][trtri!] |
| Congruences | [`congruence!`][congruence!], [`sycong!`][sycong!], [`hecong!`][hecong!], [`sy2cong!`][sy2cong!], [`he2cong!`][he2cong!], [`pocong!`][pocong!] |
| Generalized eigenproblem reductions | [`sygst!`][sygst!], [`hegst!`][hegst!] |
| Triple and weighted products | [`gemm3!`][gemm3!], [`gemmw!`][gemmw!], [`syrkw!`][syrkw!], [`herkw!`][herkw!] |
| Pullbacks for matrix products | [`gemm_pullback_a!`][gemm_pullback_a!], [`gemm_pullback_b!`][gemm_pullback_b!], [`symm_pullback_a!`][symm_pullback_a!], [`symm_pullback_b!`][symm_pullback_b!], [`hemm_pullback_a!`][hemm_pullback_a!], [`hemm_pullback_b!`][hemm_pullback_b!] |
| Pullbacks for triangular and rank-k operations | [`trmm_pullback!`][trmm_pullback!], [`trsm_pullback!`][trsm_pullback!], [`syrk_pullback!`][syrk_pullback!], [`herk_pullback!`][herk_pullback!] |
| Pullbacks for factorizations, solves and inverses | [`potrf_pullback!`][potrf_pullback!], [`potrs_pullback!`][potrs_pullback!], [`potri_pullback!`][potri_pullback!], [`getrf_pullback!`][getrf_pullback!], [`getrs_pullback!`][getrs_pullback!], [`geqrf_pullback!`][geqrf_pullback!], [`trtri_pullback!`][trtri_pullback!] |

The optimized paths target the four BLAS floating-point types. The guide
covers [mixed inputs, integer arithmetic and precision limits](doc/src/guide.md#element-types).
Dense arrays and structured views require one-based axes and concrete
element types. Reusable packed operands use an internal layout
distinct from the BLAS packed-storage format. Banded and BLAS packed-storage
routines are outside the package's scope.

## Tests and performance

The following command runs the test suite from a checkout with bounds
checks enabled.

```sh
julia --startup-file=no --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test(julia_args=["--check-bounds=yes"])'
```

[AllocCheck](https://github.com/JuliaLang/AllocCheck.jl) checks for heap
allocations in the [kernel contract tests](test/contract_tests.jl).
The checks cover a reproducible calling form for each kernel in the
contract table, with a workspace where applicable.

The [JET analysis](dev/jet/check.jl) checks six dense `Float64` operations
for potential errors and runtime dispatch. For Cholesky factorization,
the error check covers the reference implementation and the dispatch
check covers the optimized one. JET runs in a separate environment.

```sh
JULIA_PKG_PRECOMPILE_AUTO=0 julia --startup-file=no --project=dev/jet --compiled-modules=existing \
  -e 'using Pkg; Pkg.instantiate(); include("dev/jet/check.jl")'
```

The [coverage workflow](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/Coverage.yml)
runs weekly and on request. The merged line counts for `src` and `ext`
are available in the job summary and the `line-coverage` artifact.
Reports from `main` are also submitted to [Codecov](https://codecov.io/gh/KaiKLange/InnerBLAS.jl).

A short GEMM comparison with single-threaded OpenBLAS checks the benchmark
setup. The full grid runs without `--quick`. Calibration results indicate
whether the timings are suitable for comparison.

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
  covers rounding errors, machine models and kernel design. The
  [LaTeX sources](doc/theory/theory.tex) build with `cd doc/theory && latexmk`.
- [Open work](doc/implementation_plan.md) lists remaining research and validation.
- [MIT license](LICENSE)

The local documentation build runs the guide examples. The resulting
site opens at `doc/build/index.html`.

```sh
julia --project=doc -e 'using Pkg; Pkg.instantiate()'
julia --project=doc doc/make.jl
```

## AI-assisted development

OpenAI and Anthropic models contributed substantially to the implementation
of numerical kernels, error analysis, tests, performance experiments,
documentation and code review. The maintainer is responsible for design
decisions, correctness and maintenance.

The [test suite](test/) checks numerical results against BLAS, LAPACK and
independent reference calculations. The [benchmark reports](bench/results/README.md)
record the hardware, methods and limitations of the performance measurements.

[copy!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.copy!
[swap!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.swap!
[fill!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.fill!
[scal!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.scal!
[axpy!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.axpy!
[axpby!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.axpby!
[rot!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.rot!
[rotg]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.rotg
[dot]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.dot
[dotc]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.dotc
[dotu]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.dotu
[asum]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.asum
[iamax]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.iamax
[nrm2]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.nrm2
[sumsq]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.sumsq
[axpy_dot!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level1/#InnerBLAS.axpy_dot!
[gemv!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.gemv!
[symv!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.symv!
[hemv!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.hemv!
[trmv!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.trmv!
[trsv!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.trsv!
[ger!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.ger!
[geru!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.geru!
[gerc!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.gerc!
[syr!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.syr!
[her!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.her!
[syr2!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.syr2!
[her2!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.her2!
[nrm2_batch!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.nrm2_batch!
[gemv_batch!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.gemv_batch!
[ger_batch!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.ger_batch!
[gerc_batch!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.gerc_batch!
[trsv_batch!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level2/#InnerBLAS.trsv_batch!
[gemm!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.gemm!
[gemmt!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.gemmt!
[symm!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.symm!
[hemm!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.hemm!
[trmm!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.trmm!
[trsm!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.trsm!
[syrk!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.syrk!
[herk!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.herk!
[syr2k!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.syr2k!
[her2k!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/level3/#InnerBLAS.her2k!
[potrf!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.potrf!
[potrs!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.potrs!
[potri!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.potri!
[getrf!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.getrf!
[getrs!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.getrs!
[geqrf!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.geqrf!
[trtri!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.trtri!
[congruence!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.congruence!
[sycong!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.sycong!
[hecong!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.hecong!
[sy2cong!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.sy2cong!
[he2cong!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.he2cong!
[pocong!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.pocong!
[sygst!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.sygst!
[hegst!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorizations/#InnerBLAS.hegst!
[gemm3!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.gemm3!
[gemmw!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.gemmw!
[syrkw!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.syrkw!
[herkw!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/compositions/#InnerBLAS.herkw!
[gemm_pullback_a!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.gemm_pullback_a!
[gemm_pullback_b!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.gemm_pullback_b!
[symm_pullback_a!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.symm_pullback_a!
[symm_pullback_b!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.symm_pullback_b!
[hemm_pullback_a!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.hemm_pullback_a!
[hemm_pullback_b!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.hemm_pullback_b!
[trmm_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.trmm_pullback!
[trsm_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.trsm_pullback!
[syrk_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.syrk_pullback!
[herk_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/derivatives/#InnerBLAS.herk_pullback!
[potrf_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.potrf_pullback!
[potrs_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.potrs_pullback!
[potri_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.potri_pullback!
[getrf_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.getrf_pullback!
[getrs_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.getrs_pullback!
[geqrf_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.geqrf_pullback!
[trtri_pullback!]: https://kaiklange.github.io/InnerBLAS.jl/dev/reference/factorization_derivatives/#InnerBLAS.trtri_pullback!
