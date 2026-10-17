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
- Matrix operations: `gemm!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `trsm!`, and
  `trmm!`.
- Factorizations: `potrf!`, `getrf!`, and `geqrf!`.

Every operation has a reference implementation and numerical tests. SIMD.jl
paths cover `Float32`, `Float64`, `ComplexF32`, and `ComplexF64`; other supported
and mixed element types use generic reference paths by default. Cholesky, LU,
QR, and the remaining BLAS operations are proposed extensions.

Arithmetic uses the promotion of the array element types. Real scalars convert
to its real component type and complex scalars to the compute type. A complex
scalar for real data must have zero imaginary part. A scalar that cannot be
converted, such as `0.5` for integer data, raises the conversion error before
output is written. Arrays need concrete element types and one-based axes;
abstract element types and offset axes are rejected.
Inputs and outputs must not alias unless the operation explicitly permits it.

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
Workspace queries give bytes, including alignment slack. Use the operation's
own query: `gemv_workspace_size`, `gemm_workspace_size`, `syrk_workspace_size`
(for SYRK and HERK), or `trsm_workspace_size`.

## Algorithms and reproducibility

An optional final argument selects an explicit algorithm:

| Algorithm | Behavior |
| --- | --- |
| `Reference()` | Plain loops with a stated arithmetic order |
| `Widened{F}(Reference())` | The reference loops computing in at least the precision of `F`, with one rounding into the output |
| `Widened{F}(Vectorized{W,U}())` | For `dot` and `gemv!`: the vectorized loops computing in at least the precision of `F` on Float16, ComplexF16 or BLAS storage, with `W` lanes of the compute type and one rounding into the output |

The reference kernels accept the dual numbers of ForwardDiff through a
package extension, which loads with `using ForwardDiff`: the products,
updates and real solves propagate the partials in the documented order of
the reference kernels, and a dual scalar whose partials the compute type
cannot hold is rejected before any write.
| `Vectorized{W,U}()` | W-lane vectors, U vectors per iteration; reductions use U accumulators |
| `Streaming{W,U}(min_bytes)` | Copy/fill non-temporal stores or GEMV column streaming above a size threshold |
| `Nrm2Sequential{W,U}()` | NRM2 load schedule with the arithmetic of `Vectorized{W,U}` |
| `Unpacked{W,R,NR,KU,KB}()` | Matrix register tiles without packing; KB controls row loads |
| `Packed{W,R,NR,KU}(mc,kc,nc)` | Matrix drivers using caller-owned packed buffers |
| `BySize(...)` | Packed or unpacked matrix driver selected by explicit thresholds and workspace availability |
| `Sided(left,right)` | Separate algorithms for the two sides of TRSM |

The four-parameter `Unpacked` constructor uses `KB = W`. Tile dimensions are
`R*W` rows by `NR` columns, and `KU` unrolls inner steps. Level 1 and level 2
kernels accept `Reference` and `Vectorized`, except `rotg`, which accepts
`Reference`. `copy!`, `fill!`, and `gemv!` also accept `Streaming`; `nrm2` also
accepts `Nrm2Sequential`. Matrix kernel docstrings specify their tile, packing,
and profile options.

Workspace is written during a call and must be exclusive to that call. It must
not alias an operand or storage used by another active call.

Defaults depend on element types, never on the host CPU. For fixed inputs,
algorithm parameters, and floating-point environment, results repeat
bit for bit across supported targets, except arithmetic NaN signs and payloads.
Different algorithms, reduction widths, or accumulator counts can change results.
Layout paths preserve the arithmetic of the selected algorithm. See the theory for the floating-point assumptions.

The default GEMM and rank-k algorithm is `BySize`, using inner blocks of 256
steps. It uses the same blocks with or without workspace, so packing selection
does not change results. Explicit `Unpacked` accumulates the entire inner
dimension; `Packed` results depend on `kc`. TRSM preserves substitution order
for all its tile and block sizes.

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
`Tuned()` resolves it at a GEMM, SYRK, HERK, or TRSM entry point. This convenience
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

On an Intel Xeon W-2145 at one thread, the default algorithms take the
following fraction of the time of the faster of OpenBLAS 0.3.30 and MKL 2025.2
([library comparison](doc/measurements/libraries_skylake-avx512_20261014/README.md),
Float64 unless stated; the faster library is taken case by case, and a
ratio is a geometric mean over the stated group or, where stated, a range
of single cases):

| Kernels | Ratio | Limit kept |
|---|---|---|
| Level 1 | single cases 0.31–1.05 in 125 of 140; up to 1.36 for complex `dot` in L1 and L2 and `iamax` in L2, and up to 1.17 for some calls of 16 or 32 elements | Complex `dot` keeps its stated summation order |
| `gemv!`, `ger!` | 0.57 for short calls, 0.82–0.99 in L1 and L2, 0.99–1.01 from L3 on | — |
| `trsv!`, `trmv!` | 0.63–0.98 untransposed; transposed cases up to 1.46 and 1.90 at orders ≤ 256 | Transposed TRSV keeps the order of `trsm!` |
| `gemm!` | 1.24 for squares ≤ 64, 1.47–1.48 from 96; up to 10.2 for a long inner dimension | Portable register tile; one fused chain per element of C |
| `syrk!` | 0.70 for squares ≤ 64, 1.42–1.47 from 96 | Portable register tile |
| `trsm!` | 1.05–2.02 for Float64, 1.69–2.98 for ComplexF64 | Portable register tile in the packed updates |

The large-product ratios follow the register budget of the portable defaults;
profile tiles (`Tuned`, `gemm_profile`) are explicit inputs. Generic matrix
layouts and masked edge loads on NEON are further performance limits. The
[implementation guide](doc/implementation_plan.md) identifies the measurements
needed before changing these paths. Numerical conventions include the first
NaN key for `iamax`, algorithm-dependent saturation bounds for `nrm2`, and
storage rounding when a triangular solve writes a narrower output type.
Complex triangular division is not fully scaled for extreme divisors.

## Tests and measurements

Julia 1.13 or later is required. From the repository root:

```sh
julia --startup-file=no --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test(julia_args=["--check-bounds=yes"])'
```

Tests compare higher-precision references and one-thread BLAS, check layouts,
remainders, exceptional values, workspace bounds, allocation, and concurrent
callers. The benchmark harness measures generated workloads with calibration,
accuracy checks, and reproducible records against OpenBLAS and, on x86, MKL.
Benchmark scripts use `--project=bench` and document their options in their headers.

## Design documents

- [Implementation and measurement guide](doc/implementation_plan.md): contracts,
  current implementation, harness behavior, and proposed extensions.
- [Theory](doc/theory/theory.tex): arithmetic bounds, machine models, and kernel design.
- [Measurement evidence](doc/measurements/README.md): how to interpret recorded results.

Build the theory with `cd doc/theory && latexmk`; the PDF is written to
`doc/theory/build/theory.pdf`.
