# Packing thresholds of `gemm!` and the rank-k products, refitted

The times of the packed and the unpacked driver of the `BySize` algorithm
of the `default` and the `:avx512` profile over grids of shapes, the
entries of `InnerBLAS.GEMM_THRESHOLDS` selected from them, and the new
tables on a second measurement (`bench/fit_thresholds.jl`,
[harness](../README.md)).

## Scope and method

The host is a Xeon W-2145 (Skylake-SP, AVX-512, 8 cores) running Linux 6.8
and Julia 1.13.4, governor `performance`, turbo off, on an otherwise idle
machine, one process pinned with `taskset -c 7`. The source of the fits is
`2241f34`, and that of the checks the commit of this report, which changes
the tables only. Each case times `BySize` forced to its packed driver and
forced to its unpacked driver, with dense operands, `α = 0.7` and
`β = 0.5`, as the least of 9 alternating rounds of about 1 ms
(`--rounds=9 --shapes=600`). The dimensions are 8 to 512 with products of
at most `512^3`: 733 shapes for each of the forms of `gemm!` and 169 for
each rank-k form, of which the transposed one divides at the rows of a
small triangle into `rank_k_small` and `rank_k_transposed`.

The loss of a table entry in a case is the time of the driver that it
selects over that of the faster driver. Its mean is the geometric mean over
the cases of a family, and "worst packed" is the largest time of a packed
choice over the unpacked driver.

The fits read two repeats of each grid and take the least time of a case
(`--from`), with every third shape held out. An entry was selected where
the regret on the training shapes and on the held-out shapes fell clearly,
from the fit by the regret alone or with packed choices of at most 1.15 or
1.25 times the unpacked time (`--max-loss`); the other entries stay. The
check is a third run of the grid with the new tables. The files are in
`2026-11-22_gemm_thresholds_runs.tar.gz`: `fit/` holds the repeats and
the reports of the fits on the earlier tables, `check/` the third run and
its reports on the new ones, and `first/` a first run of every family and
of the stride thresholds on the earlier grid.

## Entries changed

The earlier entry with its loss in the two repeats of the fit, and the new
entry with its loss in the check, each over all shapes of the family:

| Profile | Element type | Family | Earlier entry | Mean loss | Worst packed | New entry | Mean loss | Worst packed |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `default` | Float32 | `a_rows` | `t(32, 12, 0, 0)` | 1.021 | 1.46 | `t(48, 12, 0, 0)` | 1.014 | 1.27 |
| `default` | Float32 | `both` | `t(192, 32, 0, 0)` | 1.055 | 1.26 | `t(48, 96, 0, 0)` | 1.039 | 1.13 |
| `default` | Float64 | `a_rows` | `t(32, 24, 0, 0)` | 1.010 | 1.35 | `t(48, 24, 0, 0)` | 1.008 | 1.25 |
| `default` | Float64 | `both` | `t(192, 32, 0, 0)` | 1.039 | 1.22 | `t(48, 64, 0, 0)` | 1.024 | 1.25 |
| `default` | Float64 | `rank_k` | `t(48, 0, 12, 884736)` | 1.013 | 1.29 | `t(0, 0, 24, 1404928)` | 1.004 | 1.17 |
| `default` | ComplexF32 | `a_columns` | `t(24, 24, 12, 13824)` | 1.022 | 1.07 | `t(24, 12, 0, 13824)` | 1.004 | 1.17 |
| `default` | ComplexF32 | `a_rows` | `t(32, 24, 12, 110592)` | 1.009 | 1.10 | `t(32, 24, 0, 64000)` | 1.003 | 1.15 |
| `default` | ComplexF32 | `both` | `t(32, 6, 0, 0)` | 1.065 | 2.12 | `t(96, 16, 0, 0)` | 1.011 | 1.18 |
| `default` | ComplexF64 | `a_columns` | `t(32, 24, 0, 64000)` | 1.017 | 1.17 | `t(48, 12, 0, 64000)` | 1.005 | 1.12 |
| `default` | ComplexF64 | `both` | `t(48, 6, 0, 0)` | 1.007 | 1.28 | `t(48, 12, 0, 32768)` | 1.004 | 1.13 |
| `default` | ComplexF64 | `rank_k` | `t(24, 0, 6, 0)` | 1.012 | 1.12 | `t(48, 0, 0, 175616)` | 1.001 | 1.00 |
| `default` | ComplexF64 | `rank_k_transposed` | `t(8, 0, 0, 0)` | 1.024 | 1.12 | `t(0, 0, 32, 4096000)` | 1.007 | 1.07 |
| `avx512` | Float32 | `a_columns` | `t(128, 6, 48, 7077888)` | 1.005 | 1.30 | `t(384, 0, 0, 32768000)` | 1.000 | 1.00 |
| `avx512` | Float32 | `both` | `t(192, 64, 0, 0)` | 1.064 | 1.26 | `t(96, 128, 0, 0)` | 1.055 | 1.20 |
| `avx512` | Float32 | `rank_k` | `t(192, 0, 24, 4096000)` | 1.004 | 1.15 | `t(256, 0, 48, 0)` | 1.000 | 1.02 |
| `avx512` | Float64 | `a_columns` | `t(96, 6, 24, 4096000)` | 1.007 | 1.34 | `t(384, 0, 48, 2515456)` | 1.002 | 1.04 |
| `avx512` | Float64 | `both` | `t(256, 32, 0, 0)` | 1.048 | 1.54 | `t(96, 96, 0, 0)` | 1.032 | 1.24 |
| `avx512` | Float64 | `rank_k` | `t(192, 0, 12, 2097152)` | 1.009 | 1.23 | `t(256, 0, 0, 15252992)` | 1.000 | 1.00 |
| `avx512` | ComplexF32 | `both` | `t(32, 32, 0, 0)` | 1.058 | 2.07 | `t(0, 64, 0, 0)` | 1.041 | 1.48 |
| `avx512` | ComplexF32 | `rank_k` | `t(64, 0, 0, 262144)` | 1.003 | 1.10 | `t(64, 0, 16, 373248)` | 1.000 | 1.02 |
| `avx512` | ComplexF32 | `rank_k_small` | `t(32, 0, 0, 0)` | 1.008 | 1.33 | `t(32, 0, 0, 32768)` | 1.000 | 1.00 |
| `avx512` | ComplexF64 | `a_columns` | `t(48, 6, 0, 884736)` | 1.009 | 1.28 | `t(128, 0, 0, 373248)` | 1.001 | 1.19 |
| `avx512` | ComplexF64 | `a_rows` | `t(24, 24, 4, 0)` | 1.021 | 1.55 | `t(48, 12, 0, 32768)` | 1.008 | 1.21 |
| `avx512` | ComplexF64 | `both` | `t(128, 16, 0, 0)` | 1.023 | 1.38 | `t(48, 32, 0, 0)` | 1.018 | 1.26 |
| `avx512` | ComplexF64 | `rank_k` | `t(128, 0, 8, 0)` | 1.007 | 1.19 | `t(128, 0, 24, 0)` | 1.000 | 1.03 |
| `avx512` | ComplexF64 | `rank_k_small` | `t(32, 0, 0, 0)` | 1.014 | 1.13 | `t(48, 0, 0, 0)` | 1.001 | 1.00 |

The largest changes are the products with both operands transposed, which
packed too early for ComplexF32 (to 2.1 times the unpacked time) and too
late for the real types, and the complex products with `op(A) = A`.
The `default` entries also serve the `:avx2` profile.

## Not changed

- The stride thresholds. Their candidates changed between the runs and lost
  on the held-out shapes (to 1.84 times for Float32 `nn`); the `:avx512`
  profile keeps none. The first run of this study (`first/`, at `2241f34`
  with the earlier grid to 256 and 7 rounds) fitted candidates for it that
  lower the regret on the training shapes of every form, with packed
  choices of up to 1.6 times the unpacked time on held-out shapes.
- `a_rows` of the `:avx512` profile for Float32, Float64 and ComplexF32:
  a packed choice takes up to 1.5, 1.7 and 2.1 times the unpacked time, and
  the entries that bound it raise the regret.
- `a_columns` of the real types in `default` (mean loss 1.005 to 1.007):
  the candidates differ between the runs.

## Limits

- One CPU, one package image per source, one caller, dense operands. The
  `default` table serves every machine and is fitted on this one.
- Batches of about 1 ms: a ratio within about 5% in one case is not
  resolved, and the families are judged by their sums.
- A threshold has four numbers, so that the mean loss left for the products
  with both operands transposed is 1.01 to 1.05.
- Shapes with a dimension above 512 are outside the grid: there an entry
  packs by its extension, from the rows, columns, inner dimension and work
  that it names.
