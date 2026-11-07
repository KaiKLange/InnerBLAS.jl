# Measurements previously recorded in the implementation plan

These observations were copied from `doc/implementation_plan.md` at commit
`d47da93` during the 7 November 2026 prose review. They explain why experiments
remain open; they are not new measurements or current performance guarantees.
Unless a report is linked, the plan did not retain a complete source revision,
command, calibration record or uncertainty estimate. Most unlinked observations
name a Xeon W-2145. Ratios below use the direction stated in each row.

## Register tiles, panels and packing

| Comparison | Recorded observation and scope |
| --- | --- |
| Four-column Cholesky panel versus default | Slower from order 64 for all four BLAS types on x86, and at nearly every ComplexF32 order. See the [x86 report](2026-11-03_x86_level1_level2.md). |
| Narrow GEMM tiles | AVX2 candidate/default time ratio 0.67–1.05. The plan did not identify the individual shapes. |
| GEMV unroll 8 versus 4 | Candidate/default time ratio 0.80–0.92 for T/C with AVX-512 and AVX2; 1.00–1.18 for N with AVX2. Arithmetic bits agreed. |
| GEMM dot route for two or strided rows | Candidate/default time ratio 0.26–0.90 on narrow Xeon shapes; non-unit-stride row kernels required about 1.8 MB of serialized code and data. |
| Thin real products beyond L2 | Packed/unpacked time ratio reached 1.81 for Float64 and 1.60 for Float32 at 2048 or 4096 rows. |
| Both-transposed AVX-512 GEMM without workspace | Profile/default time ratio 1.28–1.37 for Float32 orders 512 and 1024; half-vector row blocks gave 1.47–1.51. |
| Widened real rank-k | Packed calls were 1.3–3.7 times faster for Float32 storage computed in Float64 at 8–47 rows. |
| Both-transposed GEMMT threshold | Candidate/default time ratio 0.44–0.97 on most tested shapes, with regressions up to 1.11. |
| Power-of-two POTRF leading dimension | Time was 1.08–1.14 times the padded layout at Float64 orders 256 and 512. |

## Triangular and composed kernels

| Comparison | Recorded observation and scope |
| --- | --- |
| M1 unpacked ComplexF64 TRSM with strided A | Worst slowdown 17.8% in the [upper/unit/T/C view grid](2026-10-30_m1_trsm_flagviews.md). The [packing diagnostic](2026-10-30_m1_trsm_packing_diagnostic.md) reproduced the loss with 48 right-hand sides, while forced packing lost with seven. |
| Transposed-left real TRMM tiles versus lane kernel | Tiles were 1.14–1.41 times faster at orders 384–768 on Xeon. Packing was 1.23–2.01 times faster from order 384 with 16–32 columns; Float64 1024×32 gave 1.90. |
| Packed TRMM diagonal blocks | Occupied 0.28–0.65 of total time. Float32 throughput was about 27 multiply-adds/ns versus 45–56 elsewhere; the estimated whole-call benefit of a faster diagonal block was 1.1–1.35 times. |
| Transposed-left TRSM block versus plain step | Time ratios 1.87 for Float32 and 1.52 for Float64, attributed to address reloads and permutations. Complete Float32 solves gave 1.19–1.57. |
| Padded, non-inlined TRSM remainder solve | First-call compilation improved by a factor of 1.4–2.6 with equal bits. ComplexF32 remainders were 21–33% faster, but the image grew by 25.6 MB. |
| Fused rank-2k proxy | `syr2k!` took 0.98–1.03 times two `gemmt!` calls. A single `syrk!` with inner dimension 2k was 1.28–1.57 times faster at Float64 k=16, n=256–2048; 1.05–1.18 at k=64; tied at k=256. This was a proxy, not an implemented fused rank-2k kernel. |
| Shared-A GEMV column pairs versus GEMM route | Pair/GEMM time ratio 1.18–1.51 for Float32 T, 80–128 columns and 16 batch columns. A separate note estimated a potential 1.6–2.0 factor for an N pair kernel that preserves separate-call bits. |
| GER versus an LLVM-compiled plain loop | GER/loop time ratio 1.03–1.14 for 64–256 KiB matrices; Float64 1024×16 gave 1.12. |
| Recursive LU panels | Slower than default panels from order 256 on Xeon. The complete recursive algorithm and recursive panels were separate experiments. |
| Blocked Fast TRSM | Lost on some 256–384 order cases with 16 right-hand sides, on right-normal solves and at individual measured-profile shapes. See [design measurements](design_measurements.md#open-work). |

## Compilation and measurement conditions

The plan recorded a 434 MB Xeon package image and 0.67 s load time without a
complete measurement record. It also recorded up to a 1.22 time ratio between
images of unchanged source for right TRMM/TRSM at orders 128–512 and Float32
transposed TRSV. The [x86 audit](2026-11-06_x86_audit.md) compared the branch-layout
option `-x86-branches-within-32B-boundaries`; those results apply to its recorded
compiler and CPU.

The plan's sub-1% QR alignment-head difference, norm candidates that failed to
transfer between M1 and x86, and congruence route differences already have
qualified reports: [M1 Level 1](2026-11-03_m1_level1.md),
[x86 Level 1/2](2026-11-03_x86_level1_level2.md),
[M1 Fast choices](2026-11-04_m1_current.md), and
[M1 congruence screening](2026-11-01_m1_sycong.md).
The [7 November audit](2026-11-07_m1_simplification/README.md) supersedes the
plan's older request to obtain initial weighted row-shape measurements.

[The current plan](../../doc/implementation_plan.md) contains only the remaining
validation and implementation work. Historical CI failures and local test
runtimes are kept in [the CI history](../../doc/history/ci_runtime_observations.md).
