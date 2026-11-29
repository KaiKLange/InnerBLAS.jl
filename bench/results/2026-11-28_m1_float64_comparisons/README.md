# Float64 long vectors and symmetric matrix–vector products on Apple M1

The long-vector comparison covered 11 Level 1 operations at lengths 65,537,
131,071, 262,144 and 524,289, with strides one and two. The symmetric
matrix–vector comparison covered both triangles at orders 31, 127, 128 and
513, with beta zero and −0.3 and a supplied workspace. The recorded Julia
processes used one backend thread and a native M1 package image. Each backend
ran in a fresh process. Pass two reversed the backend order.

## Long vectors

The table gives the median of four **Fast time / OpenBLAS time** ratios, one
per length, from the second pass with one caller. A value below one means
Fast took less time. The first pass exceeded the 5% drift limit in its OpenBLAS
process (6.06%). All 352 observations passed the harness numerical and
allocation checks. The library fill adapter uses BLAS copy with a constant
source. These measurements cover the input distribution of the harness.

| Operation | Stride one | Stride two |
|---|---:|---:|
| dot | 0.867 | 0.311 |
| axpy! | 0.912 | 0.666 |
| axpby! | 0.932 | 0.992 |
| scal! | 0.974 | 0.843 |
| copy! | 1.005 | 0.996 |
| swap! | 0.225 | 1.004 |
| fill! | 0.258 | 0.792 |
| asum | 0.890 | 0.200 |
| iamax | 1.031 | 0.158 |
| nrm2 | 0.258 | 0.270 |
| rot! | 0.915 | 0.450 |

## Symmetric matrix–vector products

All 128 observations passed the numerical and allocation checks. Only the
first one-caller pass qualified on both backends. Twelve of its 16 paired
cases resolved the clock floor. At order 31 with the lower triangle, Fast
took 1.51 times the OpenBLAS time with beta zero and 1.57 times with beta
−0.3. With the upper triangle the corresponding ratios were 0.97 and 0.95.
At order 513 the ratios were 1.15 and 1.17 for the lower triangle and 1.11
and 1.12 for the upper triangle. All four two-caller sessions exceeded the
drift limit. One matched pass supports a follow-up at these shapes. A change
to the M1 thresholds requires independent accepted inputs and a comparison
of the internal drivers at the same shapes.

A second input seed yielded calibrated two-caller Float64 SYMV timings. The two-caller long-vector records also contain all numerical and allocation checks. [Two-caller results](two-callers/README.md)

## Reproduction

At revision 28b222f, use Julia 1.13.0 with the native Apple M1 image and set
JULIA_IMAGE_THREADS, JULIA_NUM_PRECOMPILE_TASKS, OPENBLAS_NUM_THREADS and
OMP_NUM_THREADS to one. Run the two commands serially from the repository
root in a configured benchmark environment.

```sh
julia --startup-file=no --compiled-modules=existing --project=bench -t1 bench/compare.jl level1_long --eltypes=Float64 --backends=innerblas-fast,openblas --callers=1 --passes=2 --rounds=12 --seconds=0.02
julia --startup-file=no --compiled-modules=existing --project=bench -t1 bench/compare.jl symv_focus --eltypes=Float64 --backends=innerblas-fast,openblas --callers=1,2 --passes=2 --rounds=20 --seconds=0.03
```

Run `python3 verify.py .` in this report directory to check the archive and
recompute every published ratio. The verifier matches source, case, input and
order seeds, caller count, backend positions, calibration and clock resolution.
