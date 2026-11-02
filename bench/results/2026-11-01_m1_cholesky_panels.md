# Cholesky panel widths on Apple M1

The explicit `Vectorized{4,1}()` diagonal panel reduces time for small dense
Cholesky factorizations on this M1. The benefit diminishes as the trailing
HERK and TRSM work grows. Both upper-triangle order-512 cases are slightly slower.
The portable defaults are unchanged.

The panel is the fourth argument of `Blocked`; keep its first three arguments
fixed to compare register widths. These measurements use `default_potrf(T)`
(nb=64) and an otherwise identical algorithm with the four-column panel.
Both use the same workspace query. The factor bits, failure state and arithmetic
order are preserved; this is a scheduling choice, not a precision change.

## Method

Run `julia +1.13 -t1 --project=bench bench/cholesky_panels.jl Float64 L full`,
substituting `ComplexF64` and `U` for the other batches. Julia 1.13.0, Apple M1,
one caller, one BLAS reference thread, AC power and low-power mode off.
The source is 7124ee2 plus the panel-selection change; exact source diff hashes,
calibration records and machine settings are in the accompanying metadata JSON.

Inputs are `X*X' + n*I`, generated with Xoshiro seed 19. Each variant is warmed,
checked for identical output to the default, and checked for zero allocations.
Three shuffled passes each record the minimum of 21 complete public calls.
Input restoration is outside each timer. The table shows the median of those
three minima in microseconds. Sub-microsecond cases have coarse timer resolution.
This is a dense, single-caller, Float64/ComplexF64 comparison, not a general
speedup claim for other layouts, precisions, machines or concurrent callers.

All four quick-calibration batches exceeded the 5% drift gate (5.10–5.28%).
The full-calibration repeats passed for Float64 U (2.15%), ComplexF64 L (4.94%)
and ComplexF64 U (0.44%). Float64 L still exceeded it (5.56%) and remains
exploratory. All eight batches completed with unchanged source, identical
factor outputs and zero warmed allocations. The CSV retains every pass,
including disturbed batches; those batches do not establish performance gains.

## Full-calibration results

| Type and triangle | Order | Default μs | Panel 4 μs | Time reduction | Calibration |
|---|---:|---:|---:|---:|---|
| ComplexF64-L | 31 | 4.583 | 3.750 | 18.2% | passed |
| ComplexF64-L | 64 | 21.708 | 16.875 | 22.3% | passed |
| ComplexF64-L | 128 | 122.291 | 112.375 | 8.1% | passed |
| ComplexF64-L | 512 | 5168.375 | 5129.958 | 0.7% | passed |
| ComplexF64-U | 31 | 4.875 | 3.625 | 25.6% | passed |
| ComplexF64-U | 64 | 20.458 | 18.667 | 8.8% | passed |
| ComplexF64-U | 128 | 128.458 | 125.000 | 2.7% | passed |
| ComplexF64-U | 512 | 5390.500 | 5464.333 | -1.4% | passed |
| Float64-L | 31 | 1.458 | 0.917 | 37.1% | exploratory |
| Float64-L | 64 | 4.417 | 4.208 | 4.7% | exploratory |
| Float64-L | 128 | 26.917 | 27.834 | -3.4% | exploratory |
| Float64-L | 512 | 1280.875 | 1283.458 | -0.2% | exploratory |
| Float64-U | 31 | 1.708 | 0.958 | 43.9% | passed |
| Float64-U | 64 | 5.125 | 4.292 | 16.3% | passed |
| Float64-U | 128 | 32.417 | 31.667 | 2.3% | passed |
| Float64-U | 512 | 1248.083 | 1272.292 | -1.9% | passed |

## Correctness validation

The seven Cholesky test items passed 24,756 assertions with bounds checks enabled.
They include widths 2/4/8, all four BLAS types, both triangles, remainder sizes,
strided views, nonpositive pivots and exact partial-output comparisons, workspace
and argument errors, and allocation checks. The implementation reuses the existing
panel kernels and keeps scalar fallbacks for other types and layouts.
