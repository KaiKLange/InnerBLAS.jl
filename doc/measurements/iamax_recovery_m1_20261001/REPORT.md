# Block bounds, calibration synchronization and iamax recovery

## Production fixes

`nrm2` bounds a block before multiplying its iteration count by its step.
The previous Float64 default on a 32-bit index type could multiply
`2^29 * 16`, wrap to zero and leave the outer loop without progress, even
for a short vector. The helper compares `B` with `(n - i) ÷ step` first.
If the block reaches the end, it returns `n`. Otherwise the product is at
most `n - i`, so both the multiplication and final addition fit.
The block boundaries and floating-point operations are unchanged when the
old calculation fits. Added regression test items cover Int32 and Int64
arithmetic; they have not been run. No 32-bit Julia runtime was used.

The concurrent bandwidth sweep now has a barrier after each timed size.
Every caller finishes its measurement before another caller warms the next
size. The existing abort mechanism releases waiting peers on worker errors.
The short calibration measurement completed all five stream patterns at
4 KiB, 64 KiB and 1 MiB with one and two callers. Its rates are saved in
`calibration.toml`; this is an execution check, not a comparison of bandwidth
before and after the fix.

## Experimental iamax

`proto_iamax_recovery.jl` reuses the original blocked maximum scan and replaces
its scalar recovery pass with vector comparisons. A matching mask selects
the first lane using an integer minimum. Blocks and vectors are visited in
order, preserving the first maximum and first NaN. Only a short tail uses
scalar recovery.

An alternative packs the mask into bits and counts trailing zeros. It uses
SIMD 3.7.2 in the benchmark environment; the minimum version supported by the
package lacks this helper. The integer-minimum version requires no dependency
change. The measured bitmask variant does not offer a clear advantage here.

A hybrid variant switches to the indexed SIMD scan after a maximum at the
end of a block or four consecutive improving blocks. This avoids repeatedly
scanning increasing data twice. The decision depends on the input values,
not the machine or timing. Its block size, vector width and accumulator count
are explicit prototype parameters.

### Measurements

Apple M1, Julia 1.12.7, low power mode, unpinned. One Julia thread and one
BLAS thread for iamax; calibration uses two Julia threads. StableRNG seed
20260930 plus vector length in the main comparisons. Four alternating-order
passes per case, with 25 ms requested per timing. Times below are medians
across the four per-pass medians, in microseconds, for 65,536 elements.
Clock variation is visible, particularly in the complex and hybrid runs;
compare variants within a run and do not treat these as peak rates.

| Recovery run | Current default | Scalar recovery, B=256 | Vector recovery, B=256 |
| --- | ---: | ---: | ---: |
| Float64, random | 22.13 | 14.88 | 14.47 |
| Float64, increasing | 22.17 | 58.33 | 29.27 |
| ComplexF64, random | 64.88 | 38.35 | 38.33 |
| ComplexF64, increasing | 42.00 | 85.74 | 73.65 |

The hybrid closes much of the increasing-input gap but does not establish
a consistent win: Float64 W=8/U=2 takes 34.17 us versus 33.81 us for the
default in that run; ComplexF64 W=8/U=2 takes 44.21 us versus 42.21 us.
ComplexF64 W=4/U=2 takes 40.25 us, but that setting regresses the real case.
Random-input hybrid results remain promising (Float64 W=8/U=2: 15.66 us
versus 22.31 us; ComplexF64 W=4/U=2: 35.17 us versus 42.88 us).

**Decision:** keep production iamax unchanged. Vector recovery improves the
old prototype's worst case, but the required improvement on both random and
increasing inputs is not established. The hybrid remains a candidate for
measurement on the target machine. No Skylake work was performed here.

The recovery and hybrid runs contain 704 timing records and 176 output
comparisons against the current kernel. Every compared index agrees and no
timed call reports allocation. These benchmark comparisons are outside the
timed region and are not a replacement for the test suite. `measure_tails.jl`
adds representative odd-length, stride-two, Float32/ComplexF32 and
Float64/ComplexF64 workloads, including NaNs after switching to the indexed
scan and ties with an earlier block. Results are in `tails.csv`.

## Reproduce

Run from the repository root, with only one measurement process active:

```sh
julia --startup-file=no --project=bench -t 1 doc/measurements/iamax_recovery_m1_20261001/measure.jl
julia --startup-file=no --project=bench -t 1 doc/measurements/iamax_recovery_m1_20261001/measure_hybrid.jl
julia --startup-file=no --project=bench -t 1 doc/measurements/iamax_recovery_m1_20261001/measure_tails.jl
julia --startup-file=no --project=bench -t 2 doc/measurements/iamax_recovery_m1_20261001/measure_calibration.jl
```

The scripts use repository-local harness and prototype files. CSV files keep
all passes, output comparisons and allocation flags. `recovery_metadata.toml`
records the source base, production diff and environment. Tests were not run,
as requested.
