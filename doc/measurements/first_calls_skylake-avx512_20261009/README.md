# Compile costs of the narrow tiles and row edges, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-09. `before.tsv` ran at eff4a3d and `after.tsv` at 78c7ca7.
Between them, `gemm!` takes tiles of every width below `NR` for `n < NR`
(afa1260), `syrk!` and `herk!` take tiles on small triangles (2ddf90d), the
left `trsm!` takes the columns after its groups by the tile of their width
(fbe67a8), and the rows after the tiles of `R` vectors take one tile of as
many vectors as they need (78c7ca7). Each adds compiled tiles. Julia 1.13.0
on an Intel Xeon W-2145 (Skylake-SP, AVX-512), pinned to core 2 with
`taskset` on an otherwise idle machine, turbo off.

## Method

`first_calls.jl` precompiles InnerBLAS in one partition into a temporary
depot, then times, each in a fresh process, the load and the first and
second call of `gemm!`, `syrk!` (real) or `herk!` (complex) and `trsm!` on
each side with the algorithms of `gemm_profile(T, :avx512)` and
`gemm_profile(T, :neon)`, on 64 × 64 operands with a workspace. From the
root of a clone at each commit:

```sh
taskset -c 2 julia doc/measurements/first_calls_skylake-avx512_20261009/first_calls.jl > after.tsv
```

## Findings

| quantity | eff4a3d | 78c7ca7 | ratio |
|---|---|---|---|
| precompile | 107 s | 151 s | 1.41 |
| package image | 91.9 MB | 126.1 MB | 1.37 |
| load | 222 ms | 244 ms | 1.10 |

The first call with the algorithms of a profile compiles them, since the
package image holds the default algorithms only (implementation plan,
section 3.10). In seconds, before and after:

| type | `:avx512` `gemm!` | `syrk!`/`herk!` | `trsm!` | `:neon` `gemm!` | `syrk!`/`herk!` | `trsm!` |
|---|---|---|---|---|---|---|
| Float32 | 3.6 → 13.9 | 2.2 → 5.0 | 24.5 → 62.3 | | | 0.74 → 0.74 |
| Float64 | 3.0 → 11.6 | 1.9 → 4.6 | 8.7 → 20.8 | | | 0.82 → 0.86 |
| ComplexF32 | 9.3 → 25.8 | 2.8 → 6.1 | 37.3 → 86.3 | 7.4 → 11.2 | 2.6 → 3.0 | 4.9 → 6.2 |
| ComplexF64 | 8.1 → 22.0 | 2.6 → 5.6 | 12.2 → 26.1 | 6.4 → 9.2 | 2.3 → 2.7 | 3.1 → 3.5 |

The first call of `trsm!` compiles the algorithms of both sides, so the
left and the right side took the same time; the table gives the left. The
real algorithms of `:neon` other than those of `trsm!` are those of the
default, which are in the package image: their first calls took 12 ms. Over
the 32 calls, the first calls took 2.26 times as long, 2.45 with `:avx512`
(198 s → 485 s) and 1.30 with `:neon` (38 s → 49 s). The second calls took
28 to 93 μs at both commits.

The growth follows the number of compiled tiles. `specializations.jl`
counts the specializations of the tiles that a process holds after one call
of `trsm!` with the algorithm of `:avx512` in Float32, including those of
the default algorithms in the package image:

| tile | eff4a3d | 78c7ca7 |
|---|---|---|
| `gemm_tile!` | 97 | 209 |
| `gemm_tile_edge!` | 44 | 132 |
| `gemm_tile_lanes!` | 28 | 94 |
| `gemm_tile_store!` | 282 | 618 |
| `trsm_tile_left!` | 45 | 90 |
| `trsm_tile_right!` | 14 | 14 |

The tiles of the profile have more columns and vectors than the default:
the left tile of `trsm!` has 16 columns for a real type, whose last group
takes one of 15 widths where it took groups of 8, 4, 2 and 1 columns,
and the tile of the update has `R` of 2 to 4 vectors, each of whose numbers
of vectors at the row edge is a tile of its own, masked and unmasked.
