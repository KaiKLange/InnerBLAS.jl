# Float32 GEMM at the lower packing crossover

With two callers on padded Float32 operands, changing only the normal/normal packing threshold reduced time by 12.6% at order 128, 13.2% at 129 and 10.8% at 160. The order-127 control stayed within 0.1%. Column leading dimensions were three elements greater than the corresponding row counts. The NEON threshold keeps these four cases unpacked. Portable Fast starts packing at order 128.

| Order | NEON threshold / portable threshold |
| ---: | ---: |
| 127 | 0.999 |
| 128 | 0.874 |
| 129 | 0.868 |
| 160 | 0.892 |

Calibration drift was 0.59%. The one-caller dense batch had 5.66% drift and the independent two-caller dense repeat had 14.69%. All 72 rows passed numerical and allocation checks. The [larger square and rectangular comparison](../README.md) covers the upper crossover with two dense callers.

On a [repeat with power monitoring](ac-repeat/README.md), the one-caller dense comparison qualified. Delaying packing cut time by 11.6% at order 128. Neither two-caller comparison qualified on that repeat.

Use native Julia 1.13.0 on Apple M1 at revision c10d4271. Extract experiments.tar.gz at the repository root and run the commands in sessions.json, replacing REPO with the checkout path. The one-caller dense and two-caller padded batches used input seed 1931 and order seed 1933. The dense two-caller repeat used 1993 and 1997. Run `python3 verify.py` here to verify the source, input dimensions, actual strides, caller counts, allocations, calibration and ratios.
