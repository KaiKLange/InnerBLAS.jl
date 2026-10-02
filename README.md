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
  the size (`gemv!` can use one for large matrices);
- reads and writes no global state.

Nested threading can oversubscribe the cores, and process-wide BLAS thread
settings are shared by all callers. InnerBLAS leaves parallelism to the
calling code: each kernel runs on one thread with caller-owned storage.

## Status

The package provides `dot`, `dotc`, `dotu`, `axpy!`, `axpby!`, `asum`, `iamax`,
`nrm2`, `copy!`, `swap!`, `fill!`, `scal!`, `rot!`, `rotg`, `gemv!`, `ger!`,
`geru!` and `gerc!`. Each has
a reference implementation with a fixed evaluation order. Tests compare
results with higher-precision references using stated error bounds, and with
`LinearAlgebra.BLAS`. The level 1 kernels other than the scalar `rotg`, and
the level 2 kernels, also have SIMD.jl implementations, used by default when
all arrays have the same element type among `Float32`, `Float64`, `ComplexF32`
and `ComplexF64`.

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

Implementation proceeds from BLAS level 1 and level 2 kernels to an unpacked
register-tiled matrix product, packed and blocked level 3 kernels with
caller-owned workspace, and blocked factorizations.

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

## Requirements

InnerBLAS requires Julia 1.12 or later. From the repository root:

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test()'
```

## Design documents

- [Implementation plan](doc/implementation_plan.md): implementation stages,
  generated benchmark workloads, measurement records and test requirements.
- [Theory](doc/theory/theory.tex): operations, error bounds, machine models
  and kernel design, with exercises and references.

Build the theory document from the repository root with:

```sh
cd doc/theory
latexmk
```

The PDF is written to `doc/theory/build/theory.pdf`.
