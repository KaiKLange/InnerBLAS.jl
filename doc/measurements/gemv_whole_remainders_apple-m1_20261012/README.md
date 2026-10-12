# Whole-vector GEMV remainders on Apple M1

The unit-stride register-blocked GEMV driver handles remaining rows in one
pass when their count is not a power of two. Three whole vectors therefore
use a three-vector block, with no masked tail. The arithmetic of each output
retains the reference order.

`measure.jl` compares a two-pass remainder (two vectors, then one), a direct
three-vector block, and the `gemv_n!` driver accompanying this record. It uses
three or seven vectors of rows, four vectors per full block, alpha 0.75 and
beta zero. Every call overwrites its output, and every case checks bitwise
agreement. These are register-blocked driver timings without public-entry
validation or automatic column-streaming selection.

The host is an Apple M1 MacBook Air with Julia 1.13.0, one Julia thread,
AC power and low-power mode off. Each variant has five 0.03-second samples,
with forward and reverse timing order on alternating rounds. No test or other
timing process ran locally during measurement. `prototypes.tsv` compares the
two remainder strategies; `driver.tsv` includes the actual single-pass driver.
The script defines both comparison strategies, so no separate checkout is
needed to reproduce the comparison.

Median driver time divided by median two-pass time; ranges cover Float32
(`W = 16`) and Float64 (`W = 8`):

| Columns | Rows = 3W | Rows = 7W |
|---:|---:|---:|
| 1 | 1.026–1.032 | 1.026 |
| 5 | 1.028–1.038 | 1.015–1.021 |
| 32 | 0.965 | 0.971–0.974 |
| 256 | 0.648–0.649 | 0.784–0.798 |
| 2048 | 0.741–0.745 | 1.037–1.043 |

The gain depends on shape. Very short columns pay a small dispatch cost, and
the largest seven-vector cases regress by about 4%. This record does not
establish x86 performance, image-size cost, or an optimum for other explicit
vector widths and accumulator counts.

`ac_repeat.tsv` repeats the comparison with the source and script in
`6e665e6`. AC power was checked immediately before and after the two
sequential benchmark runs; low-power mode was off. No local test job ran
during either comparison. All bitwise checks passed.

The repeat gives driver/two-pass ratios of 0.647–0.648 for three-vector
remainders at 256 columns, and 0.786–0.800 for seven-vector rows. At
2048 columns these ranges are 0.741–0.742 and 1.042–1.045. Across the
one- and five-column cases, ratios are 1.013–1.040. The repeat supports
the same shape-dependent tradeoff as `driver.tsv`.

Run from the repository root:

```sh
julia --project=bench doc/measurements/gemv_whole_remainders_apple-m1_20261012/measure.jl
```
