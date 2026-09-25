# InnerBLAS

[![Build Status](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/KaiKLange/InnerBLAS.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/invenia/BlueStyle)

InnerBLAS is a pure-Julia package of dense linear-algebra kernels meant to be
called from inside threaded code. Every kernel:

- runs on the calling thread only;
- allocates nothing, which the test suite checks with AllocCheck;
- takes any workspace from the caller, with a function that states the size;
- reads and writes no global state.

A multithreaded BLAS sets its thread count for the whole process, so a
threaded program that calls it from many tasks must either oversubscribe the
cores or change a setting that every other caller shares. InnerBLAS avoids the
question: the caller owns the parallelism, and each kernel is one thread's
worth of work.

## Status

The package has no kernels yet. The planned order is the BLAS level 1 and
level 2 kernels, then an unpacked register-tiled matrix product, then packed
and blocked level 3 kernels with caller-owned workspace, then blocked
factorizations.

## Requirements

InnerBLAS requires Julia 1.11 or later. From the repository root:

```julia
using Pkg
Pkg.instantiate()
Pkg.test()
```
