# Enzyme matrix allocation and first-call budgets on Apple M1

Each row is a fresh Julia 1.13.0 process with Enzyme 0.13.216. All eight
workloads used order 65 and 17 columns, seed 831, the public Fast algorithm,
one Julia thread and one BLAS thread. The first AD call and ten subsequent
calls passed the directional derivative or real adjoint identity check.
The warm allocation range covers all ten calls after restoring every input.
First-call elapsed time includes compilation and is sensitive to host load.

| Kernel | Mode | Type | First AD call (s) | Warm allocated bytes | Peak process RSS (MiB) |
|---|---|---|---:|---:|---:|
| sycong! | forward | ComplexF64 | 715.3 | 385,984 | 2110 |
| sycong! | forward | Float64 | 283.0 | 229,312 | 1891 |
| sycong! | reverse | ComplexF64 | 143.3 | 491,632 | 1880 |
| sycong! | reverse | Float64 | 86.2 | 298,608 | 1389 |
| trsm! | forward | ComplexF64 | 144.5 | 134,576 | 1329 |
| trsm! | forward | Float64 | 104.9 | 84,400 | 1176 |
| trsm! | reverse | ComplexF64 | 179.9 | 66,640 | 1353 |
| trsm! | reverse | Float64 | 122.8 | 20,048 | 1131 |

## Reusing the symmetric-congruence intermediates

The forward prototype expands both symmetric matrices and reuses six dense
buffers. Each call checks the stored lower triangles of the primal and
tangent against the explicit matrix formulas. Setup is timed separately.
The reported retained bytes below count the six buffers and exclude the
Julia objects that own them.

| Type | Retained buffer bytes | Extra GEMM workspace (bytes) | Warm prototype allocations (bytes) |
|---|---:|---:|---:|
| ComplexF64 | 179,808 | 89,566 | 0 |
| Float64 | 89,904 | 0 | 0 |

The prototype uses caller-owned buffers and independent dense GEMMs. Its
warm allocation count measures the potential benefit of scratch reuse.
Choosing a public rule still requires a scratch ownership and lifetime
contract, scalar activity coverage and strided inputs. These probes have
no before/after throughput calibration. The Julia compilation counter
also excludes some Enzyme LLVM work.

## Reproduction

Use the recorded revision in `sessions.json` with the pinned project and
manifest in `environment/`. Their sole local dependency path points to
the repository root. Copy the report into the same relative location in
that checkout, then instantiate the environment with Julia 1.13.0. Set `JULIA_IMAGE_THREADS=1`,
`OPENBLAS_NUM_THREADS=1` and `OMP_NUM_THREADS=1`. Run each command in
`sessions.json` in a fresh process, substituting the environment path for
`TEST_ENV`. The compressed TOML files retain all samples, setup costs,
compiler counters and inferred-code attribution. Run `python3 verify.py`
here to check their digests, source identity and sample coverage.
