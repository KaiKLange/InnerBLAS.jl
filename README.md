# InnerBLAS

[![Build Status](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)

InnerBLAS is a pure-Julia package of dense linear-algebra kernels for use
inside threaded code. Kernels run on the calling thread. With a resolved
algorithm, sufficient caller-owned scratch space and non-allocating element
arithmetic, their numerical work allocates nothing. Eligible `Fast` calls
can obtain scratch space from the calling task when no workspace is supplied.
Creating or growing that vector can allocate. Resolving a `Tuned()` profile
can also allocate. On x86-64, plain GEMM keeps one choice of register tile
per process and BLAS element type. Types such as `BigFloat` retain the
allocation costs of their arithmetic.

## Operations

- Vector movement and updates: `copy!`, `swap!`, `fill!`, `scal!`, `axpy!`,
  `axpby!`, `rot!`, and the scalar rotation constructor `rotg`.
- Reductions: `dot`, `dotc`, `dotu`, `asum`, `iamax`, and `nrm2`.
- Matrix–vector operations: `gemv!`, `symv!`, `hemv!`, `ger!`, `geru!`, `gerc!`,
  `syr!`, `her!`, `syr2!`, `her2!`, `trsv!`, and `trmv!`.
- Matrix operations: `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`,
  `syr2k!`, `her2k!`, `trsm!`, and `trmm!`.
- Factorizations, inverses and solves: `potrf!`, `getrf!`, `geqrf!`,
  `trtri!`, `potri!`, `potrs!`, and `getrs!`.
- Fused and batched forms: `axpy_dot!`, `sumsq`, `nrm2_batch!`,
  `gemv_batch!`, `ger_batch!`, `gerc_batch!`, and `trsv_batch!`.
- Triple products: the congruences `sycong!`, `hecong!`, `sy2cong!`,
  `he2cong!` and `pocong!`, the weighted products `gemmw!`, `syrkw!` and
  `herkw!`, the cross-basis product `gemm3!`, and the reductions of the
  generalized eigenproblem `sygst!` and `hegst!`.
- Derivatives: pullbacks for reverse mode of the matrix products, the
  factorizations, their solves and the inverses (`gemm_pullback_a!` and
  the others in the guide), and Enzyme rules for the kernels, except
  `sumsq`, `rotg` (scalar code that Enzyme differentiates without a rule)
  and the calls on packed operands, through a package extension
  that loads with Enzyme.

Every operation has a reference implementation and numerical tests. SIMD.jl
paths cover `Float32`, `Float64`, `ComplexF32`, and `ComplexF64`; other supported
and mixed element types use generic reference paths by default. Banded and
packed-storage BLAS operations are not implemented.

Arithmetic uses the promotion of the array element types unless the caller
explicitly requests `Widened`. Scalar arguments convert at entry and outputs
convert when stored. Arrays need concrete element types and one-based axes.
Read-only inputs may share memory; outputs and workspace must be exclusive
unless a kernel's docstring permits aliasing. The
[user guide](doc/src/guide.md#conventions) defines these conventions.

## Installation

InnerBLAS requires Julia 1.13 and is not registered:

```julia
using Pkg
Pkg.add(url="https://github.com/KaiKLange/InnerBLAS.jl")
```

The first load builds a package image with the kernels of the four BLAS
element types, so that their first calls do not compile. On a Xeon W-2145
with Julia 1.13.4 the build takes 16 minutes with a peak of 9.7 GB of memory,
and the image takes 0.66 GB on disk; on an Apple M1 the image takes 0.48 GB.
Julia builds another image for other compilation flags, such as the forced
bounds checks of `Pkg.test`.

An application that uses fewer element types can build a smaller image. Add
this to the `LocalPreferences.toml` beside its `Project.toml` and start a new
Julia process:

```toml
[InnerBLAS]
precompile_types = ["Float64"]
```

The `Float64` image for a generic x86-64 target builds in 4 minutes with a
peak of 2.6 GB and takes 0.13 GB. The other types then compile on first use.
The [compilation guide](doc/src/compilation.md) describes the preference and
the cost for packages that depend on InnerBLAS.

## Usage

Names are qualified to avoid clashes with Base and LinearAlgebra:

```julia
using InnerBLAS

x = [1.0, 2.0]
y = [3.0, 4.0]
InnerBLAS.dot(x, y)                     # 11.0
InnerBLAS.axpy!(2.0, x, y)              # y = [5.0, 8.0]
A = [1.0 2.0; 3.0 4.0]
fill!(y, NaN)
InnerBLAS.gemv!('N', 1.0, A, x, 0.0, y) # y = [5.0, 11.0]

B = [2.0 0.0; 1.0 2.0]
C = Matrix{Float64}(undef, 2, 2)
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C)
```

Flags `'N'`, `'T'`, and `'C'` mean stored, transposed, and conjugate-transposed
operands. Products with beta zero overwrite their output without reading it.

A plain GEMM call runs `Fast()`, which selects a schedule using the dimensions,
element types and layout. Large Level 3 calls with an optional workspace can
reuse a task-local byte vector. On x86-64 the first plain GEMM without a
workspace for each BLAS element type times two register tiles. The wide tile
is used on eligible shapes if it meets the timing threshold. Both tiles give
the same bits.

To choose a profile during setup and give GEMM a reusable workspace for the
matrices above:

```julia
policy = InnerBLAS.Fast(InnerBLAS.tuned_profile(Float64))
m, k = size(A)
n = size(B, 2)
ws = zeros(UInt8, InnerBLAS.gemm_workspace_size(Float64, m, n, k, policy))
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, policy)
```

`Fast` permits differences in the last bits between machines, layouts and
releases. For the same bits everywhere, pass the reproducible algorithm of
the kernel as the last argument:

```julia
alg = InnerBLAS.default_algorithm(InnerBLAS.gemm!, Float64)
ws = zeros(UInt8, InnerBLAS.gemm_workspace_size(Float64, m, n, k, alg))
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, alg)
```

The call without `ws` gives the same bits, but an explicit algorithm borrows
no scratch space and cannot pack its operands, which costs time on larger
products.

Workspace queries return byte counts including alignment slack; reuse one buffer across
sequential calls, and give each concurrent call its own. The
[user guide](doc/src/guide.md#workspace) lists the queries and explains
reusable packed operands.

## Algorithms and reproducibility

An optional final argument selects an explicit algorithm:

| Algorithm | Behavior |
| --- | --- |
| `Reference()` | Plain loops with a stated arithmetic order |
| `Fast(; ...)` | Select schedules by explicit policy fields and call properties, permitting reassociation while preserving numerical and access contracts |
| `Widened{F}(inner)` | Compute in the promotion of `F` and the array element types; output stores round to storage. Supported inner algorithms include `Reference`, `Fast`, selected vector paths and tiled matrix paths. |
| `Vectorized{W,U}()` | W-lane vectors, U vectors per iteration; reductions use U accumulators |
| `Streaming{W,U}(min_bytes)` | Copy/fill non-temporal stores or GEMV column streaming above a size threshold |
| `Nrm2Sequential{W,U}()` | NRM2 load schedule with the arithmetic of `Vectorized{W,U}` |
| `Unpacked{W,R,NR,KU,KB}()` | Matrix register tiles without packing; KB controls row loads |
| `Packed{W,R,NR,KU}(mc,kc,nc)` | Matrix drivers using caller-owned packed buffers |
| `BySize(...)` | Packed or unpacked matrix driver selected by explicit thresholds and workspace availability |
| `Sided(left,right)` | Separate algorithms for the two sides of TRSM |
| `Blocked(nb,update,solve[,panel])` | Factorization by blocks of `nb` columns with stated inner algorithms |
| `Unblocked(norm,product,update)` | QR composed of NRM2, GEMV and GERC with stated algorithms |
| `Split(inner)` | Symmetric or Hermitian congruence through half-diagonal triangles and rank-2k products |
| `Checked()` / `Saturating()` | Explicit checked or saturating integer arithmetic for supported kernels |

`W` counts vector lanes, `U` vectors per iteration, and `R*W` by `NR` is
the matrix register tile. `KU` unrolls inner steps; `KB` groups row loads.
Each kernel documents its supported algorithms and workspace requirements.
The [algorithm guide](doc/src/guide.md#algorithms) explains these parameters,
and [Fast policy](doc/src/fast_policy.md) describes explicit schedule selection.

Workspace is written during a call and must be exclusive to that call. It must
not alias an operand or storage used by another active call.

Ordinary primal calls without an algorithm use `Fast()`. Direct pullbacks
use their reproducible defaults when the caller omits the algorithm.
`default_algorithm(kernel, T)` is
the reproducible algorithm of a kernel; it depends on element types, never on
the host CPU. For fixed inputs,
algorithm parameters, and floating-point environment, algorithms without Fast repeat
bit for bit across supported targets, except arithmetic NaN signs and payloads.
Different algorithms, reduction widths, or accumulator counts can change results.
Layout paths preserve the arithmetic of an explicitly selected driver.
`Fast()` can select a different driver according to layout and workspace
availability and permits trailing-bit differences across targets, layouts and
package versions. This exception includes Fast inside wrappers and compositions.
Choose an explicit reproducible algorithm when matching bits is required.
Fast does not enable
compiler fast math or relax precision, zero-scalar or structural contracts.
The required environment is round-to-nearest, ties-to-even with gradual
underflow on each calling thread. `check_environment()` checks it without
changing it; see the theory for the assumptions.

The reproducible default for GEMM and rank-k products is `BySize`, using inner blocks of 256
steps. It uses the same blocks with or without workspace, so packing selection
does not change results. Explicit `Unpacked` accumulates the entire inner
dimension; `Packed` results depend on `kc`. Reproducible TRSM drivers preserve
substitution order across tile and block sizes, and `Packed` TRMM the reference order; the
vectorized TRMM gives the same bits with or without a workspace.

## Profiles

Select table parameters or measure a profile outside a repeated kernel loop:

```julia
p = InnerBLAS.gemm_profile(Float64, :neon) # also :avx2 and :avx512
# Alternatively: p, seconds = InnerBLAS.measure_gemm_profile(Float64)
alg = p.bysize
ws = zeros(UInt8, InnerBLAS.gemm_workspace_size(Float64, 2, 2, 2, alg))
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws, alg)
```

Register-file names select explicit tables; kernels do not detect the machine.
`measure_gemm_profile` times candidate tiles and row-load blocks in the code
that runs. It uses table cache blocks and packing thresholds; it does not tune
those thresholds. All supplied profiles share `kc = 256`, preserving the
default GEMM/rank-k arithmetic. Their `trsm` field supplies a Sided algorithm.

`tuned_profile(T)` caches a measured profile once per process and element type.
`Tuned()` resolves it for GEMM, SYMM and HEMM, triangle and rank-k products,
TRSM, TRMM and the factor solves, and in supported factorization roles. This convenience
layer can allocate and dispatch dynamically. For allocation-sensitive loops,
resolve the algorithm at setup and pass it through a function barrier. Warm the
actual call signatures when first-call compilation matters. Loading the package
performs no tuning; the package image precompiles common default calls.

```julia
p = InnerBLAS.tuned_profile(Float64)  # measure once; reuse p.bysize in a function
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, InnerBLAS.Tuned())
```

The [compilation guide](doc/src/compilation.md) explains call specialization,
package-image coverage and application setup. Resolve a concrete algorithm
and warm the signatures that the application will repeat.

## Performance status

Performance depends on element type, dimensions, layout, workspace and the
number of concurrent callers. Defaults use portable parameters. A named or
measured profile supplies other register tiles; Fast permits other arithmetic
schedules. Generic operands remain supported through reference paths.

Measure the current source before stating a speed. The harness compares the
defaults with OpenBLAS at one thread, and with MKL on x86 when `--backends`
names it:

```sh
julia --startup-file=no --project=bench bench/compare.jl gemm --callers=1 --out=/tmp/records
julia --startup-file=no --project=bench bench/report.jl /tmp/records
```

The [harness description](bench/README.md) describes the suites and the
calibration, and its [recorded evidence](bench/results/README.md)
lists the dated reports, such as the exploratory
[M1 measurements](bench/results/2026-10-24_m1_performance.md). The reports
retain their source revisions and calibration limits; they are not a current
performance guarantee. The [open work](doc/implementation_plan.md)
lists unresolved performance experiments. Kernel docstrings state numerical
limits, including storage rounding and the range assumptions of complex
triangular division.

## Tests and measurements

Julia 1.13 or later is required. The implementation targets x86-64 and
AArch64; CI runs the tests on Linux x86-64 and compares the reproducible
output digests of x86-64 and AArch64 Linux weekly. Apple M1 validation is
local. Push and
pull-request jobs check correctness and allocation; weekly and manual jobs
also cover the minimum Julia version, one-thread execution, parameter sweeps
and harness smoke tests. Native-code quality checks are opt-in.

From the repository root:

```sh
julia --startup-file=no --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test(julia_args=["--check-bounds=yes"])'
```

Tests compare higher-precision references and one-thread BLAS, check layouts,
remainders, exceptional values, workspace bounds, allocation, and concurrent
callers. The benchmark harness measures generated workloads with calibration,
accuracy checks, and reproducible records against OpenBLAS and, on x86, MKL.
Benchmark scripts use `--project=bench` and document their options in their headers.

## Design documents

- [User guide](doc/src/guide.md): how to call the kernels, supply workspace,
  choose algorithms and use them from threaded code. The guide and the
  reference of every public name build into a Documenter site with
  `julia --project=doc doc/make.jl`.
- [Kernel design](doc/design.md): contracts, test requirements, the current
  implementation, and the rules for changing a kernel.
- [Measurement harness](bench/README.md): calibration, timing, records,
  comparisons with other libraries and CI.
- [Open work](doc/implementation_plan.md): unresolved defects, validation,
  performance experiments and new functionality.
- [Release notes](NEWS.md): the contents, requirements, reproducibility
  rule and reproducible defaults of each release.
- [Theory (PDF)](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/doc/theory/theory.pdf):
  arithmetic bounds, machine models, and kernel design, built from
  [its sources](doc/theory/theory.tex).

The PDF is on the branch `records`, and the message of its commit there
names the revision of the sources. Build the theory with
`cd doc/theory && latexmk`; the PDF is written to
`doc/theory/build/theory.pdf`. `dev/records.sh theory` builds it and adds it
to the branch.
