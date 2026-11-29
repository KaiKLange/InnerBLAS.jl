# ComplexF32 NEON packing on the M1

The public NEON profile at revision `43070462` packs small transposed ComplexF32 products from order 96 through 127. These timings compare the shipped profile with its preceding packing threshold on identical HERK inputs and caller-owned workspaces. The output view had row stride two and column stride `2n + 3`. Each ratio is the geometric mean of three paired measurements of elapsed time for the slowest caller.

| Order × inner dimension | Lower, dense input, one caller | Upper, padded input, two callers |
| --- | ---: | ---: |
| 95 × 23 | 1.000 | 1.001 |
| 96 × 7 | 0.656 | 0.654 |
| 105 × 53 | 0.922 | 0.854 |
| 127 × 193 | 0.895 | 0.893 |
| 128 × 47 | 1.000 | 0.999 |

Calibration drift was 2.47% for one caller and 3.03% for two. Both passed the 5% limit. The corresponding transposed-output sessions had 14.06% and 8.64% drift. All four sessions passed their numerical and warm allocation checks on all 120 rows. The measurements exclude workspace allocation. The [five-product comparison](../../rank-k-shared/README.md) records the additional workspace per caller. These results apply to the explicit ComplexF32 NEON profile on this M1.

Use native Julia 1.13.0 at `43070462`. Extract `experiments.tar.gz` at that repository root and run the commands in `sessions.json`, replacing `REPO` with the repository path. The native package image had 483,739,600 bytes and one partition. Building and loading it took 682.92 seconds. Run `python3 verify.py` here to check the records and reproduce every ratio in the table.
