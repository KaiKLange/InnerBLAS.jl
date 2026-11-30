# Two callers running Float32 Level 3 kernels on the M1

At orders 128 and 256, two callers each running a square Float32 GEMM finished sooner with single-threaded OpenBLAS than with Fast. The table gives OpenBLAS time divided by Fast time, using the slower caller for each measurement. Each entry is the geometric mean of three paired passes on the same operands. NN uses both matrices as stored. TN transposes the left matrix.

| Order | NN | TN |
| ---: | ---: | ---: |
| 128 | 0.911 | 0.909 |
| 256 | 0.955 | 0.950 |

Calibration drift was 3.68%. The smaller GEMMs at orders 32 and 64 had 9.82% drift. The triangular product and solve sessions had 10.03% drift for orders 32 and 128 and 11.69% for orders 256 and 512. All four sessions passed the numerical and allocation checks for both backends on all 96 rows. The [four-mode comparison](../four-policies/README.md) repeats the qualified GEMMs on fresh inputs. The [30-block comparison](../../../2026-11-29_m1_two_caller_level3/README.md) measures the smaller GEMMs and triangular kernels on two further input seeds. It reports paired intervals and calibration flags for each process.

To reproduce, use native Julia 1.13.0 on the M1 at revision 145c7496. Extract experiments.tar.gz at the repository root and run the four commands in sessions.json with REPO replaced by the repository path. The input seed was 1871 and the order seed was 1877. Run `python3 verify.py` here to check the records and reconstruct the paired ratios.
