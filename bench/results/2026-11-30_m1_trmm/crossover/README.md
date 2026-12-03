# Packing as a function of order and right-hand-side count

The order at which packing pays on M1 depends on the number of right-hand sides and the diagonal tile. For the current lower-triangular Float32 Fast implementation, the unpacked path was faster at every tested order through 128 for seven right-hand sides. At 32 right-hand sides, all four comparisons favored the unpacked path at order 80 and the packed path at 96. With the narrower diagonal tile, packing won at every tested order with 32 right-hand sides, starting at 65.

The table gives the first tested order where every within-process 95% interval favored packing at that order and at all larger orders in the same grid. Each cell uses both caller counts and both layout/seed combinations. A dash means the measurements did not establish a sustained advantage through the largest tested order.

| Right-hand sides | Tested orders | Current packed Fast | Narrower packed diagonal |
| ---: | --- | ---: | ---: |
| 7 | 65, 80, 96, 112, 128 | — | 80 |
| 11 | 71, 87, 103, 119 | — | 71 |
| 32 | 65, 80, 96, 112, 128 | 96 | 65 |
| 37 | 71, 87, 103, 119 | — | 71 |
| 95 | 71, 87, 103, 119 | 87 | 71 |
| 96 | 65, 80, 96, 112, 128 | 80 | 65 |
| 128 | 65, 80, 96, 112, 128 | 80 | 65 |

For 37 right-hand sides the current packed path was clearly slower at orders 71 and 87. Its ratios at order 103 ranged from 0.987 to 0.996, close enough to equal time that the four intervals did not establish a common boundary. For seven right-hand sides at order 65, both packed versions lost. Current Fast took 36.6–37.8% longer than the unpacked path, and the narrow-diagonal candidate took 11.8–19.6% longer. At 128 × 128 the respective ratios were 0.911–0.917 and 0.578–0.582.

The baseline used the explicit vectorized algorithm without workspace. Current Fast and the candidate used their required workspace. This keeps task-local workspace selection out of the comparison. All 15,360 timing arms passed the numerical and allocation checks. The four padded sessions passed calibration. The four dense sessions exceeded the 5% limit (6.54–10.12%). Padded and dense cases used different input seeds. These data bracket workload-specific crossovers. Additional samples at seven right-hand sides include a reversal to an unresolved result at order 84 with the narrow-diagonal candidate. [Combined evidence on narrow outputs](../thin/README.md) [Paired results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/crossover/comparisons.csv)
