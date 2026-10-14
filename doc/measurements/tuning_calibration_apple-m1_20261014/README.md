# M1 profile tiles and load calibration

NEON complex GEMM uses the 32-byte 1x6 tile. The 2x4 unpacked complex
right-TRSM tile is independent of that choice: ComplexF64 right solves are
slower with 1x6. Real right solves retain the 64-byte 1x6 profile tile.
Portable defaults and AVX2/AVX-512 profile tables are unchanged. Complex
packing cutoffs are unchanged; these tile comparisons do not re-establish
optimal thresholds for the selected tile.

## Tile comparisons

The entries below are geometric means of per-case median paired time ratios.
Each case has seven rounds with alternating candidate order, eight evaluations
per sample, and a 4 ms Chairmarks budget per candidate and round. Inputs are
dense and reused. TRSM includes copying the original RHS into its destination;
GEMM uses alpha one and beta zero. Every algorithm is checked bitwise against
Reference and for zero warm allocation before timing.

| Comparison | ComplexF32 | ComplexF64 |
| --- | ---: | ---: |
| GEMM 1x6 / 2x4, selection shapes | 0.799 | 0.799 |
| GEMM 1x6 / 2x4, fresh confirmation shapes | 0.817 | 0.816 |
| GEMM 1x6 / 2x4, shipped profile blocks | 0.824 | 0.823 |
| GEMM 3x4 / 2x4, selection shapes | 0.985 | 0.910 |
| GEMM 2x6 / 2x4, selection shapes | 0.901 | 0.900 |
| Right TRSM 1x6 / 2x4, 32-byte vectors | 0.911 | 1.082 |

Every GEMM case favors 1x6 over 2x4, including confirmation (ratios
0.768–0.868). Both complex precisions retain the existing right-solve tile;
the ComplexF32 mean gain comes with individual regressions up to 12%, and
ComplexF64 regresses by up to 20%. Packed updates use the selected GEMM tile.

For real right solves, 64-byte 2x3 / 1x6 time is 1.351 for Float32 and
1.288 for Float64; every measured case favors 1x6. `tiles.jl` also measures
64-byte complex 2x3/1x6 for context; those are not the NEON complex profile
vectors. AVX2 execution is not measured by this M1 record.

`tiles.jl` has 336 algorithm checks: five RHS shapes, both triangles and
N/T/C for right solves; six GEMM shapes, N/C for A, and four tiles.
`confirm.jl` uses a separate seed and four fresh GEMM shapes, giving 64
algorithm checks. Both use fixed mc rounded from 192, kc=512 and nc=2048.
`confirm_profiles.jl` repeats the confirmation shapes using `profile_algorithms`
with the shipped type-dependent mc and kc=256, adding 64 algorithm checks.
Its independent Reference calculation follows those reduction blocks; every
case still favors 1x6 (ratios 0.779–0.874).
`right_profiles.jl` checks 120 complex right-solve variants
with the actual 32-byte profile vectors. Scalars, all shapes, seeds and block
edges are literal inputs in those scripts. The complex 2x4 tile requires
512 bytes of accumulators alone, before inputs; this exceeds the nominal
register budget, but the choice here is based on complete-product timing.

## Load-chain sweep

`loads.jl` measures 4, 8, 16 and 32 independent sums, in floating-point and
unsigned integer arithmetic, at source vector widths of 16, 32 and 64 bytes.
Each call reads an 8 KiB buffer repeatedly for 2^22 source-vector loads.
Nine samples per case follow checksum and numerical checks. `loads_repeat`
reverses the candidate order. All 48 variants pass in both runs. These are
sequential sweeps, not interleaved candidate comparisons; the repeat checks
order sensitivity but does not establish statistical confidence intervals.

At 16 bytes, sixteen integer chains take 0.84–0.87 of the eight-floating-chain
time. At 32 bytes, eight integer chains approximately tie it. At 64 bytes,
four integer chains take 0.61–0.63 of its time. The saved `.s` files show
floating adds for the floating loop and vector integer adds for the unsigned
loop. Eight 64-byte chains spill vector state inside the loop; four avoid
vector stack traffic. Counts of 16/32 at wider vectors are slower. Prologue
register saves alone are not evidence of loop spills.

The harness uses unsigned accumulation and measures 4, 8 and 16 chains for
each width, selecting the highest observed rate and retaining the full sweep.
It records the selected chain count, buffer size, method, achieved-rate scope
and `peak_verified = false`. Integer arithmetic, loop overhead, register
pressure and compiler load scheduling can still constrain the rate. These
measurements do not verify peak hardware load throughput or provide an upper
bound on kernel performance. Source vectors may span several hardware loads.
The floating eight-chain loop remains available as the comparison reference.

The production comparison (`calibration.toml`) selects 16, 8 and 4 chains
at 16, 32 and 64 bytes respectively in both precisions. Median paired times
relative to the floating reference are:

| Source vector bytes | Float32 | Float64 |
| --- | ---: | ---: |
| 16 | 0.863 | 0.878 |
| 32 | 0.993 | 0.986 |
| 64 | 0.622 | 0.612 |

The forced-bounds harness/profile checks pass 2,981 assertions; the independent
NEON triangular-profile regression passes 144. A fresh package-image reuse
check passes, and the theory document builds. These checks include the full
harness test bodies, checksum validation at multiple widths and chain counts,
invalid calibration inputs, and all profile products. A final run through `test/runtests.jl` also passes all 36 selected items
and 3,125 assertions with forced bounds and four Julia threads. This verifies
the ReTestItems path for this batch, not the full CI suite.

## Reproduction and limits

Run sequentially from the repository root with Julia 1.13.0 and automatic
bounds checks; do not run tests or image compilation concurrently:

```sh
JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --project=bench \
  doc/measurements/tuning_calibration_apple-m1_20261014/tiles.jl new_tiles
# Likewise: confirm.jl new_confirm, confirm_profiles.jl new_profiles,
# right_profiles.jl new_right,
# loads.jl new_loads, loads.jl new_loads_repeat,
# calibration.jl new_calibration.
python3 doc/measurements/tuning_calibration_apple-m1_20261014/summarize.py
```

The host is Apple M1; records include Julia version, CPU identifier, source
hashes and before/after load snapshots, without hostnames. The desktop is
unpinned and frequency is not measured. Results cover warm dense arrays on
one caller, not streaming inputs, nonunit strides or other machines.
`calibration.jl` compares the production-selected loop with the floating
reference in nine alternating rounds; its FMA denominator is an explicitly
synthetic 1 GFLOP/s, so only load rates and elapsed-time ratios are interpreted.
