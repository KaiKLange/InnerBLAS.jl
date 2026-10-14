# Measurement evidence

This directory holds reproducible experiments: scripts, raw timings, environment
metadata, generated code, and reports. A record describes its named source,
parameters, inputs, and environment. It is not a specification of the current
branch. The [implementation guide](../implementation_plan.md) describes current
behavior and proposed work; kernel docstrings define call contracts.

See the [retention and release-size policy](RETENTION.md) before adding bulk evidence
or preparing a release.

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
| Rank-update diagonal tiles and shared blocks | [M1 comparisons](rank_update_apple-m1_20261014/README.md) | Grouped complex crossings, skipped empty pieces, safe plain loads and a shared GEMM/rank-k reduction schedule |
| Weighted GEMM row blocks | [M1 setup and products](gemm_weighted_rows_apple-m1_20261014/README.md) | Caller shapes rank eligible KB settings; workload generalization still needs held-out timings |
| TRSM packed remainder groups | [M1 comparison](trsm_packed_remainders_apple-m1_20261014/README.md) | Exact-width groups preserve broadcast-panel strides; native-image cost is recorded |
| TRSM narrow packing | [M1 side/flag sweep](trsm_narrow_packing_apple-m1_20261014/README.md) | Automatic large-order left packing excludes one RHS tile; explicit thresholds remain effective |
| TRSM right remainder groups | [M1 selection and confirmation](trsm_right_remainders_apple-m1_20261014/README.md) | Selected types and widths use grouped tails; slower candidates retain single columns |
| TRSM right diagonal stride | [M1 copy experiment](trsm_right_stride_apple-m1_20261014/README.md) | Direct reads retained; the older Xeon gap is not established as resolved |
| GEMM compiler call boundaries | [M1 accumulator/store probes](gemm_boundaries_apple-m1_20261014/README.md) | Smaller retained payloads come with paired warm regressions; inline boundaries retained |
| Retained compiler data | [M1 inventory and lane-loop candidates](compiler_data_apple-m1_20261014/README.md) | Compressed inferred payloads are distinct from native file bytes; timing regressions leave current TRSM solve selection in place |
| TRSM compilation and image sections | [M1 inline comparison](trsm_inline_budget_apple-m1_20261014/README.md) | First-call allocation, native file bytes and object sections are separate quantities |
| GEMM register tiles | [real AVX2](gemm_tile_skylake-avx512_20261004/REPORT.md), [complex AVX2](gemm_complex_tile_skylake-avx512_20261004/REPORT.md), [real AVX-512](gemm_packed_skylake-avx512_20261004/REPORT.md), [complex AVX-512](gemm_complex_packed_skylake-avx512_20261004/REPORT.md) | Xeon W-2145 with explicit targets; NEON complex tiles: [M1 calibration](tuning_calibration_apple-m1_20261014/README.md); the NEON real GEMM tile has no reproducible selection sweep |
| GEMM row-load blocks | [x86 and code inspection](gemm_row_blocks_20261010/README.md), [M1 every-KB timings](gemm_row_blocks_m1_20261010/REPORT.md) | Block size depends on precision and tile; two principal shapes do not establish a universal optimum |
| Portable Float64 blocks | [32-byte blocks](default_row_blocks_skylake-avx512_20261011/README.md) | Separate GEMM and transposed rank-k thresholds |
| NEON packing | [M1 threshold sweep](bysize_thresholds_apple-m1_20261011/README.md) | GEMM and rank-k, one caller; broader layouts, scalars, CPUs, and callers remain useful |
| x86 packing | [shape sweep](bysize_thresholds_skylake-avx512_20261008/README.md), [blocked fallback](bysize_thresholds_skylake-avx512_20261009/README.md), [transposed A](gemm_rows_transposed_skylake-avx512_20261009/README.md), [both transposed](gemm_both_skylake-avx512_20261009/README.md), [complex scalar row loads](gemm_register_file_20261010/README.md) | Entry-specific evidence complements the broad sweep; the portable Float64 block record covers its two row-load thresholds |
| GEMM full-row loads | [M1 masks and complete products](gemm_full_tile_masks_apple-m1_20261012/README.md) | Unmasked full tiles improve partial column groups in the recorded M1 shapes; x86 timing remains open |
| GEMM NN/NT layout | [M1 paired products](gemm_nn_nt_apple-m1_20261013/README.md), [independent shape/unroll grid](gemm_nn_nt_apple-m1_20261013/FACTORIAL.md), [broadcast scheduling](gemm_nn_nt_apple-m1_20261013/BROADCASTS.md), [candidate validation and costs](gemm_nn_nt_apple-m1_20261013/CANDIDATES.md), [Xeon repetition](gemm_nn_nt_skylake-avx512_20261014/README.md) | Default-tile gap remains open (larger on the Xeon); the M1 candidates give no x86 gain |
| GEMM scalar stores | [M1 tuple-indexing experiment](gemm_scalar_store_apple-m1_20261013/README.md), [repeated comparison](gemm_scalar_store_apple-m1_20261013/CONFIRMATION.md), [Xeon repetition](gemm_scalar_store_skylake-avx512_20261014/README.md) | Complex microbenchmarks improve, but complete-product results on both targets do not support adoption |
| TRSM selection | [size](trsm_thresholds_skylake-avx512_20261007/README.md), [left](trsm_left_skylake-avx512_20261008/README.md), [stride](trsm_stride_skylake-avx512_20261007/README.md), [right alignment](trsm_right_skylake-avx512_20261008/README.md), [right large orders](trsm_right_packing_skylake-avx512_20261014/README.md) | Xeon measurements; NEON thresholds need a dedicated sweep |
| Library comparison | [Xeon, all kernel families](libraries_skylake-avx512_20261014/README.md), [Xeon GEMM and SYRK 2026-10-05](libraries_skylake-avx512_20261005/REPORT.md) | One thread against OpenBLAS and MKL at `bc20ad9`; level 1 and level 2 mostly at or below the libraries, GEMM and SYRK 1.4–1.5 and TRSM 1.0–3.0 for large products |
| Concurrent GEMM | [M1](gemm_callers_m1_20261005/REPORT.md), [Xeon](gemm_callers_skylake-avx512_20261005/REPORT.md) | Shared-cache and scheduling effects require caller-specific calibration |
| Compilation cost | [profile first calls](first_calls_skylake-avx512_20261009/README.md), [M1 generated-store attribution](gemm_compile_apple-m1_20261013/README.md) | Explicit profiles can compile on first use; generated TT stores reduce compiler allocations, while profile latency and image-size costs remain open |
| GER column groups | [Xeon group sweep](ger_groups_skylake-avx512_20261003/REPORT.md) | Group size trades input reuse against register pressure; evidence is target-specific |
| TRSM right tiles | [Xeon AVX2 and AVX-512 code](trsm_right_tile_skylake-avx512_20261014/README.md), [M1](tuning_calibration_apple-m1_20261014/README.md) | Real 1x6 favored with AVX2 and NEON code, 2x3 with AVX-512 code; the AVX-512 profile tile is not timed |
| TRSV and TRMV tiles | [Xeon tile sweep](trsv_trmv_skylake-avx512_20261006/README.md), [M1 TRSV widths](trsv_widths_apple-m1_20261013/README.md) | M1 width tradeoffs repeat under quieter load; defaults retained, broader shapes and x86 evidence required for a change |
| Complex dot parameters | [M1](zdot_tuning_m1_20261001/REPORT.md), [x86](zdot_tuning_skylake-avx512_20261001/REPORT.md) | Reduction parameter changes also change arithmetic association |
| GEMV whole-vector remainders | [M1 one-pass comparison](gemv_whole_remainders_apple-m1_20261012/README.md) | Shape-dependent gains up to 35%, with small measured regressions; x86 and image-size checks remain open |
| GEMV operand layouts | [M1 split layouts](gemv_split_layouts_apple-m1_20261013/README.md) | Independent real matrix loads; ComplexF64 retains the measured two-component strategy |
| GER operand layouts | [Xeon split layouts](ger_split_layouts_skylake-avx512_20261014/README.md) | A strided or reversed x keeps vector access to a contiguous A; contiguous calls unchanged; other targets unmeasured |
| GEMV masked row tails | [M1 binary tails](gemv_masked_tails_apple-m1_20261013/README.md) | Binary pieces improve isolated tails but increase code; masked production path retained |
| GEMV column remainders | [M1 grouped remainders](gemv_column_remainders_apple-m1_20261013/README.md) | Gains depend on shape and helper placement; no production change adopted |
| Dot realignment unit | [Xeon wide widths](dot_realign_unit_skylake-avx512_20261014/README.md) | Realigning to at most 64 bytes cuts first calls of wide explicit widths to about a third; run time unchanged or faster |
| Stride-two dot reads | [M1 paired load patterns](dot_stride_two_apple-m1_20261012/README.md) | Exact-element loads preserve disjoint interleaved storage; Float32 has a measured cost, while Float64 is roughly unchanged |
| Composed scheduling | [M1 persistent-worker comparison](composed_scheduling_apple-m1_20261013/README.md) | `composed-rounds` includes phase barriers and fixed-order reductions; allocation records cover one caller without orchestration, and timings are not backend rankings |
| Load calibration | [M1 accumulator comparison](load_calibration_apple-m1_20261012/README.md) | Integer accumulation helps at 16 bytes; neither loop establishes peak load throughput |

The tables in `src/tuning.jl` define current profile values. Reports need not
repeat those values; they should state what was measured and the limits of
that evidence. Local prototype functions remain experiments unless exposed by
the package's public API.

Paths in stored records are relative to the repository root. `<JULIA_DEPOT>`
denotes the local Julia depot in diagnostic logs; it is not a required user
account or installation path. Host names are omitted. Some M1 power logs
record the battery level with the power source; power-source and low-power-mode
information remain relevant to timing.
The NEON threshold analysis scripts also require Python 3.

- [M1 profile tiles and load calibration](tuning_calibration_apple-m1_20261014/README.md): complex GEMM selection, independent right-TRSM tiles and unsigned load-chain sweeps.
