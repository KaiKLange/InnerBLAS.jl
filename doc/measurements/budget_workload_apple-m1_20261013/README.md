# Budget first-call workload on Apple M1

`bench/budget.jl` identifies this workload as `default8_matrix64_v2`.
It retains 20 order-eight default cases and adds 20 order-64 cases:

- `geru!`, `trsv!` and `trmv!`.
- GEMV with a workspace and `Streaming{64 ÷ sizeof(T),1}(0)`, so the
  column form runs even for a small matrix with nonzero beta.
- GEMM, SYRK, HERK and TRSM, each with default parameters, an explicit
  `:neon` profile, a forced-packed workspace, and cold `Tuned()` resolution.

The new level-3 cases use character flags, no transpose, and the lower
triangle or left side where applicable. Their scalars are real, nonzero,
and non-unit. Explicit profiles and workspaces are prepared outside the
first-call timer. The profile case uses `unpacked`, or `trsm` for TRSM;
the workspace case uses `packed` directly. The cold tuned case only constructs
`Tuned()` before timing; selection and its candidate compilation happen in
the first call. Each timing case has its own process. The specialization
census executes the selected workload together, so it shares tuned profiles.

The order-64 inputs are deterministic constant arrays with diagonal two.
The order-eight inputs use random seed zero. Timings include top-level
dynamic dispatch and are not steady-state throughput measurements. The
second call uses the output modified by the first call. Coverage is a
representative entry-path workload, not a grid of flags, scalar values,
strides, sizes, or register profiles.

Run from the repository root with Julia 1.13:

```sh
JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --project=bench doc/measurements/budget_workload_apple-m1_20261013/validate.jl
JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --project=bench bench/budget.jl --repeats=1 --eltypes=Float64 \
  '--kernels=^(geru!|trsv!|trmv!|gemv! workspace|gemm! (default 64|profile|workspace|Tuned))' \
  --out=doc/measurements/budget_workload_apple-m1_20261013
```

`harness-tests.txt` records 71 passing bounds-checked assertions for workload
selection, first-call boundaries and specialization accounting on Julia 1.13.
`validation.txt` records 160 passing assertions. `validate.jl` executes all 20 added cases for all four BLAS element types,
checks finite outputs and compares them with `Reference()` with relative
tolerance `128eps(real(T))`. It shares one process and is a correctness check,
not a cold-call measurement.

The focused [M1 record](budget_apple-m1_20261013_innerblas_c1_1be90e27.toml)
contains all eight requested Float64 cases and verifies one loaded image
partition. The metadata reports **low-power mode**. These single observations
verify the measurement path; they do not establish a throughput or latency
baseline:

| First call | Time |
| --- | ---: |
| GEMV column form with workspace | 356 ms |
| GEMM default | 0.10 ms |
| GEMM explicit `:neon` profile | 773 ms |
| GEMM forced-packed workspace | 77 ms |
| GEMM cold `Tuned()` | 3.76 s |

The retained census contains 20,927 instances: 15,607 package-defined and
5,320 external with package types in their signatures. The native image is
113,715,280 bytes, and the `.ji` file is 606,116 bytes. This filtered run does
not supply fresh-process latency observations for SYRK, HERK, TRSM or other
element types; their cases are available in the harness and pass the numerical
validation. `smoke.txt` contains the complete console output.
