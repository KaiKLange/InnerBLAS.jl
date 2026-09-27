# InnerBLAS

[![Build Status](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)

InnerBLAS is a pure-Julia package of dense linear-algebra kernels meant to be
called from inside threaded code. Every kernel:

- runs on the calling thread only;
- allocates nothing for element types whose arithmetic does not allocate,
  which the test suite checks with AllocCheck;
- takes any workspace from the caller, with a function that states the size;
- reads and writes no global state.

Nested threading can oversubscribe the cores, and process-wide BLAS thread
settings are shared by all callers. InnerBLAS leaves parallelism to the
calling code: each kernel runs on one thread with caller-owned storage.

## Status

The package provides `dot`, `dotc`, `dotu`, `axpy!`, `axpby!`, `asum`, `iamax`,
`nrm2`, `copy!`, `swap!`, `fill!`, `scal!` and `gemv!`, implemented by
reference kernels: plain loops with a fixed evaluation order and explicit
`fma`, tested in higher precision against their stated error bounds and against
`LinearAlgebra.BLAS`. For the four BLAS element types, the level 1 kernels
other than `nrm2` run optimized SIMD kernels built on SIMD.jl; the other
kernels follow. The benchmark harness in `bench/` calibrates the machine,
measures the kernels and OpenBLAS with one or several concurrent callers,
checks every result in higher precision, and writes records; see the
implementation plan for its use.

Element types such as `BigFloat` are supported, but their arithmetic
allocates, so the allocation-free contract covers only element types whose
arithmetic does not allocate. A kernel computes in the promotion of its array
element types, and converts the scalars `α` and `β` at entry: a real scalar to
the real type of that element type and a complex scalar to the element type.

Implementation proceeds from BLAS level 1 and level 2 kernels to an unpacked
register-tiled matrix product, packed and blocked level 3 kernels with
caller-owned workspace, and blocked factorizations.

The package image contains the kernels compiled for `Float32`, `Float64`,
`ComplexF32` and `ComplexF64` on `Vector` and `Matrix` arguments, so their
first calls do not compile. Set the PrecompileTools preference
`precompile_workload = false` to skip this during development.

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

The PDF is written to `doc/theory/build/theory.pdf`. The planned benchmarks
use generated inputs and record their dimensions and seeds for reproducibility.
