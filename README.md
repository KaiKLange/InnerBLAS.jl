# InnerBLAS

[![Build Status](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)

InnerBLAS is a pure-Julia package of dense linear-algebra kernels for use
inside threaded code. Kernels run on the calling thread, take scratch memory
from the caller, and keep no mutable global state. They allocate nothing for
element types whose arithmetic does not allocate. Types such as `BigFloat`
remain supported for correctness, with the allocation costs of their arithmetic.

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

Arithmetic uses the promotion of the array element types. Real scalars convert
to its real component type and complex scalars to the compute type. A complex
scalar for real data must have zero imaginary part. A scalar that cannot be
converted, such as `0.5` for integer data, raises the conversion error before
output is written. Arrays need concrete element types and one-based axes;
abstract element types and offset axes are rejected.
Read-only inputs may alias each other; an output, an operand updated in place
or a workspace must not alias another argument unless the operation explicitly
permits it.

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
ws = zeros(UInt8, InnerBLAS.gemm_workspace_size(Float64, 2, 2, 2))
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws)
```

Flags `'N'`, `'T'`, and `'C'` mean stored, transposed, and conjugate-transposed
operands. Products with beta zero overwrite their output without reading it.
Workspace queries give bytes, including alignment slack. Use the query that
the operation's docstring names: usually the operation's name with
`_workspace_size`, such as `gemm_workspace_size` or `geqrf_workspace_size`,
and a shared one for a family: `symv_workspace_size` for SYMV and HEMV,
`symm_workspace_size` for SYMM and HEMM, `syrk_workspace_size` for SYRK and
HERK, `gemmt_workspace_size` for GEMMT, SYR2K and HER2K,
`trsv_workspace_size` for TRSV and TRMV, `syr_workspace_size` for SYR, HER,
SYR2 and HER2, `sycong_workspace_size` for SYCONG
and HECONG, `sy2cong_workspace_size` for SY2CONG and HE2CONG,
`syrkw_workspace_size` for SYRKW and HERKW, and
`hegst_workspace_size` for SYGST and HEGST. The pullbacks have queries of
their own.

## Algorithms and reproducibility

An optional final argument selects an explicit algorithm:

| Algorithm | Behavior |
| --- | --- |
| `Reference()` | Plain loops with a stated arithmetic order |
| `Fast(; ...)` | Existing kernels selected by explicit policy fields, shape, type and workspace; supports vectors, matrices, compositions and derivatives, with generic fallbacks |
| `Widened{F}(Fast())` | Existing widened implementations for supported kernels; precision is independent of the speed policy |
| `Widened{F}(Reference())` | The reference loops computing in at least the precision of `F`, with one rounding into the output per store: one store per result, two for `syr2k!` and `her2k!` |
| `Widened{F}(Vectorized{W,U}())` | For `dot`, `gemv!`, `trsv!`, `trmv!` and `trmm!`: the vectorized loops computing in at least the precision of `F` on Float16, ComplexF16, BFloat16 (computed in Float32, with BFloat16s.jl loaded) or BLAS storage, with `W` lanes of the compute type and one rounding into the output; `trsv!` and `trmv!` copy `x` and `trmm!` copies `A` and `B` into a workspace |
| `Widened{F}(Unpacked/Packed/BySize/Sided)` | For `gemm!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `gemmt!`, `syr2k!`, `her2k!` and `trsm!`: the tiles computing in at least the precision of `F`, on operands converted as they are loaded or packed |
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

The reference kernels accept the dual numbers of ForwardDiff through a
package extension, which loads with `using ForwardDiff`: the products,
updates and real solves propagate the partials in the documented order of
the reference kernels, and a dual scalar whose partials the compute type
cannot hold is rejected before any write.

The four-parameter `Unpacked` constructor uses `KB = W`. Tile dimensions are
`R*W` rows by `NR` columns, and `KU` unrolls inner steps. Level 1 and level 2
kernels accept `Reference` and `Vectorized`, except `rotg`, which uses
`Reference`. All also accept `Fast()`, which resolves an existing implementation.
`copy!`, `fill!`, and `gemv!` also accept `Streaming`; `nrm2` also accepts `Nrm2Sequential`. Matrix kernel docstrings specify their tile, packing,
and profile options.

Workspace is written during a call and must be exclusive to that call. It must
not alias an operand or storage used by another active call.

Defaults depend on element types, never on the host CPU. For fixed inputs,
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

The default GEMM and rank-k algorithm is `BySize`, using inner blocks of 256
steps. It uses the same blocks with or without workspace, so packing selection
does not change results. Explicit `Unpacked` accumulates the entire inner
dimension; `Packed` results depend on `kc`. TRSM preserves substitution order
for all its tile and block sizes, and `Packed` TRMM the reference order; the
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

With an explicit non-default GEMM algorithm, run-time character flags can compile
all four real or nine complex operation pairs on the first call. The wrapper
form, such as `gemm!(alpha, transpose(A), B, beta, C, alg)`, specializes on the
requested pair and defers other pairs until used. `Tuned()` parses flags before
its dynamic call, so the selected kernel compiles for the requested pair;
profile measurement has its own compilation cost.

```julia
p = InnerBLAS.tuned_profile(Float64)  # measure once; reuse p.bysize in a function
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, InnerBLAS.Tuned())
```

## Performance status

The level 1 and level 2 kernels are designed to run at the bandwidth or
arithmetic limit of their access pattern, and the blocked level 3 kernels at
a large fraction of the arithmetic peak of their register tile. The known
limits of the defaults are structural:

- The portable register tile of large `gemm!`, `syrk!` and `trsm!` products is
  the same on every machine. The tiles of `gemm_profile` and `Tuned()` are
  explicit inputs that fit a register file.
- Unsupported access patterns use generic reference loops. Some strided
  operands retain tiled or packing paths; eligibility is kernel-specific.
- The masked edge loads cost more on NEON than on x86.
- Factorization performance depends on panel size and the selected update
  kernels. Blocked QR can reduce time for larger matrices when workspace is
  supplied; `Fast()` makes this an explicit policy choice.
- Complex `dot` and transposed `trsv!` keep their stated summation orders.

Measure the current source before stating a speed. The harness compares the
defaults with OpenBLAS at one thread, and with MKL on x86 when `--backends`
names it:

```sh
julia --startup-file=no --project=bench bench/compare.jl gemm --callers=1 --out=/tmp/records
julia --startup-file=no --project=bench bench/report.jl /tmp/records
```

The [harness description](bench/README.md) describes the suites and the
calibration, and its [recorded evidence](bench/README.md#recorded-evidence)
lists the dated reports, such as the exploratory
[M1 measurements](bench/results/2026-10-24_m1_performance.md). The reports
retain their source revisions and calibration limits; they are not a current
performance guarantee. The [open work](doc/implementation_plan.md)
lists unresolved performance experiments. Numerical conventions include
the first NaN key for `iamax`, algorithm-dependent saturation bounds for
`nrm2`, and storage rounding when a triangular solve writes a narrower output
type. Complex triangular division is not fully scaled for extreme divisors.

## Tests and measurements

Julia 1.13 or later is required. The implementation targets x86-64 and
AArch64; CI runs on Linux x86-64, and Apple M1 validation is local. Push and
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
- [Theory](doc/theory/theory.tex): arithmetic bounds, machine models, and kernel design.

Build the theory with `cd doc/theory && latexmk`; the PDF is written to
`doc/theory/build/theory.pdf`.
