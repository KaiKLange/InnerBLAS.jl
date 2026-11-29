# Single-precision Enzyme matrix budgets on Apple M1

Each row is a fresh Julia 1.13.0 process with Enzyme 0.13.216. All eight
workloads used order 65 and 17 columns, seed 831, the public Fast algorithm,
one Julia thread and one BLAS thread. The first AD call and ten subsequent
calls passed the directional derivative or real adjoint identity check.
The Float32 oracle uses Float64, and the ComplexF32 oracle uses ComplexF64.
The normwise tolerance was 8 × 65 × eps(Float32) on these well-conditioned
inputs. The warm allocation range covers all ten calls after restoring every input.
First-call elapsed time includes compilation and is sensitive to host load.

| Kernel | Mode | Type | First AD call (s) | Warm allocated bytes | Peak process RSS (MiB) |
|---|---|---|---:|---:|---:|
| sycong! | forward | ComplexF32 | 410.9 | 229,312 | 1800 |
| sycong! | forward | Float32 | 197.4 | 84,864 | 1800 |
| sycong! | reverse | ComplexF32 | 138.5 | 371,312 | 1852 |
| sycong! | reverse | Float32 | 84.6 | 173,360 | 1659 |
| trsm! | forward | ComplexF32 | 107.5 | 84,400 | 1776 |
| trsm! | forward | Float32 | 70.2 | 27,056 | 1388 |
| trsm! | reverse | ComplexF32 | 133.9 | 20,048 | 1637 |
| trsm! | reverse | Float32 | 89.6 | 11,344 | 1463 |

## Reusing the symmetric-congruence intermediates

The forward prototype expands both symmetric matrices and reuses six dense
buffers. Each call checks the stored lower triangles of the primal and
tangent against the explicit matrix formulas. Setup is timed separately.
The reported retained bytes below count the six buffers and exclude the
Julia objects that own them.

| Type | Retained buffer bytes | Extra GEMM workspace (bytes) | Warm prototype allocations (bytes) |
|---|---:|---:|---:|
| ComplexF32 | 89,904 | 0 | 0 |
| Float32 | 44,952 | 0 | 0 |

The prototype uses caller-owned buffers and independent dense GEMMs. Its
warm allocation count measures the potential benefit of scratch reuse.
Choosing a public rule still requires a scratch ownership and lifetime
contract, scalar activity coverage and strided inputs. These probes have
no before/after throughput calibration. The Julia compilation counter
also excludes some Enzyme LLVM work.

## Reproduction

Use the recorded revision in `sessions.json` with the pinned project and
manifest in the [baseline environment](../environment/Project.toml). Their sole local dependency path points to
the repository root. Copy the report into the same relative location in
that checkout, then instantiate the environment with Julia 1.13.0. Set `JULIA_IMAGE_THREADS=1`,
`OPENBLAS_NUM_THREADS=1` and `OMP_NUM_THREADS=1`. Run each command in
`sessions.json` in a fresh process, substituting the environment path for
`TEST_ENV`. The compressed TOML files retain all samples, setup costs,
compiler counters and inferred-code attribution. Run `python3 verify.py`
here to check their digests, source identity and sample coverage.
