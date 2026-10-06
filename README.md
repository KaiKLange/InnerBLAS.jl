# InnerBLAS

[![Build Status](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)

InnerBLAS is a pure-Julia package of dense linear-algebra kernels for threaded
code. Every kernel:

- runs on the calling thread only;
- allocates nothing for element types whose arithmetic does not allocate,
  which the test suite checks with AllocCheck;
- takes any workspace it needs from the caller, with a function that states
  the size (`gemv!` can use one for large matrices, and the packed `gemm!`
  needs one);
- reads and writes no global state.

Nested threading can oversubscribe the cores, and process-wide BLAS thread
settings are shared by all callers. InnerBLAS leaves parallelism to the
calling code: each kernel runs on one thread with caller-owned storage.

## Status

The package provides `dot`, `dotc`, `dotu`, `axpy!`, `axpby!`, `asum`, `iamax`,
`nrm2`, `copy!`, `swap!`, `fill!`, `scal!`, `rot!`, `rotg`, `gemv!`, `ger!`,
`geru!`, `gerc!`, `trsv!`, `trmv!`, `gemm!`, `syrk!`, `herk!` and `trsm!`.
Each has
a reference implementation with a fixed evaluation order. Tests compare
results with higher-precision references using stated error bounds, and with
`LinearAlgebra.BLAS`. The level 1 kernels other than the scalar `rotg`, the
level 2 kernels and `gemm!` also have SIMD.jl implementations, used by default
when all arrays have the same element type among `Float32`, `Float64`,
`ComplexF32` and `ComplexF64`. For `gemm!` these are register tiles applied
directly to the operands, for real and complex types, with the results of the
reference kernel. `syrk!` and `herk!` apply the tiles and drivers of `gemm!`
to one triangle of the output, with the bits of `gemm!` there. `trsm!`
solves tiles of the output with the register tiles of `gemm!`, and large
problems in blocks with packed operands, with the bits of its reference
kernel.

The benchmark harness in `bench/` calibrates the machine, measures InnerBLAS
against OpenBLAS, and on x86 against MKL, with one or several concurrent
callers, checks results in higher precision, and writes measurement records.
Its inputs are generated from recorded dimensions and seeds. The top of each
script in `bench/` states its usage, and the implementation plan describes the
measurements.

Element types such as `BigFloat` are supported, but their arithmetic
allocates, so the allocation-free contract covers only element types whose
arithmetic does not allocate. Arithmetic kernels compute in the promotion of
their array element types. They convert `α` and `β` at entry: real scalars to
the real component type, and complex scalars to the compute type. A complex
scalar for real data must have a zero imaginary part. Arrays must have
concrete element types; `Vector{Number}` or `Vector{Union{Float32,Float64}}`
raises an `ArgumentError`.

The other level 3 operations and factorizations are not part of the current
API. Their proposed algorithms,
workspace contracts and measurement criteria are described in the
implementation plan.

The package image precompiles common calls on `Vector` and `Matrix` arguments
for the four BLAS element types. Other argument types or algorithm parameters
may compile on first use. Set the PrecompileTools preference
`precompile_workload = false` to skip this during development.

## Usage

Kernel names are qualified to avoid clashes with `LinearAlgebra` and `Base`:

```julia
using InnerBLAS

x = [1.0, 2.0]
y = [3.0, 4.0]
InnerBLAS.dot(x, y)                    # 11.0
InnerBLAS.axpy!(2.0, x, y)             # y = [5.0, 8.0]

A = [1.0 2.0; 3.0 4.0]
fill!(y, NaN)
InnerBLAS.gemv!('N', 1.0, A, x, 0.0, y) # y = [5.0, 11.0]
```

The zero `β` in `gemv!` overwrites `y` without reading it. Pass an algorithm as
the final argument to choose its evaluation order explicitly, for example
`InnerBLAS.dot(x, y, InnerBLAS.Reference())`.

In `gemv!`, `op(A)` means `A`, its transpose, or its conjugate transpose,
selected by `'N'`, `'T'`, or `'C'`. The call forms `α*op(A)*x + β*y` and writes
the result into `y`. Kernels with both `α` and `β` use this overwrite
convention. Inputs and outputs must not alias unless a kernel's docstring
explicitly permits it.

`Reference()` uses plain loops with a fixed order. `Vectorized{W,U}()` uses
vectors of `W` elements and processes `U` vectors in each main-loop step;
for a reduction, `U` is also its accumulator count. Different values of
`W` or `U` can change the last bits of a reduction. `Streaming{W,U}(min_bytes)`
uses the same arithmetic as `Vectorized` but selects a memory access path
according to the size threshold. `Nrm2Sequential{W,U}()` computes `nrm2`
with the same accumulators and arithmetic as `Vectorized{W,U}()`, loading and
updating one vector of a medium group at a time. A caller can pass it when a
measurement favors that schedule. `Unpacked{W,R,NR,KU}()` computes `gemm!`
in register tiles of `R` vectors of `W` elements by `NR` columns, with `KU`
steps of the inner loop at a time; every tile gives the results of
`Reference()`, so a caller can pass a tile measured on its machine.
`Packed{W,R,NR,KU}(mc, kc, nc)` copies the operands into blocks in a
workspace that the caller passes (`gemm_workspace_size`) for large matrices;
its results depend on `kc`, the number of inner steps it adds to `C` at a
time. The default algorithm of `gemm!`, `BySize`, packs the large products
of a call that passes a workspace, and computes the others unpacked on the
same blocks of 256 inner steps, so a call gives the same results with and
without a workspace:

```julia
ws = zeros(UInt8, InnerBLAS.gemm_workspace_size(Float64, m, n, k))
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, ws)   # packs when m, n, k are large
```

The default algorithm depends on element types, never on the host CPU.

The default tile of `gemm!` fits the 16 vector registers of AVX2. With
AVX-512 code it reaches about two thirds of the speed of a larger tile for
real types, and half for complex ones. A
profile gives tuned algorithms of `gemm!`, which the caller selects once and
passes to each call:

```julia
p = InnerBLAS.gemm_profile(Float64, :avx512)          # from the table of tiles
p, seconds = InnerBLAS.measure_gemm_profile(Float64)  # or timed on this host
InnerBLAS.gemm!('N', 'N', 1.0, A, A, 0.0, C, p.unpacked)
ws = zeros(UInt8, InnerBLAS.gemm_workspace_size(Float64, 2, 2, 2, p.packed))
InnerBLAS.gemm!('N', 'N', 1.0, A, A, 0.0, C, ws, p.packed)
InnerBLAS.gemm!('N', 'N', 1.0, A, A, 0.0, C, ws, p.bysize) # packs when large
```

Every profile gives the same results on every machine: the tile changes only
the speed, and the packed algorithm of every profile has the same `kc`. The
register file names the code that runs, which can be narrower than the host
supports; `measure_gemm_profile` times that code instead.

`tuned_profile(T)` measures the profile once per process, on its first call,
and returns it again on every later call from any thread. `Tuned()` stands
for its algorithm in the calls of `gemm!`, `syrk!`, `herk!` and `trsm!`, with
the results of the default call:

```julia
InnerBLAS.gemm!('N', 'N', 1.0, A, B, 0.0, C, InnerBLAS.Tuned())
alg = InnerBLAS.tuned_profile(Float64).bysize   # once, for a loop of calls
InnerBLAS.trsm!('L', 'L', 'N', 'N', 1.0, L, X, alg)
```

A call with `Tuned()` finds the algorithm at run time, which added 80 ns and
160 bytes of allocation per call on a Xeon W-2145; a call with the algorithm
fetched once adds nothing to the call. The first use in a process takes about
a second to measure and a few seconds to compile the kernels for the measured
tile; loading the package measures nothing. Each process measures the code
that it runs, so the processes of a cluster of different machines choose
their own tiles, with the same results. To take these costs at startup, call
`tuned_profile` and the kernels once there, in each process. Calls without
these arguments run the default algorithms, unchanged.

## Requirements

InnerBLAS requires Julia 1.13 or later. From the repository root:

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test()'
```

## Design documents

- [Implementation plan](doc/implementation_plan.md): current kernel contracts,
  generated benchmark workloads, measurement records, test requirements and
  proposed matrix kernels.
- [Theory](doc/theory/theory.tex): operations, error bounds, machine models
  and kernel design, with exercises and references.

Build the theory document from the repository root with:

```sh
cd doc/theory
latexmk
```

The PDF is written to `doc/theory/build/theory.pdf`.
