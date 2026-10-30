# M1 derivative-chain measurements, 2026-10-29

Exploratory measurements on an Apple M1 with Julia 1.13.0 and bounds checks
enabled. The baseline is the derivative implementation at `61b4fca`; the
comparison uses structured factor snapshots, weighting and triangular solves.
The dense-chain and structured-chain helpers were measured in the same
process, dense then structured for each case, using
[`compare_derivative_chains.jl`](../compare_derivative_chains.jl).
The current implementation can also be measured on its own with
[`derivative_chains.jl`](../derivative_chains.jl).

The weighted product has operands of sizes 192 × 64 and 64 × 8. The inverse
congruence has order 64. All array arguments are active. Each phase has two
warmup calls, a garbage collection, an allocation measurement and 25 timed calls;
the table shows the minimum time. Tangents and cotangents reuse the saved factors, so their
rows exclude snapshot creation. Cotangent calls reset the shadows.

| Type | Case | Phase | Dense µs | Structured µs | Dense KiB | Structured KiB |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| Float64 | weighted | values | 9.00 | 4.92 | 133.12 | 102.11 |
| Float64 | weighted | tangent | 268.00 | 151.38 | 747.39 | 716.41 |
| Float64 | weighted | cotangent | 156.33 | 104.67 | 479.80 | 417.62 |
| Float64 | inverse congruence | values | 90.33 | 22.29 | 224.83 | 97.31 |
| Float64 | inverse congruence | tangent | 245.33 | 216.79 | 641.95 | 545.61 |
| Float64 | inverse congruence | cotangent | 257.33 | 182.75 | 578.11 | 353.88 |
| ComplexF64 | weighted | values | 24.88 | 18.04 | 265.12 | 202.64 |
| ComplexF64 | weighted | tangent | 969.79 | 364.33 | 1491.39 | 1428.94 |
| ComplexF64 | weighted | cotangent | 572.62 | 231.62 | 955.80 | 830.16 |
| ComplexF64 | inverse congruence | values | 245.21 | 39.92 | 448.83 | 193.31 |
| ComplexF64 | inverse congruence | tangent | 937.83 | 831.17 | 1281.95 | 1089.61 |
| ComplexF64 | inverse congruence | cotangent | 922.62 | 707.42 | 1154.11 | 705.88 |

The allocation counts apply to these rule-level operations; the kernels
retain their non-allocating contract. These short samples are not a calibrated
whole-workload speedup claim. They exclude Enzyme compilation and the rest of
the public automatic-differentiation call. Small shapes, other aspect ratios,
first-call costs and other machines are outside this measurement. Open
validation is listed in the [implementation plan](../../doc/implementation_plan.md).
