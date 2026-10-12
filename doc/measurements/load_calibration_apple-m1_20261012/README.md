# M1 load-calibration comparison

The integer-checksum candidate takes about 10–12% less time than the
floating-point accumulator loop at a vector width of 16 bytes. At 32 and
64 bytes, neither candidate has a consistent advantage. The measurements do
not justify replacing the calibration loop at every width or interpreting
either loop as a measurement of peak load throughput.

| Element type | Vector bytes | Integer / floating minimum time, run 1 | Run 2 |
| --- | ---: | ---: | ---: |
| Float64 | 16 | 0.898 | 0.881 |
| Float64 | 32 | 1.000 | 1.000 |
| Float64 | 64 | 1.002 | 1.007 |
| Float32 | 16 | 0.878 | 0.902 |
| Float32 | 32 | 1.000 | 1.003 |
| Float32 | 64 | 1.004 | 1.000 |

`compare.jl` uses an 8 KiB buffer, eight independent accumulators and the same
load addresses in both loops. The integer candidate interprets each element's
bits as an unsigned integer and adds modulo the integer width. A checksum
assertion validates that reduction before timing. Each case warms both loops,
then measures 12 pairs with alternating order. Each call issues 2^24 source
vector loads; a source vector may require several hardware instructions.
The table reports the ratio of the two minima, not the minimum paired ratio.
Both records retain all samples and the ratios of medians.

The host is an Apple M1 with 8 GiB RAM, using AC power with low-power mode
disabled. Julia 1.13.0 uses one Julia thread and automatic bounds checks.
The runs are sequential, without a competing test or compilation job. The
desktop is unpinned; frequency and scheduling variation remain possible.
Each record includes the source revision and calibration source hash.

From the repository root, use a separate filename to preserve these records:

```sh
JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --project=bench \
  doc/measurements/load_calibration_apple-m1_20261012/compare.jl /tmp/load-comparison.toml
```

`results.toml` and `repeat.toml` are the two runs. The timing wrapper in the
repeat explicitly specializes its function and vector-type arguments; both
runs have the same loops and timing protocol. This experiment compares
accumulation choices only. Instruction inspection and a sweep over independent
load chains are needed to separate load limits from arithmetic, register
pressure and loop overhead before using the result as a peak calibration.
