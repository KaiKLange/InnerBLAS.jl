# Lower GEMM crossover on AC power

On an Apple M1 with one caller and dense Float32 inputs, delaying packing from the portable threshold to the NEON threshold reduced normal/normal GEMM time by 11.6% at order 128, 13.5% at 129 and 12.3% at 160. At order 127 both policies selected the same driver and the ratio was 0.992. Calibration drift for this session was 4.66%.

Ratios are elapsed time with the NEON threshold divided by time with the portable threshold, paired within each of three passes.

| Order | Geometric mean | Range across passes |
| ---: | ---: | ---: |
| 127 | 0.992 | 0.977–1.000 |
| 128 | 0.884 | 0.872–0.907 |
| 129 | 0.865 | 0.864–0.866 |
| 160 | 0.877 | 0.851–0.890 |

Both two-caller comparisons exceeded the 5% calibration limit. The largest change in the dense run was in the memory-sum calibration, which rose from 21.85 to 30.45 GB/s (28.23% drift under the harness definition). In the padded run the two-caller Float64 FMA calibration fell from 49.50 to 22.74 GFLOP/s per caller (54.06% drift). All 72 rows passed the numerical and warm allocation checks. The [earlier padded result](../README.md) qualified in one three-pass timing session. A [30-block comparison](../../../../../2026-11-29_m1_paired_packing/README.md) confirmed the order-128 gain for both layouts in two fresh processes.

On November 29, 2026, macOS recorded battery power at 09:56 Eastern during validation shard 4. Its tests passed. Its 69.6-minute elapsed time includes a period of battery use. The preceding packing measurements ended by 08:56 Eastern. Their continuous power state is unknown. The log recorded AC power again at 16:03 Eastern. During the new four benchmark processes, all 46 power observations showed AC and Low Power Mode off. The observations bracket each process and are about five seconds apart. They establish the sampled settings. The laptop was also in interactive use around this run. The benchmark did not record concurrent application load, temperature or clock frequency. Brief power transitions could fall between observations.

To reproduce, use revision 2fc36758 with native Julia 1.13.0 and the benchmark environment. Extract the [benchmark scripts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/float32-columns/lower/experiments.tar.gz) at the checkout root, then run the commands in sessions.json after replacing REPO with the checkout path. The shapes, seed pairs and packing policies match the previous lower-crossover sessions. Run `python3 ../verify.py .` here to reproduce the ratios, and `python3 verify_power.py` to check the power samples against the run intervals. The fourth monitored benchmark is the [Float64 triangular reuse comparison](../../../../../2026-11-29_m1_triangle_reuse/README.md).
