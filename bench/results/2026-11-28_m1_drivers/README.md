# M1 whole-kernel comparisons

## Float32 transposed-left GEMM

Reducing the row-panel inner load block from 16 to 1 helped the complete
unpacked product for five of six padded shapes with one caller. Each table
entry is the geometric mean of three within-pass time ratios. The comparison
used a supplied workspace and included the public entry checks.

| m × n × k | KB 1 / KB 16 | Fast / KB 16 |
|---|---:|---:|
| 16 × 6 × 65 | 0.779 | 0.983 |
| 31 × 11 × 65 | 1.081 | 0.989 |
| 32 × 12 × 131 | 0.803 | 0.960 |
| 65 × 23 × 131 | 0.784 | 1.009 |
| 95 × 37 × 257 | 0.867 | 0.862 |
| 127 × 49 × 257 | 0.850 | 0.762 |

Calibration drift was 0.50%. The dense one-caller session and both two-caller
sessions exceeded 5%. The slowdown at 31 × 11 × 65 limits a uniform change
even on this machine. Fast can change other parts of the algorithm.

## Float64 symmetric products and right triangular solves

For lower symmetric matrix–vector products at orders 19, 24, 25, 31 and 40,
the explicitly fused driver took 0.662–0.773 times the reproducible default
time over beta zero and −0.3. The public Fast cutoff is 24. Timing included
64 restored independent output vectors per sample and a shared workspace.
Drift was 0.74%. The corresponding upper-triangle session exceeded 5%.

The right upper-triangle solve comparison used five shapes, two transpose flags
and four leading-dimension and alignment combinations. For a transposed
64 × 191 solve, explicit unpacked time ranged from 0.89 to 0.93 times the NEON
profile time across layouts. For a transposed 256 × 513 solve, the ratio
ranged from 1.05 to 1.12. Drift was 0.82%. These ratios compare complete
calls, including packing when selected. Each case records operand strides,
alignment and workspace size.

## Float64 QR and Float32 cache blocking

At square orders 63, 64 and 65, the blocked/unblocked QR time ratios were
0.984, 0.993 and 1.300. The blocked algorithm has a crossover of 64 and
can use the unblocked panel throughout the first two shapes. Drift was
1.52%. The session covers a single seed and layout.

The Float32 packed GEMM comparison with two callers covered six shape and
transpose combinations. Against a 256 KiB packed A budget, a 128 KiB budget
changed the slower caller’s median time by less than 0.4% in each case.
The full sweep covered 64, 128, 256 and 512 KiB. A direct comparison with
the shipped 384 KiB value is still needed.

## Reproduction

On native Apple M1 with Julia 1.13.0, revision 76a9a5c, one image partition
and one backend thread, extract experiments.tar.gz at the checkout root.
Run the Julia arguments in sessions.json, replacing REPO with that root.
All 984 measured rows passed the numerical and zero-allocation checks.
Five of 11 sessions qualified. The other sessions retain the numerical
results and the calibration readings. The weighted Float32 session had
5.24% drift and the four-caller Float64 right solve had 13.25%.

Run `python3 verify.py` in this directory to check the record hashes and
reproduce every ratio in paired-ratios.csv. Timing uses the median of the
slower caller for concurrent jobs.
