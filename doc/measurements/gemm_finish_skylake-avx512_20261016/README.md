# One output finish: tile and GEMV stores

Step C4 of the [refactoring plan](../../refactor_plan.md) replaces the
eighteen store sites that wrote `fma_axpy(α, acc, β == 0 ? -0.0 : scale(β, y))`
together with their loads, masks and stores, by one `finish` function with
loader types (`LayoutLoad`, `MaskedLoad`, `PointerLoad`, `ElementLoad`) in
`src/simd/arithmetic.jl`. `finish` decides on `β` before any load, calls the
loader only for a nonzero `β`, and selects the constant of a zero `β` per real
component, as section 3.2 of the implementation plan asks; the complex scalar
stores of the GEMM tile, of `gemv/dot.jl` and of `gemv/columns.jl` no longer
choose between a composite constant and a scaled load. The scalar kinds stay
resolved once per tile, and the generated column stores create no closure.

## Evidence

- Output hashes (step A3): identical to the parent for all 95,322 cases.
- Normalized listings (step A2): identical for every GEMM tile, every
  rank-k and TRSM kernel and the column form of `gemv!`; the transposed forms
  of `gemv!` differ in their group stores, where the per-component scalar
  finish lets LLVM pack the stores of the columns of a group (ComplexF32:
  36 scalar FMAs become 20 and 38 vector FMAs become 40, in 10 more lines);
  the main loops are unchanged.
- The opt-in codegen group: 347 of 347 checks pass, with the allowances of
  the baseline records.
- `image_stores.jl` of the 2026-10-15 record on the package images of
  revision 14256b6, which holds this tree and steps C5 to C7, at 1, 2 and 8
  partitions: 356 complex tile specializations, 1608 conditional moves, no
  address selection, as in the parent.
- Test items with bounds checks on the exact tree: the items of `gemm!`,
  `gemv!`, `syrk!`, `herk!`, `trsm!` and `ger!`, the `β == 0` items with NaN
  outputs, the guard-page, workspace and allocation items, the SIMD and lane
  items, the GC-frame and precompiled-kernel items and the specialization
  count of step A7: 101 items, 2,790,766 checks, all pass.
- Paired timings of the tile with `kc = 16` (`paired.jl`, `paired.toml`):
  below.
- `bench/budget.jl` records of the parent (`budget_parent.toml`) and of this
  tree (`budget_step.toml`), one image partition, made one after the other on
  the idle machine: below.

## Paired timings

`paired.jl` loads the parent tree (295ed68) and this tree as separate modules
in one process, with the default `neon` and `avx512` unpacked tiles of each
type and one tile of `R W × NR` with `k = 16`, and alternates the variants
over seven rounds of 10 ms; all 32 cases give bitwise equal outputs and no
warm allocation. The median over seven rounds of the candidate/parent ratio,
summarized over the scalar kinds and profiles of each type:

| Type | Median | Minimum | Maximum |
| --- | ---: | ---: | ---: |
| Float32 | 1.010 | 0.947 | 1.045 |
| Float64 | 1.017 | 1.011 | 1.052 |
| ComplexF32 | 1.000 | 0.942 | 1.018 |
| ComplexF64 | 1.000 | 0.953 | 1.067 |

Over all 32 cases the median is 1.001, the minimum 0.942 and the
maximum 1.067. The tile listings are identical, so these are the
noise of the measurement: a ratio away from 1 appears for one scalar kind
of one profile and not for the others. The machine was otherwise idle
(load average below 1).

## Budget

| Quantity | Parent | Step | Step / parent |
| --- | ---: | ---: | ---: |
| Package image, `.so` bytes | 128,777,992 | 129,469,904 | 1.0054 |
| Cache file, `.ji` bytes | 631,508 | 633,184 | 1.0027 |
| Precompilation, seconds | 164.6 | 163.0 | 0.990 |
| Load, seconds (minimum of 3) | 0.2554 | 0.2539 | 0.994 |
| First calls, sum of 160 cases, seconds | 159.8 | 160.0 | 1.001 |
| Retained instances with package signatures | 35,257 | 35,521 | 1.0075 |
| Unique compressed inferred bytes | 97,876,918 | 98,029,858 | 1.0016 |

The median first-call ratio over the 160 cases is 1.008, and 1.004 over the
36 `gemm!` and `gemv!` cases; single cases range from 0.80 to 1.71, which is
the spread of a first-call measurement on this host, not a cost of the step.
The 264 further retained instances are the loader types and the `finish`
methods and their callers' specializations. The image grows by 0.54%, within
the budget that invariant 5 of the plan allows for a change that removes a
duplicated statement of the arithmetic.
