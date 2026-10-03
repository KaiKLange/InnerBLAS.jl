# Implementation plan

This plan defines the tests, benchmarks and implementation order for
InnerBLAS. The first stage supplies vector reductions, vector updates and a
matrix-vector product. Later stages add SIMD primitives, the remaining level
1 and level 2 operations, and a packed, blocked matrix product (`gemm`).
Section 4 describes the work that follows `gemm`.

The package provides reference implementations of the stage 0 and stage 2
kernels, with rounding-depth functions, underflow weights and tests. The level
1 operations `copy!`, `swap!`, `fill!`, `scal!`, `axpy!`, `axpby!`, `dot`,
`dotc`, `dotu`, `asum`, `iamax`, `nrm2` and `rot!`, and the level 2 operations
`gemv!` and `ger!` (`geru!`, `gerc!`), also have `Vectorized`
implementations. These are the default when all arrays have the same element
type among the four BLAS types. `rotg` is scalar.

The harness provides machine calibration, level 1, level 2 and composed
suites, InnerBLAS and OpenBLAS backends and on x86 an MKL backend, concurrent
callers, measurement records, comparison and reporting. Cold-cache
measurements, the other backends of section 2.1, projection checks and the `gemm` suite remain planned. The directories,
interfaces and checks below describe the requirements of each stage.
Benchmark inputs are generated from dimensions and seeds recorded with each
run.

`doc/measurements/` holds the records of two runs on a Xeon W-2145, each with
its calibration record. The first, at commit 593357e, was made before the
`Vectorized` `nrm2` and `rot!` existed, has calibration drift above the
threshold in 17 of its 19 passes, and lacks the second InnerBLAS pass of the
complex level 1 suite. The second, at commit 36e3599, has drift above the
threshold in 3 of its 12 passes. Both precede the current kernels of `nrm2`,
`iamax` and the complex `asum`, the streamed `copy!` and `fill!`, the complex
updates on interleaved vectors, the entry points that build their error
messages out of line, and the calibration of five access patterns: their
calibrations measure a sum, a copy and a triad. The completion criteria
that cite records, those of stage 0 and the performance criteria of stages 1 and
2, have not been assessed, while the kernels, tests and harness of stages 0 to 2
exist as described above. Of stage 3, the vectorized `gemv!` and `ger!`
exist; the other kernels and the later stages have not begun.

## Rules

1. Every kernel has a reference implementation in `src/reference/`: plain loops,
   no SIMD, correct for every supported element type, stride, transpose and
   conjugation. The reference kernel is written in the same stage as the kernel,
   before any optimized version. A reference kernel is generic over the element
   type and fixes its evaluation with explicit `fma` or explicitly unfused
   operations, never `muladd`, so its order of operations and its rounding
   depth are known. Run on `Float64` or `BigFloat` copies of the operands, it
   produces the higher-precision results of section 3.1. Optimized kernels are
   tested against it and against `LinearAlgebra.BLAS`, and the benchmark harness
   uses it, run in higher precision, to check every backend's output.
2. A kernel is optimized only after the harness can measure it. A performance
   claim cites a record in `doc/measurements/` that was produced from a clean,
   committed source tree.
3. A performance number for a case large enough that a roofline governs it is
   stated as a fraction of a roofline measured on the machine that produced it:
   the vector FMA throughput for compute-bound cases, the bandwidth of the cache
   level or memory that holds the operands for bandwidth-bound cases. A smaller
   case is stated as time per call (section 1.4). A ratio to another library is
   reported beside it, not instead of it.
4. Measurements never run under `Pkg.test` or with bounds checks forced on.
   CI, and `Pkg.test` on Julia 1.12, start the tests with
   `--check-bounds=yes`, which disables `@inbounds` and changes both the speed
   and the generated code; on Julia 1.13 and later `Pkg.test` inherits the
   setting of the session. `bench/common.jl` refuses to measure with the
   setting on.
5. The tile, unroll, accumulator and block sizes of a measured kernel are
   recorded with the measurement. They are the same parameters that CLAUDE.md
   requires to be stated inputs of the kernel.

## 1. Measurement harness

### 1.1 Layout

- `bench/Project.toml` and `bench/Manifest.toml`: a separate environment for the
  harness. It develops InnerBLAS from the repository and holds the
  benchmark-only dependencies: Chairmarks.jl, StableRNGs.jl and the comparison
  backends of section 2. The manifest is committed, so that a record identifies
  every dependency version. Benchmark-only dependencies stay out of the
  package's `Project.toml`.
- `bench/common.jl` includes the code shared by the scripts: `records.jl`
  (the check that the process runs with valid measurement settings, rule 4
  and the floating-point environment of section 3.1, and the header and file
  format of records, section 1.5), `cli.jl` (argument parsing),
  `machine.jl` (the caches, CPU list and power mode that the operating
  system reports) and `barrier.jl` (the barrier that releases concurrent
  callers together).
- `bench/harness.jl` includes the parts of the harness: `model.jl` (the level
  that holds a case, its roofline time and class, and the flags of its
  accuracy check), `backends.jl` (the backend adapters of section 2.1, with the
  depths that justify their bounds), `kernels.jl` (cases, generated operands,
  calls, and flop, byte and footprint counts), `check.jl` (the accuracy check
  of section 1.3), `rounds.jl` (concurrent timing and allocation checks),
  `timing.jl` (the evaluation policies) and `calibration.jl` (section 1.2).
  The package suite tests the helpers that do not require benchmark-only
  dependencies. End-to-end timing and calibration run in the CI smoke run of
  section 1.8.
- `bench/calibrate.jl`: machine calibration (section 1.2).
- `bench/suites/`: one file per suite (`level1.jl`, `level2.jl`, `gemm.jl`,
  `composed.jl`). A suite defines `cases(; quick, eltypes)`, its cases with
  their kernels and size grid; the flop and byte counts, the evaluation policy
  (section 1.3) and the traffic model (section 1.4) follow from the case. With
  `quick`, a suite runs its smallest sizes only.
- `bench/run.jl`: runs one suite against one backend in the current process,
  with a given number of concurrent callers (section 1.9), and writes a record.
- `bench/compare.jl`: starts one Julia process per backend (section 2.2), runs
  `run.jl` in each, and collects the records.
- `bench/report.jl`: prints Markdown tables from one or more records.
- `bench/budget.jl`: the specialization budget of section 3.2, measured in
  fresh processes with InnerBLAS precompiled into a temporary depot.
- `bench/tune_gemm.jl`: the parameter sweep of stage 8.
- `bench/sweep_defaults.jl`: the sweep of the `Vectorized` parameters of the
  level 1 kernels on one machine, and the summary of the records of several
  machines from which the defaults are chosen (section 5).
- `dev/asm.jl`: code inspection (section 1.6).
- `doc/measurements/`: records, named
  `<suite>_<cpu>_<yyyymmdd>_<backend>_c<callers>_<id>.toml`, where `<id>` is
  the start of the run identifier, with a short `.md` note beside a record that
  supports a decision. A calibration record has the suite `calibration` and the
  backend `none`.

### 1.2 Machine calibration

Calibration measures the rooflines that every later number is divided by. It
runs before each suite and again after it, on the same buffers. A difference
of more than a few percent between the two runs in the FMA peaks or in the
bandwidths of the last cache level and of memory marks the suite as
disturbed, for example by thermal limiting, another process, or a move to an
efficiency core; the threshold is 5% by default. The L1 and L2 bandwidths do
not enter this test: on a Xeon W-2145 they changed by up to 30% with the
working sets measured before them, with every clock fixed. Each working-set
size is timed for at least 20 ms; with 2 ms, two sweeps in a row differed by
up to 16% in L2. The calibration records the power mode (`pmset` low-power
mode on macOS, the frequency governor on Linux) and, on Linux, the turbo
setting, the limits of the uncore clock and the transparent-huge-page mode
(`machine_settings`); a calibration in a low-power mode does not represent the
machine and supports no performance claim.

On Linux x86 a measurement for a performance claim fixes the clocks and the
page size, each until the next reboot:

- the frequency governor `performance`, with
  `cpupower frequency-set -g performance`;
- turbo off, with `echo 1 > /sys/devices/system/cpu/intel_pstate/no_turbo`;
  the core clock is then the base clock under every load;
- the uncore clock, which runs the L3 cache and the on-chip network, fixed at
  its maximum, by writing `max_freq_khz` to `min_freq_khz` under
  `/sys/devices/system/cpu/intel_uncore_frequency/`; left to vary, it made the
  L2 `copy` bandwidth rise by 20% within a second of steady load;
- transparent huge pages `always`, with
  `echo always > /sys/kernel/mm/transparent_hugepage/enabled`, so that the
  buffers of 2 MB and more are in 2 MB pages, whose physical placement no
  longer decides how they fill the sets of a cache; with 4 KB pages a new
  buffer changed the L2 bandwidth by up to 16%.

The commands need root.

- **FMA latency and throughput.** Two register-only loops over `Vec{W,T}`
  values. The latency loop is one dependent `fma` chain, the instruction the
  kernels use (`muladd` may compile to a separate multiply and add on hardware
  without FMA). The accumulator is the addend, so the measured dependency
  matches the kernel's accumulation. The width `W` is chosen as the narrowest of 2, 4 and 8
  (Float64) or 4, 8 and 16 (Float32) whose rate with 16 chains is within 5% of
  the best; LLVM splits wider vectors into the hardware's. The throughput loop
  runs `k` independent chains for `k = 1, 2, ..., 32` at that width. Throughput
  rises with `k` and then saturates: the
  saturated value is the achievable compute peak of one core, and the smallest
  `k` that reaches it is the number of independent accumulators a compute-bound
  kernel needs. The loops run for Float64 and Float32, and for the split complex
  multiply-add sequence of stage 1.
- **Load throughput.** A loop of independent vector loads from a buffer held in
  L1 gives the number of vector loads per cycle, `N_ld`. Without the clock
  frequency, the calibration states it as vector loads per FMA slot, the
  ratio `N_ld / P` of the load rate to the vector FMA rate at the peak; each
  loaded vector is added to one of eight accumulators, so on a core whose
  additions are slower than its loads the ratio is a lower bound. A kernel that needs
  `l` loads per FMA can start at most `min(P, N_ld / l)` FMAs per cycle, and
  needs that rate times the FMA latency in independent accumulators (the FMA
  rate equation of the theory's machine chapter). This is the load-port limit
  of the stage 2 and 3 criteria.
- **Bandwidth per cache level.** Five access patterns of the kernels
  (`STREAM_KINDS`), with 64-byte vectors, over working sets from 4 KB to at
  least 256 MB in steps of `√2`: a read-only sum, the pattern of the reductions,
  which adds the loaded bits as integers so that the loads and not the latency
  of the additions limit it; a copy to another array, whose destination the
  processor reads into its cache before writing it (write-allocate), the pattern
  of `copy!` and of `axpby!` with `β = 0` (a streamed `copy!` or `fill!` of
  16 MiB and more does not write-allocate, so its cases can exceed the
  bandwidth of their pattern); an update in place, `a = a + b/2`,
  the pattern of `axpy!` and `axpby!`, whose written lines are already in the
  cache; a scaling in place, `a = -a`, the pattern of `scal!`, `rot!` and
  `swap!`, which read and write equal amounts; and a fill, which only writes.
  Each case is compared with the bandwidth of its own pattern, interpolated in
  the logarithm of the size between the two nearest working sets of the sweep:
  on a Xeon W-2145 the in-place kernels ran 1.3 to 2.3 times as fast as a copy
  or a triad into a third array, the scalings in L3 and memory about 1.25 times
  as fast as the updates, a `dot` read L1 1.8 times as fast as a floating-point
  sum with four accumulators, and cases just above the L2 capacity ran up to
  five times as fast as the bandwidth of L3. The plateaus give the bandwidth of
  L1, L2 and memory, and the positions of the steps give the capacities that are
  effective for one thread. The same sweep runs with `c` concurrent callers,
  each on its own buffers, for `c` from 1 to the number of cores in the measured
  class; it gives the bandwidth and effective capacity that one caller has when
  the others are active.
- **Load latency.** A pointer chase through a random cyclic permutation over
  the same buffer sizes. The permutation defeats the prefetchers, so the result
  is latency per level. It confirms the capacities from the bandwidth sweep.

The Apple M1 performance core provides a worked example for the machine
model. The values below are starting estimates, not benchmark results. Each
measurement run uses its own calibration record.

| Quantity | Value | Source |
|---|---|---|
| Vector registers | 32 × 128 bit | AArch64 NEON |
| Float64 lanes per vector | 2 | |
| Floating-point/SIMD pipes | 4 | published microbenchmark tables |
| FMA latency | 4 cycles | published microbenchmark tables |
| Accumulators needed to saturate FMA | 16 | pipes × latency |
| Vector loads per cycle | 3 | published microbenchmark tables |
| Float64 peak | about 51 GFLOP/s at 3.2 GHz | 4 pipes × 2 lanes × 2 flops × clock |
| L1 data cache | 128 KB per core | `sysctl hw.perflevel0.l1dcachesize` |
| L2 cache | 12 MB, shared by the four performance cores | `sysctl hw.perflevel0.l2cachesize` |
| Cache line | 128 bytes | `sysctl hw.cachelinesize` |
| Page size | 16 KB | |

In this model, sixteen independent chains hide the FMA latency at peak
throughput. A load-limited kernel needs fewer: a dot product uses two vector
loads per FMA, so three loads per cycle permit at most 1.5 FMAs per cycle,
three eighths of the arithmetic peak. Six chains can sustain that rate if no
other resource limits it. The cache-line size determines alignment and
prefetch distances. Shared-cache capacity also matters: four equally active
callers have a nominal L2 share of 3 MB each, which calibration must verify.

On processors with different core classes, record the intended class and
calibrate it separately. Use affinity where available. Otherwise, record the
scheduling controls used and reject runs whose calibration is inconsistent
with the intended class. Calibration detects changes in throughput; it does
not prove which core ran every timed call. Concurrent runs use at most as
many callers as there are cores in the class being measured.

Keep suites short enough that the before-and-after calibration agrees. Split
long sweeps into batches if thermal or scheduling changes disturb the run.

### 1.3 Timing protocol

- **Sampling.** Chairmarks `@be`, which keeps every sample. (`@b` returns a
  single summary sample, so a median cannot be computed from it.) The record
  keeps the minimum, the median and the number of samples. The minimum is the
  headline value for warm cases, the median for cold cases, where the variation
  is part of the result.
- **Evaluations per sample.** Chairmarks runs the setup expression once per
  sample and the timed expression `evals` times per sample. A kernel that
  writes an operand it also reads, such as `scal!`, `axpy!`, `rot!`, `trmv!`,
  `trsv!`, or a product with `beta != 0`, therefore works on changed data from
  the second evaluation of a sample on: the values drift, can reach the
  subnormal or overflow range, and change the speed. Every case of such a kernel
  uses one of two evaluation policies, and the record states which:
  - *Restore:* `evals = 1`, and the setup copies the operands from an unchanged
    source. Used when one call lasts long enough to be timed alone, about a
    microsecond or more.
  - *Prepared batch:* `evals = 1`, and the setup restores `b` independent
    copies of the operands. The timed expression calls the kernel once on each
    copy; the time per call is the sample time divided by `b`. Used for shorter
    calls. Repeating the timed batch would reuse changed operands. The copies
    enlarge the working set of the timed calls beyond one copy of the operands:
    the record states the footprint of the timed calls
    (`timed_footprint_bytes`), and the model selects the holding level of
    section 1.4 from it, not from the operands alone.

  A kernel that does not read its output, such as `dot`, `nrm2`, or a product
  with `beta == 0`, may use any `evals`.
- **Warm and cold cache.** A warm case reuses the same operands in every
  evaluation. A cold case rotates through a ring of operand copies whose total
  size exceeds four times the last cache level (on the M1, the L2 together with
  the system-level cache). The ring advances with every evaluation, not with
  every sample, so no evaluation finds its operands in cache from an earlier
  one; `evals` is at most the ring length. Restoring a copy writes it and then
  reads it, which brings it into cache also when the copy uses non-temporal
  stores, as glibc's `memmove` does above 6 MiB; so for a kernel under the
  restore or batch policy the setup
  restores the copies that the previous sample used and then reads an eviction
  buffer larger than the last cache level, before the first evaluation.
- **Inputs.** StableRNGs with fixed, recorded seeds, so every backend and every
  Julia version receives the same numbers. Values are normally distributed.
  Subnormal inputs are excluded from timing, because they take slow paths on
  some hardware; the correctness tests cover them.
- **Barriers and allocation.** Each timed call goes through a function barrier.
  The harness measures `@allocated` on the timed call and fails the case if it
  is not zero.
- **Checked results.** The output of every backend in every case is checked
  against a higher-precision result with the deterministic bound of section
  3.1, on restored operands, so a misconfigured backend cannot report a fast
  wrong answer. InnerBLAS uses the depth its kernel reports. Other backends
  use bounds justified by their adapters: `k + 2` for real and `2k + 3` for
  complex data under the classical arithmetic assumptions of section 3.1.
  A backend without a justified bound has a diagnostic accuracy result
  (`diagnostic`), which cannot certify the case.
  For products larger than about 10^8 flops, the harness checks the projection
  `Ĉ x` for a random vector `x` instead of
  every entry. The bound is the pass/fail criterion at every size. The record
  flags a case `loose` when `D u > 1/10`, because the bound then detects only
  gross errors, and `inconclusive` when `D u >= 1`, because `γ(D)` is
  undefined; an inconclusive case cannot support a performance claim, and
  smaller cases with useful bounds remain mandatory. The probabilistic bound of
  Higham and Mary (2019) is reported beside the deterministic one as a
  diagnostic, never as a criterion: random inputs do not guarantee independent,
  mean-zero rounding errors. The record states its parameter `λ` and the
  number of rounding-error terms of each case, and the report states the
  model-based probability with a union bound over all comparisons in the run.
- **Order.** Cases run in a shuffled order with a fixed, recorded seed, so
  thermal drift does not bias one end of the size grid.

### 1.4 Metrics

- **Flops** are nominal counts: `2mnk` for a real `gemm`, `8mnk` for a complex
  one, `2n` for a real `dot`, and so on; each suite lists its formulas.
  Kernels that skip work, such as triangular kernels, use the nominal formula
  for their own operation, so rates compare across backends.
- **Useful bytes** are the compulsory traffic of the operation: each input
  element read once, each output element read once (unless `beta == 0`) and
  written once. GB/s is reported as useful bytes per second. This is a lower
  bound on the traffic that the memory system carries, and several effects
  exceed it:
  - a non-unit stride loads whole cache lines, so with stride `s` the loaded
    lines carry up to `min(s, L / sizeof(T))` times the useful bytes, where `L`
    is the line size;
  - packing writes a copy of an operand and reads the copy again;
  - a blocked product reads and writes `C` once per `kc` block, `cld(k, kc)`
    times, and reads each packed block of `A` once per micro-panel of `B`;
  - a blocked triangular kernel reads parts of the right-hand side once per
    diagonal block.

  A suite with such effects states a traffic model for its cases, and the report
  shows the modeled traffic beside the useful bytes. The roofline fraction is
  computed from useful bytes, because it measures how fast the operation
  completes; the traffic model explains the distance to the roofline. On Linux,
  hardware counters (section 1.7) measure the actual traffic.
- **Performance classes.** Each case has a roofline time `t_roof`, the time it
  would take at the governing roofline `min(peak, intensity × bandwidth)`
  (Williams et al. 2009). The bandwidth is that of the case's access pattern
  (section 1.2) for a working set of the case's size, interpolated between
  the sizes of the calibration sweep; the record also names the level that
  holds the operands. A plateau value per level would misstate the cases near
  a capacity: a working set slightly larger than a cache is still served
  partly from it.
  - *Latency-bound:* `t_roof < t_min`, with a starting value of `t_min = 50
    ns`, about five times the empty-operand call time of section 2.3; the
    calibration record revises it from the measured empty call, as
    `max(50 ns, 5 t_empty)` with `t_empty` the time of `LinearAlgebra.BLAS.dot`
    on empty vectors. At 50 ns the
    boundary lies near `n = 470` for a Float64 `dot` from L1 at 150 GB/s and
    near `n = 11` for a square Float64 `gemm` at the example peak. The
    threshold separates call overhead from sustained throughput and is
    recorded rather than assumed to transfer across machines. The headline
    value is the time per call in
    nanoseconds, compared with the best fair backend, with the call on empty
    operands of section 2.3, and, for small matrix products, with StaticArrays.
    A roofline fraction is printed but is never a target: for a 1 × 1 Float64
    product at half of the M1 peak, a call would have to take about 0.08 ns.
  - *Compute-bound:* `t_roof >= t_min` and the intensity above the ridge point.
    The headline value is the fraction of FMA peak.
  - *Bandwidth-bound:* `t_roof >= t_min` and the intensity below the ridge
    point. The headline value is the fraction of that bandwidth.

  Each case reports time, GFLOP/s, useful GB/s, its class, and the roofline
  fraction. `t_min` is stored in every record; the calibration record may revise
  it.

### 1.5 Records

Each record is a TOML file with run metadata at the top level and one
`[[rows]]` table per case. The fields below identify the source, dependencies,
machine, settings and generated inputs needed to repeat the run.

- **Header:**
  - run identity: `run_id`, unique for each invocation of `run.jl`; `compare_id`,
    shared by the records of one `compare.jl` invocation; `pass` (1 or 2) and the
    backend's position in the order of that pass (section 2.2); the date;
  - machine: `cpu` (`Sys.CPU_NAME`), `arch`, `os`, and the calibration results
    from before and after the run;
  - source: `innerblas_commit`, `innerblas_dirty` (whether the working tree has
    uncommitted changes) and, for a dirty tree, a hash of the binary diff and
    untracked file paths, types and contents; ignored files and the generated
    records in `doc/measurements/` are excluded, so that writing a record does
    not change the identity of the source;
  - dependencies: `julia` (version and commit), a hash of `bench/Manifest.toml`,
    `backend`, `backend_version`, and the backend's reported configuration
    (`BLAS.get_config()`, the BLIS configuration name);
  - settings: the Julia command-line options that change code generation or
    threading (`--check-bounds`, `-O`, `--cpu-target`, `--threads`),
    `backend_threads`, `callers`, `t_min`;
  - seeds: `input_seed`, `order_seed`.
- **Row:** `kernel`, `eltype`, the shape, the transpose and conjugation flags,
  the strides and offsets, `alpha`, `beta`, `cache` (`"warm"` or `"cold"`),
  `class`, the evaluation policy (`policy`, `evals`, `batch`, `ring_copies`),
  every kernel parameter, `seconds_min`, `seconds_median`, `samples`, `gflops`,
  `useful_gbytes_per_second`, `modeled_gbytes` where the suite has a traffic
  model, the footprint of the operands (`footprint_bytes`) and of the timed
  calls (`timed_footprint_bytes`, section 1.3), `roofline_fraction`, and the
  correctness check used: the depth `depth`
  and the bound, its flag (`ok`, `loose`, `inconclusive` or `diagnostic`,
  section 1.3), and its largest ratio of error to bound.

A record from a dirty tree is useful during development but does not support a
performance claim (rule 2).

### 1.6 Code inspection

`dev/asm.jl <kernel> <eltype>` compiles the function that holds the loops of
one kernel's default algorithm for one element type and contiguous arrays,
writes the `@code_llvm` and `@code_native` output to `dev/asm/`, and prints a
summary of each innermost loop:

- vector FMA instructions and their width (`fmla v.2d` on NEON, `vfmadd...pd`
  with `ymm` or `zmm` registers on x86);
- vector loads and stores;
- stack accesses inside the loop (`[sp, ...]` on AArch64, `rsp` or `rbp`
  addressing on x86), which indicate register spills;
- scalar floating-point instructions in the main body of the loop, which
  indicate a missed vectorization.

A kernel whose inner loop spills or contains scalar arithmetic in its main body
is not ready for measurement. The summary is a heuristic; the full listing is
the reference.

### 1.7 Profilers

- Profile.jl sampling is used for composite routines, such as the blocked
  `gemm` driver, to divide the time between packing, the microkernel and edge
  handling.
- Hardware counters (cycles, instructions, cache misses) are available on Linux
  through LinuxPerf.jl or `perf`. macOS has no comparable user-level interface,
  so on the M1 the calibrated rooflines and the instruction summary of section
  1.6 take their place.
- Kernels contain no instrumentation. A counter inside a hot loop changes the
  code that is being measured.

### 1.8 Continuous integration

CI checks correctness and harness operation; it does not enforce performance
targets. It runs in two tiers:

- On every push and pull request, one Linux job runs the full test suite with
  the current Julia release and four threads, so that the concurrency tests
  of section 3.1 run their callers in parallel. Documentation-only changes
  skip CI.
- Weekly and on a manual trigger, the other configurations run on Linux on
  x86-64 (AVX2 or AVX-512): the minimum Julia version 1.12 with one thread and
  four, and the current release with one thread. The one-thread configuration
  checks caller behavior without parallel execution. CI does not run on
  AArch64; the NEON code is tested on the machines where it is measured.
  The harness smoke run, on Linux, runs every suite with `--quick`:
  the smallest sizes, one sample per case, a reduced calibration, InnerBLAS
  and OpenBLAS as the only backends, and one and two callers, then measures
  the specialization budget and prints the report.

Performance claims use records from machines whose load and calibration
satisfy section 1.2.

### 1.9 Concurrent callers

InnerBLAS kernels are called from many threads at once, and the speed of one
call depends on what the other callers do to the shared caches and memory
bandwidth. A kernel or a parameter set that is fast for one caller can be slow
for several: on the M1, a packed `A` block sized to half of the L2 fills twice
the L2 when four callers run.

`bench/run.jl` takes a caller count `c` and starts `c` tasks, one per Julia
thread, each with its own output and workspace. The callers either share one
read-only input and divide its rows, as in the composed workloads of section
2.4, or run independent products of one shape. The record gives the
aggregate throughput and the throughput per caller relative to one caller, for
`c` from 1 to the number of cores in the measured class. OpenBLAS runs the
same workload with one BLAS thread, called from the same `c` tasks.

Independent products are timed in rounds rather than with Chairmarks: in each
round every caller restores its operands, all callers pass a barrier, each
times a batch of calls on its own operands, on copies of the output for a
kernel that reads it, which enlarge the timed footprint as under the batch
policy of section 1.3, and all pass a barrier again before the next
restoration, so that no restoration runs while another caller is timing. The case is also timed in rounds with one caller, so
that the throughput per caller relative to one caller compares the same
method. A round ends when its slowest caller ends, so the
aggregate throughput of a round is the number of callers divided by the
slowest caller's time per call, and the record gives its median over the
rounds; the throughput per caller relative to one caller divides the
one-caller time per call by the median slowest time. The composed workload divides its chunks among the
callers inside one call, which Chairmarks times as with one caller.

## 2. Comparison with other libraries

### 2.1 Backends

| Backend | Loaded through | One-thread setting | Platforms | Role |
|---|---|---|---|---|
| OpenBLAS | Julia's default (`OpenBLAS_jll`) | `BLAS.set_num_threads(1)` | all | primary reference |
| Apple Accelerate | AppleAccelerate.jl | `VECLIB_MAXIMUM_THREADS=1` at process start | macOS | level 1 and 2 reference; level 3 runs on the AMX unit (section 2.3) |
| BLIS | BLISBLAS.jl (`blis_jll`) | `BLIS_NUM_THREADS=1` at process start | where `blis_jll` is built | the same `gemm` design as stages 4 to 7 |
| MKL | MKL.jl, loaded only by the MKL process | `MKL_THREADING_LAYER=SEQUENTIAL` at process start | x86 only | reference on Intel machines |
| Octavian.jl | `matmul_serial!` | single-threaded function | if it loads | pure-Julia `gemm` built on LoopVectorization; may not load on current Julia |
| StaticArrays | `SMatrix` products | not threaded | all | sizes up to 16 only |
| InnerBLAS reference | `src/reference/` | not threaded | all | baseline: plain loops |

BLIS is a fair representative only with a configuration for the machine it runs
on. BLIS reports its active configuration; the record states it, and a result
from a generic ARMv8 or x86 configuration is labeled as such.

Other libraries, such as faer through a Rust shim, can be added later through
the same process interface.

### 2.2 Process isolation

Each backend runs in its own Julia process:

- Accelerate and BLIS read their thread settings from the environment when the
  library starts, so the settings must be in place before the process starts.
- libblastrampoline forwards `LinearAlgebra.BLAS` to one library at a time for
  the whole process. Switching within one process is possible, but it leaves
  thread pools and hardware state behind that bias the next measurement.
- A crash or a wrong result in one backend does not stop the others.

`bench/compare.jl` starts the processes one after another, never concurrently,
and runs the full set twice with the backend order reversed. Each process
writes its own record, identified by `run_id`, `pass` and position. The report
shows both passes; a case whose two passes differ by more than the calibration
drift is marked.

Before timing, each process confirms that its configuration took effect:
`BLAS.get_config()` names the forwarded library, `BLAS.get_num_threads()`
returns 1 where that is meaningful, and one large `gemm` timed against the
calibrated single-core peak catches a library that ignored its thread setting.

### 2.3 Fairness rules

- All backends receive the same inputs and layouts, including the strided,
  offset and transposed cases, and run on one thread.
- Backends are called through the `LinearAlgebra.BLAS` wrappers, which add
  argument checks and a `ccall`. For cases shorter than about a microsecond the
  report also shows the time of a call with empty operands, so that call
  overhead is not mistaken for kernel speed.
- On Apple Silicon, Accelerate's matrix products run on Apple's undocumented
  matrix coprocessor (AMX), not on the NEON units that InnerBLAS uses. Its level
  3 rates can exceed the NEON roofline. They are reported as a separate
  reference, not as a target. Its level 1 and level 2 rates are fair
  comparisons.
- MKL selects code paths by CPU vendor. Its records name the CPU model in the
  backend configuration.
- Targets are stated against the roofline first and against the best fair
  backend second. Matching a backend that is itself far from the roofline is
  not the goal.

### 2.4 Size and shape grids

- **Level 1:** every `n` from 0 to 64; then powers of two from 128 to 2^24,
  each with `2^k - 1` and `2^k + 1`. Unit stride, stride 2, and a view offset
  by one element, so that the start of the data is not aligned.
- **Level 2:** square `n` from 1 to 64 (every size) and powers of two up to
  4096; tall matrices with `m = 2^k` and `n` in {1, 2, 4, 8, 16, 32}, and their
  transposes. Every transpose flag, and `beta` in {0, 1, other}.
- **`gemm`:** square `n` from 1 to 64, then multiples of 32 from 96 to
  2048. Rectangular cases use a long dimension in {256, 1024, 4096} and short
  dimensions in {1, 2, 4, 8, 16, 32, 64}: large `k` with small `m, n`, or
  large `m` with small `n, k`. Include small-`k` updates and every transpose
  and conjugation combination.
- **Composed workloads:** fixed sequences of kernels on generated arrays.
  Use matrices `V, W` of size `n × k`, with `n` in {1024, 16384, 262144},
  `k` in {4, 16, 64}, and row-chunk lengths in {64, 256, 1024}. The suite
  defines three operations: `C[r, :] = α*V[r, :]*Y + β*C[r, :]` for a shared
  `k × k` matrix `Y`; partial products `V[r, :]'*W[r, :]`, combined in fixed
  chunk order; and a reduction/update sequence `h = V'*x`, `y = x - V*h`,
  followed by `dot(y, y)` and `nrm2(y)`. In the sequence, each chunk computes
  its partial `h_r = V[r, :]'*x[r]` with `gemv!`, and the partials are added
  into `h` with `axpy!` in chunk order; each chunk then computes
  `y[r] = x[r] - V[r, :]*h` with `gemv!` (`α = -1`, `β = 1` on a copy of
  `x[r]`), its partial `dot(y[r], y[r])`, added in chunk order, and its norm
  `nrm2(y[r])`; the chunk norms are combined by `nrm2` of the vector of chunk
  norms, which equals the norm of `y` in exact arithmetic and does not
  overflow. All arrays are generated from the recorded input seed. A row chunk is a view whose leading dimension remains
  the full `n`. Each worker has its own partial output and workspace; results
  are combined in chunk order. Construct row views with `view` or `@view`;
  ordinary Julia slicing would copy the data. Run each case with one caller
  and with the available caller counts of section 1.9. Stage 0 uses the reduction/update
  sequence; matrix-matrix cases are added when `gemm!` is available.
- **Element types:** Float64 first, then ComplexF64, Float32 and ComplexF32.

### 2.5 Report

`bench/report.jl` prints one table per kernel and element type, with sizes in
rows and backends in columns. Each entry is the headline value of the case's
class (section 1.4): nanoseconds per call for latency-bound cases, GFLOP/s or
useful GB/s with the roofline fraction otherwise. A summary line per kernel
gives the geometric mean of the ratio of InnerBLAS to each backend, separately
for latency-bound cases, sizes held in L1, sizes held in L2, and larger sizes.
A pair of results enters it only if both passed an accuracy check with a
justified, defined bound (`ok` or `loose`) without allocating; the line counts
the pairs left out by reason. Concurrent runs get one table per caller count, whose entries add the
throughput per caller relative to one caller, and the composed workload its
speedup over one caller. The report states the calibration values it used,
and the time of a call with empty operands beside the latency threshold.

## 3. Build order

### 3.0 Summary

| Stage | Contents | Depends on | Complete when |
|---|---|---|---|
| 0 | initial kernels: `dot`, `axpy!`, `nrm2`, `gemv!` as reference kernels; argument handling and dispatch; test utilities; minimal harness; one composed workload | nothing | tests pass at one and four threads; the composed workload runs against OpenBLAS with up to four available callers |
| 1 | vector primitives; full calibration | 0 | primitives vectorize at W = 2, 4, 8 |
| 2 | level 1; full harness | 1 | bandwidth-bound cases at the roofline; latency-bound cases faster than every backend; at least equal to OpenBLAS |
| 3 | level 2 | 2 | bandwidth-bound cases at the roofline; at least equal to OpenBLAS |
| 4 | `gemm` microkernel | 1 | 90% of FMA peak with panels in L1 |
| 5 | unpacked `gemm`, all transposes | 4 | 70% of peak in L2; latency targets below size 32; edge tiles correct |
| 6 | packing and workspace | 5 | packing under 5% of `gemm` time; workspace tests pass |
| 7 | blocked `gemm` | 6 | 85% of FMA peak for large sizes; scaling recorded with up to four available callers |
| 8 | tuning | 7 | a tuned parameter entry per measured machine and caller count |

A stage is complete when its criteria are met, or when a record in
`doc/measurements/` explains why a criterion was changed. The percentages are
starting targets; the first calibration record may revise them.

### 3.1 Common test requirements

Every kernel is tested as CLAUDE.md requires: against the reference kernel and
`LinearAlgebra.BLAS`; for every size up to three times its unroll width, that is
every `n` from 0 to `3·U·W` elements for an unroll width of `U` vectors of `W`
lanes, and for larger random sizes; with strided inputs and with views,
including a view offset by one element so that the data does not start on an
aligned address; for every transpose and conjugation variant; with `beta == 0`
and a NaN-filled output; with an AllocCheck test (`check_allocs`) for element
types whose arithmetic does not allocate; and for identical results on repeated
calls with the same inputs and parameters. The rules below state the accuracy
check of each kind of operation, the degenerate cases, the workspace, and
concurrent calls.

#### Products and reductions

For a product with inner dimension `k`, the elementwise check is

    |Ĉ - C| <= K γ(D) S + μ η,
    S = |α| |op(A)| |op(B)| + |β| |C₀|,
    γ(D) = D u / (1 - D u),   u = eps(real(T)) / 2,   η = nextfloat(zero(real(T))).

The depth `D`, factor `K` and underflow allowance `μ` follow the actual
operations, as derived in `doc/theory/chapters/error_analysis.tex`.

- Compute `C` and `S` in higher precision: Float64 for Float32 data, and
  BigFloat for Float64 data, by running the reference kernel of rule 1 on
  operands converted to that type. The reference error must be negligible
  beside the bound. Computing `S` in the kernel's type can overflow or round to
  zero.
- Count every rounding on a path from an exact term to the output, including
  the final scaling and addition. A serial real inner product has depth
  `Dₛ = k`. A store `fma(α, s, β*C₀)` has depth `max(Dₛ + 1, 2)`; an unfused
  store has depth `max(Dₛ + 2, 2)`. Quick paths can have smaller depths.
  Each kernel comes with two functions, kept next to its implementation:
  `rounding_depth(kernel, alg, T, dims...)` returns `D`, including the store,
  for element type `T`, counted over real operations for a complex `T`; and
  `underflow_weight(kernel, alg, T, scalars..., dims...)` returns `μ`, with
  the scalars of the kernel: `α` for `axpy!`, `scal!` and `gemv!`, `α` and
  `β` for `axpby!`, `c` and `s` for `rot!`, none for the reductions. `K` depends only
  on `T`, `α` and `β` (below), so the test utilities compute it. The tests
  take `D` and `μ` from these functions, and the harness writes `D` into every
  row (section 1.5). The tests report the largest ratio of error to bound: a
  depth formula that is too loose shows as a small ratio, and one that is
  wrong as a ratio above one.
- Compare with `LinearAlgebra.BLAS` using `K (γ(D) + γ(D')) S` on inputs
  whose evaluation has no underflow or overflow. For classical arithmetic in
  the input precision, use `D' = k + 2` for a real product. A complex chain
  of `2k` real FMAs followed by complex scaling and addition is covered by
  `D' = 2k + 3`, with `K = 2`. Each backend adapter states the arithmetic
  assumptions that justify its bound. These formulas do not cover arbitrary
  algorithms or reduced-precision accumulation. A comparison without a
  justified backend bound is diagnostic and cannot certify a benchmark's
  accuracy. The higher-precision check remains the primary test; subnormal
  data is checked against it directly. Kernels other than products state
  their own `D'` in their tests and in the backend adapters, the same value
  in both. `asum` uses `m` for a sum of `m` nonnegative terms in any order
  (`n` for a real and `2n` for a complex vector), with `K = 1`. `nrm2` uses
  `4m + 2`: at most four roundings per real component in a scaled sum of
  squares, then the square root and the scaling, an assumption about the
  library's algorithm that its adapter states. `rot!` uses the product bound
  with `k = 2`, each output being a sum of two products; `trsv!` states its
  own when it is built. For Float32 the library bound becomes loose near
  `k = 2^21` and undefined near `k = 2^24` (`2^23` for ComplexF32); such cases
  are flagged as in section 1.3.
- For real products, `K = 1`. For complex products, `D` counts real operations:
  use `K = √2` when `α` and `β` are real, and `K = 2` otherwise. A real scalar
  keeps a real type after the conversion at entry (section 3.2), so the kernel
  omits the products with its imaginary part. A chain that
  adds both real products to one accumulator per component has depth `2k`
  before the store; the complex-product bound for a different arrangement
  cannot be reused without counting its depth.
- Count underflow errors where they occur and propagate them through later
  scalings. Each underflowing rounding adds at most `η/2`, carried through at
  most `D` later roundings, so the underflow term is `(1 + γ(D))/2 · μ η`,
  which is at most `μ η` when `D u <= 1/2`. For a real product that applies
  `α` after accumulation, `μ = |α| k + 2`. Blocked stores and complex
  arithmetic need their own counts. If `gemv!` first computes `α*x[j]`, its
  underflow error is amplified by the corresponding matrix entries.
- The bound assumes no overflow and `D u < 1`. Tests normally use
  `D u <= 1/10` so the tolerance remains useful. At `D u >= 1`, `γ(D)` is
  undefined. Larger cases follow the accuracy policy in section 1.3; a
  probabilistic estimate does not replace a deterministic correctness check.
- A level 1 reduction uses the same analysis: `dot` is one inner product, and
  `asum` is a sum of nonnegative terms (`2n` real terms for complex input).

#### Floating-point environment

Accuracy and reproducibility checks use round-to-nearest, ties-to-even and
gradual underflow on every calling thread. The caller establishes this
environment; kernels neither inspect nor change it. Both settings are
per-thread hardware state: flush-to-zero is set by `set_zero_subnormals`, and
the rounding mode, which Julia's public interface does not change for
`Float32` and `Float64`, can still be changed through
`Base.Rounding.setrounding_raw`. The test utilities assert, on every thread of
the default pool and on the calling thread, `get_zero_subnormals() == false`
and `rounding(T) == RoundNearest` for both types before the accuracy,
reproducibility and concurrency tests; the benchmark harness checks the same
before it measures. Reproducibility compares the
same element types, layouts, parameters and evaluation path. The sign and
payload of a NaN result of arithmetic are not part of the guarantee: they
depend on the instructions that the compiler selects, for example whether a
negation is applied to the NaN operand, and differ between the scalar and the
vector code of one kernel. A NaN that a kernel only moves, as in `copy!`,
keeps its bits.

#### Exceptional values

The bound applies to finite results only. Tests with Inf and NaN place ±Inf
and NaN at chosen positions of the inputs and check that each output entry is
NaN where the reference kernel gives NaN, and ±Inf with the same sign where the
reference gives ±Inf. The finite entries of these tests are small enough that
no summation order overflows, so the expected class of each entry does not
depend on the order. Inputs near the overflow threshold are tested only for
kernels that promise not to overflow, such as `nrm2`.

#### Kernel-specific checks

- **Triangular solves** (`trsv!`, later `trsm!`) are checked by a residual
  computed in higher precision. For real arithmetic without underflow, use
  `|b - T x̂| <= γ(d) |T| |x̂|`, with `d` derived for the evaluation order.
  Complex multiplication and division require separate local error bounds;
  underflow requires an additive allowance. The local-residual construction in
  the theory's triangular-solve section covers both cases. Each solver states
  these bounds before they are used in tests. Compare solutions with
  `LinearAlgebra.BLAS` on well-conditioned matrices, such as diagonally
  dominant ones; an ill-conditioned system can have a large forward error
  despite a small residual.
- **`nrm2`** is compared with a BigFloat result. The bound counts the square
  accumulation and the operations that combine the scaled accumulators.
  If the only inexact underflow is the final rescaling, use an absolute check
  `|r̂ - r| <= γ(D + c) r + η/2`, with `c` counted for the implementation.
  Any underflow in intermediate operations needs a separate propagated term.
  For a nonempty vector with `m` real components, the reference kernel's
  `rounding_depth` returns `m + 5 + t`, where `t` bounds the accumulator
  transfers, and its `underflow_weight` is 1. Both are zero for an empty
  vector. The derivation is in `src/reference/nrm2.jl`.
  A relative-only bound cannot cover subnormal norms: `[η, η]` has exact norm
  `√2η` and rounds to `η`. Tests include values near `floatmax(T)`, near
  `floatmin(T)` and in the subnormal range. The result must be nonzero
  whenever the correctly rounded norm is nonzero, and finite whenever the
  exact norm is at most `floatmax(T)` and `D u < 1`; a computed norm above
  `floatmax(T)` by no more than `γ(D)` is returned as `floatmax(T)`.
  Inf and NaN entries follow the rules of LAPACK 3.10.
- **`rotg`** is checked through identities of its outputs `(c, s, r)` for inputs
  `(a, b)`: `c² + |s|² = 1` within a few `u`, and the rotation applied to
  `(a, b)` gives `(r, 0)` within a bound scaled by `|a| + |b|`. The zero cases
  and sign conventions follow LAPACK 3.10 `drotg` and `zrotg`, and are checked
  exactly. `rot!` uses the product check with `k = 2`.
- **`iamax`** is checked exactly. The result is the first index of the largest
  key, where the key is `|x[i]|` for real types and `|re(x[i])| + |im(x[i])|`
  for complex types, computed in `T` by the same formula as the reference. The
  inputs contain ties: a repeated maximum in different vector lanes, in
  different accumulators, in different unrolled blocks, and at both ends, so
  that a vectorized search that returns a later tie fails. `n == 0` returns 0,
  the index counts elements of the vector and not memory positions, and a
  vector with a NaN key returns the index of the first NaN key.

#### Quick paths and degenerate operands

Each kernel's docstring lists its quick paths. They follow the reference BLAS
unless the docstring states otherwise:

- A dimension that makes the output empty returns without reading or writing
  anything.
- For products, `alpha == 0` or an empty inner dimension makes the result
  `beta*C`: with `beta == 0` the output is filled with zeros without being read,
  with `beta == 1` it is not written, and otherwise it is scaled. `A`, `B` and
  `x` are not read. This is the rule of the reference `DGEMM`. The reference
  `DGEMV` returns early when either dimension of `A` is zero, so with
  `trans = 'T'` and `m == 0` it leaves `y` unscaled; OpenBLAS does the same.
  InnerBLAS returns `beta*y` in that case, as `LinearAlgebra.mul!` does, and the
  test compares with that result.
- `axpy!` with `alpha == 0` returns without reading `x`, as in the reference
  `DAXPY`. `scal!` with `alpha == 0` sets `x` to zero without reading it, so
  NaN and Inf entries do not propagate, by the rule for `beta == 0`; the
  reference BLAS multiplies. `scal!` with `alpha == 1` neither reads nor
  writes `x`.

The tests fill every operand that a quick path must not read with NaN and check
the output exactly: NaN-filled `A`, `B` and `x` with `alpha == 0`, NaN-filled
`C` with `beta == 0`, and an empty inner dimension with `beta` in {0, 1, other}.

#### Workspace

- A kernel that needs scratch memory takes a unit-stride vector of bytes, such
  as a `Vector{UInt8}` or a contiguous view of one, and has a companion
  function `<kernel>_workspace_size(T, dims..., params)` that returns the
  required length in bytes.
- The size covers every buffer at its padded size and the worst-case alignment
  slack. For `gemm`: a packed `A` block of `cld(min(mc, m), mr) * mr` rows by
  `min(kc, k)` columns, a packed `B` block of `min(kc, k)` rows by
  `cld(min(nc, n), nr) * nr` columns, and `align - 1` bytes per buffer, where
  `align` is the alignment of a packed buffer (the cache line). The size does
  not depend on the address of the workspace, so any buffer of that length
  works.
- The kernel checks the length before it writes anything, including the output,
  and raises an error that states the required and the given length.
- Results do not depend on the address or on any length beyond the required
  one. Tests: a buffer of exactly the required length, at every byte offset from
  0 to `align - 1` within a larger allocation, gives bitwise identical results; a
  buffer one byte shorter raises the error and leaves the output unchanged; and
  the bytes before and after the workspace are filled with a guard pattern that
  must be unchanged after the call.

#### Concurrent callers

Every public kernel that reads arrays has a concurrency test; `rotg` reads only
its two scalars. `2 × Threads.nthreads()` tasks call the kernel repeatedly on
shared read-only inputs, each task with its own output and workspace. Each
result must be bitwise identical to the result of the same call made alone, and
the shared inputs must be unchanged afterwards. CI runs these tests with four
threads (section 1.8).

### 3.2 Stage 0: initial kernels

Stage 0 builds the smallest set of kernels that a threaded caller can use and
the harness can measure, and fixes the interfaces that later kernels share.

- **Kernels.** `dot` (with `dotc` and `dotu` for complex types), `axpy!`,
  `nrm2`, and `gemv!` for every transpose, marked `public` and implemented by
  their reference kernels, with the tests of section 3.1. The reference kernels are
  generic over the element type (rule 1), so the same code run on `BigFloat`
  operands gives the higher-precision results of the tests. Such types are
  supported for correctness; the allocation-free contract covers only element
  types whose arithmetic does not allocate (section 5). `nrm2`
  uses the safe scaling of stage 2 from the start, because a plain sum of
  squares is not a correct reference. Stages 2 and 3 replace the bodies with
  optimized code and keep the reference kernels for testing. Each kernel ships
  with its depth and underflow functions (section 3.1). The reference kernels
  fix their evaluation in their source files: one accumulator per real
  component, updated in increasing index order with explicit `fma`, so a real
  inner product of length `k` has depth `k` before the store and a complex one
  `2k`, and `gemv!` stores with `fma(α, s, β*y[i])` (for a complex type, the
  corresponding real operations, written out).
- **API.** The kernels use BLAS names and are not exported, so they do not
  clash with the exported names of `LinearAlgebra`; callers write
  `InnerBLAS.gemv!(...)` and the names are marked `public`. A matrix operand is
  given in either of two forms, which take different numbers of positional
  arguments: a BLAS character flag, `gemv!('C', α, A, x, β, y)`, or a
  `LinearAlgebra` wrapper, `gemv!(α, A', x, β, y)`. The entry point converts
  either to an internal flag type (`NoTrans`, `Trans`, `ConjTrans`) and the
  stored matrix; `'C'` and `adjoint` of a real matrix become `Trans`, and a
  transpose of an adjoint of a complex matrix, conjugation without
  transposition, raises an `ArgumentError`. Every kernel takes an optional
  last argument, an `Algorithm`, that selects the implementation and carries
  its parameters; `default_algorithm(kernel, args...)` supplies it when it is
  omitted. `LinearAlgebra` is a runtime dependency for its wrapper types.
- **Scalars and mixed element types.** A kernel computes in `T`, the promotion
  of the element types of its array arguments. The entry point converts each
  scalar once: a real `α` or `β` to `real(T)`, so that it keeps a real type
  and a complex kernel omits the products with its imaginary part, and a
  complex one to `T`. The kernel computes with the converted value, and the
  tests compute the exact result with it; a `Float64` scalar passed with
  `Float32` data is rounded to `Float32` once, at entry. The `alpha == 0` quick
  path tests the converted value. A complex scalar with a nonzero imaginary
  part for a real `T`, and a complex `T` with a real output, raise an
  `ArgumentError`, as do an output that cannot hold values of `T` (an integer
  output for floating-point data; floating-point formats only round into each
  other) and an array whose element type is not concrete, such as
  `Vector{Number}`. Arrays with different element types take the generic path
  and accumulate in the promoted type; the result is converted to the output's
  element type when it is stored.
- **Stride selection.** An array's type does not always show its stride:
  `view(x, 1:1:n)` and `view(x, 1:2:n)` have the same type and strides 1 and 2.
  Each entry point therefore checks strides once, at run time, and then
  dispatches on the result, a layout tag: `UnitStride` for a `StridedArray`
  whose element type is one of the four BLAS types, whose first element lies
  at a multiple of the size of its real components (`components_aligned`), and
  whose first stride is 1 (a matrix may have any column stride);
  `NonUnitStride` for any other such `StridedArray`, including negative
  strides; and `GenericLayout` for every other array, including a strided
  array whose components are not aligned, such as a reinterpretation of bytes
  at an odd offset, including other element types such as `BigFloat` and the
  `transpose` of a vector. Arguments with different element types take the
  generic path. Julia has no trait for arrays that implement `strides` and
  `pointer`, so `StridedArray`, Base's union of dense arrays and their strided
  views, reshapes and reinterpretations, is the criterion. The methods below
  the entry point dispatch on the tag, so the fast path is selected by
  dispatch and its loops contain no stride tests.
- **Compile-time and run-time parameters.** A parameter that fixes the shape of
  the generated code is a type parameter: the vector width `W`, the register
  tile `mr × nr`, the unroll width and accumulator count, and the transpose and
  conjugation variant of a microkernel. A parameter that only sets loop bounds
  is a run-time field: the cache blocks `mc`, `kc` and `nc`, the triangular
  block `nb`, and the unpacked-to-packed threshold. Changing a run-time field
  compiles nothing; changing a type parameter compiles a new specialization.
  Both kinds are stated inputs, because both can change the order of summation.
- **Specialization budget.** Every combination of element type, width, tile,
  variant and edge size is a separately compiled method. Stage 0 records the
  precompilation time, the size of the compiled package image, the load time,
  and the time of the first call of each kernel, and later stages repeat the
  measurement. A kernel design states how many specializations it generates per
  element type, and a change that adds many states its cost in these quantities.
  `bench/budget.jl` measures these quantities and the number of method
  specializations retained after the calls, for every kernel except the scalar
  `rotg` and for every BLAS element type, and writes a record with the suite
  `budget`. This count includes inferred instances that have no emitted native
  code. A PrecompileTools workload (`src/precompile.jl`) compiles every public
  kernel for the four BLAS element types on `Vector` and `Matrix` arguments,
  with scalars of the converted types and default algorithms, into the package
  image. A test checks that these calls do not compile in a fresh process, using
  Julia's compile-time counter. Other argument types and explicit algorithm
  parameters may compile on first use. A kernel that adds specializations
  extends the workload, and its cost shows in the precompile time and image
  size.
- **Other argument handling.** Dimension checks, and the aliasing rule: aliased
  arguments are unsupported unless a docstring says otherwise, and are not
  checked.
- **Source layout.** `src/InnerBLAS.jl` includes `algorithms.jl` (the
  `Algorithm` types and defaults), `arithmetic.jl` (scalar operations with a
  fixed evaluation: the `fma` sequences of complex products and updates),
  `simd.jl` (the vector primitives of stage 1),
  `flags.jl` (operation flags and their conversion), `layout.jl` (layout
  tags), `checks.jl` (argument checks, scalar conversion and the output
  scaling of the quick paths), `workspace.jl`, `depth.jl` (the depth
  and underflow functions), one file per public kernel under `level1/` and
  `level2/` with its entry point, and the reference kernels under
  `reference/`. Optimized kernels are added under the level directories.
- **Test utilities in `test/`.** `test/testutils_testsetup.jl` defines the
  `TestUtils` test setup. Size grids; the checks of section 3.1, with
  higher-precision results from the reference kernels on converted operands and
  depths from the kernels' depth functions; the floating-point environment
  assertion of section 3.1; generators for strided and offset views; NaN-filled
  and guarded buffers; an AllocCheck helper; the comparison with
  `LinearAlgebra.BLAS`; and a helper that runs a call from concurrent tasks and
  compares their results.
- **Minimal harness.** Chairmarks `@be` sampling with the evaluation policies
  of section 1.3; warm cache; the correctness check; records with the full
  header of section 1.5; concurrent callers; OpenBLAS as the only backend; and a
  calibration of FMA throughput and of bandwidth per cache level, with one
  caller and with several.
- **Composed workload.** `bench/suites/composed.jl` runs the reduction/update
  sequence of section 2.4 with `n` in {1024, 16384}, `k` in {4, 16}, and
  chunk lengths in {64, 256}. It uses `gemv!` for the products, `axpy!` for
  vector updates, and `dot` and `nrm2` for the reductions. Partial results
  are combined in fixed chunk order. Run with 1, 2 and 4 callers where the
  measured core class has enough cores, and compare with OpenBLAS using the
  same partition and combination order.
- **CI.** The four-thread test configuration of section 1.8.

Complete when the initial kernels pass tests with one and four threads, a
calibration record exists for the measured CPU, and records compare InnerBLAS
and OpenBLAS on the composed workload at every available caller count up to
four. The decisions marked stage 0 in section 5 must also be documented.

### 3.3 Stage 1: vector primitives

The runtime dependencies outside the standard library are SIMD.jl, for the
vector primitives, and PrecompileTools, for the precompile workload in
`src/precompile.jl`. The calibration of section 1.2 is completed with FMA
latency, the split complex sequence, and load latency.

Internal building blocks shared by all later kernels, each with its own tests:

- load and store of a full vector from contiguous memory;
- tail handling. NEON has no masked loads, and LLVM emulates masked operations
  on NEON with scalar code, so a tail is handled with vector steps of halving
  width where they apply and then scalar steps. Two reductions differ, as
  section 3.4 states: `nrm2` loads its last partial vector with a masked load,
  and `iamax` ends with a vector that overlaps the elements before it;
- horizontal reduction of a vector and of a set of accumulators, in a fixed
  tree order, written as explicit `shufflevector` steps and vector additions.
  SIMD.jl (3.4) implements `sum` and `prod` of a floating-point `Vec` with the
  LLVM reduction intrinsics and the `reassoc` fast-math flag, so their order
  is the compiler's choice and can differ between targets and LLVM versions;
  they are not used. `maximum` and `minimum` carry no such flag but are
  replaced by explicit trees as well, so that NaN handling is the kernel's
  own. `reduce(+, v)` is ordered but serial: a dependent chain of `W` scalar
  additions starting from `+0.0`, with depth `W - 1`. The explicit tree has
  depth `⌈log₂ W⌉`; with Julia 1.12 on the M1 it compiled to the same vector
  additions and `faddp` as the `reassoc` reduction, two instructions shorter,
  because the `reassoc` form also adds its `+0.0` start value;
- the split complex multiply-add: interleaved complex data is loaded as real
  vectors, and a complex product is expressed as real FMAs on de-interleaved real
  and imaginary parts. The conjugated form differs only in signs;
- a gather path for non-unit strides (scalar loads into a vector), used by the
  strided reductions: a `Strided` address (first element and stride) with
  one unordered atomic load per lane, which the compiler does not combine into
  a gather instruction. The elementwise kernels process non-unit strides one
  element per step (`element_loop`).

The vector width `W` is a type parameter of every optimized kernel's
`Algorithm`, and it changes the order of summation, so it is a stated input
like the other parameters. When the caller omits the algorithm,
`default_algorithm` uses a width fixed in bytes, the same on every target:
`default_width(T) = DEFAULT_VECTOR_BYTES ÷ sizeof(real(T))` with
`DEFAULT_VECTOR_BYTES = 64`, so `W = 8` for Float64 and 16 for Float32. The
current defaults therefore give the same order of operations and the same
results on every machine, and no instruction set is detected. The caller can
pass any `W` explicitly, and the harness records the value used. On 128-bit
NEON a 64-byte vector occupies four registers and on AVX2 two, so a kernel
design counts registers at the native width; where the stage 2 measurements
show that a kernel needs a narrower default everywhere, its default is again
a fixed number of bytes. Where measurements show that a machine gains from
other parameters, they enter the tuned table of section 3.10 and reach the
kernels as the algorithm argument; the defaults stay the same everywhere
(section 5). All code below an
entry point is compiled for its `W`. As a result, every width can be
compiled and tested on any machine: SIMD.jl emits LLVM vector operations, and
LLVM splits a `Vec{8,Float64}` into the vectors the hardware has without
changing any lane's arithmetic or an explicit shuffle tree, so the AVX-512 code
shapes can be tested for correctness on the M1. This holds only because the
kernels use lane-wise operations and explicit shuffles; a reduction with a
reassociation flag has no fixed order under splitting.

Complete when each primitive's vector path contains no scalar arithmetic (checked
with `dev/asm.jl`) and its tests pass for `W` = 2, 4 and 8 on each test target.

### 3.4 Stage 2: level 1

The harness is completed before the first performance claim of this stage: cold
cache, process isolation and the other backends of section 2, and the report.
Each new kernel gets its reference kernel in this stage; `dot`, `axpy!` and
`nrm2` have theirs from stage 0.

In order, simplest first:

1. `copy!`, `swap!`, `scal!`, and filling and zeroing (`fill!`).
   Bandwidth-bound, no reductions. `copy!(y, x)` takes the destination first,
   as Julia's `copy!(dst, src)`, not the source first as the BLAS `copy`.
   `scal!` with `alpha == 0` writes zeros without reading `x`: the reference
   BLAS multiplies, so NaN and Inf in `x` propagate, and optimized libraries
   have not all agreed (the OpenBLAS shipped with Julia 1.12 multiplies);
   InnerBLAS follows its rule for `beta == 0` instead.
2. `axpy!` and `axpby!`.
3. `dot`, and for complex types `dotc` (conjugated first argument) and `dotu`.
   These are the first reductions. The number of accumulators matters for
   sizes held in L1, where a kernel needs `r × L` chains, `r` the FMA rate the
   loads allow (section 1.2): about six vector accumulators on the M1 if three
   vector loads issue per cycle. The default count follows the register rule
   below, not the calibration of the machine that runs it; the calibration
   shows how far a default lies from the chain count a machine needs, and a
   machine whose measurements show a clear gain from another count gets an
   entry in the tuned table, which a caller passes explicitly (sections 3.10
   and 5). More accumulators add registers and a longer remainder and change
   the bits without adding speed. The reduction order is fixed by the
   accumulator count and unroll width, which are parameters.
4. `asum` and `iamax`. For complex types BLAS defines both with `|re| + |im|`
   rather than the modulus; InnerBLAS follows BLAS. Implementations differ on
   NaN entries; InnerBLAS's `iamax` returns the index of the first NaN key, so
   a NaN is never hidden behind a larger finite entry.
5. `nrm2` with safe scaling, following the algorithm adopted in LAPACK 3.10
   (Anderson 2017): one pass with separate accumulators for small, medium and
   large magnitudes. Scaling prevents intermediate overflow for finite inputs
   with a representable norm. Accumulator moves also handle long vectors;
   the large-entry threshold is raised for `Float16` to keep scaled squares
   normal. The accuracy bound includes underflow in the final result.
6. `rot!` and `rotg`, the plane rotations, with `rotg` also from Anderson 2017.
   No later stage in this document needs them, but QR and the eigenvalue
   routines do, and they are small.

The optimized kernels share one algorithm type, `Vectorized{W,U}`, with the
vector width `W` and the vectors per main-loop iteration `U` as type parameters;
for a reduction `U` is the number of vector accumulators. `copy!` and `fill!`
default to `Streaming{W,U}(DEFAULT_STREAMING_BYTES)`, the same loop with
non-temporal stores from the first aligned element when all their arrays are
unit-stride and hold at least 16 MiB together; it gives the same bits, and
every other kernel rejects it. A kernel reads with
vector loads the unit-stride arrays whose components are aligned. A reduction
reads other strided and generic arrays one element at a time into the same
vectors, and an elementwise kernel processes them one element per step, so every
layout gives the same bits. A strided array whose components are not aligned, a
reinterpretation of bytes at an odd offset, takes the generic layout. `dot` and
`asum` add their remaining full vectors to accumulators 1, 2, ... in order, sum
the accumulators and then the lanes by fixed trees, and add a scalar tail last,
as in the theory's dot product algorithm. `nrm2` adds its tail as one more
vector, whose missing lanes a masked load sets to zero, and `iamax` ends with a
vector that ends at the last element and overlaps the elements before it, which
cannot change the first index of the largest key. An elementwise kernel handles
its tail in vector steps of halving width, and its results equal the reference
kernel's bit for bit, except for the sign and payload of NaN results. The
real `dot` loads misaligned unit-stride operands of `REALIGN_BYTES` and more
from the aligned vectors that hold their elements, one load and one shuffle
per vector, which gives the lanes of the unaligned loads and so the same
bits; on a Xeon W-2145 misaligned operands in L2 ran at 0.55 of the aligned
speed with unaligned loads and at the aligned speed realigned, and on an
Apple M1 the realigned loop costs nothing above 32 KiB. The realigned `asum`
took 1.25 to 1.5 times the time of the unaligned loads on the M1 and is not
a default. The
defaults follow one rule: the accumulators, the operands and the scalar
broadcasts of one iteration take at most 384 bytes, three quarters of the 512
bytes of vector registers of 128-bit NEON and AVX2. For the reductions this sets
`U`: `U = 4` for a real and `U = 1` for a complex `dot` with 64-byte vectors
(`U = 2` for `ComplexF64`, an exception that the records of the Xeon and the
M1 decide), `U
= 3` for `asum`, `U = 4`, `3` or `2` for `iamax` (`Float32`, `Float64` and
complex types: the search loop of 64-bit parts also holds a vector of sums),
and `U = 2` for `nrm2`, which keeps `U`
medium accumulators, one small and one large accumulator shared by all, and the
largest and smallest values of a group. For an elementwise kernel, whose `U`
does not change the results, it sets the vector width: the complex `axpby!`
and `rot!` use 32-byte widths (`narrow_width`) to leave room for both operands,
their swapped components and the scalar broadcasts. Complex `axpy!`, scaling,
`axpby!` and `rot!` keep components interleaved and swap adjacent lanes for
imaginary products; their explicit multiplications and FMAs follow the scalar
reference order. The complex `nrm2` and `asum` take 32-byte vectors of elements
as well, which hold 64 bytes of components. Every other kernel uses 64-byte
vectors. The kernels whose loops store to an array, `copy!`, `swap!`, `fill!`,
`scal!`, `axpy!`, `axpby!` and `rot!`, pass the addresses of their unit-stride
arrays in registers (`Contiguous`), so that the compiler does not reload them
after each store; the reductions only load, and index their arrays directly. The
measurements against the criteria below have not been made.

Performance criteria: for bandwidth-bound cases held in L1, within about 10% of
the load-port or FMA limit from the calibration, whichever applies; for larger
bandwidth-bound cases, within about 10% of the bandwidth measured for their
access pattern and working-set size (section 1.4); at least equal to single-threaded OpenBLAS for every size
above 64. For latency-bound cases, InnerBLAS has no `ccall` and no library
argument checking, and should be faster than every backend.

### 3.5 Stage 3: level 2

Each new kernel gets its reference kernel in this stage; `gemv!` has its
reference from stage 0.

1. `gemv!` without transpose (`y = alpha*A*x + beta*y`), in axpy form over the
   columns, with register blocking in both directions: a block of `y` stays in
   registers while a group of columns (for example four) streams past, so each
   element of `A` is loaded once and each register of `y` serves several
   columns. Each register of `y` is one dependent FMA chain, so the block needs
   at least `r × L` vectors, with `r` the FMA rate the loads allow (about one
   vector load of `A` per FMA, section 1.2): about 12 vectors, 24 Float64
   elements, on the M1 for data in L1. A block of four vectors limits the
   kernel to one FMA per cycle, below the L2 bandwidth. The row and column
   block sizes are parameters. The `Vectorized{W,U}` kernel keeps `U`
   vectors of `W` rows in registers and sweeps all columns per block, which
   is the evaluation of the reference kernel for every element; a matrix of
   `GEMV_COLUMNS_BYTES` (1 MiB) and more with `GEMV_COLUMNS_MIN` (32)
   columns and more streams groups of `U` columns over
   the accumulators instead, which reads memory at the bandwidth of the
   hardware prefetcher where the blocks, one piece of `U W` rows per column
   and page, ran at half of it on a Xeon W-2145, alone beyond the caches
   and with eight concurrent callers from 8 MB; the accumulators are `y`
   with `β == 0` and otherwise a workspace of `gemv_workspace_size` bytes,
   which the caller passes, so a caller in threaded code passes one.
   `Streaming{W,U}(min_bytes)` streams the columns of every matrix of
   `min_bytes` and more, whatever its number of columns, for the caller whose
   matrices come from memory, which no rule of the kernel can tell from
   matrices in cache: on a Xeon W-2145 a loop over thousands of matrices of
   up to 256 rows per thread lost 12 to 14% to the libraries in blocks and
   matched them with the columns streamed.
2. `gemv!` with transpose or conjugate transpose, in dot form: a group of
   columns is processed together, each column with its own accumulators, and `x`
   is loaded once per group. The number of accumulators per column times the
   group width must reach `r × L`, with `r` the FMA rate the loads allow in
   this form, about one vector load of `A` per FMA (section 1.2). The
   `Vectorized{W,U}` kernel takes groups of `U` columns with one accumulator
   each, so each element is the `Vectorized{W,1}` dot of its column with `x`.
3. `ger!` (`geru!` and `gerc!` for complex types): a rank-1 update, one axpy per
   column. Each element receives one product and one `fma`, so no blocking
   changes the bits, and the `Vectorized` kernel runs the elementwise loop of
   `axpy!` down each column with the product of the column's `y` element.
4. `trmv!` and `trsv!`: upper and lower triangles, unit and non-unit diagonal,
   all transposes. Blocked: a diagonal block of size `nb` is handled by a small
   unblocked kernel and the off-diagonal part by `gemv!`. `nb` is a parameter.
   These are the first kernels built from other kernels, and they fix the
   internal interfaces that the level 3 drivers use later.
5. `symv!` and `hemv!`, reading one stored triangle only. One pass over the
   triangle computes the contributions of the triangle and of its transpose, so
   `A` is read once.
6. `syr!`, `her!`, `syr2!` and `her2!`.

Banded and packed-storage variants (`gbmv`, `tbsv`, `spmv` and others) are not
planned. They are added if a caller needs them.

Performance criteria: for matrices larger than the caches, within about 10% of
memory bandwidth and at least equal to single-threaded OpenBLAS; for matrices
held in L2 (on the M1, up to about 1000 × 1000 in Float64), within about 15% of
L2 bandwidth. Both forms of `gemv!` reach the same fraction of the roofline, so
neither transpose is a slow path. The composed workload of stage 0 is at least
equal to OpenBLAS with one caller and with four when enough cores are available.

### 3.6 Stage 4: the `gemm` microkernel

The microkernel computes `C_tile += A_panel * B_panel` for an `mr × nr` tile of
`C`, with `A_panel` of size `mr × kc` and `B_panel` of size `kc × nr`. The whole
tile of `C` stays in vector registers for the duration of the `k` loop. It is the
only part of `gemm` that runs at peak rate; stages 5 to 7 exist to supply it with
data.

1. A reference tile kernel and a tile test harness: random panels, every tile
   size under test, and every `kc` from 1 to three times the unroll width.
2. The outer-product form. In each `k` step the kernel loads `mr / W` vectors
   from a column of the `A` panel, takes `nr` elements from a row of the `B`
   panel, and issues `mr * nr / W` FMAs. On NEON the element of `B` is used
   through a lane-indexed FMA (`fmla v.2d, v.2d, v.d[lane]`), which needs no
   separate broadcast instruction; `dev/asm.jl` confirms that LLVM emits it.
3. Tile sizes. The number of accumulators, `mr * nr / W`, must be at least the
   calibrated accumulator count, and the accumulators plus the registers for
   `A` and `B` must fit in the register file. Starting candidates:

| Target | Registers | W (Float64) | Candidates (mr × nr) | Accumulators | Registers used |
|---|---|---|---|---|---|
| NEON (M1) | 32 × 128 bit | 2 | 8×4, 4×8, 8×6, 12×4 | 16, 16, 24, 24 | 22, 22, 31, 32 |
| AVX2 | 16 × 256 bit | 4 | 8×6, 12×4 | 12, 12 | 15, 16 |
| AVX-512 | 32 × 512 bit | 8 | 16×12, 24×8, 32×6 | 24, 24, 24 | 27, 28, 29 |

   The register counts assume that `B` elements are loaded as vectors and used
   through lane-indexed FMAs on NEON, and broadcast one at a time into a single
   register on x86. A candidate that uses every vector register leaves none
   for extra vector temporaries, such as shuffles or prefetched operands, and
   may spill; `dev/asm.jl` checks the generated loop. Addresses use a separate
   register file.
4. The complex microkernel: separate real and imaginary accumulators, four real
   FMAs per complex multiply-add, and conjugation of either operand through the
   signs in the FMA sequence. Built after the real microkernel meets its target.
5. The store step. The kernel accumulates into registers that start at zero,
   and the store computes `C = beta*C + alpha*acc`. With `beta == 0` it writes
   without reading `C`.

Performance criterion: with both panels in L1 and `kc` near 256, the Float64
microkernel reaches at least 90% of the calibrated FMA peak. This is the ceiling
for stages 5 to 7; if the microkernel does not reach it, nothing built on it can.

### 3.7 Stage 5: unpacked `gemm`

A driver that applies the microkernel directly to the operands, without packing,
for all four transpose combinations:

- `C = A*B`: the microkernel reads contiguous columns of `A` and takes elements
  of `B` along rows, at a stride of the leading dimension of `B`.
- `C = Aᵀ*B`: the dot form. Both operands are contiguous along `k`, the tile
  accumulators run along `k`, and each accumulator is reduced horizontally once
  after the `k` loop. This is a separate microkernel variant with its own tile
  candidates.
- `C = A*Bᵀ` and `C = Aᵀ*Bᵀ`: rows of `B` are contiguous, so the elements of `B`
  come from contiguous memory; the `A` side is as in the first two cases.
- Edge tiles, when `m` or `n` is not a multiple of `mr` or `nr`: edge kernels
  generated from the same code with the edge size as a type parameter, rather
  than one generic slow edge kernel. One kernel per pair of row and column edge
  sizes is 47 extra kernels for an 8 × 6 tile, per transpose combination and
  element type. The design states the number it generates and its cost in the
  budget of stage 0; where the cost is too high, the row edge uses fewer
  vectors with a partial last one, and the column edge a run-time loop. Most
  defects in `gemm` implementations are in edge handling; the tile test harness
  covers every edge width.
- The quick paths of section 3.1: an empty `C` returns at once, and `alpha ==
  0` or `k == 0` makes the result `beta*C` without reading `A` or `B`.

The unpacked driver remains in the package permanently. For small matrices,
packing costs more than it saves, and threaded callers that perform many small
products use this path.

Performance criteria: at least 70% of peak for square sizes held in L2; at least
50% of peak for square sizes from 32 to 64, edge tiles included. Below size 32,
where the call overhead is a large part of the time and the smallest sizes are
latency-bound, the time per call is at least equal to OpenBLAS at every size, and its ratio to StaticArrays is recorded up to size 16.
For the rectangular shapes of section 2.4, at least equal to OpenBLAS with
one caller and with four when enough cores are available.

### 3.8 Stage 6: packing and workspace

- `pack_A!` copies an `mc × kc` block of `A` into consecutive `mr × kc`
  micro-panels, in the order in which the microkernel reads them. Transposition
  and conjugation happen here: the routine reads `A`, `Aᵀ` or `Aᴴ` and always
  writes the same layout. The last micro-panel is padded with zeros to `mr` rows.
- `pack_B!` does the same for a `kc × nc` block of `B`, in `kc × nr`
  micro-panels padded with zeros to `nr` columns.
- With packing, one microkernel serves every transpose and conjugation case, and
  edge tiles are handled by the zero padding and a partial store of `C`, not by
  separate microkernels.
- For complex types, packing de-interleaves the real and imaginary parts, so the
  complex microkernel reads split data without shuffles.
- The caller supplies the workspace, under the rules of section 3.1.
  `gemm_workspace_size(T, m, n, k, params)` returns the bytes for one padded
  packed block of `A` and one of `B`, with the alignment slack. Packed buffers
  start on a cache-line boundary within the workspace (128 bytes on the M1).

Performance criterion: packing takes less than about 5% of the total time for
square sizes above 512, measured with Profile.jl on the blocked driver.

### 3.9 Stage 7: blocked `gemm`

The five-loop structure of Goto and van de Geijn (2008), as used by BLIS (Van Zee
and van de Geijn 2015), after the quick paths of section 3.1:

```
if m == 0 or n == 0: return
if alpha == 0 or k == 0:
    C = beta*C                   # zero fill without reading C when beta == 0
    return
for jc in 1:nc:n                 # block of nc columns of B and C
    for pc in 1:kc:k             # block of kc along the inner dimension
        beta_p = (pc == 1) ? beta : 1
        pack_B!(Bc, B[pc:pc+kc-1, jc:jc+nc-1])            # Bc stays in L3 or memory
        for ic in 1:mc:m         # block of mc rows of A and C
            pack_A!(Ac, A[ic:ic+mc-1, pc:pc+kc-1])        # Ac stays in L2
            for jr in 1:nr:nc    # micro-panel of Bc      # stays in L1
                for ir in 1:mr:mc
                    microkernel!(C tile, Ac micro-panel, Bc micro-panel, alpha, beta_p)
```

- `GemmParams{T,W,MR,NR}` holds the register tile as type parameters and `mc`,
  `kc`, `nc` and the size below which the unpacked driver of stage 5 is used as
  run-time fields of an immutable argument. `beta` is applied during the first
  `pc` block only; later blocks accumulate with `beta = 1`. Because `k > 0`
  after the quick paths, the first block always runs.
- The default `GemmParams` are fixed values, the same on every machine, from
  the capacity rules of the theory's matrix multiplication chapter applied to
  the smallest cache configuration among the measured machines; the first
  sweep of section 3.10 fixes the values. Tuned parameters are an explicit input: the table of
  section 3.10, keyed by register file, element type and caller count, and
  the analytical model of Low et al. (2016) applied to a machine's measured
  cache sizes both yield a `GemmParams` that the caller passes. The function
  that returns a tuned `GemmParams` takes the number of concurrent callers as
  an argument and divides the shared cache levels between them. The parameters
  are part of the call and appear in every record, so a result can be
  reproduced by passing the same parameters.
- Starting points on the M1 before tuning, from the capacity rules of the
  theory's matrix multiplication chapter: `kc` such that a `B` micro-panel and
  two `A` micro-panels, `(nr + 2 mr) kc sizeof(T)` bytes, use at most half of
  the 128 KB L1, which gives `kc <= 409` for an 8 × 4 Float64 tile, so `kc`
  between 256 and 400; `mc` such that the packed `A` block uses about half of
  one caller's share of the L2, `mc ≈ (L2 share / 2) / (kc sizeof(T))`, about
  2048 with one caller and `kc = 384`, and a quarter of that with four callers;
  `nc` of several thousand, limited by the workspace the caller provides.

Performance criteria: at least 85% of the calibrated FMA peak for square sizes
from 512 to 4096 on the M1 with one caller, and at least equal to
single-threaded OpenBLAS above size 256. With 2 and 4 callers, the aggregate
throughput and the throughput per caller are recorded, beside OpenBLAS with the
same callers. Accelerate's AMX rate is recorded beside these as a reference.

### 3.10 Stage 8: tuning

`bench/tune_gemm.jl` sweeps the tile candidates of stage 4, then `kc`, then `mc`,
then `nc`, then the unpacked-to-packed threshold, each with the values chosen so
far held fixed, on a fixed set of shapes, with one caller and with as many
callers as there are cores in the measured class. The cache blocks that are best for one
caller are often too large for several. It writes a record and prints the
`GemmParams` table entries for the machine. The table in the source changes only
together with a committed record.

Run the same sweep on available AArch64 and x86 machines to populate the
parameter table for their instruction sets. Each entry includes its
calibration and benchmark records; an unmeasured target uses the documented
fallback parameters.

Tuned parameters are an input of the kernels, never a default (CLAUDE.md,
design requirements). A profile holds the parameters of every kernel for one
machine and one caller count, and a caller passes it, or the algorithm it
yields for a kernel, as the algorithm argument, as it passes a workspace. The
parameters that fix the shape of the generated code, the vector width, the
accumulator count and the register tile, are type parameters drawn from a
small closed set that the precompile workload compiles; the loop bounds, the
cache blocks and the packing threshold, are fields, so a profile for a new
machine compiles no new kernel code for the argument types that the workload
covers, which the fresh-process test of section 3.2 checks. A caller extracts
each kernel's algorithm from the profile before a hot loop, so that its own
code specializes on the algorithm and not on the whole profile. Records store
the profile of every run, tests run under a pinned profile, and the harness
times any profile on any machine, since LLVM runs every width anywhere.

A profile comes from one of three sources, in order of machinery: the table
in the source, keyed by the register file of the host (128-bit NEON, AVX2 or
AVX-512), with the machine-independent defaults as the fallback of an
unmeasured class; a sweep on the host, such as `bench/tune_gemm.jl`, written
as a record that the caller loads; or a planner that times a few candidates
at the caller's setup and returns the fastest, whose choice the caller
records, because timing noise makes it nondeterministic and the bits of a
reduction depend on it. The sweep and the planner measure the process that
runs them; the table holds earlier measurements, and its class is named by
the caller or chosen by a setup-time detector of the host's register file
that lives outside the kernels. No kernel reads the host, and nothing reads
it at compile time: a value read from the host at compile time is captured
once in the package image, and a multi-target image carries it to other CPUs;
a value read at run time describes the host, not the code variant that Julia
loaded, which is narrower when the image's target list lacks the host's
level. A mismatch between the table's class and the loaded variant costs
speed only: the arithmetic and the recorded parameters are those of the
parameters passed.

The kernels keep no process state. A convenience layer above them, such as
the `mul!` methods of section 5, may resolve a profile once per process and
caller count where measurements show a gain that a default call would notice.

The interface of tuned calls, with `profile`, `host_class`, `tune`,
`algorithm`, `parameters` and `bind` the functions that this stage adds:

```julia
using InnerBLAS
const IB = InnerBLAS

# Setup, once per process and caller count: a profile from the table, with
# the class named by the caller or found by the setup-time detector, or from
# the planner, which times the precompiled candidates on this process.
p = IB.profile(:avx512; callers=8)
p = IB.profile(IB.host_class(); callers=8)
p = IB.tune(Float64; callers=8)
IB.parameters(p)                      # the values, for a log or a record

# Either pass each kernel's algorithm, extracted before the loop for the
# arrays' types, after the workspace ...
alg_dot = IB.algorithm(p, IB.dot, x, y)
alg_gemm = IB.algorithm(p, IB.gemm!, A, B, C)
ws = Vector{UInt8}(undef, IB.gemm_workspace_size(Float64, m, n, k, alg_gemm))
s = IB.dot(x, y, alg_dot)
IB.gemm!('N', 'N', α, A, B, β, C, ws, alg_gemm)

# ... or bind the profile once and call the bound routines by their names.
(; dot, gemm!) = IB.bind(p)
s = dot(x, y)
gemm!('N', 'N', α, A, B, β, C, ws)
```

A call without the algorithm argument uses the machine-independent default.
A profile holds the algorithms of one level of section 5: host-tuned, the
`Vectorized` and `Streaming` parameters of the class, which `profile`
returns by default, or fast, the parameters of `Fast` for the class, which
`profile` returns when asked for that level, for example by a keyword such
as `level = :fast`. `tune` measures the candidates of the level it is asked
for. `algorithm(p, kernel, arrays...)` takes the arrays as `default_algorithm`
does and returns the profile's entry for their types, or `Reference()` for
arrays of different element types or of types outside the four BLAS types,
so a profile never rejects a call that the default accepts. `bind(p)`
returns a named tuple with one closure per kernel; each captures only that
kernel's entries of the profile, so that a change of another kernel's
parameters does not change its type, and passes the entry for its array
arguments as the last argument, so a bound routine accepts every argument
form of the kernel. A closure is a value whose type carries its entries'
types, so a call through it compiles to the same code as the explicit form
and allocates nothing. Destructuring the tuple gives the kernels' names to
local variables without the package exporting them, which it does not do
because the names clash with those of `LinearAlgebra`; in a scope that has
imported `LinearAlgebra`'s `dot` or `axpy!` the destructuring goes in a
function or a `let` block. A bound routine takes no algorithm argument; a
call that needs another algorithm uses the qualified kernel. The candidates
of `tune` are the closed set that the precompile workload compiles, so tuning
compiles no kernel code for `Vector` and `Matrix` arguments.

The machine-independent defaults are acceptable when the tuned profile of a
measured machine gains less than about 10% over them: the geometric mean of
the time ratios of the profile to the defaults per class, over the cases of
the level 1 and level 2 suites, as the report computes it, from records whose
calibration drift is below the threshold and whose two passes agree within
it. A larger gain on one class is a reason to revise the default for every
machine when the revision loses little elsewhere, and otherwise a reason for a
table entry, not for a machine-dependent default.

## 4. After `gemm`

Later stages address gaps identified by the repository's benchmarks, in this
order:

1. **Rectangular products and combined reductions.** Measure the shapes and
   composed workloads of section 2.4. Consider fused kernels when they remove
   a pass over memory, such as a dot product and a norm in one vector pass,
   or two products `V*Y` and `W*Y` that reuse the same small matrix `Y`.
2. **Reusable packed operands and serial batch APIs.** Allow a caller to pack
   an operand once and share it read-only across products. A serial batch
   interface processes multiple products on the calling thread with one
   workspace. Both interfaces leave parallelism and storage with the caller.
3. **Packing by shape.** Compare unpacked, partially packed (only `A` or only
   `B`) and fully packed paths over the size grid. Select thresholds from
   measurements. Packing fused with the first microkernel pass (Xu et al.
   2023) is a separate experiment.
4. **Other level 3 kernels and factorizations.** Add `syrk!` and `herk!` using
   the `gemm` machinery to compute one output triangle, and `trsm!` using
   `gemm!` for off-diagonal updates. Cholesky, LU with partial pivoting and QR
   follow with their own reference implementations, tests and benchmark
   suites. Each uses caller-owned workspace and the completed level 3 kernels.

## 5. Open decisions

Each is settled at the stage named, and the decision is recorded in CLAUDE.md or
in the docstring of the kernel concerned.

- **API shape and transpose representation (stage 0): settled.** BLAS names,
  not exported and marked `public`; matrix operands given either with a BLAS
  character flag or as a `LinearAlgebra` wrapper; internal flag types below
  the entry points (section 3.2). Recorded in the docstring of the
  `InnerBLAS` module. `mul!` methods can be added on top later without
  changing these entry points.
- **How the vector width reaches the kernels (stage 1): settled.** The default
  width is fixed in bytes, the same on every target: 64 (`DEFAULT_VECTOR_BYTES`,
  `default_width`), or 32 (`narrow_width`) for a kernel whose operands and
  scalar broadcasts of one vector exceed the register budget at 64: the complex
  `axpby!` and `rot!`, and the complex `nrm2` and `asum`, whose vectors hold
  twice as many components as elements (section 3.4). LLVM splits the vectors
  into the hardware's (section 3.3). A width detected at run time would make
  every call dispatch on a run-time value. Recorded in CLAUDE.md and in the
  docstrings of `DEFAULT_VECTOR_BYTES` and `default_width`.
- **Tuned parameters as an input (stage 2): settled.** Default parameters are
  the same on every machine, so a default call gives the same bits everywhere.
  Parameters tuned to a machine reach a kernel only as the algorithm argument,
  from the table, a sweep or a planner of section 3.10, and records store the
  parameters of every call, so passing them on another machine repeats the
  result. The kernels detect nothing and keep no process state; a convenience
  layer above them may keep a process-wide profile. A default computed from
  the host at compile time is not used because a package image captures it
  once and a multi-target image carries it to other CPUs, and one computed at
  run time is not used because it describes the host, not the code variant
  that Julia loaded, and because it would give a default call different bits
  on different machines. Recorded in CLAUDE.md.
- **`scal!` with `alpha == 0` (stage 2): settled.** `x` is set to zero
  without being read, by the rule for `beta == 0`, although the reference
  BLAS multiplies. Recorded in the docstring of `scal!`.
- **`iamax` with NaN entries (stage 2): settled.** The result is the index of
  the first NaN key. Recorded in the docstring of `iamax`.
- **The argument order of `copy!` and `swap!` (stage 2): settled.** Julia's
  order: `copy!(y, x)` with the destination first, as `copy!(dst, src)`,
  although the BLAS `copy(x, y)` takes the source first; `swap!(x, y)` is
  symmetric. Recorded in the docstring of `copy!`.
- **Scalar conversion (stage 0): settled.** Scalars are converted at entry to
  `real(T)` if real and to `T` otherwise, where `T` is the promotion of the
  array element types (section 3.2). Recorded in CLAUDE.md and in the
  docstrings of the module and of each kernel with scalars.
- **Allocation with allocating element types (stage 0): settled.** The
  allocation-free contract covers element types whose arithmetic does not
  allocate. For a type whose arithmetic allocates, such as `BigFloat`, a
  kernel allocates only what that arithmetic allocates, and results also
  depend on the type's own global settings, such as the `BigFloat` precision.
  Such types are supported for correctness, for example as higher-precision
  references. Recorded in CLAUDE.md, the README and the module docstring.
- **The register budget of the complex `axpy!` (stage 2).** With a complex
  `α`, the default complex `axpy!` holds per vector `x` and `y`, 128 bytes of
  interleaved components each, and two broadcasts of the parts of `α`, 512
  bytes in all, above the budget of 384 bytes counted at full vector size. The
  AVX2 code has no spills, because LLVM keeps one register per broadcast. A
  narrow width with `U = 3` measured on a Xeon W-2145 (Skylake-SP) took
  0.88-1.03 of the time on AVX2 code but up to 1.22 on AVX-512 code in L1;
  the M1 is unmeasured. Decide whether the budget counts broadcasts at the
  size of one hardware register, or the default width of the complex `axpy!`
  becomes `narrow_width`.
- **Element types with fast paths (stage 2).** The reference kernels are
  generic and run on `BigFloat` in tests from stage 0 (rule 1). Decide which
  types beyond the four BLAS types, such as double-double numbers, get
  optimized paths.
- **Minimum Julia version: settled.** Julia 1.12, the oldest version that CI
  tests (section 1.8). Recorded in `Project.toml` and the README.
- **A relaxed algorithm beside the reproducible one (after stage 2, before
  stage 5): settled.** A separate set of kernels, `Fast`, is optimal for the
  machine and takes all its parameters as input, from a profile of section
  3.10; it has no machine-independent defaults. `Vectorized` stays the
  reproducible algorithm, with defaults that are the same on every machine,
  and is the test oracle of `Fast`. `Fast` keeps the error bounds, computed
  with the largest depth over its choices, the allocation-free and
  thread-free kernels, and determinism for the same data, address,
  parameters and machine; it gives up bitwise equality across layouts,
  addresses and machines, so that it may peel for alignment in reductions,
  take accumulator counts and widths per target, and sum vectors in pairs.
  It never makes results depend on timing or thread count, and never changes
  the floating-point environment. The measured costs that motivate it, on a
  Xeon W-2145: `nrm2` and `iamax` over an array whose start is not a
  multiple of 64 bytes take 1.3 times as long in L2 as over an aligned one,
  where OpenBLAS peels elements up to an aligned address (the real `dot`
  forms its vectors from aligned loads and shuffles there, which keeps the
  bits; for `asum` the same loop loses on the M1), and the reductions in L1
  lose 10% to 20% to the
  accumulator counts that the register budget of 128-bit NEON and AVX2
  allows. With peeling, two runs of one program can differ in the last bits,
  because their arrays lie at different addresses; applications that compare
  results bit for bit need `Vectorized`.

  Two independent choices describe a call. The algorithm type states what
  fixes the bits: `Reference`, the scalar loops and the test oracle, by the
  data alone; `Vectorized`, and `Streaming`, which gives its bits, by the
  data and the parameters, on every machine; `Fast` by the data, the
  parameters, the addresses and the layout, on one machine. The source of
  the parameters is the other choice: the machine-independent defaults, used
  by a call without the algorithm argument, or a profile of section 3.10
  tuned to the host. `Vectorized` takes either; `Fast` takes a profile only.
  A call of `Vectorized` with tuned parameters is not a contract of its own:
  passing the same parameters on another machine gives the same bits.
  Offered to users as levels, these choices form four, from strict to fast:
  `Reference`; portable, a call with the defaults; host-tuned, `Vectorized`
  with a profile; and fast, `Fast` with a profile. Only the convenience layer
  above the kernels names the levels, as a choice in `profile` (section
  3.10); the kernels know only the algorithm types, and public names spell
  the levels out rather than abbreviate them. Recorded here until the first
  `Fast` kernel, then in CLAUDE.md and its docstring.
- **Defaults of `Vectorized` (stage 2).** The defaults are chosen to be
  sensible on several machines at once, in the hope that their optimal
  parameters coincide, rather than for one machine. `bench/sweep_defaults.jl
  run` times every candidate `Vectorized{W,U}` of each level 1 kernel and
  element type on a host, at short sizes and at a quarter of each data cache,
  aligned and offset by one element, and writes a record; `summarize` ranks
  the candidates of the records of several machines by their worst ratio to
  the fastest candidate of each machine. A default changes only with records
  of at least the Xeon W-2145 (AVX-512 and AVX2 code) and an AArch64 machine
  such as the M1. A change of a reduction's default changes its bits, so the
  defaults change rarely and together. Not covered by the sweep: algorithms
  other than `Vectorized{W,U}`, such as a complex `dot` on interleaved
  components, and the size thresholds of the kernels (`iamax_search_length`,
  `ALIGN_HEAD_BYTES`), which change only the speed.

## References

- E. Anderson, Algorithm 978: Safe scaling in the Level 1 BLAS, ACM Trans. Math.
  Softw. 44(1), Article 12 (2017), doi:10.1145/3061665.
- K. Goto and R. A. van de Geijn, Anatomy of high-performance matrix
  multiplication, ACM Trans. Math. Softw. 34(3) (2008).
- N. J. Higham, Accuracy and Stability of Numerical Algorithms, 2nd ed., SIAM
  (2002), chapters 3 and 8.
- N. J. Higham and T. Mary, A new approach to probabilistic rounding error
  analysis, SIAM J. Sci. Comput. 41(5), A2815–A2835 (2019).
- T. M. Low, F. D. Igual, T. M. Smith and E. S. Quintana-Ortí, Analytical
  modeling is enough for high-performance BLIS, ACM Trans. Math. Softw. 43(2)
  (2016).
- Reference BLAS, `dgemm.f`, `dgemv.f` and `daxpy.f`, https://www.netlib.org/blas/.
- F. G. Van Zee and R. A. van de Geijn, BLIS: A framework for rapidly
  instantiating BLAS functionality, ACM Trans. Math. Softw. 41(3) (2015).
- D. Viswanath and L. N. Trefethen, Condition numbers of random triangular
  matrices, SIAM J. Matrix Anal. Appl. 19(2), 564–581 (1998).
- S. Williams, A. Waterman and D. Patterson, Roofline: an insightful visual
  performance model for multicore architectures, Commun. ACM 52(4), 65–76
  (2009).
- R. Xu, F. G. Van Zee and R. A. van de Geijn, GEMMFIP: unifying GEMM in BLIS,
  arXiv:2302.08417 (2023).
