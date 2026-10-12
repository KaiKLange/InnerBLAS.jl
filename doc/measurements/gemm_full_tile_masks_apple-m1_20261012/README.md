# Full GEMM tiles with column-limited stores on Apple M1

`measure.jl` compares the existing tile kernel with a run-time full row count
and with `nothing` for unmasked row loads. Both calls store only the final
column. The other output columns stay untouched, and their complete outputs
are checked bitwise before timing. `tiles.tsv` contains seven paired samples
per case, alternating which form runs first. Each sample uses Chairmarks for
0.05 seconds.

The kernel source is `8cdf97d`. The host is an Apple M1 MacBook Air with 8 GiB
of memory, Julia 1.13.0, one Julia thread, and low-power mode enabled on battery.
The package image has one `apple-m1` target. These are tile timings under those
conditions, not whole-product speedups.

Median unmasked time divided by masked time:

| Type | Depth 32 | Depth 200 | Depth 512 |
|---|---:|---:|---:|
| Float32 | 0.604 | 0.531 | 0.519 |
| Float64 | 0.745 | 0.713 | 0.708 |
| ComplexF32 | 0.714 | 0.683 | 0.688 |
| ComplexF64 | 0.851 | 0.848 | 0.847 |

## Complete products and image size

`products.jl` measures complete unpacked GEMM calls at depth 200, with 511 and
512 rows and 7, 12, 13 and 31 columns. Each case has five 0.05-second samples
and records its explicit `Unpacked` parameters.
The `_ac.tsv` files compare both drivers on AC power with low-power mode off.
The battery baseline is retained separately and is excluded from this comparison
because its unchanged controls differ substantially from the AC runs.

Median unmasked time divided by masked time for `A*B`; ranges cover both row counts:

| Type | 7 columns | 13 columns | 31 columns |
|---|---:|---:|---:|
| Float32 | 0.687–0.699 | 0.766–0.776 | 0.866–0.873 |
| Float64 | 0.830–0.833 | 0.879–0.882 | 0.936–0.938 |
| ComplexF32 | 0.827–0.830 | 0.877–0.879 | 0.934–0.936 |
| ComplexF64 | 0.914–0.918 | 0.941–0.944 | 0.969 |

Twelve-column products use two full column tiles and provide an unchanged
control: their ratios range from 0.999 to 1.001. The transposed-A controls,
whose full row tiles already use unmasked loads, range from 0.986 to 1.014.

The unmasked driver passes `nothing` as the final argument of
`gemm_tile_lanes!` inside the full-row loop of `gemm_rows_last!`. True row
edges keep their row count and masks; column-limited stores are unchanged.
To reproduce the masked variant, use the kernel at `8cdf97d`, where that
argument is `whole_rows(a, R * W)`.

The single-target `apple-m1` package-image library grows from 120,949,872 to
121,283,808 bytes (0.28%). This file contains inferred IR as well as native
code. The `.ji` files are 603,010 and 602,866 bytes. The two image metadata
files record these values. There is no x86 timing claim.

Run either script from the repository root with `julia --project=bench`.
