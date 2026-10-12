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

For harness TOML rows with `policy = "rounds"`, the throughput headline uses
`seconds_slowest_min`: the minimum, across rounds, of the slowest caller in
each round. `seconds_min` is a fastest-call latency diagnostic. A record that
lacks `seconds_slowest_min` cannot supply that headline; a slowest-caller
median is a different statistic, not a reconstruction of the minimum. Compare
backend rows only when their protocol version, policy, batch size, and cache
regime agree. The report excludes incompatible pairs and disturbed runs.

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
| GEMM register tiles | [real AVX2](gemm_tile_skylake-avx512_20261004/REPORT.md), [complex AVX2](gemm_complex_tile_skylake-avx512_20261004/REPORT.md), [real AVX-512](gemm_packed_skylake-avx512_20261004/REPORT.md), [complex AVX-512](gemm_complex_packed_skylake-avx512_20261004/REPORT.md) | Xeon W-2145 with explicit targets; NEON tile selection has no reproducible sweep |
| GEMM row-load blocks | [x86 and code inspection](gemm_row_blocks_20261010/README.md), [M1 every-KB timings](gemm_row_blocks_m1_20261010/REPORT.md) | Block size depends on precision and tile; two principal shapes do not establish a universal optimum |
| Portable Float64 blocks | [32-byte blocks](default_row_blocks_skylake-avx512_20261011/README.md) | Separate GEMM and transposed rank-k thresholds |
| NEON packing | [M1 threshold sweep](bysize_thresholds_apple-m1_20261011/README.md) | GEMM and rank-k, one caller; broader layouts, scalars, CPUs, and callers remain useful |
| x86 packing | [shape sweep](bysize_thresholds_skylake-avx512_20261008/README.md), [blocked fallback](bysize_thresholds_skylake-avx512_20261009/README.md), [transposed A](gemm_rows_transposed_skylake-avx512_20261009/README.md), [both transposed](gemm_both_skylake-avx512_20261009/README.md), [complex scalar row loads](gemm_register_file_20261010/README.md) | Entry-specific evidence complements the broad sweep; the portable Float64 block record covers its two row-load thresholds |
| GEMM full-row loads | [M1 masks and complete products](gemm_full_tile_masks_apple-m1_20261012/README.md) | Unmasked full tiles improve partial column groups in the recorded M1 shapes; x86 timing remains open |
| TRSM selection | [size](trsm_thresholds_skylake-avx512_20261007/README.md), [left](trsm_left_skylake-avx512_20261008/README.md), [stride](trsm_stride_skylake-avx512_20261007/README.md), [right alignment](trsm_right_skylake-avx512_20261008/README.md) | Xeon measurements; NEON thresholds need a dedicated sweep |
| Concurrent GEMM | [M1](gemm_callers_m1_20261005/REPORT.md), [Xeon](gemm_callers_skylake-avx512_20261005/REPORT.md) | Shared-cache and scheduling effects require caller-specific calibration |
| Compilation cost | [profile first calls](first_calls_skylake-avx512_20261009/README.md) | Explicit profiles can compile on first use; compare specialization cost with steady-state gains |
| GER column groups | [Xeon group sweep](ger_groups_skylake-avx512_20261003/REPORT.md) | Group size trades input reuse against register pressure; evidence is target-specific |
| TRSV and TRMV tiles | [Xeon tile sweep](trsv_trmv_skylake-avx512_20261006/README.md) | Default tile evidence; broader shapes and M1 validation remain useful |
| Complex dot parameters | [M1](zdot_tuning_m1_20261001/REPORT.md), [x86](zdot_tuning_skylake-avx512_20261001/REPORT.md) | Reduction parameter changes also change arithmetic association |
| GEMV whole-vector remainders | [M1 one-pass comparison](gemv_whole_remainders_apple-m1_20261012/README.md) | Shape-dependent gains up to 35%, with small measured regressions; x86 and image-size checks remain open |
| Stride-two dot reads | [M1 paired load patterns](dot_stride_two_apple-m1_20261012/README.md) | Exact-element loads preserve disjoint interleaved storage; Float32 has a measured cost, while Float64 is roughly unchanged |
| Load calibration | [M1 accumulator comparison](load_calibration_apple-m1_20261012/README.md) | Integer accumulation helps at 16 bytes; neither loop establishes peak load throughput |

The tables in `src/tuning.jl` define current profile values. Reports need not
repeat those values; they should state what was measured and the limits of
that evidence. Local prototype functions remain experiments unless exposed by
the package's public API.

Paths in stored records are relative to the repository root. `<JULIA_DEPOT>`
denotes the local Julia depot in diagnostic logs; it is not a required user
account or installation path. Host names and battery percentages are omitted;
power-source and low-power-mode information remain relevant to timing.
The NEON threshold analysis scripts also require Python 3.
