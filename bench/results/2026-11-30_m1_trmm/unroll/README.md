# Four inner steps per iteration in the rectangular update

Unrolling four inner steps in the rectangular update of the packed Float32 left TRMM produced no repeatable order-512 gain on M1. Candidate/Fast time ratios ranged from 0.994 to 1.011. All four paired 95% intervals included equal time. Only the second dense process passed the 5% calibration limit. At 257 × 131 all four ratios favored the current loop (1.007–1.024).

The candidate keeps the packing, panel dimensions, diagonal tiles and per-element FMA order. A direct call selects the four-step specialization for stored lower Float32 triangles with a 16-lane vector and a one-step parent tile. All 1,200 timing arms passed numerical and warm-allocation checks. The independent reference check passed 520 full-output comparisons, including partial rows, exceptional values and output padding.

The [paired estimates](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/unroll/comparisons.csv) include both execution orders and the independently source-loaded control. Apply the [patch](candidate.patch) only to an experimental checkout, or use the [paired driver](compare.jl) to apply it to a temporary copy.

An alternative that passed the tile parameters as a splatted tuple gave the correct values but allocated 1,120 bytes per warm call at 512 × 512, 1,008 bytes at 511 × 257, and 576 bytes at 257 × 131. Those calls failed the allocation requirement and are excluded from the timing table. Run `allocation/diagnose.jl` with the benchmark environment and two Julia threads to reproduce the allocation check. [Observed byte counts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/unroll/allocation/observed.txt) · [Tested patch](allocation/candidate.patch)
