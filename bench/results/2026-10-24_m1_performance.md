# M1 performance measurements, 2026-10-24

The strongest opportunities in this sample are algorithm selection and workspace
use: blocked QR, packed real transposed TRMM, and workspace-backed SYMV/HEMV.
The current GEMM paths are generally competitive with the tested OpenBLAS build.
The measurements do not support replacing them wholesale with Vectorized GEMM
or selecting the NEON profile for every shape.

These are exploratory measurements. Both runs exceeded the harness's 5% drift
limit: **9.35% for the baseline and 5.27% for the variants**. The larger gains
below repeat in all three variant passes, but small differences and absolute
throughput need confirmation on a quieter host. No kernel implementation or
default was changed.

## Conditions and validation

- Apple M1, MacBookAir10,1, 8 GiB RAM; AC power and normal power mode during
  both measurement runs. Background load was substantial and variable.
- Source: `c6174266ee2381f3c1ddf1a21dca21def6a60ef7`. Each record includes the
  uncommitted-file fingerprint, and each run confirmed that its source stayed
  unchanged. Uncommitted files were review artifacts and benchmark drivers.
- Julia 1.13.0, normal optimization and automatic bounds checks, no startup
  file, one Julia caller, one BLAS thread, `JULIA_IMAGE_THREADS=1`.
- OpenBLAS 0.3.30, ILP64, runtime core `neoversen1`, through Julia's
  libblastrampoline. This is a comparison with that build, not with Accelerate
  or every available M1 library.
- Optimized JIT compilation with `--compiled-modules=existing`. No InnerBLAS
  package image was loaded (`image_threads=0`, target unknown). An initial full
  image build was stopped after about nine minutes as memory/I/O pressure
  increased; this is not a clean measurement of precompilation cost.
- Three shuffled passes, alternating baseline backend order, 80 ms Chairmarks
  budget per row, warm-cache measurements. Outputs that are read are restored
  outside the timed call. Workspace allocation is also outside timing.
- Full calibration before and after each run, using the same calibration
  buffers. Arithmetic peak calibration was stable; the overall drift gate also
  includes bandwidth. There is no core pinning on this heterogeneous CPU.
- 408 baseline timing rows and 408 variant timing rows. All numerical checks
  passed, and every timed configuration was allocation-free. Baseline results
  were checked on each pass; the variants checked each of their 136 seeded
  configurations once and reused that validation for identical inputs in later
  passes. The harness uses higher-precision checks, sampling entries of larger
  matrices; these are not exhaustive correctness tests.

Times below are the median of the three per-pass medians. Ranges are the minimum
and maximum of those three medians, not confidence intervals. Comparisons in
the recommendations use the same variant run, rather than mixing its quieter
timings with the baseline.

## Observations at the measured revision

### 1. Make blocked QR the easy performance choice for larger matrices

| Square QR | Public unblocked default | Explicit blocked | Speedup |
|---|---:|---:|---:|
| Float64, 128 | 193.75 us | 175.46 us | 1.10x |
| ComplexF64, 128 | 715.60 us | 507.63 us | 1.41x |
| Float64, 512 | 14.777 ms | 6.671 ms | 2.22x |
| ComplexF64, 512 | 44.916 ms | 21.959 ms | 2.05x |

At order 512, the real ranges were 14.496–15.423 ms unblocked and
6.646–6.756 ms blocked; the complex ranges were 44.807–45.793 ms and
21.788–22.545 ms. These are well-separated despite host noise. Substituting the
NEON GEMM profile inside blocked QR did not produce a convincing additional gain.

Use `blocked_geqrf(T)` with its queried workspace for larger current workloads.
`Fast()` now provides this blocked/unblocked choice. Further threshold and
rectangular-shape measurements are tracked in the implementation plan.
There is no need to make blocked QR match the unblocked default's trailing bits.
Keep the existing algorithms available as explicit choices.

Relevant code: [the two QR algorithms](../../src/level3/geqrf_unblocked.jl) and
[the block application](../../src/level3/geqrf_blocked.jl). The standard harness
already benchmarks explicit blocked QR, so its baseline results alone would
hide this opportunity in the public default.

### 2. Tune TRMM packing by type, operation and shape

All these cases use a lower triangle, left multiplication, a non-unit diagonal,
and a square output. `T` means transpose, without conjugation.

| TRMM case | No workspace, default | Workspace, default | Explicit default packed |
|---|---:|---:|---:|
| Float64 N, 128 | 112.88 us | 106.04 us | 107.10 us |
| Float64 T, 128 | 178.00 us | 170.71 us | 112.17 us |
| Float64 N, 512 | 6.021 ms | 4.571 ms | 4.606 ms |
| Float64 T, 512 | 8.416 ms | 8.271 ms | 4.353 ms |
| ComplexF64 T, 128 | 341.13 us | 436.08 us | 435.67 us |
| ComplexF64 T, 512 | 19.113 ms | 21.437 ms | 21.943 ms |

For real transposed TRMM at 512, explicit packing is **1.93x faster** than
the default without workspace. Its pass range was 4.309–4.421 ms, against
8.015–8.638 ms. The workspace default does not select packing for this real
transposed path because it retains its lane-summed order; explicit Packed uses
the reference order instead. `Fast()` now selects this path above explicit thresholds.

Conversely, the current automatic packing decision for complex transposed
TRMM costs about 28% at 128 and 12% at 512 relative to the no-workspace path.
The [packing predicate](../../src/level3/trmm_packed.jl) uses the order cutoff
64 for eligible left-side calls. An M1 profile should distinguish real/complex
and transposed/stored operands, and account for the number of right-hand sides.
Sweep narrow rectangular outputs before changing a cutoff; these measurements
do not cover them, right-side multiplication, upper triangles, or adjoints.

The explicit default and NEON packed GEMM algorithms have identical parameters
for the two measured types. Their TRMM timing differences here are repeat noise,
not evidence for different register tiles.

### 3. Reuse workspace for repeated SYMV/HEMV with nonzero beta

| Lower-triangle matrix-vector product | No workspace | Workspace | Speedup |
|---|---:|---:|---:|
| Float64, 128 | 3.250 us | 1.959 us | 1.66x |
| Float64, 512 | 52.417 us | 27.062 us | 1.94x |
| ComplexF64, 128 | 10.375 us | 7.125 us | 1.46x |
| ComplexF64, 512 | 164.459 us | 110.083 us | 1.49x |

Here beta is 0.5. The [workspace path](../../src/level2/symv_vectorized.jl)
accumulates by columns; without it the row-block path reads stored elements
twice. A reusable workspace in higher-level repeated operations is an immediate
improvement. These ratios do not apply to beta zero, where a suitable output
already serves as the accumulator.

Even with workspace, real SYMV took 1.3–1.7x OpenBLAS's baseline time; complex
HEMV was faster than OpenBLAS. Profile the real column-group loop next, including
group width, loads and accumulator traffic. The present data does not identify
which instruction or loop change would close that remaining gap.

### 4. Refresh selected GEMM thresholds, not the entire kernel family

- Float64 NN with output 32x32 and k=2048: default 137.00 us; NEON BySize
  111.58 us; explicit Unpacked 108.58 us. NEON's choice is about 1.23x faster
  than the default. Its BySize policy retains the stated block association;
  standalone Unpacked is a separate arithmetic choice.
- Float64 TT, 32 cubed: default 1.959 us versus NEON 2.500 us. The NEON profile
  packs too early for this sampled shape.
- ComplexF64 TT, 128 cubed: default 396.38 us versus NEON 441.98 us. Explicit
  NEON Packed takes 397.52 us: its current TT threshold delays packing here.
- At 512 cubed there was no consistent large benefit from replacing the
  default with NEON. For these types their packed tile and block parameters
  are already the same; the policies and, for real Unpacked, row-load blocking
  differ.

Use these as seed cases for a focused sweep of
[the NEON thresholds](../../src/tuning.jl), with held-out shapes and a quieter
repeat. Do not adopt the profile blindly or change portable defaults from this
single-host sample.

The tested `Vectorized(T; unroll=2)` GEMM is not an M1 shortcut for stored NN
operands: with output 8x8 and k=2048, it took 17.08 us versus 8.96 us for the
real default, and 53.92 versus 40.08 us for complex. At output 32x32 it took
256.33 versus 137.00 us for real, and 928.88 versus 472.92 us for complex.
Other widths and transposed-A dot paths were not tested by this comparison.

## Baseline context

Across the sampled square GEMMs, the ratio of InnerBLAS time to OpenBLAS time
was 1.00–1.37 for Float64 and 0.77–1.06 for ComplexF64. Most real cases were
within roughly 10%; the 32-cubed TN case was the larger exception. Given the
disturbed run, differences close to parity should not determine priorities.
GEMV consistently favored InnerBLAS in this sample. Cholesky and explicit
blocked QR were broadly competitive, with some clear small-matrix wins.

For `Fast()`, prioritize the measured algorithm choices above before building
new microkernels. This experiment shows gains from changing QR/TRMM algorithms;
it does not measure the general cost of reproducibility or prove that relaxing
every kernel's association would help.

## Reproduction and artifacts

From the repository root with the benchmark environment instantiated, run the
two drivers sequentially:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto bench/m1_focus.jl
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto bench/m1_variants.jl
```

The actual runs used a temporary depot overlay ahead of the user's normal
depot. No kernel tuning parameters were read from the environment. The scripts
record the Julia, package, source, backend, power and calibration metadata and
the algorithms of every variant. Repeat on AC power without competing work.

- [Baseline driver](../m1_focus.jl)
- [Variant driver](../m1_variants.jl)
- [Baseline medians and ranges](2026-10-24_m1_baseline.csv)
- [Variant medians and ranges](2026-10-24_m1_variants.csv)
- [Baseline raw record](../../doc/measurements/m1-focus_apple-m1_20261024_paired_c1_55163ee8.toml)
- [Variant raw record](../../doc/measurements/m1-variants_apple-m1_20261024_innerblas_c1_21ef1cbe.toml)

Raw records are local generated files under the repository's ignored
`doc/measurements/` directory. The CSV summaries and this report preserve the
main evidence in version control. Coverage is Float64 and ComplexF64 only;
Float32, narrow/dual/integer types, generic strided layouts, triple products and
derivatives require separate measurements.

Open measurement and optimization work is tracked in the
[implementation plan](../../doc/implementation_plan.md).
