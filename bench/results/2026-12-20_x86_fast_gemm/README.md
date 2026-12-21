# Fast GEMM rules for x86-64 on a Xeon W-2145

The [record of the AArch64 choices on this machine](../2026-12-20_xeon_projection/README.md)
found that two of them gain on x86-64. This record measures the two rules
that follow from it, with the full package image:

- a product with one inner step streams the output columns, for all four
  BLAS types, with 64-byte vectors and four columns of a real output per
  pass (`gemm_streams`, `gemm_stream_shape`);
- the last one to five columns of the six-column packed schedule run a tile
  of that width (`gemm_packed_edge!`), in every packed product.

Results:

- With one inner step, the Fast call took 0.56, 0.55, 0.33 and 0.33 of the
  time of the default schedule for `Float64`, `Float32`, `ComplexF64` and
  `ComplexF32` (geometric means over the cases above the thresholds; single
  cases 0.18 to 1.01). None of 316 cases was slower by more than 2%. With
  two callers the means were 0.61, 0.58, 0.34 and 0.33, and none of 100
  cases was slower. With AVX2 code they were 0.59, 0.57, 0.56 and 0.52, and
  one of 316 was slower, `Float64` with 65,536 rows and 2 columns (1.09).
- The exact edge tile took 0.86 of the time of the padded tile (0.45 to
  1.00 over 480 products) with one caller, 0.86 (0.39 to 1.08) with two and
  0.73 (0.05 to 0.99) with AVX2 code. Both give the bits of the packed
  default.
- The public calls of the [December 19 study](../2026-12-19_m1_projection/study.jl)
  took 0.41 of their earlier time with one inner step, 0.89 with a partial
  last tile and more steps, and 0.97 where neither rule applies. The
  complete Cholesky projections took 0.87 (0.81 to 0.90).
- The library grew by 4,170,368 bytes (0.6%).
- Fast remains slower than the call without an algorithm for products with
  more than one inner step: the plain call, which can use the wide tile it
  times once per process, took 0.66 of the Fast time for thin outputs of
  tall products and 0.62 for square products. This is the documented
  contract of an explicit algorithm and the largest open choice for Fast on
  this machine.

## Trees and method

Four trees were built with the full precompile workload, one build each, in
private depots:

| Tree | Source | CPU target |
|:--|:--|:--|
| `new` | `b423f08d`, before the rules | native (`skylake-avx512`) |
| `fast` | the commit that adds the rules and this record | native |
| `new_hsw` | `b423f08d` | `haswell` |
| `fast_hsw` | the commit that adds the rules and this record | `haswell` |

### Builds

| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |
|:--|--:|--:|--:|
| new | 16:50 | 9.60 | 662,959,536 |
| fast | 16:55 | 9.66 | 667,129,904 |
| new_hsw | 18:03 | 9.68 | 673,592,336 |
| fast_hsw | 17:29 | 9.78 | 677,696,064 |

Two to four builds ran at the same time, so the build times are upper
limits and do not compare the trees. The `haswell` trees give AVX2 code on
this CPU: the processes ran with `-C haswell` against images of that target
in depots that share only the package sources with the user's depot,
because a process accepts an image of another target for the same source.
The logs name the image and its target.

Every timing process checked each method numerically and for allocations,
ran four warmup rounds and measured 11 rounds in a new random method order
per round. A process had two threads on two physical cores
(`taskset -c 2,3`), no address randomization and one thread in the library.
Two callers time the slower completion of each round. Small products
repeat inside a round until about 30,000 to 200,000 element products have
run. A ratio within one process is the median of the 11 paired ratios, and
a range with a mean is the geometric mean over the cases with the least and
the largest case. The default test suite ran on the other cores during the
session; the repeats of one method inside a process show the resulting
noise for each table.

## One inner step

`stream.jl` compares, in one process, the default schedule (the explicit
default algorithm with a workspace), the Fast call, the plain call,
OpenBLAS and the stream kernel with other shapes. A is `m × 1`, B is the
conjugated `n × 1` column, the scalars are -1 and 1, and the columns of
products with at least 1,024 rows and 16 columns also run with three rows of
padding. The stream gives the bits of the reference kernel in every case.

Fast over the default schedule, AVX-512 code, one caller (428 cases; a
repeat of the default stayed within 0.963 to 1.025):

| Rows | Float64 | Float32 | ComplexF64 | ComplexF32 |
|--:|--:|--:|--:|--:|
| 8 | 1.07 (0.99–1.13) | 1.02 (0.95–1.11) | 1.08 (1.05–1.12) | 1.08 (1.05–1.14) |
| 15 | 1.07 (1.03–1.15) | 1.02 (0.95–1.10) | 1.09 (1.00–1.17) | 1.06 (1.02–1.09) |
| 16 | 0.63 (0.54–0.68) | 1.09 (1.00–1.17) | 0.41 (0.33–0.59) | 1.09 (1.04–1.16) |
| 24 | 0.58 (0.51–0.72) | 1.02 (0.95–1.08) | 0.35 (0.28–0.55) | 1.07 (1.03–1.13) |
| 32 | 0.53 (0.49–0.59) | 1.10 (1.05–1.20) | 0.33 (0.27–0.51) | 0.42 (0.33–0.58) |
| 48 | 0.50 (0.46–0.61) | 1.07 (0.93–1.21) | 0.32 (0.26–0.46) | 0.36 (0.28–0.55) |
| 64 | 0.47 (0.42–0.54) | 0.56 (0.50–0.62) | 0.30 (0.26–0.44) | 0.33 (0.26–0.53) |
| 100 | 0.45 (0.39–0.53) | 0.49 (0.44–0.57) | 0.29 (0.24–0.40) | 0.31 (0.27–0.43) |
| 256 | 0.41 (0.33–0.59) | 0.43 (0.37–0.54) | 0.26 (0.20–0.34) | 0.27 (0.21–0.36) |
| 1,000 | 0.48 (0.28–0.72) | 0.46 (0.26–0.61) | 0.26 (0.19–0.34) | 0.24 (0.19–0.31) |
| 4,096 | 0.63 (0.40–1.01) | 0.53 (0.27–0.83) | 0.27 (0.18–0.33) | 0.27 (0.19–0.34) |
| 16,384 | 0.69 (0.39–0.90) | 0.62 (0.41–0.84) | 0.34 (0.29–0.46) | 0.31 (0.22–0.36) |
| 65,536 | 0.83 (0.64–0.99) | 0.76 (0.36–0.92) | 0.52 (0.39–0.82) | 0.49 (0.38–0.76) |

The stream starts at 16 rows for `Float64` and `ComplexF64`, 32 for
`ComplexF32` and 64 for `Float32`. Below these counts the Fast call takes
the default schedule, and its 2% to 10% over the explicit default algorithm
is the cost of the Fast entry, which the tree before the rules has too.
Across the trees the Fast call below the thresholds took 1.01 to 1.04 of
its earlier time by type, and the explicit default, which runs the same
source in both trees for these sizes, 1.02 to 1.07, with single cases
between 0.97 and 1.22 (`small_new`, `small_fast`; 4 to 15 rows, calls of
40 to 1,100 ns).

Over the cases above the thresholds:

| Code, callers | Type | Fast / default | Plain call / default | OpenBLAS / default | Fast slower by more than 2% |
|:--|:--|--:|--:|--:|--:|
| AVX-512, one | Float64 | 0.56 (0.28–1.01) | 0.66 (0.32–1.04) | 0.75 (0.48–1.44) | 0 of 91 |
| | Float32 | 0.55 (0.26–0.92) | 0.64 (0.33–1.11) | 0.79 (0.44–1.79) | 0 of 59 |
| | ComplexF64 | 0.33 (0.18–0.82) | 0.34 (0.18–0.83) | 0.46 (0.19–1.48) | 0 of 91 |
| | ComplexF32 | 0.33 (0.19–0.76) | 0.35 (0.19–0.76) | 0.48 (0.19–1.50) | 0 of 75 |
| AVX-512, two | Float64 | 0.61 (0.34–0.94) | 0.68 (0.39–1.12) | 0.77 (0.49–1.22) | 0 of 27 |
| | Float32 | 0.58 (0.31–0.91) | 0.65 (0.37–1.00) | 0.80 (0.51–1.84) | 0 of 23 |
| | ComplexF64 | 0.34 (0.19–0.74) | 0.35 (0.19–0.74) | 0.48 (0.22–1.43) | 0 of 27 |
| | ComplexF32 | 0.33 (0.22–0.62) | 0.34 (0.24–0.69) | 0.49 (0.24–1.41) | 0 of 23 |
| AVX2, one | Float64 | 0.59 (0.38–1.09) | 0.61 (0.39–1.09) | 0.66 (0.31–1.34) | 1 of 91 |
| | Float32 | 0.57 (0.38–0.81) | 0.58 (0.39–0.82) | 0.72 (0.41–1.67) | 0 of 59 |
| | ComplexF64 | 0.56 (0.35–0.77) | 0.55 (0.35–0.78) | 0.45 (0.18–1.43) | 0 of 91 |
| | ComplexF32 | 0.52 (0.35–0.75) | 0.52 (0.35–0.73) | 0.47 (0.16–1.51) | 0 of 75 |

The plain call takes the same stream; its small excess is the entry cost of
the call without an algorithm at the smallest sizes. The slower case is
`Float64` with 65,536 rows and 2 columns with AVX2 code, 1.09; one column
per pass took 1.52 there.

## Exact edges

`edges.jl` runs the packed schedule of a product with the padded six-column
tile and with a tile of the exact width for its last columns, on 24 to
32,768 rows, 3 to 35 columns and 4, 32 and 128 inner steps (480 products per
process, on the tree `new`, whose packed call pads). The exact form runs
the row driver that `gemm_packed_edge!` calls. Both give the bits of the
packed default algorithm. Exact over padded by the columns of the last
tile:

| Code, callers | Type | 1 column | 2 columns | 3 columns | 4 columns | 5 columns |
|:--|:--|--:|--:|--:|--:|--:|
| AVX-512, one | Float64 | 0.86 (0.71–0.96) | 0.88 (0.73–0.97) | 0.83 (0.53–0.97) | 0.92 (0.83–0.98) | 0.95 (0.82–0.99) |
| | Float32 | 0.86 (0.72–0.97) | 0.87 (0.68–0.97) | 0.81 (0.49–0.97) | 0.90 (0.78–0.98) | 0.94 (0.81–1.00) |
| | ComplexF64 | 0.82 (0.74–0.90) | 0.81 (0.69–0.91) | 0.77 (0.51–0.94) | 0.91 (0.85–0.95) | 0.95 (0.90–0.99) |
| | ComplexF32 | 0.80 (0.67–0.89) | 0.79 (0.65–0.90) | 0.74 (0.45–0.91) | 0.89 (0.81–0.95) | 0.94 (0.84–0.99) |
| AVX-512, two | Float64 | 0.88 (0.74–0.98) | 0.86 (0.39–0.97) | 0.84 (0.53–0.99) | 0.93 (0.84–0.99) | 0.95 (0.86–1.00) |
| | Float32 | 0.85 (0.72–0.97) | 0.85 (0.49–0.98) | 0.80 (0.47–0.98) | 0.90 (0.67–0.99) | 0.93 (0.80–1.00) |
| | ComplexF64 | 0.83 (0.69–0.91) | 0.83 (0.69–0.92) | 0.78 (0.52–0.94) | 0.91 (0.78–0.96) | 0.99 (0.93–1.08) |
| | ComplexF32 | 0.81 (0.72–0.89) | 0.79 (0.55–0.91) | 0.75 (0.47–0.92) | 0.90 (0.83–0.95) | 0.95 (0.87–0.99) |
| AVX2, one | Float64 | 0.55 (0.05–0.91) | 0.59 (0.05–0.92) | 0.57 (0.08–0.92) | 0.76 (0.49–0.94) | 0.86 (0.65–0.99) |
| | Float32 | 0.70 (0.51–0.90) | 0.71 (0.43–0.92) | 0.64 (0.25–0.92) | 0.78 (0.57–0.94) | 0.83 (0.57–0.97) |
| | ComplexF64 | 0.78 (0.66–0.90) | 0.72 (0.15–0.89) | 0.70 (0.38–0.92) | 0.86 (0.76–0.94) | 0.91 (0.71–0.98) |
| | ComplexF32 | 0.76 (0.63–0.89) | 0.74 (0.54–0.90) | 0.67 (0.34–0.90) | 0.84 (0.71–0.93) | 0.90 (0.73–0.98) |

A repeat of the padded tile stayed within 0.97 to 1.03 in the three
processes. With one caller no exact tile was slower by more than 2%. With
two callers five `ComplexF64` products with 4 inner steps and at most 509
rows were, up to 1.08. The gain falls with the inner steps, since the
edge is one tile of the product: 0.77 at 4 steps, 0.88 at 32 and 0.93 at
128 with AVX-512 code, and 0.58, 0.78 and 0.87 with AVX2 code. The AVX2
minima are `Float64` products with 4 inner steps (509 × 8: 54.0 µs padded,
2.9 µs exact).

On the tree `fast` the public packed call, which runs the exact tiles,
took 0.85 to 0.90 of the padded schedule by type (`edges1_fast`); on `new`
it took 1.02 to 1.07.

## Public calls across the trees

The December 19 study ran unchanged on `new` and `fast`, twice per tree in
both orders with different inputs, and once per `haswell` tree. A tree's
time is the geometric mean of its process medians.

| Cases | Count | fast / new, AVX-512 | Slower by more than 5% | fast / new, AVX2 | Slower by more than 5% |
|:--|--:|--:|--:|--:|--:|
| One inner step | 40 | 0.41 (0.19–0.86) | 0 | 0.38 (0.09–0.80) | 0 |
| Partial last tile, more steps | 168 | 0.89 (0.64–1.28) | 9 | 0.83 (0.41–1.23) | 5 |
| Neither rule | 32 | 0.97 (0.87–1.07) | 1 | 1.01 (0.93–1.09) | 3 |
| Complete projections | 8 | 0.87 (0.81–0.90) | 0 | 0.80 (0.56–0.89) | 0 |
| Mirror, pullback, triple, weighted | 32 | 0.86 to 0.89 by group | 0 | 0.81 to 0.90 by group | 0 |

The products that neither rule touches run the same source in both trees.
They took 0.93 and 0.94 for the real types and 1.01 and 1.00 for the complex
types with AVX-512 code, and 0.98 to 1.03 with AVX2 code: one build per
tree does not resolve differences of this size, as in the earlier record.

Ten AVX-512 cases were slower by more than 5%, all with 4,096 rows, 32
inner steps and one caller. In nine of them, with 4 and 8 columns, Fast
runs the unpacked driver, whose source did not change. Its explicit call
moved by the same factor between the trees (1.06 to 1.28), and its time
differed by 1.05 to 1.42 between the two processes of one tree, which use
different inputs and operand addresses. The tenth is a full-tile
`ComplexF64` product of 12 columns (1.07; the two processes of one tree
differ by 1.09). In the seven complex cases of the nine the packed driver
with exact edges is faster than the unpacked driver that Fast selects, at
0.66 to 0.94 of its time (402 against 612 µs for `ComplexF64` with 8
columns).

The focused products of the study, one caller:

| Type | Rows | Inner steps | new (µs) | fast (µs) | OpenBLAS (µs) | fast / new |
|:--|--:|--:|--:|--:|--:|--:|
| ComplexF32 | 4,096 | 1 | 83.2 | 16.7 | 21.6 | 0.20 |
| ComplexF32 | 4,096 | 32 | 324.3 | 300.2 | 240.5 | 0.93 |
| ComplexF32 | 16,384 | 1 | 381.5 | 91.1 | 118.8 | 0.24 |
| ComplexF32 | 16,384 | 32 | 1,591.3 | 1,394.5 | 1,224.0 | 0.88 |
| ComplexF64 | 4,096 | 1 | 182.2 | 43.7 | 53.8 | 0.24 |
| ComplexF64 | 4,096 | 32 | 701.9 | 597.0 | 394.0 | 0.85 |
| ComplexF64 | 16,384 | 1 | 732.8 | 234.2 | 250.0 | 0.32 |
| ComplexF64 | 16,384 | 32 | 3,613.5 | 3,185.9 | 2,014.2 | 0.88 |
| Float32 | 4,096 | 1 | 8.3 | 4.7 | 8.0 | 0.56 |
| Float32 | 4,096 | 32 | 69.3 | 54.7 | 90.6 | 0.79 |
| Float32 | 16,384 | 1 | 49.3 | 38.7 | 46.2 | 0.79 |
| Float32 | 16,384 | 32 | 330.5 | 274.2 | 438.9 | 0.83 |
| Float64 | 4,096 | 1 | 17.2 | 9.6 | 16.6 | 0.56 |
| Float64 | 4,096 | 32 | 155.8 | 126.0 | 106.6 | 0.81 |
| Float64 | 16,384 | 1 | 106.9 | 87.2 | 110.6 | 0.82 |
| Float64 | 16,384 | 32 | 765.6 | 625.3 | 525.3 | 0.82 |

## Choices not taken

**The wide tile for Fast.** `landscape.jl` runs the Fast call beside the
plain call, the wide tile as an explicit algorithm, OpenBLAS and MKL. The
plain call selected the wide tile for all four types in these processes.
Ratios to the Fast time, for more than one inner step:

| Products | Cases | Plain call / Fast | OpenBLAS / Fast | MKL / Fast |
|:--|--:|--:|--:|--:|
| Thin: 1,024 to 16,384 rows, 16 columns, 8 to 48 steps | 36 | 0.66 (0.45–1.56) | 0.76 (0.47–1.87) | 0.55 (0.35–1.05) |
| Square: orders 16 to 256 | 16 | 0.62 (0.45–1.01) | 0.71 (0.53–1.11) | 0.66 (0.43–1.98) |

The complex types gain most: the plain call took 0.45 to 0.69 of the Fast
time in every complex case with one caller. The plain call was slower by
more than 2% in three thin real cases with 32 steps (`Float64` with 4,096
and 16,384 rows, 1.10 and 1.56; `Float32` with 16,384 rows, 1.03); with two
callers in three (`Float64` with 16,384 rows and 32 steps, 1.13; `Float32`
with 4,096 and 16,384 rows and 48 steps, 1.06 and 1.39). The process with
AVX2 code kept the default tile for all four types. An explicit algorithm, including `Fast()`, does not read the
tile choice of the process (doc/design.md, section 14); letting unprofiled
Fast read it is a change of that contract and is not part of this record.

**Thin real outputs without packing.** `thin.jl` compares the two default
drivers for `Float64` and `Float32` with 256 to 32,768 rows, 8 to 32
columns and 4 to 64 inner steps (1,176 cases per process). Fast took 1.026
and 1.021 of the time of the faster driver on average with one and with two
callers, more than 1.10 in 108 and 90 cases and more than 1.20 in 39 and
25. For 16 to 32 inner steps, the packing decision follows the shape and
NT stride thresholds of `6b623b06`. The fixture supplies a full workspace
and both caller counts use the same strides. Where Fast packs, the
unpacked driver took 0.92 and 0.85 of the packed time for 8 columns with
one caller (1.00 and 1.11 with two). For 13 to 32 columns it took 1.00 to 1.19 with one
caller and 1.08 to 1.31 with two. The AArch64 rule for 16 columns gives no
gain here.

**Thin complex outputs with packing.** The default thresholds pack no
complex output of fewer than 12 columns. With exact edges the packed
driver is faster for tall products with many inner steps (`thin3`, packed
over unpacked):

| Type | Columns | Rows | 8 steps | 16 steps | 32 steps | 64 steps |
|:--|--:|--:|--:|--:|--:|--:|
| ComplexF64 | 4 | 4,096 | 1.02 | 1.03 | 0.93 | 0.63 |
| ComplexF64 | 4 | 16,384 | 1.06 | 1.04 | 0.37 | 0.34 |
| ComplexF64 | 8 | 4,096 | 0.99 | 0.94 | 0.65 | 0.57 |
| ComplexF64 | 8 | 16,384 | 0.99 | 0.93 | 0.46 | 0.29 |
| ComplexF64 | 10 | 4,096 | 0.91 | 0.87 | 0.61 | 0.43 |
| ComplexF64 | 10 | 16,384 | 0.92 | 0.92 | 0.31 | 0.30 |
| ComplexF32 | 4 | 4,096 | 1.09 | 1.03 | 1.03 | 0.74 |
| ComplexF32 | 4 | 16,384 | 1.12 | 1.15 | 0.51 | 0.49 |
| ComplexF32 | 8 | 4,096 | 1.04 | 0.92 | 0.95 | 0.71 |
| ComplexF32 | 8 | 16,384 | 1.05 | 0.97 | 0.55 | 0.43 |
| ComplexF32 | 10 | 4,096 | 0.93 | 0.81 | 0.83 | 0.65 |
| ComplexF32 | 10 | 16,384 | 0.98 | 0.82 | 0.52 | 0.42 |

Over the 48 cases from 4,096 rows and 32 steps the packed driver took 0.54
of the unpacked time (0.24 to 1.03). With 256 and 1,024 rows it took 0.65
to 1.28 by shape. A Fast rule for these shapes needs the workspace query of Fast to
return the packed size for them, which it does not today; the rule is open
work.

**The tall Float64 update.** It gains on x86-64 only with eight-lane
vectors and 40 rows per tile
([earlier record](../2026-12-20_xeon_projection/README.md)), which needs
the 32 vector registers of AVX-512, and is not ported.

## Limits

- One CPU with AVX-512. The AVX2 code ran on this CPU; an AVX2 CPU and
  AMD CPUs are not measured.
- One build per tree. The comparisons inside a process do not depend on
  the build; the comparison of trees does.
- The test suite ran on six other physical cores during the session. The
  repeats bound the effect: 0.96 to 1.04 for the public calls and 0.93 to
  1.03 for the streams and edges; the thin studies with their largest
  operands had repeats of 0.84 to 1.14.
- The unpacked driver's time for 4,096 rows, 4 to 12 columns and 32 steps
  differed by up to 1.42 between two processes of one tree. A comparison of
  trees for such a shape needs more processes per tree than the two here.
- B is a conjugated column in the stream study; the transposed and the
  stored row of B take the same kernel with another load of the scalar and
  are covered by the tests, not by timings.

## Reproduction

```sh
dev/records.sh fetch bench/results/2026-12-20_x86_fast_gemm
python3 bench/results/2026-12-20_x86_fast_gemm/summarize.py
sh bench/results/2026-12-20_x86_fast_gemm/run.sh OUT REVISION
```

`run.sh` builds the four trees and runs every process; `REVISION` is the
commit that adds the rules. The scripts need the root and bench projects
instantiated, and MKL for one process. `summarize.py` prints the tables
from the data files. The archived logs replace the output directory by
`OUT`, the repository by `REPOSITORY` and the home directory by `~`.
