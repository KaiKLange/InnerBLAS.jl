# Repeated complex scalar-store comparison

This GEMM-6 experiment compares vector indexing with tuple indexing in the
two complex scalar-store helpers. The candidate is the same computation as
`candidate.patch`, installed as process-local methods by `confirm.jl`.
Production files, profile parameters and defaults remain unchanged.

## Correctness and allocation scope

Each variant checks 2,432 complete products with bounds checks forced on.
ComplexF32 and ComplexF64 use `Unpacked{32/sizeof(real(T)),2,3,2}`. StableRNG
seed 924 supplies real and imaginary input components separately. Output
column counts span zero through three full row tiles plus one; row counts
are two larger. Reduction depths are 0, 1, 3 and 17. All four combinations
of transpose and conjugate-transpose are checked.

Alpha is `0.7 + 0.2im`; beta is zero or `0.5 + 0.2im`, converted to the element
type. Beta-zero outputs start filled with NaNs. C is an interior view with
sentinel rows and columns. Each case checks bitwise Reference equality,
unchanged sentinels and zero warm allocation. Sentinels detect writes, not
out-of-bounds operand reads; this is not a guard-page test.

A further 596 direct-store cases per variant cover both complex types,
32- and 64-byte component vectors, every valid lane interval including empty
intervals, the count form and the interval form, and zero/nonzero complex
beta. They check complete backing-array equality against scalar lane
arithmetic and zero warm allocation. Other rows and columns remain unchanged.
This checks the interval helper used by triangular stores; it is not a
complete rank-k-driver validation.

## Timing protocol

Five fresh processes run baseline, tuple, baseline, tuple and baseline.
Each checks and times the same 24 TT cases as the initial product probe:
ComplexF32/ComplexF64, column counts 7, 17 and 31, two additional output rows,
depths 8 and 16, non-real alpha and beta=0 or 0.5. Seed 925 supplies matched
operands. A corresponding NN call computes the same logical product and
serves as an unchanged store-path control. Both forms pass bitwise Reference
and zero warm-allocation checks before timing.

Each case records six alternating TT/NN pairs of 40-ms Chairmarks trials.
C resets to its initial values before each trial; repeated calls within a
trial update C normally, with beta=0 or 0.5. No reset is timed. Each trial
contributes its median sample time. For each candidate process, divide its
six-trial median by the mean of the adjacent baseline process medians; the
case ratio averages the two candidate ratios. Report controls using the
same formula. Summaries across cases are descriptive, not confidence intervals.

Imports and driver compilation are excluded from first-call `@timed`
records. The first specialization for each complex type can compile helpers;
later cases share them. Allocated bytes include compiler work. These are
source-loaded measurements with `--compiled-modules=existing`, not normal
package-image startup or image-size measurements.

## Results and decision

All 120 timed process/case combinations pass both forms' bitwise and warm
allocation checks. Together, the two validation processes pass 4,864 full
products and 1,192 direct-store cases.

| Type | TT minimum | TT median | TT maximum | NN control minimum | NN control median | NN control maximum |
|---|---:|---:|---:|---:|---:|---:|
| ComplexF32 | 0.725 | 1.013 | 1.061 | 0.735 | 1.025 | 1.090 |
| ComplexF64 | 0.987 | 1.015 | 1.071 | 0.888 | 0.990 | 0.999 |

These results do not establish a tuple-store speedup. In particular, the
ComplexF32 order-17/depth-8/beta-zero apparent gain has almost the same NN
control shift. Some controls vary by more than 10%; do not interpret those
cases as store-specific gains or regressions. One-minute load snapshots span
2.9–4.3, but cannot explain individual trial disturbances. Method invalidation
and native-code placement also differ between processes, so unchanged control
source does not prove identical machine-code placement or isolate host load.

Retain vector indexing in production. The candidate passes the stated
numerical and allocation grid, but neither complex type has a repeated
median benefit here. This rejects adoption on the present evidence, not the
possibility of a benefit under better-controlled conditions or on another
CPU. A targeted follow-up needs stable controls and a consistent full-product
gain; x86 and the per-column closure tradeoff remain unmeasured.

### Per-case ratios

| Type | Columns | Depth | Beta | TT ratio | NN control ratio |
|---|---:|---:|---:|---:|---:|
| ComplexF32 | 7 | 8 | 0 | 0.984 | 1.078 |
| ComplexF32 | 7 | 8 | 0.5 | 0.982 | 1.090 |
| ComplexF32 | 7 | 16 | 0 | 1.011 | 1.069 |
| ComplexF32 | 7 | 16 | 0.5 | 0.954 | 1.024 |
| ComplexF32 | 17 | 8 | 0 | 0.725 | 0.735 |
| ComplexF32 | 17 | 8 | 0.5 | 0.980 | 0.973 |
| ComplexF32 | 17 | 16 | 0 | 1.036 | 1.057 |
| ComplexF32 | 17 | 16 | 0.5 | 1.038 | 1.025 |
| ComplexF32 | 31 | 8 | 0 | 1.061 | 1.061 |
| ComplexF32 | 31 | 8 | 0.5 | 1.021 | 1.013 |
| ComplexF32 | 31 | 16 | 0 | 1.017 | 1.017 |
| ComplexF32 | 31 | 16 | 0.5 | 1.014 | 1.025 |
| ComplexF64 | 7 | 8 | 0 | 1.006 | 0.888 |
| ComplexF64 | 7 | 8 | 0.5 | 1.067 | 0.983 |
| ComplexF64 | 7 | 16 | 0 | 1.069 | 0.978 |
| ComplexF64 | 7 | 16 | 0.5 | 1.071 | 0.988 |
| ComplexF64 | 17 | 8 | 0 | 0.989 | 0.980 |
| ComplexF64 | 17 | 8 | 0.5 | 0.996 | 0.992 |
| ComplexF64 | 17 | 16 | 0 | 0.995 | 0.992 |
| ComplexF64 | 17 | 16 | 0.5 | 0.987 | 0.996 |
| ComplexF64 | 31 | 8 | 0 | 1.012 | 0.967 |
| ComplexF64 | 31 | 8 | 0.5 | 1.018 | 0.998 |
| ComplexF64 | 31 | 16 | 0 | 1.021 | 0.997 |
| ComplexF64 | 31 | 16 | 0.5 | 1.021 | 0.999 |

### First-call observations

The table describes the first TT call per type in each process. MB denotes
1,000,000 allocated bytes, averaged over baseline or candidate processes.

| Type | Variant | Elapsed seconds range | Allocated MB |
|---|---|---:|---:|
| ComplexF32 | baseline | 11.70–13.64 | 137.57 |
| ComplexF32 | tuple | 10.66–11.12 | 140.36 |
| ComplexF64 | baseline | 12.16–13.71 | 855.37 |
| ComplexF64 | tuple | 13.63–14.03 | 852.18 |

Tuple stores add about 2.0% to the ComplexF32 first-call allocation count and
reduce ComplexF64's by about 0.4%. Elapsed times overlap or vary substantially;
these observations establish no startup improvement. Compilation costs and
warm kernel allocation are separate: the latter is zero in every checked case.

## Reproduction

From the repository root, with Julia 1.13.0 and the benchmark environment
instantiated:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
script=doc/measurements/gemm_scalar_store_apple-m1_20261013/confirm.jl
for variant in baseline tuple; do
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=yes "$script" "$variant" validate "$variant-check"
done
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" baseline time b1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" tuple time a1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" baseline time b2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" tuple time a2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$script" baseline time b3
```

The seven `confirm-*.toml` records retain case parameters, every trial or validation
count, compiler/host metadata, load snapshots and source hashes. CPU name
describes the host, not a proven active package-image target. The shared M1
has no core-affinity or thermal control. Records contain no hostname.
