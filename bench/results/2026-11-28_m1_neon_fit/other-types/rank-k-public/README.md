# ComplexF32 Hermitian rank-k updates on the M1

Packing transposed inputs from 48 rows gave mixed results for HERK. At
49 rows and 47 inner terms the lower and upper updates took 1.115 and
1.042 times the shipped rule's time. At 127 rows and 31 inner terms the
ratios were 0.755 and 0.774. The full fitted rule also packs some inputs
above 127 rows, where the driver uses its general transposed threshold.
At 255 rows and 51 inner terms the corresponding ratios were 0.871 and
0.858. A single cutoff at 48 rows would introduce a regression near its
boundary.

| Rows | Inner terms | Lower fitted/shipped | Upper fitted/shipped |
|---:|---:|---:|---:|
| 47 | 49 | 1.003 | 1.001 |
| 49 | 47 | 1.115 | 1.042 |
| 63 | 95 | 0.966 | 0.959 |
| 65 | 89 | 1.024 | 0.922 |
| 127 | 31 | 0.755 | 0.774 |
| 129 | 27 | 1.021 | 0.946 |
| 255 | 51 | 0.871 | 0.858 |

All three sessions used dense inputs, one Julia caller and three shuffled
passes. The first session used input seed 1373 and timed both
triangles together. It passed all 168 numerical and allocation checks
with 7.11% calibration drift. Separate sessions for the lower and upper
triangles used input seed 1433 and order seed 1439. Each passed all 84
checks. Calibration drift was 0.83% for the lower triangle and 1.40%
for the upper triangle. Each reported ratio is the geometric mean of the
three matched fitted/shipped times for one shape and triangle.

Use native Julia 1.13.0, one image partition and one BLAS thread. The
session manifest records each measured revision and command. Extract
experiments.tar.gz at the repository root to restore the scripts. Run
python3 verify.py in this directory to check the archives, calibration,
operand layouts, seeds, allocation outcomes and all 28 accepted ratios.
