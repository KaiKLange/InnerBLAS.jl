# Float32 GEMM tiles and weighted tuning on M1

Replacing only the default unpacked GEMM tile with the NEON profile tile
gave a geometric mean time ratio of 0.998 across 28 dense Float32 products
with one caller. The AVX-512 profile tile took 1.656 times the default time
on the same inputs. The packed driver and all packing thresholds were fixed.
The NEON ratios ranged from 0.904 for a 32×32×32 transposed-left product to
1.018 for a normal/normal 31×127×17 product. The largest AVX-512 ratio
was 2.668 for normal/normal 96×96×96. These trials support keeping the
default tile for this workload.

| Study | Candidate | Compared with | Cases | Geometric mean time ratio |
|---|---|---|---:|---:|
| Dense GEMM | NEON unpacked tile | Default unpacked tile | 28 | 0.998 |
| Dense GEMM | AVX-512 unpacked tile | Default unpacked tile | 28 | 1.656 |
| Weighted wide training | Weighted shape selection | Micro-panel selection | 4 | 0.998 |
| Weighted wide training | NEON profile | Micro-panel selection | 4 | 1.003 |
| Weighted wide training | Portable profile | Micro-panel selection | 4 | 1.071 |

The weighted selector took 0.992–1.000 times the micro-panel time on four
held-out shapes. This difference is small relative to the 0.71% calibration
drift. The dense tile comparison had 3.90% drift. All 426 timing rows across
four sessions passed numerical and allocation checks. Lower ComplexF64 SYMV
and four-caller padded Float64 TRSM had 16.06% and 7.13% drift, respectively,
and still need calibrated timing.

Use revision c1883f22, native Julia 1.13.0 on M1, one image partition and one
BLAS thread. Extract experiments.tar.gz at the checkout root. Run the commands
in sessions.json with the recorded thread counts and benchmark environment.
Run `python3 verify.py` in this directory to reproduce the 68 within-pass
comparisons and the calibration decisions.
