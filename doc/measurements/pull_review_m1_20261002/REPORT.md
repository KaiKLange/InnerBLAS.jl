# Review of 207e3e0 to d68a846 on Apple M1

## Findings

### P1: GEMV leaves rows unwritten for supported unroll counts

`src/level2/gemv_vectorized.jl:237–243` visits each remainder block size
`U ÷ 2, U ÷ 4, ...` once. That covers every remainder only when U is a power
of two, but `Vectorized` accepts other positive integer unroll counts.

With `Vectorized{1,3}()`, an untransposed 2×1 matrix writes only the first
output row. With `Vectorized{8,3}()`, a 23×1 matrix leaves rows 16–23
unwritten. A NaN-filled output therefore retains NaNs even with beta zero.
Both examples failed the benchmark output comparison, with and without a
workspace. The matrix is too small to enter the streaming column path.
The current default unroll counts of 4 for real and 1 for complex data are
not affected.

Use a repeated remainder block at each size, or another decomposition that
covers every accepted U. Changing the single `if` at line 239 to a `while`
would cover these missing blocks without changing a row's arithmetic order.

### P2: automatic realignment regresses M1 asum

`src/level1/asum_vectorized.jl:152–155` sends misaligned real operands of
at least 32 KiB through the new realignment path on every machine. On this
M1, the change increases the time by 47–49% for 32–64 KiB inputs and about
25% at 65,536 elements. Aligned inputs remain essentially unchanged.

| Case, output-independent reduction | Previous ns | Current ns | Paired ratio |
| --- | ---: | ---: | ---: |
| Float64 asum, n=4096, offset 8 bytes | 541.7 | 804.1 | 1.484 |
| Float64 asum, n=8192, offset 8 bytes | 1063.3 | 1588.0 | 1.493 |
| Float32 asum, n=8192, offset 4 bytes | 547.1 | 803.7 | 1.470 |
| Float32 asum, n=65536, offset 4 bytes | 5058.3 | 6323.0 | 1.250 |

These are six-round alternating-order repeats. For the first three rows,
the paired ratios vary by less than 0.005 across rounds. The path is correct
on the measured inputs, but the unconditional threshold is a substantial
performance regression on this machine. Retain the ordinary load path until
the realignment strategy or its explicit selection can avoid this loss.

The corresponding dot realignment is about 7% slower at 32 KiB per input
on this M1, but essentially unchanged in the larger sampled cases.

### P2: the nrm2 regression is only partly recovered

The short path has moved out of `vnrm2`, and the classification mode no
longer crosses the ordinary loop. The changes improve performance relative
to 207e3e0, but do not restore the earlier Float64 and ComplexF64 rates.
At 4,096 and 16,384 elements, the focused repeat still takes about 5.1%
longer for Float64 and 7.8–7.9% longer for ComplexF64 than f4b7052.

| Ordinary nrm2 input | f4b7052 ns | Current ns | Paired ratio |
| --- | ---: | ---: | ---: |
| Float64, n=4096 | 1770.8 | 1861.1 | 1.051 |
| Float64, n=16384 | 7000.0 | 7354.0 | 1.051 |
| ComplexF64, n=4096 | 3390.6 | 3656.3 | 1.078 |
| ComplexF64, n=16384 | 13479.2 | 14541.5 | 1.079 |

The current source comment describing preservation of the optimistic loop
does not establish recovery of whole-call throughput. Continue comparing
that loop and its surrounding group work with the original baseline. The
Float32 and ComplexF32 ordinary cases are approximately back to their old
rates. Some larger-case rounds experienced clock variation; the table uses
the focused sizes with more consistent paired results.

The deliberately restored full-width path for short strided norms also
costs time on M1: at length seven and stride two, Float64 rises from about
19.4 to 24.0 ns, Float32 from 19.6 to 28.3 ns, and ComplexF32 from 18.9 to
24.0 ns. This is a small absolute latency tradeoff, separate from the bulk
regression.

### P2: the default sweep omits current defaults

`bench/sweep_defaults.jl:45` supplies U values 1, 2, 4 and 8. Every current
asum default and the new Float64 iamax default uses U=3. None of those
defaults is measured or marked by a run with the documented defaults,
although the summary is designed to show how the default compares.
Insert each actual default into its kernel/type candidate set, including
when the user supplies a restricted grid.

### P2: candidate timings use different operands

`bench/sweep_defaults.jl:139` seeds the inputs with the flat candidate index,
which includes W and U. Candidates for the same workload therefore see
different input values. This confounds configuration comparisons for
data-dependent kernels such as iamax. Key the input seed by the workload
(kernel, type, size and offset), excluding the candidate parameters, and
record that seed. Changing the grid should not change the data being timed.

### P3: workspace sizing accepts invalid dimensions and wraps

`src/level2/gemv.jl:104–105` performs unchecked `Int(m) * sizeof(T) + 63`.
For Float64, a negative row count of -1 reports 55 bytes; on a 64-bit host,
`m = typemax(Int) ÷ 4 + 1` wraps the product and reports 63 bytes. Validate
nonnegative dimensions and use checked arithmetic. This is a public
companion-API issue; ordinary allocated matrices cannot reach the overflowing
byte size. This finding follows from the source arithmetic and was not
exercised as a runtime test.

## Improvements and previous findings

The Apple assembly-parser issue is fixed: `dev/asm.jl` recognizes the
semicolon form of anonymous block comments and has a corresponding fixture.
Read-only review found no defect in the realigned-load bounds or preservation
of reduction association. The nrm2 regrouping preserves its arithmetic order.

The new default GEMV substantially outperforms its former Reference default
for the larger measured matrices. For beta 0.5 at 128×128, ordinary calls
take about 0.13–0.14 of the old time for Float64 and 0.17–0.24 for ComplexF64
across N and T forms. A workspace helps the largest N cases, but is not a
universal speedup: at 512×512 ComplexF64 it takes about 0.23 of the old time
versus 0.14 without one, while at 2048×512 it takes about 0.22 versus 0.42.
The 4×4 complex transpose is about 17% slower than the old default; the
larger cases dominate the gains above.

Review dimensions: correctness needs the GEMV remainder fix; performance
has the gains and regressions described above; maintainability needs the
sweep input/default fixes and workspace validation. No security issue was
identified in the reviewed changes.

## Evidence and limits

Source baseline: 207e3e0. Current source: d68a846. Historical nrm2 baseline:
f4b7052. Apple M1, Julia 1.12.7, one Julia thread, one BLAS thread, native
target, Low Power Mode enabled, unpinned and with the desktop active. These
are paired regression measurements, not peak rates.

`benchmark_common.jl` carries the timing helpers from the previous local
record so this directory is self-contained. Old source snapshots and the
current package are loaded into distinct modules in one process; both use
the same dependencies, data and timing code. Compilation is excluded by
Chairmarks. Reduction rounds alternate order, with 12 ms per timing in the
broad run and 25 ms in the focused repeat. The reported statistic is the
median of paired per-round minimum-time ratios. Absolute times are medians
of per-round minima. CSVs retain every round.

- 188 reduction workloads: all outputs match the previous version bit for
  bit; 1,504 timing records with no allocation flags.
- A six-round focused repeat contains 360 timings. The earlier three-version
  nrm2 comparison is also retained in `nrm2_historical.csv`.
- 60 default GEMV workloads cover Float64/ComplexF64, N/T/C, beta 0/0.5,
  and matrices from 4×4 to 2048×512. Output comparisons pass with and without
  workspace. N agrees bitwise; T/C use a tolerance because their default
  summation order intentionally changes.
- Two explicit GEMV workloads with U=3 expose the unwritten rows. All four
  current/workspace output comparisons fail; the old Reference outputs pass.
- GEMV records contain 744 timings, all without allocation flags. Tiny
  matrices use 32 calls per timed batch with restoration before each batch,
  avoiding single-call clock quantization. Larger matrices use one call.

The latest code CI, d24518f, passed; d68a846 changes only the plan after it.
The run is https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/37049700309.
Tests were not run locally. No production code was edited or committed.
The review covers source and tooling changes; the imported historical
measurement archive was not rerun in full.

## Reproduce

From the repository root at d68a846, run one Julia process at a time:

```sh
previous_source=$(mktemp -d)
historical_source=$(mktemp -d)
git archive f1ee365 src | tar -x -C "$previous_source"
git archive 0c345db src | tar -x -C "$historical_source"
julia --startup-file=no --project=bench -t 1 doc/measurements/pull_review_m1_20261002/reductions.jl "$previous_source" "$historical_source"
julia --startup-file=no --project=bench -t 1 doc/measurements/pull_review_m1_20261002/repeat.jl "$previous_source" "$historical_source"
julia --startup-file=no --project=bench -t 1 doc/measurements/pull_review_m1_20261002/gemv.jl "$previous_source"
python3 doc/measurements/pull_review_m1_20261002/summarize.py
```

`metadata.toml` records the revision IDs and environment. `gemv_checks.csv`
keeps the output failures as evidence; timings for those incorrect explicit
configurations must not be used to select a faster algorithm.
