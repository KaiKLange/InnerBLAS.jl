# InnerBLAS kernel trials, 1 January 2027

Apple M1, Julia 1.13.0, one Julia thread and one BLAS thread, starting at
`2544779f`. Each comparison loads the package from the revision being timed
in a fresh process. These are local, warm, single-caller experiments except
where the first call is explicitly timed. Other work was running on the
machine. Absolute times varied, so the first three comparisons use a fixed
control timed beside each call, with alternating order.

## Products

For each shape and seed let `q` be the median of control time divided by
Fast time within the pairs. The table gives the median of `q_before / q_after`
over the matching shapes and seeds. Below one means Fast took less time
relative to the control. Both sides must agree bitwise with the control
and have zero warmed allocations. The independently checked numerical
references are in the regression tests.

| Operation and selection | Cases | Relative time after / before |
| --- | ---: | ---: |
| Float32 GEMV batch, N, widths 8 / 16 / 32 | 8 per width | 0.597 / 0.841 / 0.825 |
| Float64 GEMV batch, N, widths 8 / 16 | 8 per width | 0.737 / 0.801 |
| Float32 GEMV batch, T, widths 8 / 16 / 32 | 8 per width | 1.006 / 1.001 / 1.005 |
| Float64 GEMV batch, T, widths 8 / 16 / 32 | 8 per width | 0.987 / 0.989 / 0.994 |
| Float32 TRMM, left lower N, 128 × 128 / 256 × 256 / 512 × 512 | 2 per size | 0.633 / 0.720 / 0.811 |
| Float32 TRMM, 127 × 95 / 129 × 129 / 128 × 8 | 2 per size | 0.650 / 0.679 / 0.695 |
| Float32 GEMM, TN, 4096 × 8 / 4096 × 16 | 12 per width | 0.893 / 0.998 |

- [Products](products.jl) uses 23 pairs of repeated calls. The GEMV batch
  control supplies one column's workspace. The effective shapes are 511 × 575,
  512 × 576, 513 × 577 and 576 × 512 with two seeds. Float64 width 32 is
  outside the new rule and had a relative time of 1.002 for N.
- [TRMM](trmm.jl) uses 101 pairs, restoring B before each timer. The control
  changes the entire tile to `Packed{4,2,6,1}`. Fast changes only the
  diagonal. The comparison is against the same control on both revisions.
- The GEMM control uses an explicit unpacked tile with four inner steps per
  row load. The inner dimensions are 4, 8, 12, 16, 24 and 32 with two seeds.
  The 16-column cases retain their original policy.

## Profile dispatch

The `profile` argument of [products.jl](products.jl) and the second entry
in [thin_solve.jl](thin_solve.jl) select the x86-64 policy on the M1.
This checks routing, results and allocation. All generated instructions
are native to the M1. The dispatch measurements cannot establish x86-64
speedups. The basis for the x86-64 ranges is the earlier Xeon W-2145
[transposed GEMM](../2026-12-24_xeon_caller_remedies/README.md#inner-step-bound-of-a_rows)
and [triangular solve](../2026-12-24_xeon_caller_remedies/README.md#blocks-and-diagonal-blocks-of-trsm-with-fast)
record. Hardware validation of the integrated choices remains open.

For 4096-row TN GEMM with 8 or 16 columns and 4, 8 or 12 inner steps,
the forced policy had normalized after/before times of 0.607 for Float32
and 0.539 for ComplexF32. The 16-step guards keep their original policy.

The left-solve probe restores B before each of 23 alternating pairs. It
compares the forced x86-64 entry with the native profile and one-thread
BLAS. Every selected case wrote to the queried workspace after the change
and none did before. The 16-column guard wrote no scratch on either run.
The non-transposed cases still accept a zero-length buffer. The conjugate
transpose cases retain the original profile minimum.

| Type | Order × columns, triangle and operation | Forced / native before | Forced / native after | Queried bytes after |
| --- | --- | ---: | ---: | ---: |
| ComplexF64 | 448 × 8, L N | 1.167 | 1.338 | 184509 |
| ComplexF64 | 512 × 8, U N | 0.856 | 1.304 | 184509 |
| ComplexF32 | 448 × 24, L N | 1.001 | 1.254 | 147645 |
| ComplexF32 | 500 × 31, U N | 0.999 | 1.213 | 153789 |
| ComplexF64 | 480 × 31, L C | 0.918 | 1.108 | 1622205 |
| ComplexF64 | 512 × 31, L C | 1.001 | 1.075 | 1622205 |
| ComplexF64 | 512 × 16, L C | 0.974 | 1.003 | 1548477 |

Forcing this policy on the M1 was slower than native dispatch on the
selected cases. The M1 retains the native policy. The original measurements
used several callers on the Xeon. These single-caller runs on a different
architecture do not reproduce that experiment.

## First call of a profiled triangular solve

[The cold solve probe](cold_solve.jl) times the first call after package
loading, profile construction and input setup. Each run uses a fresh
process with a Float64 128 × 128 left, lower, non-transposed, non-unit
solve, an explicit `:avx512` profile and caller-owned workspace. It records
total bytes allocated during that call, including compilation. The warm
time is the median of 31 calls with B restored before timing.

| Measurement | Before, two runs | After, two runs |
| --- | ---: | ---: |
| First call, seconds | 45.84 / 41.89 | 26.19 / 23.38 |
| First call, allocated GB | 9.79 / 9.79 | 5.42 / 5.42 |
| Warm call, microseconds | 153.50 / 146.96 | 164.04 / 147.58 |
| Warm call, bytes allocated | 0 / 0 | 0 / 0 |

The two-run means give a 43.5% reduction in first-call time and a 44.7%
reduction in bytes allocated. Treat the warm times as a regression check
given the variation between runs. The separate `--tails` grid covers
orders 96 (8–16 columns), 128 and 512 (120–131 columns). The median ratios
of new to old warm times at those orders were 0.819, 0.925 and 0.927.
All 33 cases allocated zero bytes after warm-up. Each case checks BLAS
agreement, and unblocked solves also check exact reference results.

## Forward symmetric congruence

[The direct probe](forward.jl) uses EnzymeCore 0.8.30 and the registered
forward rule with active A, U and C, constant scalars, transposed U and a
caller-owned split workspace. Each row is the median of 31 warm calls.
Input restoration and the independent dense derivative check are outside
the timer. The allocation count was constant within each row.

| Type and dimensions | Before, µs | After, µs | Before, bytes | After, bytes |
| --- | ---: | ---: | ---: | ---: |
| Float64, 2 × 2 | 3.250 | 1.833 | 2512 | 288 |
| Float64, 65 × 17 | 89.542 | 47.125 | 219632 | 288 |
| ComplexF64, 2 × 2 | 5.666 | 1.625 | 2992 | 288 |
| ComplexF64, 65 × 17 | 204.167 | 120.833 | 367600 | 288 |

The two temporary matrices fit in the existing split workspace for these
shapes. The direct rule retains a small fixed allocation. Mixed storage
and valid workspaces without room for both tangent matrices still use
the general path.

The [end-to-end probe](../2026-12-23_m1_fast/cold.jl) uses
`Enzyme.autodiff` with Enzyme 0.13.228 on the same Float64 2 × 2 case.
The median warm time fell from 3.292 to 1.417 µs and allocations fell
from 2368 to 144 bytes. There is a startup tradeoff. One fresh run on
each revision took 99.2 and 120.0 seconds respectively for the first
call, almost entirely compilation, and reported peak memory of 1.50
and 1.81 GB. Those single observations include machine load and do not
establish a stable first-call ratio.

## Reproduction

Set `TRIALS` to an absolute path to this directory from the completed tree.
Run the scripts against each revision in a fresh Julia process. Use an
instantiated environment with the revision of InnerBLAS under test as
a path dependency. For the derivative probes also include Enzyme 0.13.228
and EnzymeCore 0.8.30. Set `ENVIRONMENT` to the environment directory.
Use the repository root as the working directory.

| Probe | Before | After |
| --- | --- | --- |
| GEMV batch | `2544779f` | `3e16d2a6` |
| TRMM | `3e16d2a6` | `5a7429f8` |
| TN GEMM | `2544779f` for plain, `5a7429f8` for profile | `2c366389` |
| Thin TRSM | `2c366389` | `14c74730` |
| Cold TRSM | `14c74730` | `26caaf42` |
| SYCONG forward | `26caaf42` | Revision containing this report |

```sh
export OPENBLAS_NUM_THREADS=1
run_trial() {
    julia --startup-file=no --compiled-modules=existing --threads=1 \
        --project="$ENVIRONMENT" "$@"
}
run_trial "$TRIALS/products.jl" batch
run_trial "$TRIALS/trmm.jl"
run_trial "$TRIALS/products.jl" gemm profile
run_trial "$TRIALS/thin_solve.jl" ComplexF64
run_trial "$TRIALS/thin_solve.jl" ComplexF32
run_trial "$TRIALS/cold_solve.jl" public Float64 avx512
run_trial "$TRIALS/cold_solve.jl" public Float64 avx512 --tails
run_trial -O1 "$TRIALS/forward.jl"
run_trial -O1 bench/results/2026-12-23_m1_fast/cold.jl sycong Float64 forward 2 2 31
```

The original product baseline combined `batch gemm` in one process. The
profile baseline was separate. The original thin-solve baseline ran both
types in one process. Specifying the types separately limits peak memory.
