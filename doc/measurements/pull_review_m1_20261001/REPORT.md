# Review of f4b7052 to 207e3e0 on Apple M1

## Findings

### P2: normal-data nrm2 is slower

The new main branch takes 7% longer for Float64 and 11% longer for
ComplexF64 norms of ordinary random data at 4,096 and 65,536 elements.
Float32 and ComplexF32 regress by about 4–5%. The difference repeats across
alternating old/new measurement order, with no allocations in the measured
calls. This is a regression in the common input case, despite the gain for
very small components.

The isolated comparison identifies two contributions:

| Change, relative to 0f29e79 | Float64 normal | ComplexF64 normal |
| --- | ---: | ---: |
| c08565b, classified groups | 1.047–1.048 | 1.084 |
| 207e3e0, current | 1.070–1.071 | 1.107–1.108 |

Ratios are new time / old time at 4,096 and 65,536 elements. The classification
change adds state and a mode branch at `src/level1/nrm2_vectorized.jl:195`.
The subsequent short-input path at line 164 also changes the generated
code for long inputs. For Float64, the ordinary medium-data inner loop in
the saved assembly grows from 82 instructions and four stack memory
instructions at c08565b to 104 instructions and seven stack memory
instructions on current main, while both perform eight vector FMAs.
This supports a register-allocation cost in the latter change; it does not
attribute all of the measured slowdown to one branch or instruction.

Recommendation: separate the short-input path and uncommon classified mode
from the ordinary loop sufficiently to preserve its generated code, then
repeat the paired measurements. Keep the small-input and small-component
benefits where possible. No source fix was made during this review.

### P3: the assembly inspector misses Apple anonymous blocks

`dev/asm.jl:132` recognizes `%bb.N:` comments introduced by `#` or `//`.
Apple LLVM uses `; %bb.N:`. Consequently, an anonymous exit block can be
included in the preceding loop's instruction range. For example, the saved
`level1_m1_20260930/implemented_axpy_ComplexF64.s` has an exit block at
lines 115–116 containing `mov x9, x10`, which the parser folds into the loop.
Recognize the semicolon form as another block delimiter. This affects the
inspection report, not kernel execution. The nrm2 assembly above was read
directly rather than relying on this parser.

## Performance summary

Representative times at 4,096 elements, in nanoseconds per call. These are
medians of four per-round minima; ratios are medians of paired round ratios.
The scalar parameters of update kernels are real. Full results, including
short lengths, offsets and both stride signs, are in `summary.csv`.

| Kernel and input | Old | New | New / old |
| --- | ---: | ---: | ---: |
| nrm2 Float64, normal | 1771.5 | 1894.4 | 1.069 |
| nrm2 ComplexF64, normal | 3395.8 | 3755.9 | 1.106 |
| nrm2 Float64, very small components | 7156.2 | 5608.2 | 0.783 |
| nrm2 ComplexF64, very small components | 14020.5 | 11062.5 | 0.789 |
| dotc ComplexF64, contiguous | 2909.7 | 2907.4 | 0.999 |
| dotc Float64, stride 2 | 1746.1 | 1579.8 | 0.904 |
| dotc ComplexF64, stride 2 | 5875.0 | 3991.0 | 0.679 |
| iamax Float64, random | 1400.0 | 1197.0 | 0.855 |
| iamax ComplexF64, random | 2637.5 | 2298.6 | 0.872 |

`iamax` also improves for increasing inputs. Float32 `iamax` is about twice
as fast at 65,536 elements. Contiguous dot and asum are essentially unchanged.
Real misaligned elementwise kernels often improve substantially.

There is a smaller alignment tradeoff for complex updates. A focused repeat
with longer timed batches found that a ComplexF64 output offset by one
element makes real-factor `scal!` about 7–8% slower at 256 elements and
3–4% slower at 512. `axpby!` is about 3–4% slower at 256 and 2% slower at 512.
This is roughly a few to ten nanoseconds per call, and shrinks at larger
lengths. The new alignment head is entered from 4 KiB. An initial short
measurement suggested much larger losses, but individual samples were
too close to the clock resolution; those estimates are not used here.
Independent input/output offsets are included in `updates_repeat.csv`.

## Review and validation scope

Read the production, reference, parameter/checking, SIMD, harness and assembly
tool changes. No kernel correctness defect was confirmed by this review.
All 252 benchmark workload output comparisons agree bit for bit, including
their actual strides and alignment. The final broad run has 2,016 timing
records and no allocation flags. This covers the specified workloads, not
all possible supported inputs. Tests were not run, as requested.

The latest pulled commit was 207e3e0 and its Linux CI run was successful:
https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/36953835951

## Method and limitations

Apple M1, Julia 1.12.7, one Julia thread, one BLAS thread, native compilation.
Low Power Mode was enabled; CPU affinity was not set. The desktop remained
active. Treat these as paired regression measurements, not peak hardware
rates or a comparison with the pinned Skylake measurements.

The old package source is extracted from Git into a temporary directory and
included inside a separate module. The current package and baseline therefore
run in the same process with identical inputs, dependencies and timing code.
The benchmark does not use either revision's measurement harness. Both
versions are warmed and compilation is excluded by Chairmarks. Each case
alternates measurement order across four rounds, with 12 ms requested per
variant per round. Reductions permit repeated calls. Updates restore their
inputs outside timing and use a fixed number of copies shared by both
versions. Input seed is `Xoshiro(17+n)`. The small-component profile scales
random values by `sqrt(floatmin(real(T)))`.

The focused nrm2 run compares 0f29e79, c08565b and current main over six
alternating rounds with 25 ms per variant. It records 288 timings. Its saved
assembly uses the actual default parameters: W=8/U=2 for Float64 and
W=4/U=2 for ComplexF64.

The focused update repeat uses six alternating rounds and 16 calls per timed
batch before restoring, avoiding sub-microsecond clock quantization. Values
remain ordinary finite numbers during these calls. It records 384 timings.
The repeat uses the original f4b7052 baseline. No tests, kernel edits,
commits or pushes were made for this review.

## Reproduce

Run from the repository root at 207e3e0, one process at a time:

```sh
review_base=$(mktemp -d)
classify_before=$(mktemp -d)
classify_after=$(mktemp -d)
git archive 0c345db src | tar -x -C "$review_base"
git archive 56c2e03 src | tar -x -C "$classify_before"
git archive 9e0e38e src | tar -x -C "$classify_after"
julia --startup-file=no --project=bench -t 1 doc/measurements/pull_review_m1_20261001/compare.jl "$review_base"
julia --startup-file=no --project=bench -t 1 doc/measurements/pull_review_m1_20261001/nrm2_isolate.jl "$classify_before" "$classify_after"
julia --startup-file=no --project=bench -t 1 doc/measurements/pull_review_m1_20261001/updates_repeat.jl "$review_base"
python3 doc/measurements/pull_review_m1_20261001/summarize.py
```

`nrm2_assembly.jl` regenerates only the saved assembly using the same two
source-directory arguments as `nrm2_isolate.jl`. Environment details are in
`compare_metadata.toml`; the measurement timestamp is UTC.
