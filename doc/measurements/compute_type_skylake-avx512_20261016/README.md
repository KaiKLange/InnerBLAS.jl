# The compute type through the vectorized bodies

Step D6 of the [refactoring plan](../../refactor_plan.md), commits 6e830e7 to
18ec723 on the parent 63aae42, passes the compute element type that the
algorithm gives (`compute_type(alg, arrays...)`) from each kernel entry
through its vectorized body, in place of the register type that the body
derived from the element type of its arrays. For every default call the two
are the same type. The loads convert their lanes to the compute type and the
stores convert back when the types differ (`lanes` in `src/simd/loads.jl`),
the elements read one at a time are converted (`widen_to`), and
`storage_layout` classifies the storage of a strided array independently of
its arithmetic. One commit per family: `dot`; the elementwise level-1
kernels; `ger!`; `gemv!`; the column and dot forms of `trsv!` and `trmv!`;
`asum`, `iamax` and `nrm2`; the stores of the level-3 tiles; and a fix of
the type parameters of the `ger!` and `trsv!` group methods.

## Evidence

- Output hashes (step A3): identical to the baseline for all 96,378 cases
  at a36131c, the tree of the six kernel families. The two later commits,
  the tile stores and the parameter fix, have identical listings for every
  kernel and give identical outputs for `gemm!`, `syrk!`, `herk!` and
  `trsm!` on a seeded grid of 544 cases of four element types, four shapes
  with inner dimensions up to 300, every flag, both scalars of `β`, with
  and without a workspace (`level3_values.jl`, run in each tree). The
  reductions commit was compared the same way on 1,656 values of `asum`,
  `iamax` and `nrm2` (`reduction_values.jl`).
- Normalized listings (step A2): identical to the parent for every kernel
  and every BLAS type, except the signature comment of the four loop
  functions that gained a type argument (`vdot`, `vasum`, `viamax_search`,
  `vnrm2`: 96 comment lines in 48 files, with the same instructions). Each
  family was compared on its own tree before its commit.
- The full test suite with bounds checks at a36131c: 3,519,856 checks pass
  and 2 are broken as before; 14 failures were the method ambiguity and the
  unbound parameters of the `ger!` and `trsv!` group methods for empty
  tuples, and the assembly-count item rejecting a `Type` argument, fixed in
  18ec723, after which the Aqua, tooling, `ger!`, `trsv!`, `trmv!`,
  `Vectorized` and `SIMD` items pass (332,803 checks). The `gemm!`,
  `syrk!`, `herk!` and `trsm!` items on the tree of the tile stores:
  1,943,690 checks pass. The opt-in codegen items of the dot and the
  default kernels pass.
- New test items check the converting loads and stores and each body on
  Float16, ComplexF16 and Int8 storage with a Float32 or Float64 compute
  type against the same body on converted copies, or the Float32 arithmetic
  rounded once where a store ends the step.
- `bench/budget.jl` records of the parent (`budget_parent.toml`) and of
  this tree (`budget_step.toml`), one image partition, made one after the
  other on the idle machine (load average below 1): below.

## Budget

| Quantity | Parent | Step | Step / parent |
| --- | ---: | ---: | ---: |
| Package image, `.so` bytes | 130,345,440 | 130,211,128 | 0.9990 |
| Cache file, `.ji` bytes | 650,139 | 662,293 | 1.0187 |
| Precompilation, seconds | 165.4 | 163.2 | 0.9864 |
| Load, seconds (minimum of 3) | 0.2541 | 0.2572 | 1.0122 |
| First calls, sum of 160 cases, seconds | 160.8 | 160.8 | 1.0000 |
| Retained instances with package signatures | 36,471 | 36,656 | 1.0051 |
| Unique compressed inferred bytes | 98,030,275 | 97,935,733 | 0.9990 |

The median first-call ratio over the 160 cases is 0.992; single cases range
from 0.72 to 1.27, the spread of a first-call measurement on this host. The
185 further retained instances are the `lanes` and `widen_to` methods, the
converting loads and stores and the loop methods with their type argument.
The image is 0.10% smaller and the cache file 12 KB larger. The step adds no
compiled code to the default calls: every added method is the identity for
the compute type of the element type, which LLVM removes, as the listings
show.
