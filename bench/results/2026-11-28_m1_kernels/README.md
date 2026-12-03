# Dense kernels on Apple M1

On this M1, an aligned copy of a strided Float64 vector reduced the time for a transposed triangular solve from order 127 through 512. For small LU factorizations, the scalar panel continued to beat the vector panel past the portable cutoff of eight rows. Both crossovers depended on element type. The measurements below use clean source `caff2293`, Julia 1.13.0, automatic bounds checks and a single-partition native `apple-m1` image.

## Strided triangular operations

The candidate finds a 64-byte-aligned vector in the supplied byte workspace, copies the input there, calls Fast on contiguous storage and copies the result back. Both copies and entry checks are timed. Each input uses a dense upper triangle with small random off-diagonal entries and diagonal ones. Validation compares the result with OpenBLAS and checks that the other elements of the vector’s parent remain untouched.

| Order | Float64 TRSV, copy / current | Float64 TRMV, copy / current |
|---:|---:|---:|
| 32 | 1.067 | 1.011 |
| 64 | 0.967 | 0.999 |
| 127 | 0.797 | 0.999 |
| 128 | 0.808 | 0.845 |
| 191 | 0.866 | 0.806 |
| 256 | 0.816 | 0.892 |
| 384 | 0.803 | 0.887 |
| 512 | 0.774 | 0.875 |

The table uses stride two. At stride five the median TRSV ratio over these orders was 0.817. The ComplexF32 median over orders and transpose flags was 0.647 at stride two. Copying made some ComplexF64 TRMV cases up to 29% slower. The two Float32 sessions exceeded the calibration limit, at 17.74% and 5.08% drift. The sampled upper triangles support different cutoffs for multiplication and solution. Lower triangles and independent repeats remain open. [Case ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/qualified-pairs.csv)

## Short reductions

The existing IAMAX maximum form took less time than the select form at every measured short real length and stride in the accepted sessions. Within each length the ratio uses three pass-matched minimum times. The table gives the median of those ratios across lengths.

| Type | Lengths per stride | Stride 1 | Stride 2 | Drift |
|---|---:|---:|---:|---:|
| Float32 | 7 | 0.956 | 0.964 | 3.53% |
| Float64 | 8 | 0.882 | 0.902 | 1.44% |

Each real type has one accepted session. The two independent repeats had 8.34% and 5.68% drift. Both forms returned the reference index and allocated zero bytes in every timed row.

For NRM2, each of the four sessions covered all lengths from 1 to 16. Inputs were unit-stride vectors of ordinary finite values. The independent norm reference accumulated the squared magnitudes in BigFloat. Ratios above one mean Fast took less time. [Case ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/qualified-pairs.csv)

| Type | OpenBLAS / Fast, median across lengths | Scalar Reference / Fast | Drift |
|---|---:|---:|---:|
| Float32 | 1.181 | 1.898 | 1.72% |
| Float64 | 0.891 | 1.410 | 4.96% |
| ComplexF32 | 1.304 | 2.216 | 1.07% |
| ComplexF64 | 0.954 | 1.615 | 1.91% |

The existing scalar Reference algorithm was slower at every tested length. A second prototype accumulates ordinary components directly and calls the scaled production kernel for extreme or exceptional components. The Float64 candidate took 0.56–0.96 times Fast for lengths 2–16 and 1.18 times Fast at length one. It bypassed the public entry checks. Its timings therefore screen the loop only. A public choice needs a bound for its accumulation order and measurements with entry checks. [Prototype measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/panel-norm-ratios.csv)

## Small LU panels

The scalar and vector branches of `getrf!` produced identical factors, pivots and success flags at 14 orders, in dense storage and with three extra rows per leading dimension. A separate reconstruction check applied the recorded pivots to the input and compared it with the product of the triangular factors. Each timed batch contained 8 or 64 independent matrices restored outside the timer. All four element types passed calibration.

| Dense order | Float32 | Float64 | ComplexF32 | ComplexF64 |
|---:|---:|---:|---:|---:|
| 8 | 1.90 | 1.37 | 1.82 | 1.48 |
| 9 | 1.87 | 1.34 | 1.61 | 1.40 |
| 12 | 1.63 | 1.18 | 1.11 | 1.21 |
| 16 | 1.14 | 0.97 | 0.70 | 0.93 |
| 20 | 1.01 | 0.89 | 0.56 | 0.87 |
| 24 | 0.90 | 0.70 | 0.41 | 0.75 |
| 32 | 0.59 | 0.57 | 0.27 | 0.64 |

Each cell is vector-panel time divided by scalar-panel time. At order nine, where the package selects the vector panel, the scalar panel was faster for all four types. By order 24 the vector panel was faster for every type. [Panel and public-entry case ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/panel-norm-ratios.csv)

In a separate public-entry check, Float32, Float64 and ComplexF64 had excessive drift. The accepted ComplexF32 session had 3.99% drift and used fresh square inputs at odd orders. The Fast/Reference time ratios on dense arrays were 1.59 at order 9, 1.27 at 11, 1.05 at 13, 0.94 at 15, and 0.67 at 17. These public calls include entry checks, pivoting and the factorization. This grid places the ComplexF32 crossover between 13 and 15 for these inputs.

## Cholesky panel widths

The dense single-caller Float32 lower-triangle session passed at 4.03% drift. The four-column panel took 0.44 times the default panel at order 31, 1.40 times at 64, and 1.01 times at 512. Each pass measured the minimum of 21 full factorizations after restoring the input. Both algorithms produced identical factors and allocated zero bytes. The Float32 upper-triangle session exceeded the drift limit. These measurements give no single panel-width preference across orders. [Per-order ratios and calibration flags](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/cholesky-ratios.csv)

## Shared-A batched GEMV and unchanged-precision widening

For a transposed 64×64 Float32 matrix and four right-hand sides, four OpenBLAS GEMV calls took 1.666 times Fast on dense storage and 1.684 times Fast with three extra rows in the leading dimension. A single OpenBLAS GEMM took 0.948 and 0.939 times Fast respectively. Supplying a workspace to Fast changed its times by less than 1%. The repeat covering 24 shape/layout pairs passed at 1.89% drift. The first session had 5.12% drift. [Batch and widening ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/qualified-pairs.csv)

Across five shapes, median ComplexF32 and ComplexF64 widened Fast time ratios to ordinary Fast were 1.000 and 1.000 for GEMV, and 1.000 and 0.998 for GEMM. The corresponding complex dotc ratios were 1.379 and 1.472. In the accepted real-type repeats, widened dotc ratios were 0.749 and 0.862. The preferred dot path depends on element type even when the wrapper preserves compute precision.

## Long-vector accuracy

At length 1,048,576, OpenBLAS NRM2 exceeded the study’s predeclared relative-error screen of 0.0002441. At strides one and two, errors relative to Float64 accumulation were 0.0002885 and 0.0002934 for Float32, and 0.0008130 and 0.0008139 for ComplexF32. Fast passed the screen and the package rounding-depth bound in all 16 tested combinations of type, length and stride. Its largest observed relative error was 0.00000427. The corrected runs exclude exactly those four OpenBLAS comparisons. Both corrected sessions exceeded 5% calibration drift, so they establish numerical and allocation behavior only. [Independent numerical checks](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/long-norm-check.csv)

## Native code and load cost

The selected inner loops of all 90 tile and packer specializations contained the expected vector instruction and zero scalar floating-point instructions. Of these, 41 referenced stack storage. In the most FMA-heavy ComplexF32 transposed TRSV loop the listing contains 754 stack-reference instructions and 256 vector FMAs. The corresponding counts for the Float32 GEMM row-panel loop are 363 and 384. These static counts include unrolling. They identify tile shapes to time before setting compiler-specific regression limits. [Loop counts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/tile-loops.csv)

The library occupies 483,738,496 bytes and the Julia cache occupies 1,969,759 bytes, excluding debug symbols. Three fresh processes loaded LinearAlgebra first and then timed loading InnerBLAS. Their times were 0.489, 0.508 and 0.470 seconds. [Load records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/image-loads.json)

A separate fresh-depot build forced recompilation with `Base.compilecache(Base.identify_package("InnerBLAS"))`. Package compilation took 728.21 seconds. The complete process, including verification of the loaded single-partition image, took 733.04 seconds. macOS `/usr/bin/time -l` reported a maximum resident set of 3,263,791,104 bytes (3.04 GiB). One build measures this revision and compiler configuration. [Build measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/image-build.txt)

## Conditions and reproduction

The host has 8 GiB of RAM, four performance cores with 128 KiB of L1 data cache per core and 12 MiB of shared L2, and four efficiency cores. The calibration read the performance-cluster cache description from macOS. Core residency was unobserved. The machine was on AC power in normal power mode. The calibration measured 50.3 and 100.6 GFLOP/s for single-caller Float64 and Float32 FMA, respectively, and a latency floor of 50 ns. These values describe the session. Each throughput study uses its own before/after calibration.

Raw records retain all passes, including disturbed sessions. Qualification requires unchanged source, complete cache metadata, one native-image partition, a single BLAS thread, successful numerical and allocation checks, and at most 5% drift. Short-loop ratios use resolved batches above the timer floor. Three passes within one process measure within-session variation. Independent-process repeatability is a separate condition. [Sessions and commands](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/sessions.json) · [Raw TOML records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/records.tar.gz)

To reproduce, check out the measured revision and use its benchmark manifest. Extract the experiment scripts at the repository root. Run the corresponding command from the session manifest with Julia 1.13.0, replacing `REPO` with that checkout. Set `JULIA_IMAGE_THREADS=1`, `OPENBLAS_NUM_THREADS=1` and `OMP_NUM_THREADS=1`. Precompile InnerBLAS before using `--compiled-modules=existing`. Run one heavy process at a time. To verify the retained archive and case ratios, run `python3 verify.py` from this directory. [Experiment scripts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_kernels/experiments.tar.gz) · [Verifier](verify.py)
