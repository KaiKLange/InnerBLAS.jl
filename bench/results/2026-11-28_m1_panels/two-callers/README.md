# ComplexF32 Cholesky with two callers on Apple M1

Two Julia callers each factored its own padded matrix with one BLAS thread.
The four-column panel took 0.568 times the default time for lower triangles
at order 31 and 0.823 times for upper triangles. At order 511 the ratios
were within 0.5% of one. The comparison includes the public factorization,
its workspace checks and the trailing updates.

| Order | Lower panel4/default | Upper panel4/default |
|---:|---:|---:|
| 31 | 0.568 | 0.823 |
| 63 | 0.881 | 0.844 |
| 65 | 0.922 | 0.903 |
| 127 | 0.964 | 0.952 |
| 256 | 0.970 | 0.996 |
| 511 | 0.998 | 0.995 |

Each entry is the geometric mean of three within-pass ratios using the median
time of the slower caller. Lower and upper drift were 4.58% and 4.15%.
All 252 rows across the seven sessions passed the factorization and allocation
checks. The one-caller padded and two-caller dense ComplexF32 sessions and
the two-caller upper dense Float32 session exceeded the 5% drift limit.
The accepted comparisons cover one input seed and one image.

To reproduce the timings, use revision 9702a9a, Julia 1.13.0, a native M1
image with one image partition, and the benchmark manifest. Extract
experiments.tar.gz at the repository root. Run the arguments from
sessions.json with Julia, replacing REPO with the checkout path. To verify
the saved results without Julia, run `python3 ../verify.py` in this directory.
