# Stride-two dot loads on Apple M1

The real dot kernel loads only the operand elements for strides +2 and -2.
Its unordered atomic scalar loads prevent LLVM from widening a read across
interleaved elements that another caller may write. They retain the same lane
groups and arithmetic order. Concurrent writes to operand elements remain
unsupported.

`measure.jl` compares two address wrappers around the same `vdot` reduction:
exact-element loads and two overlapping contiguous vector loads followed by a
shuffle. The latter reads interleaved elements and is used only as a benchmark
baseline on private read-only arrays. These are internal reduction timings,
not public-entry timings. The script checks bitwise agreement for each case.

Measurements use an Apple M1 MacBook Air, Julia 1.13.0, one Julia thread,
AC power and low-power mode off. Each case has five paired samples, alternating
measurement order, with 0.03 seconds per sample. The reduction uses the default
width and accumulator count, recorded in every row. No other test or timing
job ran locally during the comparison. The source revision is `5e6da06`;
the two load variants are defined completely in the script.

Median exact-element time divided by median overlapping-load time; ranges
cover strides +2 and -2 for both operands:

| Elements | Float32 | Float64 |
|---:|---:|---:|
| 32 | 1.022–1.049 | 0.980–1.002 |
| 256 | 1.152–1.177 | 0.981–1.019 |
| 4096 | 1.722–1.736 | 0.947 |
| 65536 | 1.541–1.546 | 0.985–0.987 |

The Float32 cost is substantial for the larger cases. A faster implementation
must still load only operand elements and preserve the reduction's lane groups.
These results do not establish x86 performance or concurrent throughput.

`ac_repeat.tsv` repeats the comparison with the source and script in
`6e665e6`. AC power was checked immediately before and after the two
sequential benchmark runs; low-power mode was off. No local test job ran
during either comparison. All bitwise checks passed.

In the repeat, Float32 exact/overlapping ratios are 1.724–1.734 at
4096 elements and 1.543–1.548 at 65536. Float64 ranges from 0.952 to
1.001 across all sizes and directions. The larger Float32 regression
therefore remains a performance priority under the exact-read contract.

Run from the repository root:

```sh
julia --project=bench doc/measurements/dot_stride_two_apple-m1_20261012/measure.jl
```
