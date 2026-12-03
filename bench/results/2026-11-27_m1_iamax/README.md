# IAMAX comparison forms and package-image cost on Apple M1

Keep the existing AArch64 maximum form on the measured Apple M1. It had
lower times at every measured complex length and stride in the two qualified
complex sessions. The Float64 search loop also favored it. Float32 search
times were within 0.3% for the two forms. Calibration left the short real
loops unresolved.

## IAMAX

Each table entry summarizes time for the maximum form divided by time for
the select form. Within each case the ratio is the geometric mean of the
three pass-matched minimum-time ratios. The table gives the median across
lengths, followed by the range. Each row comes from one qualified session.

| Type and traversal | Lengths per stride | Stride 1 | Stride 2 | Calibration drift |
| --- | ---: | --- | --- | ---: |
| ComplexF32, full grid | 15 | 0.762 (0.626–0.842) | 0.878 (0.798–0.916) | 3.22% |
| ComplexF64, full grid | 15 | 0.641 (0.597–0.800) | 0.743 (0.610–0.849) | 1.94% |
| Float32, search | 8 | 1.000 (0.998–1.000) | 1.000 (0.999–1.000) | 2.66% |
| Float64, search | 7 | 0.642 (0.626–0.698) | 0.744 (0.738–0.769) | 0.15% |

The full grid used commit `4fa2f3f`. Each type had seven sessions. Two of
the 28 sessions passed the 5% calibration gate. The real-type follow-up
at `66dcc3c` separated the short and search loops using the same inputs.
Two of its 12 sessions passed. All timed variants agreed with the reference
index and allocated zero bytes. Every session retained its original source
identity. The records include all rejected sessions. The machine ran in
low-power mode with one Julia thread and one OpenBLAS thread. Other AArch64
processors and power settings remain unmeasured.

Reproduce a full session for each of Float32, Float64, ComplexF32 and
ComplexF64 at the first revision. Use Julia 1.13.0 with the committed
benchmark manifest.

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no -t1 \
    --project=bench bench/level1_study.jl iamax ComplexF32
```

At the second revision run each real type with both `iamax-short` and
`iamax-search`. Each of the three sessions per combination included a full
warm-up calibration before the usual before/after pair.

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no -t1 \
    --project=bench -e 'include("bench/level1_study.jl"); BLAS.set_num_threads(1); calibrate(; callers=[1]); GC.gc(); study_main(ARGS)' \
    iamax-search Float64
```

The session files record the seeds, source identity, environment and
calibration spectra. The timing files contain all three passes, and the
ratio files include the intervals for each length and stride.
[Full sessions](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/full_runs.json.gz), [times](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/full_studies.csv.gz) and [ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/full_ratios.csv.gz).
[Split sessions](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/split_runs.json.gz), [times](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/split_studies.csv.gz) and [ratios](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/split_ratios.csv.gz).

## Package image

At `4fa2f3f`, a fresh-depot build took 1,150.4 seconds and produced a
483,704,912-byte native library and 1,967,540 bytes of Julia cache data,
463.17 MiB combined. The loaded image reported one partition and the
`apple-m1` target. Fresh-process package loads after loading LinearAlgebra
took 752, 702 and 704 ms. The eight first-call probes for IAMAX and NRM2
across the four BLAS types recorded zero first-call compilation time.
Setup compilation was measured separately. This run used automatic bounds
checks and configured no size or time limits. [Compilation record](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-27_m1_iamax/budget.toml.gz).

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no -t1 \
    --project=bench bench/budget.jl --repeats=3 --image-threads=1 \
    --eltypes=Float32,Float64,ComplexF32,ComplexF64 '--kernels=^(iamax|nrm2)$'
```
