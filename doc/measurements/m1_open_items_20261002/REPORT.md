# M1: nrm2 recovery and complex unrolling

## Decisions supported by these measurements

- The current Float64 and ComplexF64 `nrm2` bulk regression is reproducible.
  A prototype that loads and processes one vector at a time recovers the old
  throughput while retaining the current group size and accumulator arithmetic.
  It is the candidate to take forward. Its serial extrema comparisons need an
  x86 measurement before applying it everywhere.
- Complex GEMV with U = 2 is faster on this M1 at 64–256 rows, for both
  precisions and all three operations. M1 register pressure does not justify
  rejecting it. It is a good default candidate, subject to accepting the small
  absolute cost on tiny matrices and the repository's full measurement gate.
- Do not change all complex dot defaults to U = 2. Current ComplexF64 benefits
  at larger sizes; ComplexF32 still loses. The earlier M1 ComplexF64 result
  remains reproducible on the historical source, but no longer describes the
  current generated code.

This is a measurement record. Production kernels and defaults are unchanged.
No tests were run. Output comparisons described below were outside timing.

## Environment and method

Current source: `8360dc918d76ad1265262f53668427181a931893`.
Historical source: `f4b7052`, loaded from an exported `src` tree inside a
separate module, using the current benchmark environment and dependencies.
Apple M1, Julia 1.12.7, one Julia thread and one OpenBLAS thread. Low power
mode was enabled. This was an active desktop, without CPU affinity or a
reserved core. `metadata.toml` records the environment from the complex sweep.
The other sweeps used the same session setup.

Each case alternates candidate order between rounds. Reported ratios are the
median of the per-round ratios of minimum sample times. CSV files also retain
sample medians. There are six rounds for complex kernels and four for nrm2;
each measurement requests 25 ms or 15 ms as specified in its script. Only one
Julia measurement process ran at a time. Compilation and setup are excluded.
GEMV restores its output before a batch, then makes four timed calls (32 in
the tiny sweep), consuming each result. These are repeated hot-data calls.

This focused sweep is not the complete stage 8 harness: it has no calibration
drift gate or full level 1/2 geometric mean. Treat differences of a few percent
cautiously. It establishes M1 behavior for the measured cases, not a formal
pass of section 3.10. The GEMV grid covers square and tall matrices, contiguous
arrays, and no workspace; most large cases use nonzero beta. It does not cover
every stride, workspace path, or matrix shape.

The complex sweep has 2,304 timing rows and 384 comparisons against Reference,
including the OpenBLAS results. All comparisons passed the script's stated
tolerance and all timing allocation flags are false. The separate historical
dot sweep, tiny GEMV sweep, and final nrm2 candidate sweeps also report no timed
allocations. The deliberately outlined `group` nrm2 experiment allocates and
is rejected. These observations are not substitutes for AllocCheck or tests.

## nrm2

Normal random inputs, n = 16,384. Time relative to f4b7052, lower is faster.
These values come from `nrm2_sequential.csv`, the complete sequential sweep.

| Type | Current | Sequential, group 16 | Sequential, group 32 | Sequential, group 64 |
|---|---:|---:|---:|---:|
| Float64 | 1.082 | 0.997 | 0.967 | 0.954 |
| ComplexF64 | 1.089 | 0.994 | 0.967 | 0.963 |
| Float32 | 1.000 | 0.998 | 0.970 | 0.958 |
| ComplexF32 | 0.999 | 0.996 | 0.970 | 0.957 |

The sequential prototype unrolls load, square/FMA, and extrema updates one
vector at a time. Each medium accumulator receives the same values in the
same order. It changes the extrema comparisons from a tree across the vectors
to serial updates. That reduces the simultaneously live vectors, but also
lengthens the extrema dependency chain: an x86 speedup is not established here.
The independent paired sweep reproduced the Float64 and ComplexF64 recovery
(both 0.995 of historical time). One ComplexF32 paired-sweep case varied more;
use the complete sequential sweep above for the conservative comparison.

The same sweep includes n = 4,096 and four input profiles: normal, all small,
every seventh element zero, and every seventh element small. Every output
comparison was bitwise equal to the current implementation. Group 16 keeps
the small-input improvement: at n = 16,384 its times are about 0.75–0.81 of
historical across the four types. Larger groups sometimes hurt zero-containing
or small inputs, so they are not needed to repair this regression.

Other measured alternatives:

- Outlining the recovery branch makes normal double-precision inputs about
  30% slower than historical; outlining the whole group allocates.
- Inlining the small-value scan reduces the double-precision normal regression
  to about 4%. Combining that with larger groups gets within about 2%.
- Pairing each load with its FMA while retaining the existing extrema tree
  leaves a 7–8% regression. Changing source expression order alone is not enough.

### Short strided calls

The latest source is already faster than f4b7052 in the sampled short strided
cases. The remaining opportunity is avoiding the full `vnrm2` setup for n < W.
`nrm2_short.csv` measures strides +2 and -2, sizes 1, 2, 3, 7, all four types.
All 512 output comparisons are bitwise equal; no timing allocation was seen.

Selected stride +2 times in ns:

| Type, n | Current | Full-width partial helper | Narrow short helper |
|---|---:|---:|---:|
| Float64, 2 | 22.95 | 17.36 | 11.22 |
| Float64, 3 | 22.95 | 17.34 | 13.27 |
| ComplexF64, 1 | 22.45 | 16.33 | 11.73 |
| ComplexF64, 2 | 22.45 | 16.33 | 12.75 |
| Float32, 7 | 25.01 | 19.90 | 14.79 |

The full-width helper alone saves roughly a quarter in these cases and avoids
requiring narrower SIMD gathers. The narrow helper gives larger M1 gains.
Keep the exact real n = 1 shortcut. Apply either candidate only for n < W:
the standalone prototype wrapper adds overhead when it delegates longer
vectors back to the public kernel. Do not interpret that wrapper overhead as
a regression in the proposed short path. Short-path selection still needs x86
measurement before a global change.

## Complex GEMV

Time of U = 2 relative to U = 1, real alpha/beta, square matrices:

| Type | Rows | N | T | C |
|---|---:|---:|---:|---:|
| ComplexF64, W = 8 | 64 | 0.859 | 0.841 | 0.842 |
| | 128 | 0.828 | 0.832 | 0.831 |
| | 256 | 0.806 | 0.825 | 0.825 |
| ComplexF32, W = 16 | 64 | 0.856 | 0.822 | 0.819 |
| | 128 | 0.820 | 0.798 | 0.798 |
| | 256 | 0.809 | 0.787 | 0.787 |

With complex alpha/beta, U = 2 takes 0.807–0.937 of U = 1 for ComplexF64
and 0.787–0.867 for ComplexF32 across these cases. Both U values already beat
this machine's OpenBLAS in this grid. U = 2 takes 0.397–0.806 of OpenBLAS time
for ComplexF64 and 0.380–0.675 for ComplexF32, including both scalar choices.
The AVX-512 observation that U = 1 loses to OpenBLAS does not carry over to M1.

At 1,024 square and 16,384 by 8, U = 2 also wins in the real-scalar cases.
The CSV retains the complex-scalar and U = 4 measurements as well.

Tiny calls have a cost: the worst 1 by 1 ratios are 1.144 for ComplexF64 and
1.332 for ComplexF32, corresponding to about 1.3 ns and 2.6 ns. Some 4–16-row
cases also lose up to about 2.6 ns. All measured 32- and 65-row cases win.
The tiny grid includes beta = 0 and beta = 0.5, N/T/C, and complex alpha.

Generated code explains why a spill/no-spill binary rule is insufficient.
The principal U = 2 N loops have no directly addressed stack accesses in the
parser's counts, for either precision or scalar kind. T/C loops have some
stack accesses, yet are faster. U = 4 has much heavier stack traffic.
`complex_loops.csv` contains every detected loop, not only the principal one.
Counts recognize direct stack operands; they are not a complete dataflow
analysis of stack aliases or dynamic spill frequency.

For GEMV, U groups independent outputs; changing U with W fixed preserves the
documented arithmetic order. This differs from dot's multiple accumulators.

## Complex dot

Current ComplexF64, W = 8: U = 2 takes 0.904–0.918 of U = 1 at n >= 512
in the sweep, including both 64-byte aligned views and one-element offsets.
At n = 8 it costs about 18%; by n = 64–128 it starts to win.

Current ComplexF32, W = 16: U = 2 remains slower, including 4.7–9.2% at
n >= 512 across both offsets. Keep U = 1 for this type.

The historical comparison runs both sources in the same process:

| Type | n | f4b7052 U2/U1 | Current U2/U1 |
|---|---:|---:|---:|
| ComplexF64 | 512 | 1.139 | 0.918 |
| ComplexF64 | 4096 | 1.135 | 0.911 |
| ComplexF32 | 512 | 1.143 | 1.060 |
| ComplexF32 | 4096 | 1.137 | 1.047 |

The principal ComplexF64 view loop at U = 2 changes from 106 instructions
and 6 direct stack accesses to 69 instructions and 2, with 32 vector FMAs in
both. The current ComplexF32 view specialization has 12 direct stack accesses.
`dot_history_loops.csv` uses the actual view argument type of the timings;
the separate `complex_loops.csv` dot inspection uses Vector arguments and can
produce different code. Assembly and LLVM IR are retained under `assembly/`.

Together with the supplied AVX-512 data, these results make ComplexF64 U = 2
a plausible default candidate for bulk calls. They do not support a blanket
complex default change or claim that tiny calls lose nothing. A dot default
change also changes result bits because it changes the accumulation tree.

## Reproduction

Run from the repository root at the recorded revision, with the benchmark
environment already instantiated. Run the Julia commands sequentially.
Use a fresh directory for the historical export:

```sh
mkdir -p /tmp/innerblas-nrm2-baseline-f4b7052
git archive 0c345db src | tar -x -C /tmp/innerblas-nrm2-baseline-f4b7052
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/complex_sweep.jl
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/complex_short.jl
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/inspect_complex.jl
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/dot_history.jl /tmp/innerblas-nrm2-baseline-f4b7052
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/nrm2_sweep.jl /tmp/innerblas-nrm2-baseline-f4b7052
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/nrm2_groups.jl /tmp/innerblas-nrm2-baseline-f4b7052
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/nrm2_sequential.jl /tmp/innerblas-nrm2-baseline-f4b7052
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/nrm2_paired.jl /tmp/innerblas-nrm2-baseline-f4b7052
julia --startup-file=no --project=bench -t1 doc/measurements/m1_open_items_20261002/nrm2_short.jl /tmp/innerblas-nrm2-baseline-f4b7052
python3 doc/measurements/m1_open_items_20261002/summarize.py
```

The scripts overwrite their named outputs. Prototype functions are generated
from the current source and therefore require the recorded revision. The final
CSV files come from the scripts as saved: preliminary sweeps with allocating
benchmark closures or an allocating recursive prototype were replaced after
fixing those measurement artifacts. `nrm2.csv` deliberately retains the
allocating outlined-group experiment so its rejection is inspectable.
