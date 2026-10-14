# GEMV masked row tails on Apple M1

L2-16 is closed as a measured performance/code-size tradeoff. The production
masked pass remains in use. An unmasked binary decomposition is faster in
this real-type sample, but specializing every possible remainder increases
the dispatcher code substantially. This decision does not claim the masked
pass is the fastest implementation.

## Method and results

`probe.jl` compares the production partial-row helper with full vectors plus
power-of-two pieces for the final vector. Both traverse columns once and
preserve each output's FMA order. The candidate dispatches the run-time
remainder to a static specialization. It exists only in this probe.

StableRNG seed 930 supplies Float32/Float64 inputs. All 1,800 implementation
cases pass bitwise Reference and zero warm-allocation checks: widths 4/8/16,
zero to two whole vectors, every nonzero partial width, 1/3/17 columns,
alpha=-0.7 and beta=0/0.3. Beta-zero outputs start with NaNs. Zero columns are
outside this helper's production precondition and use the public quick return.
Complex types, arbitrary strides and general exceptional inputs are outside
this experiment. Bounds checks are automatic.

Timings use eight alternating pairs of 40-ms Chairmarks trials per case;
each trial contributes its median sample. Ratios are medians of paired
binary/masked times. Values below one favor the binary candidate.

| Type | Rows | 32 columns | 256 columns | 1024 columns | Masked instruction lines | Binary instruction lines |
|---|---:|---:|---:|---:|---:|---:|
| Float32 | 7 | 0.909 | 0.876 | 0.884 | 190 | 253 |
| Float32 | 23 | 0.706 | 0.546 | 0.503 | 398 | 1159 |
| Float64 | 7 | 0.902 | 0.835 | 0.828 | 213 | 275 |
| Float64 | 23 | 0.897 | 0.729 | 0.888 | 280 | 831 |

The saved native listings include the entire helper and its run-time remainder
dispatch. Instruction-line counts are not byte sizes, spill counts or package
image measurements. The 23-row cases emit about three times as many lines.
These are isolated tail timings, not whole-product speedups. Julia 1.13.0 on
Apple M1, one Julia thread; one-minute load was 2.30 before and 2.58 after,
including compilation. There is no affinity, thermal control or x86 evidence.

A future alternative should bound the dispatch/code-size cost and measure
whole products, short calls, complex types, compiler time and package-image
size before adoption. It also needs forced-bounds, protected-memory and full
layout/scalar validation. The current disposition accepts the compact masked
implementation; these are criteria for a future optimization, not completed
validation of this candidate.

## Reproduction

From the repository root with the benchmark environment instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/gemv_masked_tails_apple-m1_20261013/probe.jl
```

Preserve `results.toml` and the native listings before rerunning. The record
contains every trial, source/script hashes, CPU name and load snapshots.
CPU name identifies the host, not the package-image variant. No hostname is
collected. Native listings depend on the Julia/LLVM version.
