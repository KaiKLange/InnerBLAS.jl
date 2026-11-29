# Native Julia compilation budget on Apple M1

At revision `3340f1f`, building the native package image took 704.0 seconds.
The native library occupied 483,754,912 bytes and its Julia cache occupied
1,969,759 bytes, excluding debug bundles. Three fresh processes that loaded
LinearAlgebra first took 0.521, 0.477 and 0.470 seconds to load InnerBLAS.
The build used a new leading depot, an existing dependency cache, Julia
1.13.0 and one image partition.

The harness ran 67 first-call workloads for each of the four BLAS types.
Each of the 268 measurements began in a fresh process, with operand setup
outside the call timer. The table gives the largest elapsed first-call time
for each type and the compilation time counted during that interval.

| Type | Most expensive first call | Elapsed (s) | Compilation (s) |
|---|---|---:|---:|
| Float32 | SYRK with cold Tuned selection | 2.889 | 2.877 |
| Float64 | GEMM with cold Tuned selection | 2.914 | 2.898 |
| ComplexF32 | TRSM with cold Tuned selection | 3.623 | 3.611 |
| ComplexF64 | TRSM with cold Tuned selection | 3.456 | 3.447 |

For ComplexF64, resolving the profile on its own took 2.513 seconds. The
first GEMM with a profile prepared during setup took 0.032 seconds. First
use of the explicit right NEON TRSM at 48 by 513 took 2.807 seconds. These
are distinct workloads in separate processes. After exercising the full
catalogue together, the harness counted 86,086 retained method
specializations, including 24,038 external methods with a package type in
their signature.

The previous M1 build took 728.2 seconds. Both builds put the cost near
12 minutes on this machine. Elapsed build and first-call times are
single observations under the recorded host load. Numeric budget limits
were disabled for this baseline. [Earlier build](../2026-11-28_m1_kernels/README.md)

## Reproduction

Use the revision and Julia command in `session.json` with the benchmark
environment instantiated. Set `JULIA_IMAGE_THREADS=1`,
`JULIA_NUM_PRECOMPILE_TASKS=1`, `OPENBLAS_NUM_THREADS=1` and
`OMP_NUM_THREADS=1`. The gzip-compressed TOML includes every setup, first
and second call, the three load samples and retained-code attribution.
Run `python3 verify.py` here to verify the source, image, workload coverage
and all timing fields.
