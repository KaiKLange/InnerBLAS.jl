# Packing with four, seven and eleven right-hand sides

With four right-hand sides the unpacked vectorized kernel beat both packed kernels at all six tested orders from 65 through 84. At order 65, stock Fast took 67–71% longer than unpacked, and the narrow-diagonal candidate took 51–60% longer. With eleven right-hand sides, the narrow-diagonal candidate beat unpacked at every tested order from 65 through 256. Stock Fast reached a consistent advantage only at the tested orders of 160, 192, 224 and 256. [All shapes and intervals](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/thin/comparisons.csv)

| RHS count | Stock Fast relative to unpacked | Narrow-diagonal candidate relative to unpacked |
| ---: | --- | --- |
| 4 | Unpacked won throughout the tested 65–84 range. | Unpacked also won throughout that range. |
| 7 | All point estimates at the tested orders 65–256 favored unpacked. At 128 and 192 one interval included equal time. | Unpacked won at 65, 68, 72 and 76. Packed won at 80, but the sessions disagreed at 84. Packed won from 96 through 224 at the tested orders. One interval included equal time at 256. |
| 11 | Unpacked won through 119 and at 144. At 128 the point estimates favored packing by 1.6–2.1%, with one interval including equal time. At 160–256 packing won throughout the tested grid. | Packed won at all 16 tested orders. The ratios ranged from 0.944–0.966 at order 65 and 0.693–0.720 at 256. |

The table combines the [earlier crossover grid](../crossover/README.md) with 14,400 additional timed arms. A win requires the 95% intervals from every measured session for that shape to favor the same path. Each shape has one- and two-caller sessions and dense and padded inputs. At some shapes there are two independent rounds of these measurements. Exact orders and the number of sessions within the drift limit appear in the [combined classifications](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/thin/boundaries.csv). Reproduce them with `python3 -B boundaries.py | diff boundaries.csv -`.

Four of the eight additional processes met the 5% calibration limit. All timing arms passed numerical and warm-allocation checks. The two-caller padded process at the larger orders had only 0.81% calibration drift, yet three individual intervals included parity. For example, its candidate/unpacked ratio at 256 × 7 was 0.944 (95% interval 0.834–1.069). This is why both calibration drift and the uncertainty in the paired effect matter when choosing a cutoff.
