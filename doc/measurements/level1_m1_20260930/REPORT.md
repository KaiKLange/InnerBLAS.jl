# Level 1 review and local performance experiments

The subsequent implementation and paired measurements are recorded in [IMPLEMENTATION.md](./doc/measurements/level1_m1_20260930/IMPLEMENTATION.md).

Date: 2026-09-30 local time. Source: `3731b9a3942666cfed8bf6fd4804a83499dbdc3d` (`main`), pulled from `09c423e`.

## Recommendation

Start with interleaved complex `axpy!`, then investigate the index bookkeeping in `iamax`. Keep the current `nrm2` grouping. Treat vector-parameter and streaming-threshold tuning as explicit caller profiles. The measurements do not justify changing machine-independent defaults to match this M1.

Only experiment scripts, results and this report were added. Production source is unchanged. No package tests, test items, or test suite were run. The prototype benchmarks compare outputs outside the timed region; these small sanity comparisons are not a replacement for the repository's correctness and allocation checks before adopting a change.

## Machine and method

The session ran for approximately 20 minutes (02:32:45–02:52:44 UTC), including pull, compilation and review. The final result sets contain 6520 timing rows; the discarded allocating iamax prototype is separate.

- Apple M1, arm64, 8 CPU cores, 8 GB RAM; Julia 1.12.7, CPU target `apple-m1`.
- One Julia thread and one OpenBLAS thread; `--startup-file=no --project=bench -t 1`.
- Low Power Mode was enabled and left unchanged. No affinity was imposed. Scheduling, temperature and clock changes can affect results.
- StableRNG seed `20260930+n`; ordinary inputs come from the existing harness. Array creation, compilation and restoration are outside timed calls. Timings measure warmed repeated calls, not cold-cache latency.
- Baseline: Float32/Float64 and ComplexF32/ComplexF64, lengths 0, 1, 7, 32, 65, 256, 4096, 65536 and 1048576. Includes complex coefficients and stride 2. Covers dotu/dotc, asum, iamax, nrm2, axpy, axpby, scal, rot, copy, swap and fill. Scalar rotg was reviewed statically, not benchmarked.
- Parameter sweep: Float64/ComplexF64, lengths 32/4096/65536, 14 explicit width/unroll pairs. Its purpose is candidate selection.
- Focused comparisons use a common output batch size across variants, independent of their speed. Outputs of updates are restored before each sample. Four alternating-order passes for prototypes and streaming; six for parameter finalists.
- Tables report the median of each pass's minimum time. CSVs also retain median sample times, sample counts, batch policy and allocation flags. Short per-comparison budgets are 12–80 ms. This is an exploratory session, not the fully calibrated concurrent harness or a cross-machine study.

## 1. Interleaved complex axpy: the strongest measured implementation option

[src/level1/axpy_vectorized.jl](./src/level1/axpy_vectorized.jl) splits complex input and output into real and imaginary vectors. `proto_axpy.jl` keeps them interleaved. With a real coefficient it performs one FMA on the component vector. With a complex coefficient it swaps adjacent components and uses alternating negative/positive imaginary coefficients, retaining the existing two-FMA order.

At the current default width and unroll:

| Type | Coefficient | Elements | Current µs | Prototype µs | Speedup |
|---|---|---:|---:|---:|---:|
| ComplexF32 | real | 4096 | 1.583 | 0.792 | 2.00× |
| ComplexF32 | complex | 4096 | 1.708 | 1.041 | 1.64× |
| ComplexF64 | real | 4096 | 3.230 | 2.688 | 1.20× |
| ComplexF64 | complex | 4096 | 3.500 | 2.750 | 1.27× |
| ComplexF32 | complex | 65536 | 28.291 | 23.855 | 1.19× |
| ComplexF64 | complex | 65536 | 56.916 | 49.083 | 1.16× |

The saved native code supports the intended mechanism: the current ComplexF32 loop uses `ld2`/`st2` for split components; the prototype uses paired raw loads/stores and `rev64` for component swaps. The large-vector gain is smaller as data movement becomes more important. Narrower vectors helped some tiny cases but did not consistently improve the large cases.

All 72 axpy prototype/default output comparisons matched, including lengths 7 and 65. These inputs do not establish the full exceptional-value contract. Before implementation is adopted, cover signed zeros, infinities, NaNs, subnormals, every remainder, views and nonunit strides, and the allocation contract.

### Extend the helper in stages

1. Complex `scal!` and scaled copy: [src/level1/copy_vectorized.jl:184](./src/level1/copy_vectorized.jl:184). This also serves `axpby!` when beta is zero.
2. `axpby!` with complex coefficients: [src/level1/axpby_vectorized.jl:52](./src/level1/axpby_vectorized.jl:52). Compose raw scaling of y with raw axpy.
3. `rot!` with complex s: [src/level1/rot_vectorized.jl:52](./src/level1/rot_vectorized.jl:52). Load both old vectors before either store.

These follow-on gains have not been measured. Real-coefficient scaling, real/real axpby, real-s rotation, and copy/swap/fill already use component vectors. Preserve scalar conversion and quick paths, especially beta-zero output handling. Dispatch on Real versus Complex type: a complex scalar with zero imaginary part must retain its specified exceptional arithmetic. Preserve multiplication/FMA order and avoid fastmath. Inspect spills because a complex raw vector has twice W real lanes.

## 2. Iamax: address the algorithm before further unroll tuning

The current SIMD scan carries maxima, index vectors and a NaN detector ([src/level1/asum_vectorized.jl:187](./src/level1/asum_vectorized.jl:187)). That is more work than a maximum-only pass. The final parameter comparison still shows a substantial gap:

| Type | Elements | Current µs | OpenBLAS µs | Explicit W4/U2 µs |
|---|---:|---:|---:|---:|
| Float64 | 65536 | 24.875 | 12.750 | — |
| ComplexF64 | 65536 | 41.833 | 22.334 | 40.000 |
| Float64 | 1048576 | 357.563 | 192.459 | — |
| ComplexF64 | 1048576 | 676.125 | 382.771 | 647.146 |

OpenBLAS's ordinary finite-data speed is a useful target; it does not prove equivalent NaN behavior. Width/unroll changes alone do not close the gap. Complex W4/U2 gives only about 4–5% at the larger lengths.

The final isolated prototype scans blocks for maxima and NaNs, then recovers an index only when a block beats the previous best. It preserves first ties and first NaNs in the sampled cases. At 65536 elements:

| Type/input | Current µs | Block 256 µs | Block 1024 µs |
|---|---:|---:|---:|
| Float64 random | 21.958 | 14.771 | 15.625 |
| Float64 increasing | 21.958 | 58.042 | 50.000 |
| Float64 repeated maxima | 21.958 | 13.969 | 12.938 |
| ComplexF64 random | 41.855 | 35.708 | 35.666 |
| ComplexF64 increasing | 41.834 | 85.458 | 81.416 |
| ComplexF64 repeated maxima | 41.855 | 35.041 | 34.291 |

Random-data gains are about 1.5× for Float64 and 1.17× for ComplexF64. Increasing data makes each block recover its index at the end, exposing the scalar rescan cost. Do not adopt this implementation as a universal replacement. Next, vectorize index recovery: compare vector keys with the block maximum, skip vectors with no match, and locate the first matching lane. Measure adversarial patterns again. A block algorithm could then be exposed explicitly or selected by an input parameter, with no change to exact first-index semantics.

All 64 current/prototype output comparisons matched, including first-NaN and repeated-maximum profiles; no allocations were observed in the final timing samples. The first prototype accidentally captured reassigned tuples in closures and allocated heavily. Those rejected measurements are retained as `iamax_boxed_initial.csv`. The saved prototype uses tuple `map` and a fixed loop-index capture; final results are in `iamax.csv`. This was a prototype compilation issue, not a package-kernel issue.

## 3. Nrm2: retain the group size; other options need measurements

The current norm is already several times faster than this OpenBLAS build on ordinary medium/large vectors. It retains overflow/underflow handling, which should remain part of the contract.

The isolated group prototypes retain lane assignment, accumulation order and move boundaries, changing only the speculative medium-data group from 16 to 32 or 64 iterations.

| Input, 65536 elements | Current µs | Group 32 µs | Group 64 µs |
|---|---:|---:|---:|
| Float64 random | 26.791 | 26.125 | 26.292 |
| ComplexF64 random | 53.416 | 52.354 | 52.562 |
| Float64 extreme magnitudes | 63.792 | 84.896 | 72.792 |
| ComplexF64 extreme magnitudes | 95.438 | 126.917 | 166.584 |

Only 2–3% on ordinary data, against up to 75% more time on extreme complex inputs. Reject this as a general default change. All 54 norm comparisons matched current outputs. Extreme data inserts 1e-200 every 511 elements and 1e200 every 997 elements; zeros profile inserts zero every 16 elements.

Other options remain hypotheses: use SIMD max/min operations for the medium-group extrema if NaN handling is preserved, and assemble a zero-padded tail from narrower loads instead of a masked wide load on NEON. Preserve exact lane placement and arithmetic.

## 4. Dot and asum: limited gains from explicit profiles

Real dot and asum are already close to the best measured width/unroll choices. Gains of a few percent are below what this short, unpinned session can reliably distinguish from system variation.

Complex dot is more promising: W4/U3 or W4/U4 usually improved the cache-resident cases, roughly 5–15% in this session, but the exact winner changed across passes and sizes. Keep these as candidates for an explicit caller-supplied profile and repeat with the full harness. Changing reduction width or accumulator count changes floating-point association, so record and pass these parameters explicitly; do not choose them implicitly inside a kernel.

## 5. Streaming stores: tune the workload, not just the array length

The new 16 MiB threshold counts both arrays for copy and one for fill: it starts at an 8 MiB copy output and a 16 MiB fill output. This fixed default was motivated by the documented Xeon measurements.

Forced streaming improved ComplexF64 fill on this M1: at a 4 MiB output, temporal took 107.1 µs and streamed 68.7 µs; at 16 MiB, 454.8 versus 304.6 µs. Float64 fill at 4 MiB was essentially tied at 68.8 µs, and large Float64 copy results varied substantially. Do not infer a universal lower threshold or attribute every gain solely to cache bypass: loop shape and generated code differ too.

The Float64 immediate-consumer comparison times copy/fill followed by `asum` on the result. At a 4 MiB output, temporal versus streamed copy+consume was 241.9 versus 242.8 µs; fill+consume was 151.7 versus 151.8 µs. At 32 MiB, temporal copy+consume was 1.935 ms versus 2.074 ms streamed. This session supports an explicit streaming policy for write-only outputs, with a separate choice for outputs read immediately. It does not support changing the global default from these short measurements.

The OpenBLAS fill reference is emulated with copy from a zero-stride source, not a tuned fill routine. Do not present that comparison as a memset comparison.

## 6. Smaller opportunities

- Tiny dense-array calls: investigate eliminating redundant component-alignment checks for plain Array where the storage guarantee suffices ([src/layout.jl:80](./src/layout.jl:80)). Keep reinterpret/view alignment checks. Measure public entry points; wrapper overhead matters at lengths below a vector.
- Copy/fill tails: an overlapping final full vector can reduce the halving-width tail ladder, if all accesses stay within the valid range. This is safe to investigate for idempotent copy/fill stores, not general updates.
- Nonunit-stride elementwise kernels currently choose `Vectorized{1,4}` ([src/simd.jl:449](./src/simd.jl:449)), regardless of the supplied W/U. A stride-specific tuning project must change that path; sweeping dense parameters cannot optimize it. Gather/scatter and scalar unroll alternatives need their own evidence.
- Swap and the real update paths were generally competitive with OpenBLAS. Wider unrolling was not a consistent improvement. Prioritize the complex arithmetic and iamax work first.

## Correctness and harness findings

### [P2] Default nrm2 can hang on 32-bit Julia

At [src/level1/nrm2_vectorized.jl:158](./src/level1/nrm2_vectorized.jl:158), the newly capped lane block can still overflow when converted to an element span. For `nrm2(ones(Float64,16))` on a 32-bit build, default W=8/U=2 gives lane block 2^30, B=2^29, and B*U*W=2^33. The multiplication wraps to zero. Then last=i-1, the inner loop never advances i, and the outer loop remains true. ComplexF64 has the same problem from eight elements. This is a static derivation; the machine here is 64-bit, and no 32-bit runtime was executed.

Compare B with the remaining iteration count before multiplying. If B is at least `cld(n-i+1,U*W)`, use last=n; otherwise the span fits. The length guard cannot prevent this defect because these inputs are tiny.

### [P2] Concurrent bandwidth calibration still needs an ending barrier

[bench/calibration.jl:536](./bench/calibration.jl:536) warms the next size as soon as a worker finishes timing the current size. A slower worker may still be measuring the previous size, so the workloads overlap. Add an ending barrier after the timed assignment, as the timed-round code now does. Today's one-thread comparisons are unaffected.

### Timing artifact excluded from recommendations

One sweep process measured default complex axpby at 14.65 µs for 4096 elements while an explicit, identical W4/U2 algorithm took 4.42 µs. The baseline and two fresh paired comparisons measured both around 4.42 µs; 65536 elements likewise matched around 71.3 µs. Restoration and coefficient types were checked, and the actual wrapper/kernel code was captured in `anomaly_code/`. The cause remains unresolved. It is not evidence of a 3× parameter-tuning opportunity.

### Review coverage and assessment

Reviewed the updated level 1 public entry points, reference arithmetic, SIMD loops, layout and parameter checks, new streaming stores, scalar rotation fix, and benchmark changes. The previous restoration-size, end-of-round synchronization and uncertified-summary issues are addressed. The scalar quick paths and explicit parameter model give clear contracts worth retaining.

Correctness needs the 32-bit block-end fix. Performance has concrete opportunities above. Maintainability would benefit from shared raw complex arithmetic helpers, with reference operations kept as the specification. No new security issue was identified in these numerical-kernel paths; security was not the focus of this local review.

## Reproduce

Run each command from the repository root, sequentially:

```sh
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/explore.jl baseline
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/explore.jl sweep
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/focused.jl prototypes
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/explore.jl streaming
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/focused.jl finalists
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/focused.jl consumer
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/anomaly.jl
julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/iamax_experiment.jl
```

The scripts use the existing bench environment. Metadata TOMLs, raw CSVs, prototype output comparisons and native-code listings are alongside this report. Re-running overwrites each mode's results. The prototypes are experiments, not supported package algorithms.
