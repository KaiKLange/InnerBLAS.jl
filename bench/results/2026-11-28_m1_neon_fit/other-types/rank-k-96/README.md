# ComplexF32 transposed HERK packing on Apple M1

Starting packed computation at order 96 changed 24 calibrated case comparisons. Of these, 24 ran faster. The geometric mean candidate/shipped time was 0.825. The largest ratio was 0.943 at order 97 and inner dimension 109 (L, padded).

| Triangle | Layout | Callers | Changed comparisons | Faster | Geometric mean | Largest ratio |
|---|---|---:|---:|---:|---:|---:|
| L | dense | 1 | 4 | 4 | 0.847 | 0.936 |
| L | dense | 2 | 8 | 8 | 0.813 | 0.937 |
| L | padded | 1 | 4 | 4 | 0.855 | 0.943 |
| U | dense | 2 | 4 | 4 | 0.809 | 0.889 |
| U | padded | 1 | 4 | 4 | 0.814 | 0.892 |

All 1,296 warm numerical and allocation checks passed. 6 of 16 sessions met the 5% calibration limit. Each pair measures the same private operands and caller count over three passes. The table includes orders 96 through 127. The shipped and candidate policies make the same choice below 96 and from 128 in this comparison.

The original NEON fit included 13 cases at order 96. Packing won all nine training cases (geometric mean packed/unpacked time 0.736) and all four held-out cases (0.736). It had no orders between 96 and 128. On the earlier public-call grid the more aggressive cutoff of 48 slowed order 49 for both triangles. These results cover HERK with transposed complex inputs on one M1. The same profile field also controls complex symmetric products.

Use native Julia 1.13.0 and the benchmark environment at the source revision recorded per session. Extract experiments.tar.gz at the repository root, replace REPO in sessions.json with that root and run each command. The input seed is 1483 and the case order seed is 1487. Run `python3 verify.py` here to check source identity, numerical results, allocation results, calibration and the published ratios.
