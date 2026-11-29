# Apple M1 symmetric and Hermitian matrix–vector products

For a dense lower ComplexF32 Hermitian product at order 31, Accelerate
took 0.56 times the InnerBLAS Fast time with beta zero and 0.65 times
with beta −0.3. At order 513 the ratios were 2.32 and 2.24. OpenBLAS
took 1.39–2.67 times the Fast time across the ten cases. The calibrated
comparison covers one caller and a supplied InnerBLAS workspace.

| Order | Accelerate/Fast, beta zero | Accelerate/Fast, beta −0.3 |
|---:|---:|---:|
| 31 | 0.563 | 0.648 |
| 97 | 1.154 | 1.181 |
| 128 | 1.376 | 1.043 |
| 257 | 1.823 | 2.057 |
| 513 | 2.321 | 2.236 |

Both the dense ComplexF32 lower-triangle and padded Float64 upper-triangle
batches passed all 90 numerical and allocation checks apiece. Every case
used NaNs in the unstored triangle. Beta-zero cases started with NaNs in
the output, and the Hermitian input had complex diagonal entries. The
ComplexF32 session had 3.95% calibration drift. The Float64 session had
12.21% drift and needs a fresh timing comparison.

The native SDK calls use the ILP64 SYMV or HEMV entry point while Julia's
BLAS reference uses OpenBLAS. Before timing, three half-second windows
at orders 512 and 1024 check process CPU time against caller thread time.
The independently checked results include the control measurements and
the predeclared 1% CPU allowance.

Use source 176f616, native Julia 1.13.0 on M1, one image partition and
one library thread. Set VECLIB_MAXIMUM_THREADS=1 and point
INNERBLAS_ACCELERATE_DIAGNOSTICS at a writable directory. From the repository root, run
`julia --project=bench -t1 bench/results/2026-11-28_m1_backends/accelerate/triangle-mv/accelerate_symv.jl 1 dense ComplexF32 L`. The Float64 run uses
`1 padded Float64 U`. Run `python3 verify.py` in this directory to
reproduce the 20 qualified Accelerate/Fast and OpenBLAS/Fast ratios.
