# Measurement evidence

This directory holds reproducible experiments: scripts, raw timings, environment
metadata, generated code, and reports. A record describes its named source,
parameters, inputs, and environment. It is not a specification of the current
branch. The [implementation guide](../implementation_plan.md) describes current
behavior and proposed work; kernel docstrings define call contracts.

## Reading a comparison

Use matched cases with the same dimensions, scalars, layout, arithmetic
parameters, Julia target, package-image partition count, and caller count.
Read the method and limits before using a ratio. Minimum, median, and median
of paired ratios are different statistics and need not agree numerically.
Source revisions and baseline/candidate filenames identify experimental inputs;
they are retained for reproducibility, not as a development sequence.

A warm same-process comparison can isolate a variant while differing from a
package-image call. Low-power, unpinned, or interactive desktop measurements
can rank candidates within a controlled run but do not establish a calibrated
peak. Check per-case controls, allocation and accuracy status, and calibration
drift. A passing timing check does not replace bounds-checked correctness tests.

Raw data and source fingerprints are preserved. Reports consolidate the
interpretation; rerunning a script against a different source produces new
evidence. Use a separate output location where supported. Otherwise copy the
measurement directory or preserve its outputs before running a script that
overwrites them. Run timings sequentially, without a test or compilation job
competing for the same machine.

## Evidence for current design choices

| Subject | Records | Scope and remaining work |
| --- | --- | --- |
| GEMM row-load blocks | [x86 and code inspection](gemm_row_blocks_20261010/README.md), [M1 every-KB timings](gemm_row_blocks_m1_20261010/REPORT.md) | Block size depends on precision and tile; two principal shapes do not establish a universal optimum |
| Portable Float64 blocks | [32-byte blocks](default_row_blocks_skylake-avx512_20261011/README.md) | Separate GEMM and transposed rank-k thresholds |
| NEON packing | [M1 threshold sweep](bysize_thresholds_apple-m1_20261011/README.md) | GEMM and rank-k, one caller; broader layouts, scalars, CPUs, and callers remain useful |
| x86 packing | [BySize fallback comparisons](bysize_thresholds_skylake-avx512_20261009/README.md) | Compare against the blocked unpacked fallback, not one whole-inner-dimension call |
| TRSM selection | [left](trsm_left_skylake-avx512_20261008/README.md), [stride](trsm_stride_skylake-avx512_20261007/README.md), [right alignment](trsm_right_skylake-avx512_20261008/README.md) | Xeon measurements; NEON thresholds need a dedicated sweep |
| Concurrent GEMM | [M1](gemm_callers_m1_20261005/REPORT.md), [Xeon](gemm_callers_skylake-avx512_20261005/REPORT.md) | Shared-cache and scheduling effects require caller-specific calibration |
| Compilation cost | [profile first calls](first_calls_skylake-avx512_20261009/README.md) | Explicit profiles can compile on first use; compare specialization cost with steady-state gains |
| Complex dot parameters | [M1](zdot_tuning_m1_20261001/REPORT.md), [x86](zdot_tuning_skylake-avx512_20261001/REPORT.md) | Reduction parameter changes also change arithmetic association |

The tables in `src/tuning.jl` define current profile values. Reports need not
repeat those values; they should state what was measured and the limits of
that evidence. Local prototype functions remain experiments unless exposed by
the package's public API.
