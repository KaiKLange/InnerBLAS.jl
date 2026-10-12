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

The masked full tile shares a compiled method with row edges. An unmasked full
tile needs an additional specialization. Whole-product timings and package-image
size are needed to assess that tradeoff. `masked_image.toml` records the package
image sizes. `products.jl` measures complete unpacked
GEMM calls, including aligned-column controls and row/column remainders;
`masked_products.tsv` contains five samples for each of 64 cases.

Run either script from the repository root with `julia --project=bench`.
