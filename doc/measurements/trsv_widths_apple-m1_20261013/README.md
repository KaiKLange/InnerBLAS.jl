# TRSV width and column grouping on Apple M1

L2-6 is closed as a documented register-budget exception, with defaults
retained. These probes compare existing explicit algorithms. They change no kernel,
profile or default. The default width is 64/sizeof(real(T)); the unroll count
is four for real and two for complex types. Alternatives halve W while
retaining U, or retain W and set U=1.

## Method and limits

StableRNG seed 927 supplies four BLAS types, orders 32, 96 and 256, and N/T/C
forms of an upper, non-unit-diagonal solve. Diagonal entries are 2n+2 to keep
the systems well conditioned. All 108 parameter cases pass bitwise equality
with Reference and zero warm-allocation checks. Bounds mode is automatic;
this is not a forced-bounds or exhaustive edge test. Lower/unit-diagonal,
strided, mixed-type and TRMV cases are outside the grid.

Each of the 36 input cases has eight sets of 25-ms Chairmarks trials,
alternating default/half-width/one-column and the reverse order. A trial
contributes its median sample time; the ratio is the median of paired
candidate/default trial ratios. Timed work includes copying the same right
hand side into x before every solve. That shared reset cost is not subtracted.

**The host was busy:** one-minute load snapshots were 25.9 before and 18.1
after the sweep. These readings include compilation and cannot attribute
interference to individual trials. Treat this as disturbed exploratory
evidence, not a calibrated comparison or a basis for changing defaults.
No affinity, thermal control, hardware counters or new native spill counts
are collected. CPU name describes the host, not an identified package-image
variant. Julia 1.13.0, Apple M1, one Julia thread.

## Ratios

Values below one favor the explicit alternative. The U parameter does not
control transposed TRSV's solve tile, so its T/C timings provide an approximate
unchanged-work control; they do not prove that narrowing has the same noise.

| Type | Order | Form | Half-width/default | One-column/default |
|---|---:|---|---:|---:|
| Float32 | 32 | N | 0.738 | 1.520 |
| Float32 | 32 | T | 0.856 | 1.006 |
| Float32 | 32 | C | 0.861 | 0.994 |
| Float32 | 96 | N | 0.990 | 1.712 |
| Float32 | 96 | T | 0.954 | 0.996 |
| Float32 | 96 | C | 0.954 | 1.018 |
| Float32 | 256 | N | 0.969 | 1.441 |
| Float32 | 256 | T | 1.101 | 1.000 |
| Float32 | 256 | C | 1.101 | 0.997 |
| Float64 | 32 | N | 1.014 | 1.886 |
| Float64 | 32 | T | 1.091 | 1.003 |
| Float64 | 32 | C | 0.949 | 1.001 |
| Float64 | 96 | N | 1.088 | 1.786 |
| Float64 | 96 | T | 1.110 | 1.000 |
| Float64 | 96 | C | 1.111 | 1.006 |
| Float64 | 256 | N | 1.017 | 1.380 |
| Float64 | 256 | T | 1.413 | 0.999 |
| Float64 | 256 | C | 1.414 | 1.001 |
| ComplexF32 | 32 | N | 0.751 | 1.393 |
| ComplexF32 | 32 | T | 0.945 | 0.999 |
| ComplexF32 | 32 | C | 0.943 | 1.000 |
| ComplexF32 | 96 | N | 0.922 | 1.299 |
| ComplexF32 | 96 | T | 0.812 | 1.001 |
| ComplexF32 | 96 | C | 0.820 | 1.013 |
| ComplexF32 | 256 | N | 0.995 | 1.305 |
| ComplexF32 | 256 | T | 0.707 | 0.999 |
| ComplexF32 | 256 | C | 0.705 | 0.999 |
| ComplexF64 | 32 | N | 1.012 | 1.394 |
| ComplexF64 | 32 | T | 0.821 | 1.001 |
| ComplexF64 | 32 | C | 0.830 | 0.995 |
| ComplexF64 | 96 | N | 1.060 | 1.345 |
| ComplexF64 | 96 | T | 0.886 | 0.990 |
| ComplexF64 | 96 | C | 0.892 | 1.000 |
| ComplexF64 | 256 | N | 1.090 | 1.349 |
| ComplexF64 | 256 | T | 0.926 | 1.001 |
| ComplexF64 | 256 | C | 0.927 | 1.000 |

Complex transposed cases suggest investigating half-width vectors further:
ratios span 0.705–0.945 in this run. Real transposed cases are mixed, including
regressions above 1.4 at order 256 for Float64. One-column N solves are slower
in every sampled case (ratios 1.30–1.89), so the register-budget count alone
does not justify reducing the default column grouping. T/C one-column controls
stay within about 1.8%, but the high host load still limits inference.

## Quieter confirmation and disposition

`confirm.jl` repeats the same grid and timing procedure in a fresh process;
only its output filename differs from `probe.jl`. All 108 parameter cases
again pass bitwise Reference and zero warm-allocation checks. One-minute load
is 2.54 before and 3.17 after, rather than 18–26. No benchmark ran concurrently
with the local test processes. The table summarizes confirmation ratios over
the three orders (and both T/C flags where applicable).

| Type | Form | Half-width min | Max | One-column min | Max |
|---|---|---:|---:|---:|---:|
| Float32 | N | 0.776 | 0.995 | 1.489 | 1.711 |
| Float32 | T/C | 0.827 | 1.103 | 0.996 | 1.002 |
| Float64 | N | 1.013 | 1.092 | 1.507 | 1.879 |
| Float64 | T/C | 0.925 | 1.417 | 0.999 | 1.001 |
| ComplexF32 | N | 0.751 | 0.998 | 1.297 | 1.382 |
| ComplexF32 | T/C | 0.707 | 0.945 | 0.999 | 1.001 |
| ComplexF64 | N | 1.013 | 1.085 | 1.345 | 1.394 |
| ComplexF64 | T/C | 0.828 | 0.928 | 0.998 | 1.001 |

The quieter run supports the same choice: retain the column grouping and
portable defaults, with the register-budget exception stated beside the
default. Narrower complex transposed tiles remain promising for explicit
profiles. Neither run establishes cross-target superiority or removes the
reported spill risk. For a future internal tile change, inspect generated
code, measure x86 targets and compiler/image costs, and validate full
edge/layout coverage. The logical register budget is a heuristic, not proof
of spilling or a timing model. Accepting the existing default is not a claim
that every case is optimal.

## Reproduction

From the repository root, with the benchmark environment instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/trsv_widths_apple-m1_20261013/probe.jl
```

The script writes `results.toml`, including every trial, parameters, source
and script hashes, load snapshots, CPU name, Julia version and thread count.
Preserve that record before rerunning. Run `confirm.jl` with the same flags
to write `confirmation.toml`. No hostname is collected.
