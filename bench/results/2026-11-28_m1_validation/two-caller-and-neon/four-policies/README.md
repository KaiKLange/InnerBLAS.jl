# Two-caller GEMM with measured Float32 profiles on Apple M1

For normal/normal Float32 GEMM at order 128, Fast with the measured profile took 0.877 times the portable Fast time. Single-threaded OpenBLAS took 0.925 times the portable time on the same operands. At order 256 and in the transposed-left cases the measured profile stayed within 1% of portable Fast. These results cover two simultaneous callers, each with its own output and workspace.

| Flags | Order | Fast with measured profile / Fast | Reproducible profile / Fast | OpenBLAS / Fast |
| --- | ---: | ---: | ---: | ---: |
| NN | 128 | 0.877 | 0.894 | 0.925 |
| TN | 128 | 1.001 | 1.009 | 0.910 |
| NN | 256 | 1.001 | 1.003 | 0.955 |
| TN | 256 | 1.000 | 1.002 | 0.950 |

Both InnerBLAS profile modes reused one profile measured before calibration. Its setup took 1.47 seconds in this process. The ratios use the slowest caller in each pass and exclude this setup. Calibration drift was 4.14%. The [previous Fast/OpenBLAS comparison](../paired-level3-halves/README.md) used different inputs and yielded the same ordering on all four cases. The measured profile changes both packing thresholds and tile parameters, so the [isolated packing comparison](../float32-columns/README.md) measures the threshold separately at nearby sizes.

The Float32 triangular and Float64 GEMM sessions exceeded 5% drift. Across all three sessions both callers passed numerical and allocation checks for every variant, a total of 144 rows. See session-checks.csv for per-session drift and paired-ratios.csv for the range across three passes.

Use native Julia 1.13.0 at revision 5277c6ae. Extract experiments.tar.gz at the checkout root and run the three commands in sessions.json, substituting the repository path for REPO. The input seed was 1901 and the order seed was 1907. Run `python3 verify.py` here to verify the source, four backend modes, input cases, allocation checks, calibration and paired time ratios.
