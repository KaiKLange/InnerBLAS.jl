# Reusing a packed triangular factor on the M1

At order 64 for a lower ComplexF64 left solve with seven right-hand sides, packing the factor once paid for itself against ordinary packed solves at two uses. Fast remained quicker at every measured reuse count. At 16 uses the persistent path took 0.814 times the ordinary packed time and 1.135 times the Fast time.

| Uses of the factor | Persistent/ordinary packed | Persistent/Fast |
|---:|---:|---:|
| 1 | 1.032 | 1.433 |
| 2 | 0.912 | 1.266 |
| 4 | 0.852 | 1.146 |
| 8 | 0.821 | 1.144 |
| 16 | 0.814 | 1.134 |

The timed persistent operation includes one pack followed by all solves. The benchmark allocates the caller-owned buffers and restores the right-hand sides before timing. Each ratio is the geometric mean of matched ratios over three passes. The ComplexF64 session had 1.56% calibration drift. A transposed Float64 left solve at order 256 with 16 right-hand sides had 25.13% drift. Both sessions passed all 90 numerical and allocation checks.

For the Float64 right normal solve at order 256 with 16 right-hand sides, persistent packing took 1.349, 1.173, 1.082, 1.038 and 1.020 times the ordinary packed time at 1, 2, 4, 8 and 16 uses. At 16 uses it took 1.061 times the Fast time. All 45 checks passed and calibration drift was 2.17%.

The transposed Float64 right solve at the same order and right-hand-side count passed all 45 numerical and allocation checks. Its 16.64% calibration drift exceeded the 5% limit, leaving its packing break-even unresolved. The [power samples](../2026-11-28_m1_validation/two-caller-and-neon/float32-columns/lower/ac-repeat/README.md) showed AC power and Low Power Mode off throughout the sampled interval.

Use native Julia 1.13.0 at the revision recorded for each session, one caller and the benchmark environment. Extract experiments.tar.gz at the repository root and run the commands in sessions.json, substituting the repository path for REPO. Run `python3 verify.py` here to verify the records and reproduce the packed-baseline ratios. Divide the persistent ratio by the Fast ratio at the same reuse count to obtain persistent/Fast.
