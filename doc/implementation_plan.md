# Implementation and measurement guide

This document states the kernel contracts, numerical tests, benchmark methods
and performance criteria for InnerBLAS. It also specifies proposed matrix
and factorization kernels. Sections 1 and 2 define how to make and interpret
measurements. Section 3 describes the current vector and matrix--vector
kernels, followed by the proposed matrix product and tuning interface.

The current API contains the level 1 operations `copy!`, `swap!`, `fill!`,
`scal!`, `axpy!`, `axpby!`, `dot`, `dotc`, `dotu`, `asum`, `iamax`, `nrm2`, `rot!`
and `rotg`, the level 2 operations `gemv!`, `ger!`, `geru!` and `gerc!`, and
the level 3 operation `gemm!`. Every kernel has a reference implementation and
numerical tests. Except for the scalar `rotg`, each also has an optimized
implementation, selected by default when all arrays have the same one of the
four BLAS element types: `Vectorized`, and for `gemm!` the unpacked driver
`Unpacked`, which uses register tiles for real types and the loops of the
reference kernel for complex ones.

The harness provides calibration, level 1, level 2, `gemm` and composed
workloads, InnerBLAS and OpenBLAS backends, an MKL backend on x86, concurrent
callers, accuracy checks, measurement records, comparison and reporting.
Inputs are generated from dimensions and seeds saved in each record. Cold-cache
measurements, the other backends in section 2.1, projection checks and the
composed workloads that need `gemm` are specified here but are not
implemented. Records in
`doc/measurements/` include experiments from different commits and machines;
each record's source fingerprint, calibration drift and accuracy status must
be checked before using it to support a performance claim.

## Rules

1. Every kernel has a reference implementation in `src/reference/`: plain loops,
   no SIMD, correct for every supported element type, stride, transpose and
   conjugation. A reference kernel is generic over the element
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
   CI starts the tests with `--check-bounds=yes`, which disables `@inbounds`
   and changes both the speed and the generated code; `Pkg.test` inherits
   the setting of the session. `bench/common.jl` refuses to measure with the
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
  fresh processes with InnerBLAS precompiled into a temporary depot, in one
  image partition unless `--image-threads` gives more (section 1.5).
- `bench/tune_gemm.jl`: the proposed parameter sweep for a matrix product;
  the script is not implemented yet.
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

Calibration measures the rooflines used to interpret kernel timings. It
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
  multiply-add sequence used by the vector primitives.
- **Load throughput.** A loop of independent vector loads from a buffer held in
  L1 gives the number of vector loads per cycle, `N_ld`. Without the clock
  frequency, the calibration states it as vector loads per FMA slot, the
  ratio `N_ld / P` of the load rate to the vector FMA rate at the peak; each
  loaded vector is added to one of eight accumulators, so on a core whose
  additions are slower than its loads the ratio is a lower bound. A kernel that needs
  `l` loads per FMA can start at most `min(P, N_ld / l)` FMAs per cycle, and
  needs that rate times the FMA latency in independent accumulators (the FMA
  rate equation of the theory's machine chapter). This is the load-port limit
  of the level 1 and level 2 criteria.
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
- **Warm and cold cache.** Current suites reuse the same operands for warm
  cases. A proposed cold case rotates through a ring of operand copies whose total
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
  A future check for products larger than about 10^8 flops can use the projection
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
    `image_threads`, the number of partitions of the loaded package image of
    InnerBLAS (0 if it is not loaded from one), `backend_threads`, `callers`,
    `t_min`;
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

Julia compiles a package image in `JULIA_IMAGE_THREADS` partitions, by default
half the CPU threads available to the compiling process, and optimizes each
partition on its own: a function or a constant of another partition is an
external declaration to it. The same source can therefore compile to different
code, with the same bits. On the Xeon W-2145, 988 of the 1592 specializations
of InnerBLAS compiled to the same instructions in images of 1 and 8
partitions; the others were mostly drivers and error paths, whose loads of
Julia objects of other partitions differ. Two effects changed timings:

- A choice between a loaded complex element and `zero(Complex{F})` compiles to
  a load from a choice of two addresses, one of them a constant in memory,
  which LLVM folds only if the constant is in the same partition. In images of
  4 and 8 partitions the `trsm!` tiles with transposed loads gathered their
  elements one at a time and spilled, and `trsv!` with `op(A)` transposed took
  1.3 times as long below order 1024. The tiles now choose each real part
  against a real zero (`parts_or_zero`) and compile to the same code in both
  images. A kernel does not choose between a loaded value and a constant of a
  composite type.
- Identical instructions at other addresses: the loop of `nrm2` for
  ComplexF64 spanned three cache lines in the image of 8 partitions and two in
  that of 1, and took 1.12 to 1.18 times as long. The source does not control
  this placement, which also changes with unrelated changes to the package.

A default precompilation with `Pkg` uses several partitions, and one started
from a process under `taskset` uses one, since it sees one CPU. A record that
compares commits or supports a claim uses an image of one partition, built for
example with `JULIA_IMAGE_THREADS=1 julia --project=bench -e 'using InnerBLAS'`
in a clone with its own depot or project; the header field `image_threads`
shows the partitions of the image that ran, and `bench/report.jl` does not
compare records of different partition counts.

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
  x86-64 (AVX2 or AVX-512): the minimum Julia version 1.13 with one thread and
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

The table lists implemented and proposed adapters. The current harness has
InnerBLAS, OpenBLAS and, on x86, MKL adapters. The remaining adapters need
implementations and validation before their results can support comparisons.

| Backend | Loaded through | One-thread setting | Platforms | Role |
|---|---|---|---|---|
| OpenBLAS | Julia's default (`OpenBLAS_jll`) | `BLAS.set_num_threads(1)` | all | primary reference |
| Apple Accelerate | AppleAccelerate.jl | `VECLIB_MAXIMUM_THREADS=1` at process start | macOS | level 1 and 2 reference; level 3 runs on the AMX unit (section 2.3) |
| BLIS | BLISBLAS.jl (`blis_jll`) | `BLIS_NUM_THREADS=1` at process start | where `blis_jll` is built | the matrix-product design of sections 3.6--3.9 |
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
  and conjugation combination. `bench/suites/gemm.jl` implements this grid
  with `α = 1`, `β = 0.5`, and `β = 1` for the updates; the InnerBLAS backend
  passes the workspace of the default algorithm, so that its large products
  pack. The accuracy check of a product computes up to 24 rows and 24
  columns of `C` in higher precision, evenly spaced from the first to the
  last, since all of `C` in BigFloat would take minutes at `n = 1024`.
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
  and with the available caller counts of section 1.9. The current suite uses
  the reduction/update sequence; matrix-matrix cases require `gemm!`.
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

## 3. Kernel design and test requirements

### 3.0 Scope

Reference kernels, SIMD primitives, level 1 kernels, `gemv!`, `ger!`,
`gemm!` with the real and complex register tiles of section 3.6, the unpacked driver of
section 3.7 and the packed and blocked driver of sections 3.8 and 3.9,
`syrk!` and `herk!` on the tiles and drivers of `gemm!` (section 3.11),
`trsm!` with its reference kernel, unpacked tiles and packed driver (section
3.12), `trsv!` and `trmv!` (section 3.5), tests and the measurement harness
are present. The level 2 symmetric and Hermitian operations described below
are proposed. The dot form,
default block sizes and the tuning interface of matrix multiplication are
proposed in sections 3.7--3.10. Their numerical and performance criteria
are design targets, not measured properties of the current package. A record in `doc/measurements/` must identify any change to
a target. The percentages below are starting targets to compare with measured
rooflines.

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

### 3.2 Common kernel contracts

The entry points share argument checks, scalar conversion, algorithm
selection and layout dispatch. These rules apply to the implemented kernels
and constrain proposed kernels as well.

- **Reference kernels.** Each public operation has a plain-loop implementation
  in `src/reference/`. Its source fixes the evaluation order and its rounding
  depth and underflow functions support the checks of section 3.1. These
  kernels are generic over element type, so `BigFloat` operands provide
  higher-precision reference results. Their arithmetic may allocate; the
  allocation-free contract applies to element types whose arithmetic does
  not allocate. `nrm2` uses scaled sums of squares so finite inputs with a
  representable norm do not overflow in an intermediate sum. A real dot
  product accumulates in increasing index order with explicit `fma`; its
  depth is `k`. A complex dot product has depth `2k`. `gemv!` applies `α`
  after this accumulation and stores with the operations stated in its
  reference source.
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
  variant and edge size is a separately compiled method. Record the
  precompilation time, the size of the compiled package image, the load time,
  and the time of the first call of each kernel after changes that add
  specializations. A kernel design states how many specializations it generates per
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
  size. The budget compiles the image in one partition (section 1.5), so that
  the size does not depend on the CPU threads of the machine; an image of
  InnerBLAS in 8 partitions was 4.4 MB larger on the Xeon.
- **Other argument handling.** Dimension checks, and the aliasing rule: aliased
  arguments are unsupported unless a docstring says otherwise, and are not
  checked.
- **Source layout.** `src/InnerBLAS.jl` includes `algorithms.jl` (the
  `Algorithm` types and defaults), `arithmetic.jl` (scalar operations with a
  fixed evaluation: the `fma` sequences of complex products and updates),
  `simd.jl` (the vector primitives),
  `flags.jl` (operation flags and their conversion), `layout.jl` (layout
  tags), `checks.jl` (argument checks, scalar conversion and the output
  scaling of the quick paths), `workspace.jl`, `depth.jl` (the depth
  and underflow functions), one file per public kernel under `level1/` and
  `level2/` with its entry point, the register tile of the matrix product
  under `level3/gemm/`, and the reference kernels under `reference/`. SIMD kernels live under the level directories and the shared
  vector helpers under `src/simd/`.
- **Test utilities in `test/`.** `test/testutils_testsetup.jl` defines the
  `TestUtils` test setup. Size grids; the checks of section 3.1, with
  higher-precision results from the reference kernels on converted operands and
  depths from the kernels' depth functions; the floating-point environment
  assertion of section 3.1; generators for strided and offset views; NaN-filled
  and guarded buffers; an AllocCheck helper; the comparison with
  `LinearAlgebra.BLAS`; and a helper that runs a call from concurrent tasks and
  compares their results.
- **Measurement harness.** Chairmarks sampling uses the evaluation policies
  of section 1.3, calibration, accuracy checks and the record header of
  section 1.5. The suites measure warm-cache cases with one or several
  concurrent callers against OpenBLAS and, on x86, MKL.
- **Composed workload.** `bench/suites/composed.jl` runs the reduction/update
  sequence of section 2.4 with `n` in {1024, 16384}, `k` in {4, 16}, and
  chunk lengths in {64, 256}. It uses `gemv!` for the products, `axpy!` for
  vector updates, and `dot` and `nrm2` for the reductions. Partial results
  are combined in fixed chunk order. Run with 1, 2 and 4 callers where the
  measured core class has enough cores, and compare with OpenBLAS using the
  same partition and combination order.
- **CI.** The four-thread test configuration of section 1.8.

The package tests exercise the common contracts with one and four threads.
Performance claims about the composed workload require calibration records
and comparison at each available caller count up to four.

### 3.3 Vector primitives

The runtime dependencies outside the standard library are SIMD.jl, for the
vector primitives, and PrecompileTools, for the precompile workload in
`src/precompile.jl`. The calibration of section 1.2 is completed with FMA
latency, the split complex sequence, and load latency.

The implemented kernels share these building blocks, each with its own tests:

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
design counts registers at the native width; where measurements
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

Check each primitive's generated vector path with `dev/asm.jl` and run its
tests for `W` = 2, 4 and 8 on each test target.

### 3.4 Level 1 kernels

The following operations have reference and optimized implementations except
for scalar `rotg`. Their performance claims require the records, accuracy
checks and calibration of sections 1 and 2.

1. `copy!`, `swap!`, `scal!`, and filling and zeroing (`fill!`).
   Bandwidth-bound, no reductions. `copy!(y, x)` takes the destination first,
   as Julia's `copy!(dst, src)`, not the source first as the BLAS `copy`.
   `scal!` with `alpha == 0` writes zeros without reading `x`: the reference
   BLAS multiplies, so NaN and Inf in `x` propagate, and optimized libraries
   have not all agreed (the OpenBLAS shipped with Julia 1.12 multiplies);
   InnerBLAS follows its rule for `beta == 0` instead.
2. `axpy!` and `axpby!`.
3. `dot`, and for complex types `dotc` (conjugated first argument) and `dotu`.
   The number of accumulators matters for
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
   QR and eigenvalue routines use these operations.

The optimized kernels primarily use `Vectorized{W,U}`, with the
vector width `W` and the vectors per main-loop iteration `U` as type parameters;
for a reduction `U` is the number of vector accumulators. `copy!` and `fill!`
default to `Streaming{W,U}(DEFAULT_STREAMING_BYTES)`, the same loop with
non-temporal stores from the first aligned element when all their arrays are
unit-stride and hold at least 16 MiB together; it gives the same bits.
`gemv!` also accepts `Streaming` to set its column-streaming size threshold.
`nrm2` accepts `Nrm2Sequential{W,U}`, which updates each vector in a medium
group before loading the next and preserves the arithmetic result. Other
kernels reject these specialized algorithms. A kernel reads with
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
Compare measurements against the criteria below using records whose source
fingerprint and calibration match the kernel being assessed.

Performance criteria: for bandwidth-bound cases held in L1, within about 10% of
the load-port or FMA limit from the calibration, whichever applies; for larger
bandwidth-bound cases, within about 10% of the bandwidth measured for their
access pattern and working-set size (section 1.4); at least equal to single-threaded OpenBLAS for every size
above 64. For latency-bound cases, InnerBLAS has no `ccall` and no library
argument checking, and should be faster than every backend.

### 3.5 Level 2 kernels

`gemv!`, `ger!`, `trsv!` and `trmv!` have reference and optimized
implementations. The symmetric and Hermitian operations in items 5 and 6 are
proposed.

1. `gemv!` without transpose (`y = α*A*x + β*y`) uses the axpy form over the
   columns. The `Vectorized{W,U}` kernel keeps `U`
   vectors of `W` partial sums in registers and sweeps all columns per block, which
   is the evaluation of the reference kernel for every element. On a
   unit-stride matrix, rows left after the blocks that blocks of fewer
   vectors and vectors of halving width would take in more than one pass,
   other than whole vectors, take one pass: the whole vectors and a masked
   vector for the rows after them: on a Xeon W-2145, 7 rows of Float32 and
   Float64 with 16 and 96 columns took 0.44 to 0.74 of the time of the passes
   and 63 rows 0.25 to 0.69
   (`doc/measurements/gemv_rows_skylake-avx512_20261008`); a matrix of
   `GEMV_COLUMNS_BYTES` (1 MiB) and more with `GEMV_COLUMNS_MIN` (32)
   columns and more streams groups of `U` columns over
   the accumulators instead, which reads memory at the bandwidth of the
   hardware prefetcher where the blocks, one piece of `U W` rows per column
   and page, ran at half of it on a Xeon W-2145, alone beyond the caches
   and with eight concurrent callers from 8 MB; the accumulators are `y`
   with `β == 0` and otherwise a workspace of `gemv_workspace_size` bytes,
   which the caller passes when this form is wanted with `β != 0`. Columns
   that do not start at multiples of 64 bytes take 1.8 to 2.2 times as long
   from L2, where every load spans two cache lines, as with MKL (1.5 to 1.8)
   and OpenBLAS; loads at multiples of 64 bytes with a shuffle into the
   rows, as the realigned `dot`, gained 12 to 15% and took 1.7 times the
   time of aligned columns, since the shuffle takes the port of a
   multiply-add, and are not used
   (`doc/measurements/gemv_misaligned_skylake-avx512_20261009`).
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
3. `ger!` (`geru!` and `gerc!` for complex types): a rank-one update down each
   column. Each real element first rounds `x[i]*y[j]`, then updates `A[i,j]`
   with `fma(α, product, A[i,j])`. Complex products and updates use the
   explicit real operations of `scale` and `fma_axpy`. No output element
   depends on another, so vector width and column traversal do not change
   the bits. The `Vectorized` path applies these operations lane by lane.
   On a unit-stride matrix it updates groups of `ger_group(T)` columns, 4
   for a real and 2 for a complex type, then groups of half as many: each
   vector of `x` is loaded once per group, and the broadcasts of the
   group's elements of `y` are formed before the loop over rows. On a Xeon
   W-2145 the groups take about half the time of one column per pass for
   matrices of 8 to 64 rows and columns, 0.2 to 1 for wide matrices of few
   rows and 0.6 to 0.85 for tall matrices from memory, with AVX-512 and AVX2
   code; Float64 matrices of up to 7 rows and columns take up to 1.3 times
   as long, and some matrices held in L2 up to 1.1 times
   (`doc/measurements/ger_groups_skylake-avx512_20261003`).
4. `trsv!` and `trmv!`: upper and lower triangles, unit and non-unit
   diagonal, all transposes (`src/level2/trsv.jl`). Every algorithm gives the
   bits of the reference kernel, except the transposed `trmv!` below.
   `trsv!` has the operations of `trsm!` on the left for one column. Each
   element of `trmv!` is accumulated from zero over its row of the triangle
   from the diagonal outward, the order of the reference BLAS, in which a
   traversal by rows and one by columns both run in place. With
   `op(A) = A` both stream groups of `U` columns over the rest of `x`, as
   the column form of `gemv!` does, each element by the columns in order.
   Blocks of `U W` rows, which read `U W` elements of each column, took 2.0
   to 2.2 times the time of OpenBLAS and MKL at 4096 on the Xeon, where the
   prefetcher followed them at half the bandwidth of a stream, and 1.2 to 2
   times the time of the column form below 256 in Float64. With `op(A)`
   transposed, `trsv!` takes blocks of one vector of rows
   (`TRANSPOSED_VECTORS`) with the tiles of `trsm!` for one column, which
   read blocks of `W` steps along the columns of `A` and transpose them in
   registers. The vectorized `trmv!` with `op(A)` transposed computes each
   element as the vectorized `gemv!` computes an element of its `'T'` form,
   the inner product of the off-diagonal part of its column with `x` in `W`
   lanes, and then adds the diagonal term: bits that depend on `W`, the
   same on every machine for the default. In the order of the reference
   kernel it needed the transposes, and took up to 2.2 times the time of
   MKL in the caches, which computes these elements in lanes too; in lanes,
   up to 1.9 times (a lower triangle, whose parts of columns start at
   different rows, so that the columns of a group do not share their
   loads of `x`), and 0.63 to 1.09 of the time of OpenBLAS.
   Measured on the Xeon (`doc/measurements/trsv_trmv_skylake-avx512_20261006`):
   with `op(A) = A`, 0.40 to 0.99 of the time of OpenBLAS and MKL at every
   order, except MKL's `trmv` at 64 and 256 (up to 1.25); `trsv!`
   transposed, 0.96 to 1.38 at 1024 and 4096, and 0.54 to 1.16 of
   OpenBLAS's time below; `trmv!` transposed, 0.82 to 1.01 of the time of
   both libraries at 1024 and 4096. A triangular solve with a blocked update by `gemv!`, as proposed
   earlier, would sum each block of terms from zero and subtract the sum,
   which makes the bits depend on the block size.
5. Proposed `symv!` and `hemv!`, reading one stored triangle only. One pass over the
   triangle computes the contributions of the triangle and of its transpose, so
   `A` is read once.
6. Proposed `syr!`, `her!`, `syr2!` and `her2!`.

Banded and packed-storage variants (`gbmv`, `tbsv`, `spmv` and others) are not
planned. They are added if a caller needs them.

Performance criteria: for matrices larger than the caches, within about 10% of
memory bandwidth and at least equal to single-threaded OpenBLAS; for matrices
held in L2 (on the M1, up to about 1000 × 1000 in Float64), within about 15% of
L2 bandwidth. Both forms of `gemv!` reach the same fraction of the roofline, so
neither transpose is a slow path. The composed workload is at least
equal to OpenBLAS with one caller and with four when enough cores are available.

### 3.6 `gemm` microkernel

The microkernel computes `C_tile = alpha*A_panel*B_panel + beta*C_tile` for an
`mr × nr` tile of `C`, with `A_panel` of size `mr × kc` and `B_panel` of size
`kc × nr`. The whole tile of `C` stays in vector registers for the duration of
the `k` loop. It is the part of `gemm` intended to run at peak rate; the
drivers and packing routines supply it with data. The microkernel,
`gemm_tile!` in `src/level3/gemm/tile.jl`, is present for real and complex
types; it is internal, and the drivers call it.

1. The reference tile kernel, `gemm_tile_reference!`, and the tile test harness
   (`test/gemm_tile_tests.jl`): random panels inside larger matrices, nine
   tiles, unrolls 1 to 3, every `kc` from 0 to three times the unroll and
   random larger ones, `B` by columns and by rows, and `beta == 0` with a
   NaN-filled tile. The microkernel gives the reference's bits.
2. The outer-product form. In each `k` step the kernel loads `mr / W` vectors
   from a column of the `A` panel, broadcasts the `nr` elements of a row of the
   `B` panel one at a time, and issues `mr * nr / W` FMAs. The tile is
   `RegisterTile{W,R,NR,KU}`: `R` vectors of `W` lanes, `NR` columns, and `KU`
   steps per iteration. None of these change the bits. `A` and `C` are
   `ColumnPanel`s, addresses with unit-stride columns, and `B` is a
   `ColumnPanel` or a `RowPanel`, for `B` stored by columns, a packed panel
   and `Bᵀ` stored by columns. On NEON the element of `B` could be used
   through a lane-indexed FMA (`fmla v.2d, v.2d, v.d[lane]`); whether LLVM
   emits one for the broadcast is not yet checked.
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
   may spill; `dev/asm.jl gemm_tile <type>` checks the generated loop of the
   budget tile below. Addresses use a separate register file.

   Measured on a Xeon W-2145
   (`doc/measurements/gemm_tile_skylake-avx512_20261004`): with AVX-512 code,
   tiles of 18 to 24 accumulators of 64 bytes reach 0.88 to 0.94 of the FMA
   peak at `kc = 256`. The budget tile, one 64-byte vector by 6 columns
   (Float64 8 × 6, 384 bytes of accumulators), reaches 0.63 to 0.69 there,
   because its 6 accumulators are fewer than the 8 that the latency needs. With
   AVX2 code the budget tile reaches 0.88 to 0.92, and the larger tiles spill.
   The budget tile is the largest tile of 64-byte vectors without spills in
   the 16 registers of AVX2; its loop has no stack access on the x86 targets
   of the CI runners, which the vectorization test checks. NEON is not yet
   checked. A default tile, the same on every machine, and
   tuned tiles as an input (section 3.10) are open until a driver exists and
   the M1 has been measured.
4. The complex microkernel, present for ComplexF32 and ComplexF64. `W`
   counts complex elements, and each vector accumulator of the real tile
   becomes two, of `W` real parts and of `W` imaginary parts. Each step loads
   `W` interleaved elements of a column of `A` as one vector of `2W` lanes and
   separates their parts by shuffles, broadcasts the real and the imaginary
   part of each element of the row of `B`, and issues four real FMAs per
   complex multiply-add in the order of `fma_dot`, so the tile gives the bits
   of the reference kernel. The form of the products,
   `TileProduct{CV,CU,SWAP}`, conjugates either operand through the signs of
   the FMAs, which costs no instruction, and with `SWAP` makes the broadcast
   operand the first factor, for `transpose(C) = B*A`: the two products of
   the imaginary part are added in the order of the factors, so the swap
   changes the bits unless the tile follows it. The nine pairs of flags give
   nine forms and panel layouts, each a separate compiled tile. `α` and `β`
   are passed as their parts and kind (`ScalarParts`), so that one compiled
   tile serves real and complex scalars, which have different stores, instead
   of four.

   The complex budget tile has 32-byte vectors of parts by 6 columns
   (ComplexF64 4 × 6): 384 bytes of accumulators, and with the vectors of
   `A` and the broadcasts the 16 registers of AVX2, as the real budget tile.
   Measured on a Xeon W-2145
   (`doc/measurements/gemm_complex_tile_skylake-avx512_20261004`), it reaches
   0.75 to 0.82 of the FMA peak with AVX2 code and 0.31 to 0.39 with AVX-512
   code, whose vectors it fills by half. Tiles of 64-byte vectors of parts
   with 16 to 24 accumulators reach 0.76 to 0.82 with AVX-512 code at
   `kc = 256`, and 0.58 to 0.70 with AVX2 code, where they spill. The best
   complex tiles stay below the 0.88 to 0.94 of the best real ones. Per FMA
   they issue twice the broadcasts of a real tile with as many columns, and
   they shuffle the parts of `A`. A packed `A` with separate parts
   (`SplitPanel`, section 3.8) removes the shuffles: on it the tile of 2
   vectors of 64-byte parts by 6 columns reached 0.81 to 0.87 with AVX-512
   code, against 0.72 to 0.78 on interleaved elements in the same run
   (`doc/measurements/gemm_complex_packed_skylake-avx512_20261004`).
5. The store step. The kernel accumulates into registers that start at zero,
   and the store computes `C = fma(alpha, acc, beta*C)` per element, the store
   of `gemv!` (`store_block!`). With `beta == 0` it adds `-0.0` in place of
   `beta*C` and does not read `C`. The store writes a full tile; the partial
   tiles at the edges of `C` are proposed with the drivers (sections 3.7 and
   3.8).

Performance criterion: with both panels in L1 and `kc` near 256, the Float64
microkernel reaches at least 90% of the calibrated FMA peak. This is the ceiling
for the complete matrix product; a slower microkernel limits every driver that
uses it. On the Xeon W-2145 the best tiles reach it at `kc = 256`, where the
panels exceed its 32 KB L1, and 0.85 to 0.90 at `kc = 128`, where they fit.

### 3.7 Unpacked `gemm`

A driver that applies the microkernel directly to the operands, without
packing. `gemm!` and its algorithm `Unpacked{W,R,NR,KU,KB}` are present
(`src/level3/gemm.jl`, `src/level3/gemm/unpacked.jl`); the default algorithm,
`BySize` (section 3.9), runs this driver with the budget tile of section 3.6
for the calls that it does not pack. Every case of `Unpacked` gives the bits
of the reference kernel (`src/reference/gemm.jl`): each element of `C` is the
inner product over the whole inner dimension, from zero in the order of the
index, and the store of `gemv!`. `Unpacked` does not split the inner
dimension; a blocked driver that adds blocks of `kc` steps to `C` changes the
bits when `kc < k`, which makes `kc` a stated input of that driver (section
3.9). For `BySize` the driver runs on the blocks of `kc` steps of the packed
driver (`gemm_unpacked_blocks!`), with the bits of the packed driver.

- Present, real types with unit-stride columns of `A`, `B` and `C`, every
  pair of flags. `C = A*B` and `C = A*Bᵀ`: the tile reads the rows of
  `op(A)` as vectors from the columns of `A`, and the elements of `op(B)`
  from the columns of `B` (`ColumnPanel`) or, for `Bᵀ`, from its rows
  (`RowPanel`). `C = Aᵀ*Bᵀ` is computed as `Cᵀ = B*A`, with the tile stored
  into rows of `C`; `fma(a, b, s) == fma(b, a, s)`, so the bits are the
  same. `C = Aᵀ*B` reads the rows of `op(A)`, rows of `A`, in blocks of `KB`
  steps, `W` by default: `KB` contiguous elements of each row of a vector of
  the tile, transposed in registers into the vectors of the steps for `KB`
  rows at a time, and the steps after the blocks one element at a time, with
  the same operations in the same order; `KB = 1` reads one element at a
  time. With blocks of `W` steps, on a Xeon W-2145 it took 1.22 to 1.29
  times the time of `A*B` in Float64 and 1.35 to 1.43 in Float32, where one
  element at a time took 1.9 to 2.0 and 3.0 to 3.1
  (`doc/measurements/gemm_rows_transposed_skylake-avx512_20261009`). One
  element at a time remains for fewer than `KB` steps and for a complex
  tile of several vectors or of rows of blocks of more than 64 bytes, which
  took up to 1.9 times as long with blocks, and for ComplexF64, whose loads
  of one element move 16 bytes each: with blocks, its default tile took up
  to 1.43 times as long in code for 16 registers of 32 bytes, the register
  file of AVX2 and the size of that of NEON, and 1.37 on an Apple M1
  (`doc/measurements/gemm_register_file_20261010`). The blocks compile in every
  tile that reads a row panel: the package image grew from 140.0 MB to
  152.6 MB, and the first call of `gemm!` with the algorithms of `:avx512`
  took 32.1 s in Float32, against 26.2 s. The fastest block depends on the
  register file (`doc/measurements/gemm_row_blocks_20261010`): with the
  default tiles, blocks of 16 bytes took 1.07 to 1.47 times the time of
  whole vectors with AVX-512 and 0.71 to 0.92 in code for 16 registers of 32
  bytes, and on an Apple M1 whole vectors took 1.20 to 1.32 times the time
  of one element at a time in the real types, whose AArch64 code with
  blocks moves registers through the stack, and blocks of 16 bytes were 17
  to 23% faster than one element at a time in Float32. The default reads
  blocks of 32 bytes in Float64, which took 0.90 to 0.92 of the time of
  whole vectors on the Xeon in both codes and were 14 to 17% faster on the
  M1, and whole vectors in the other types; the profiles take the blocks of
  their register files (section 3.10).
- Present, complex types with unit-stride columns, every pair of flags, by
  the same paths with the complex tile. A flag `'C'` conjugates its operand
  through the form of the tile's products, and `Cᵀ = B*A` swaps their
  factors (section 3.6), so the nine pairs of flags compile nine tiles of
  each size. On a Xeon W-2145
  (`doc/measurements/gemm_complex_tile_skylake-avx512_20261004`), the
  default tile reaches about 0.27 of the FMA peak from `n = 32` to 128, 1.1
  to 2.9 times the time of OpenBLAS, and a tile of 64-byte vectors of parts
  by 6 columns 0.65 to 0.70, equal to OpenBLAS at 128. Below `n = 16` the
  default takes less time than OpenBLAS at every size.
- Present: edge tiles. When `m` is not a multiple of `mr = R W`, the rows
  after the last full tile take, for `A` by columns, one tile of as many
  vectors as they need, whose loads of `A` and stores of `C` are masked to
  them (`gemm_tile_edge!`), unmasked for whole vectors: with tiles of
  `R ÷ 2, ..., 1` vectors and then a masked one, each a pass over `B`, 31
  rows took 1.4 to 1.8 times as long as 32 with the tuned tiles
  (`doc/measurements/sizes_skylake-avx512_20261008`), and the one tile took
  0.83 to 0.96 of their time on average for 1 to 100 rows unpacked and 0.94
  to 0.98 packed (`doc/measurements/gemm_rows_skylake-avx512_20261009`);
  for `A` by rows (`transpose(A)*B`), tiles of `R ÷ 2, ..., 1` vectors and
  single vectors of halving width, as the blocks of `gemv!`, since a mask
  cannot load elements a row apart together. When `n`
  is not a multiple of `nr`, the remaining columns take tiles of `nr`
  columns that store only them (`gemm_tile_lanes!`): with `n >= nr` they end
  at column `n` and read columns of the group before, and in a packed
  micro-panel they read its zero columns; with `n < nr` unpacked, tiles of
  `n` columns, whose rows after the whole vectors take tiles of one column
  for `A` by rows. A tile of one column has one accumulator per vector, whose
  steps wait for each other: on the Xeon W-2145 the tiles of `nr` columns
  took 0.73 to 0.95 of the time of single columns on products with columns
  left, such as 16 × 16 × 16 and 1000 × 100 × 100, and tiles of 2 to 5
  columns took 0.25 to 0.81 of the time of single columns, which read all
  of `A` again for each column
  (`doc/measurements/gemm_narrow_skylake-avx512_20261008`); they grew the
  package image from 91.4 MB to 106.0 MB. With the budget tile this compiles 2 row variants with `nr` columns and
  with one per element type and layout, and for `A` by rows `log2 W + 1`:
  4 tiles per layout of every type, 8 for Float64 and 10 for Float32 with
  `A` by rows. Against tiles of halving width for every layout, the masked
  edge took 2.8 MB from the package image of `47da687` (50.0 MB). On a Xeon
  W-2145 (`doc/measurements/gemm_edges_skylake-avx512_20261005`) it took
  0.70 to 0.89 of the time at the median of the shapes with edges for the
  real types and ComplexF32, 1.05 for ComplexF64, and 0.5 to 0.8 for most
  squares of 3 to 21, but up to 1.7 times as long with 1 or 2 rows left,
  where it computes a whole vector. The tile tests cover every edge width.
- Present: the quick paths of section 3.1. An empty `C` returns at once,
  and `alpha == 0` or `k == 0` makes the result `beta*C` without reading `A`
  or `B`, by the elementwise kernels.
- Present, with the loops of the reference kernel and its bits: other
  layouts.
- Proposed: `C = Aᵀ*B` in the dot form, where both operands are contiguous
  along `k`, the tile accumulators run along `k`, and each accumulator is
  reduced horizontally once after the `k` loop. Its order of summation is
  that of a dot product with several lanes, not the serial order, so it is a
  separate algorithm with other bits. Packing `op(A)` (section 3.8) keeps
  the serial order and replaces the loads of one element at a time.

The unpacked driver remains in the package permanently. For small matrices,
packing costs more than it saves, and threaded callers that perform many small
products use this path.

Performance criteria: at least 70% of peak for square sizes held in L2; at least
50% of peak for square sizes from 32 to 64, edge tiles included. Below size 32,
where the call overhead is a large part of the time and the smallest sizes are
latency-bound, the time per call is at least equal to OpenBLAS at every size, and its ratio to StaticArrays is recorded up to size 16.
For the rectangular shapes of section 2.4, at least equal to OpenBLAS with
one caller and with four when enough cores are available.

### 3.8 Packing and workspace

Packing is present, for the blocked driver of section 3.9
(`src/level3/gemm/packed.jl`).

- `pack_a!` copies an `mc × kc` block of `op(A)` into consecutive `mr × kc`
  micro-panels stored by columns, in the order in which the register tile
  reads them. Transposition happens here: the routine reads `A` or `Aᵀ` and
  always writes the same layout. From a matrix with unit-stride columns, the
  whole micro-panels are copied by vectors, and where the matrix and the panel
  have different orders, blocks of 64 bytes by as many columns are transposed
  in registers; other layouts and the remainders are read by indexing.
- `pack_b!` does the same for a `kc × nc` block of `op(B)`, in `kc × nr`
  micro-panels stored by rows.
- With packing, one register tile serves every pair of flags. A partial
  micro-panel at the edge of a block is handed to the traversal of the
  unpacked driver, whose edge tiles read only the rows and columns that exist
  and store into `C` directly. Its missing rows or columns hold zeros, for
  the tiles of `syrk!` across the diagonal, which read whole micro-panels:
  with subnormal bytes left in a workspace there, they took 10 times as long
  on the Xeon W-2145.
- Complex types. `pack_a!` separates the real and imaginary parts of
  `op(A)`: each step of a micro-panel holds the real parts of its `MR` rows
  and then their imaginary parts (`SplitPanel`), which the complex tile
  loads as two vectors without shuffles. `pack_b!` keeps the elements of
  `op(B)` interleaved, since the tile broadcasts each part. Both conjugate
  the operand of the flag `'C'`, so every pair of flags runs the one form of
  the tile's products. From unit-stride columns, the parts of a column of
  `A` are separated by shuffles, and blocks of steps are transposed in
  registers by parts.
- The caller supplies the workspace, under the rules of section 3.1.
  `gemm_workspace_size(T, m, n, k, alg)` returns the bytes for one packed
  block of `op(A)`, rounded up to whole micro-panels, and one of `op(B)`,
  with 63 bytes of slack each, so that each buffer starts at a 64-byte
  boundary.

Performance criterion: packing takes less than about 5% of the total time for
square sizes above 512. On a Xeon W-2145, packing took 4.1% of the time of a
1024 × 1024 Float64 product with the operands as stored and 5.3% with both
transposed (`doc/measurements/gemm_packing_skylake-avx512_20261004`). The
rest of the transposed case is the copy of `Bᵀ`, whose reads move to a new
column of `B` every 48 bytes. For ComplexF64 and ComplexF32, packing took
2.4% to 3.5% of the time, as stored and with both operands conjugated and
transposed (`doc/measurements/gemm_complex_packed_skylake-avx512_20261004`).

### 3.9 Blocked `gemm`

The five-loop structure of Goto and van de Geijn (2008), as used by BLIS (Van Zee
and van de Geijn 2015), after the quick paths of section 3.1, is present as the
algorithm `Packed{W,R,NR,KU}(mc, kc, nc)`, with a workspace from the caller:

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

- `Packed{W,R,NR,KU}` holds the register tile as type parameters and `mc`,
  `kc` and `nc` as run-time fields. `beta` is applied during the first `pc`
  block only; later blocks accumulate with `beta = 1`, whose product with `C`
  is exact. Because `k > 0` after the quick paths, the first block always
  runs. The results are those of the reference kernel applied to the blocks of
  `kc` steps one after the other (theory, chapter on matrix multiplication):
  `kc` changes the bits, and the tile, `mc` and `nc` do not. With `kc >= k`
  the results are those of the reference kernel.
- Present: the default algorithm, `BySize(unpacked, packed, a_columns,
  a_rows, both)` (`src/level3/gemm/bysize.jl`). A call with a workspace runs
  the packed driver for a product that reaches the `PackThreshold` (rows
  along the tiles, columns across, `k` and multiply-adds) of the form of the
  unpacked driver that it would run otherwise: `A` by columns, `A` by rows,
  or both operands transposed, where the driver computes `Cᵀ` and its rows
  are the columns of `C`. Every other call runs the unpacked driver on the
  same blocks of `kc` steps. Both give the bits of the reference kernel
  applied to the blocks, so the thresholds and the presence of a workspace
  change only the speed, and a call without a workspace keeps working at
  every size. The default has the budget tiles, `kc = 256`, `mc` for a
  packed block of `op(A)` of about 384 KiB, `nc = 2048`, and the thresholds
  of `GEMM_THRESHOLDS`, the same on every machine, which depend on the type
  and the form; in Float64, from 24 rows, 16 columns and `64^3` multiply-adds
  with `A` by columns, from 12 rows, 8 columns and `16^3` multiply-adds with
  `A` by rows, and from 32 rows and 16 columns of `Cᵀ` with both transposed. The profiles
  of section 3.10 take the thresholds of their register file. For `k > 256`
  the default therefore gives the bits of the reference kernel on blocks of
  256 steps, not those of the reference kernel. The thresholds were measured
  on a Xeon W-2145 with random shapes of 1 to 768 rows, columns and inner
  dimension (`doc/measurements/bysize_thresholds_skylake-avx512_20261009`),
  against the unpacked driver on the blocks of 256 steps that `BySize`
  runs: the packed driver needs enough rows, since it copies each element of
  `op(B)` once for all of them, and how many depends on how fast the
  unpacked driver reads `A`: with `A` by rows, whose blocks of steps it
  transposes in registers, from 6 to 12 columns for the real types
  (`doc/measurements/gemm_rows_transposed_skylake-avx512_20261009`). On
  those shapes the default took 1.003 to 1.039 times the time of the faster
  driver on average. With
  both operands transposed, the unpacked driver stores the tile of `Cᵀ`
  into the rows of `C`: the `NR` elements of a row of the tile are
  contiguous, and a transpose of blocks of P × P lanes in registers,
  P = min(W, nextpow2(NR)), stores each as a vector, for real `α` and `β`
  (for a complex type, elements of two lanes, its interleaved parts). On the
  Xeon the unpacked driver of the real types took 0.78 to 0.93 of the time
  of the store of one element at a time on average, and of the complex types
  with real scalars 0.88 to 0.98
  (`doc/measurements/gemm_both_skylake-avx512_20261009`). One element at a
  time remains for complex `α` or `β` and where the transpose costs more:
  rows of parts of fewer than 32 bytes (2.5 to 5 times as long), a complex
  tile of P < 8 that splits its vectors, and fewer than P / 2 rows or
  columns to store. The store compiles in every tile of the form: the
  package image grew from 126.1 MB to 140.0 MB, and the first call of
  `gemm!` with the algorithms of `:avx512` took 1.1 to 1.9 times as long,
  26.2 s in Float32. No single threshold fits both operands transposed better
  than 1.011 to 1.051 over the default and the profile: the packed driver
  pays for small products and copies long panels for few columns of `C`.
- Measured with concurrent callers on a Xeon W-2145, whose L2 is private to
  each core (`doc/measurements/gemm_callers_skylake-avx512_20261005`): with
  1, 2, 4 and 8 callers, the default block sizes ran at 0.94 to 1.00 of the
  best of 20 combinations of `mc` and `nc`, so the defaults do not depend on
  the number of callers there. Each caller's rate fell by 10% to 27% from 1
  to 8 callers for every block size. A machine whose cores share their L2,
  such as the M1, may need smaller blocks for several callers; the same
  script measures it.
- Proposed: default block sizes from the capacity rules of the theory's
  matrix multiplication chapter applied to the smallest cache configuration
  among the measured machines, which the first sweep of section 3.10 fixes.
  Tuned parameters are an explicit input:
  the table of section 3.10, keyed by register file, element type and caller
  count, and the analytical model of Low et al. (2016) applied to a machine's
  measured cache sizes both yield a `Packed` that the caller passes. The
  function that returns tuned parameters takes the number of concurrent
  callers as an argument and divides the shared cache levels between them. The
  parameters are part of the call and appear in every record, so a result can
  be reproduced by passing the same parameters.
- Starting points on the M1 before tuning, from the capacity rules of the
  theory's matrix multiplication chapter: `kc` such that a `B` micro-panel and
  two `A` micro-panels, `(nr + 2 mr) kc sizeof(T)` bytes, use at most half of
  the 128 KB L1, which gives `kc <= 409` for an 8 × 4 Float64 tile, so `kc`
  between 256 and 400; `mc` such that the packed `A` block uses about half of
  one caller's share of the L2, `mc ≈ (L2 share / 2) / (kc sizeof(T))`, about
  2048 with one caller and `kc = 384`, and a quarter of that with four callers;
  `nc` of several thousand, limited by the workspace the caller provides. On a
  Xeon W-2145 with the 32 × 6 Float64 tile, `kc` from 256 to 384 and `mc`
  from 96 to 384 ran within 3% of each other at 1024 × 1024.

Performance criteria: at least 85% of the calibrated FMA peak for square sizes
from 512 to 4096 on the M1 with one caller, and at least equal to
single-threaded OpenBLAS above size 256. With 2 and 4 callers, the aggregate
throughput and the throughput per caller are recorded, beside OpenBLAS with the
same callers. Accelerate's AMX rate is recorded beside these as a reference.
On a Xeon W-2145, with the tile of 2 vectors of 64-byte parts by 6 columns
and `(mc, kc, nc) = (96, 256, 2048)`, the complex product reached 0.71 to
0.84 of the FMA peak from 128 to 1024 for every pair of flags, 0.77 to 1.03
times the time of OpenBLAS and 1.07 to 1.15 times that of MKL
(`doc/measurements/gemm_complex_packed_skylake-avx512_20261004`).

### 3.10 Proposed tuning

The current kernels accept an explicit `Algorithm` argument. Their default
vector widths and accumulator counts are fixed across machines. A caller can
measure alternatives with `bench/sweep_defaults.jl` and pass the selected
`Vectorized{W,U}` or `Streaming{W,U}` value to each call. The parameter values
must be included in a measurement record, because changing them can change a
reduction's floating-point result.

Profiles of `gemm!` are present (`src/tuning.jl`). A `GemmProfile` holds an
`Unpacked` and a `Packed` algorithm for one element type. A caller selects it
once, outside the kernel, and passes its algorithms as ordinary arguments:

- `gemm_profile(T, register_file)` takes the tile from `GEMM_TILES`, a table
  keyed by a register file that the caller names: `:avx2` (16 registers of 32
  bytes), `:avx512` (32 of 64 bytes) and `:neon` (32 of 16 bytes). Each entry
  lists the tiles measured fastest on one machine of that register file,
  first the one the profile takes. The `:neon` tiles come from an exploratory
  sweep on an Apple M1 that is not in the repository. The unpacked
  algorithm reads the rows of `A` in the blocks of `GEMM_ROW_BLOCK_BYTES`
  (section 3.7): whole vectors for `:avx512`, 16 bytes of each row for
  `:avx2`, and for `:neon` one element at a time in Float64 and 16 bytes in
  Float32. The `:neon` packing thresholds were measured on the M1 with these
  row blocks, on 6400 GEMM and 3200 rank-k shapes from 1 to 768
  (`doc/measurements/bysize_thresholds_apple-m1_20261011`). The selected
  driver took 1.005 and 1.001 times the time of the faster driver on average,
  against 1.029 and 1.049 with the default thresholds. Finite work cutoffs
  retain packing for larger products, checked at 1024 and 2048.
- `measure_gemm_profile(T)` times every tile of the table on the host, each
  alone on packed panels of `PROFILE_KC` steps in the cache, the tiles taking
  turns over several rounds, and takes the one with the least time per
  multiply-add; then the blocks of the rows of `A` of the register files
  and of the default, with that tile on a panel of rows. It measures the code that runs, which a
  register-file name can only describe. On a Xeon W-2145 it took about 1 s
  per element type, most of it compilation, and chose the `:avx512` tiles
  with AVX-512 code and the `:avx2` tiles with AVX2 code.

The tile, `mc` and `nc` change only the speed, and every profile has the same
`kc`, `PROFILE_KC = 256`, the one parameter that changes the bits of
`Packed`. So every profile gives the same bits on every machine: those of the
reference kernel unpacked, and those of the reference kernel on blocks of 256
steps packed. A measured choice can differ between runs without changing
results. `mc` makes the packed block of `op(A)` about 384 KiB and `nc` is 2048,
values measured on the Xeon only. The package image holds the default
algorithms only; the first call with a profile's algorithm compiles it.
Kernel code does not inspect the host or keep a profile: a multi-target Julia
image can run a code variant narrower than the host's instruction set, and a
host value captured while building the image need not describe a later
machine.

A convenience layer above the kernels (`src/tuned.jl`) resolves a profile
once per process, as CLAUDE.md permits: `tuned_profile(T)` caches the
profile of `measure_gemm_profile(T)` in a `Base.OncePerProcess`, which
concurrent first calls share and the package image does not hold, and
`Tuned()` is an algorithm that the entry points of `gemm!`, `syrk!`,
`herk!` and `trsm!` and their workspace sizes replace by the `BySize`
algorithm of that profile, or for `trsm!` by its `Sided` algorithm `trsm`,
before any kernel runs. The kernels see ordinary algorithms and keep no
state, and the bits are those of the default call.

The tile of a profile suits the update and the solve of the right side, whose
independent chains are its vectors of rows, but not the solve of the left
side, one chain through the rows of a vector with one chain per 32 bytes of
columns. The `trsm` of a profile therefore runs on the left the unpacked tile
of `TRSM_LEFT_TILES` for the register file of the profile's tile (one vector
of 16 columns for a real type and 8 for a complex one with AVX-512, the
budget tiles otherwise) and the packed algorithm of the profile, and on the
right the profile's `BySize`. On the Xeon, against MKL on the left with
`op(A) = A`: 16 × 16 took 0.72 of MKL's time in Float64 and 0.99 in
ComplexF64 (2.40 and 1.95 with the profile's tile), 64 × 64 1.69 and 1.45
(2.25 and 1.82), and 8 × 600 2.06 and 2.31 (5.09 and 3.74). The thresholds
from which each side packs are those of `TRSM_THRESHOLDS` for the register
file. With AVX-512 the left side of Float64 packs from an order of 128 with
128 columns of `B`, and that of ComplexF64 from an order of 192, where the
packed tile of the profile runs the updates faster than the left tile:
256 × 256 took 1.48 to 1.60 of MKL's time in Float64 and 1.46 to 1.65 in
ComplexF64, where unpacked it took 1.66 to 1.71 and 1.56 to 2.10, which
varied between runs. The left tiles of Float32 and ComplexF32 do not pack
below `kc` for `op(A) = A`; with `op(A)` transposed, ComplexF64 packs from
an order of 48 and ComplexF32 from an order of 80, with 64 columns, Float32
from an order of 160 with 6 columns and Float64 from an order of 64 and
`64^3` multiply-adds
(`doc/measurements/bysize_thresholds_skylake-avx512_20261008`). On the
right, the profiles with AVX-512
pack by the stride of `B` (`TrsmThreshold`), from a span of 1.5 MiB and an
order of 96 for real types and of 1 MiB for complex ones, and ComplexF32
with `op(A)` transposed also from `160^3` multiply-adds with columns that
do not all start at a multiple of 64 bytes
(`doc/measurements/trsm_right_skylake-avx512_20261008`).
The algorithm is known only at run time, so a call with `Tuned()` dispatches
dynamically: 80 ns and 160 bytes of allocation per call of `gemm!` on the
Xeon, where the algorithm fetched once and passed costs nothing. With it a
256 × 256 × 256 Float64 `gemm!` took 0.40 ms against 0.62 ms by default.

Proposed: a sweep of `kc`, `mc`, `nc` and the thresholds of `BySize`
between the unpacked and packed drivers, keeping earlier choices fixed while
each parameter is varied, with one and several callers, since concurrent
calls divide shared cache capacity and bandwidth. A tuned `kc` would change the bits, so it
would be stated in every record. The `bench/tune_gemm.jl` file reserves this
command but currently raises an error. Profiles keyed by caller count are
proposed with it.

The algorithms of a profile accept every array that a default call accepts:
other layouts run the loops of the reference kernel, and element types
without a SIMD path take `Reference()`. They are not in the precompile
workload, which would grow by the tiles of every register file (section
3.2); the first call with each compiles it instead. On the Xeon, the first
call with the algorithms of `:avx512` took 12 to 26 s for `gemm!`, 5 to 6 s
for `syrk!` and `herk!`, and 21 to 86 s for `trsm!`, which compiles the
algorithms of both sides; the tiles of every width below `NR` and of every
number of vectors at the row edge made these 2.1 to 3.9 times as long as at
eff4a3d, and precompilation 1.41 times
(`doc/measurements/first_calls_skylake-avx512_20261009`).
`doc/measurements/gemm_profiles_skylake-avx512_20261004` compares the
algorithms of the profiles with the machine-independent default on the same
cases, and records the time of these first calls.

### 3.11 `syrk` and `herk`

`syrk!(uplo, trans, α, A, β, C[, ws][, alg])` and `herk!` overwrite the
triangle `uplo` of `C` with that of `α*op(A)*op(A)ᵀ + β*C` or
`α*op(A)*op(A)ᴴ + β*C`. They take the BLAS flags: `'U'` or `'L'`, and `'N'`
with `'T'` (`syrk!`) or `'C'` (`herk!`); for a real type both accept all
three and are the same operation. `herk!` takes real scalars and writes a
real diagonal: the real part of the computed value, from the real part of
`C[i,i]`, with imaginary part `+0.0`, as the BLAS does. The other triangle is
neither read nor written. `syrk_workspace_size(T, n, k[, alg])` is
`gemm_workspace_size(T, n, n, k, alg)`.

Contract: each element of the triangle has the bits of that element of
`gemm!` with `B = A` and the flags `('N','T')`, `('T','N')`, `('N','C')` or
`('C','N')`, and the same algorithm and workspace. The algorithms are those
of `gemm!`: `Reference`, `Unpacked`, `Packed` and `BySize`, which packs with
a workspace the products that reach its thresholds of `syrk!` for the flag
of `op(A)` (`GEMM_THRESHOLDS`; measured on random shapes in
`doc/measurements/bysize_thresholds_skylake-avx512_20261008`, where those
of the forms of `gemm!` took up to 1.146 times the time of the faster
algorithm on average, and again in
`doc/measurements/bysize_thresholds_skylake-avx512_20261009`), so the
default call has the bits of the default
`gemm!` with or without a workspace. The test compares every element of the triangle with `gemm!`
bitwise, for every algorithm, triangle and flag, every `n` up to three tiles
and `k` over several blocks, with small blocks and thresholds so that small
sizes take every driver, and with the workspace filled with `0xff`.

Unpacked driver (`src/level3/syrk/unpacked.jl`): the column groups of `NR`
columns of `gemm!`'s unpacked driver. For each group, the rows outside its
`NR × NR` diagonal block are whole rows of the triangle and run the tiles and
edges of `gemm!`. The diagonal block takes tiles of one vector that store, in
each column, only the lanes of the triangle (`gemm_tile_lanes!`), placed
so that their `W` rows are rows of `C`. For `n < max(W, NR)` the whole
triangle takes such tiles of `NR` columns and then of the columns left, in
pieces of `W` rows, which load the `n < W` rows of a column panel by masks
and repeat the last row of a row panel in the lanes after it; one element,
and with `op(A)` transposed triangles of up to `W / 2` rows of a real type
and of fewer than 3 or at most `W / 4` rows of a complex type, take tiles
of one column, as row panels load `W` elements per step whatever `n`. On a
Xeon W-2145 the small triangles took 0.64 of the time of single columns on
average (`doc/measurements/syrk_small_skylake-avx512_20261008`), and the
package image grew from 106.0 MB to 110.4 MB. The triangle is a run-time
Bool in the driver, so one compiled driver serves both. With `op(A) = A`, the tile
reads `op(A)` from the columns of `A` and the second factor from its rows,
the form of `A*transpose(B)`; with `op(A)` transposed, the form of
`transpose(A)*B`.

Packed driver (`src/level3/syrk/packed.jl`): the loops of the packed `gemm!`
with the block of `op(A)ᵀ` packed as `op(B)`. The blocks of rows cover only
the rows of the triangle in each block of columns; in the macro-kernel, a
micro-tile in the triangle runs the tiles of `gemm!`, one outside it is
skipped, and one across the diagonal runs a triangle tile per vector of the
micro-panel. These read whole micro-panels, also the rows and columns after
the end of a partial one, which the workspace holds, and store only the
elements of the triangle.

Measured on the Skylake-AVX512 machine, one thread, β = 0.5, lower triangle,
with a workspace, as ratios of times
(`doc/measurements/syrk_packed_skylake-avx512_20261005`; the unpacked version
before the triangle tiles is in `syrk_first_skylake-avx512_20261005`):

| Type | trans | n | k | syrk! / packed gemm! | syrk! / OpenBLAS syrk! |
| ---- | ----- | - | - | -------------------- | ---------------------- |
| Float64 | N | 64 | 64 | 0.67 | 1.01 |
| Float64 | N | 256 | 256 | 0.57 | 1.18 |
| Float64 | N | 1024 | 1024 | 0.53 | 1.44 |
| Float64 | T | 1024 | 1024 | 0.54 | 1.44 |
| Float64 | N | 64 | 1024 | 0.62 | 1.01 |
| ComplexF64 | N | 1024 | 1024 | 0.51 | 2.17 |
| ComplexF64 | T | 1024 | 1024 | 0.51 | 2.13 |

`syrk!` takes about half the time of the packed `gemm!` on the same
operands, so its rate per multiply-add of the triangle is that of `gemm!`;
its distance from OpenBLAS is that of `gemm!`, larger for complex types,
whose default tile is the 32-byte tile of the register budget (section 3.6).

`bench/budget.jl` measured the package image at 49.5 MB without the two
kernels and 54.3 MB with them: both triangles and flags precompiled for the
four element types, without and with a workspace. Passing complex scalars to
the unpacked driver as `ScalarParts`, as `gemm!` does, made the image larger,
because the driver then holds the diagonal and reference loops of all four
kinds of scalars, and complex `herk!` uses one.

### 3.12 `trsm`

`trsm!(side, uplo, transA, diag, α, A, B[, alg])` overwrites `B` with the
solution `X` of `op(A)*X = α*B` (`side = 'L'`) or `X*op(A) = α*B`
(`side = 'R'`) for a triangular `A`, with the BLAS flags. Only the triangle
`uplo` of `A` is read, and a unit diagonal is not read. With `α == 0`, `B` is
set to zero without being read, and `A` is not read. The compute type must
have floating-point components; a zero on a diagonal that is read gives the
infinities or NaNs of division by zero.

Contract: every element is computed by substitution in a fixed order. It
starts from `t = α*B[i, j]` (`B[i, j]` for `α == 1`), subtracts the terms of
the earlier unknowns in the order of the substitution, each with `fma_dot`
and the negated first factor, and is then divided by the diagonal element
(`divide`: Smith's algorithm with explicit `fma` for a complex divisor, so
that the bits do not depend on Base's complex division). This is the
column-oriented form that the theory's section on triangular kernels
recommends: an update that subtracts a block of terms from `B` one term at a
time keeps the sequence of every element, so a blocked driver gives the bits
of the reference kernel for every block size and tile, and `nb`, `kc` and the
tile change only the speed. A driver that summed a block of terms from zero
and then subtracted the sum would make the bits depend on the block size.

Reference kernel (`src/reference/trsm.jl`): the row form, element by element.
The test compares it bitwise with a column form written in the test, and
checks the residual `α*B - op(A)*X` in higher precision against
`K γ(D) (|op(A)| |X| + |α B|)` with `D = k + 1` for a real and `2k + 4` for a
complex type, `k` the order of `A`, and the solution against
`LinearAlgebra.BLAS` through `|op(A)⁻¹|` and both residual bounds, on
diagonally dominant matrices whose other triangle and unit diagonal hold NaN.

Unpacked driver (`src/level3/trsm/tile.jl`, `src/level3/trsm/unpacked.jl`):
the register tiles of `gemm!` with accumulators loaded from `B` and multiplied
by `α`, products subtracted with the vector operand negated (`fma(-a, b, s)`,
one `vfnmadd` on x86), which is the update of the contract, and then a solve
of the unknowns of the tile:

- side 'L': a tile of `R W` rows and `NR` columns of `B` subtracts the terms
  of all solved rows, with the solved rows of `X` as the broadcast operand,
  and then solves its own rows. With `NR > 1` it transposes each vector in
  registers into its `W` rows of the `NR` columns, in chunks of 32 bytes:
  row `g` is divided by `op(A)[g, g]` by vectors, one division for all
  columns, and subtracted with the broadcast elements of column `g` of the
  diagonal block from the later rows of the vector; the rows are stored by
  columns and subtracted from the later vectors by lanes. A division of 32
  bytes has about half the latency of one of 64 on the Xeon, and the rows of
  a vector form one chain. On the Xeon this solve took 0.56 to 0.68 of the
  time of the solve by lanes for 8 rows (Float64 and ComplexF64), where that
  divided one lane of every column at a time by scalar divisions. A tile of
  one column solves by lanes: the lane of row `g` is divided, stored,
  broadcast, and subtracted from the later lanes with column `g` of the
  diagonal block under a mask. Row blocks run in the order of the
  substitution, column groups independently: groups of `NR` columns, then
  one group of the columns left by the tile of their width. On the Xeon the
  column counts that groups of `NR ÷ 2, ..., 1` columns had split took 0.27
  to 0.98 of their time with it, 0.68 on average
  (`doc/measurements/trsm_columns_skylake-avx512_20261009`); the tiles of
  every width below `NR` grew the package image from 110.4 MB to 124.2 MB.
- side 'R': a tile of rows of `B` subtracts the terms of all solved columns,
  with the solved columns of `X` as the vector operand, and then solves its
  columns in order, each by one vector division per vector; a complex
  division by a broadcast element takes the branch of Smith's algorithm once
  for all lanes. The vectors of rows are the independent chains of this
  solve, so the default runs the right side with the accumulators of the
  budget tile as 2 vectors of rows by 3 columns (`Sided`, below).
- an upper triangular `op(A)` for 'L', or a lower one for 'R', runs backward:
  panels from the last row or column with negative strides
  (`StridedPanel`).
- `op(A)` transposed for 'L' reads the rows of `A` one element at a time, as
  `transpose(A)*B` in the unpacked `gemm!`; `BySize` with a workspace packs
  the larger of these problems, by the thresholds of `TRSM_THRESHOLDS` for
  `op(A)` transposed. The tiles of one
  column of `trsv!` and `trmv!` read blocks of `W` steps of `W` rows of
  `op(A)` as `W` vectors along the columns of `A` and transpose them in
  registers (`TransposedPanel`), which keeps the order of the steps. For the
  tiles of `trsm!` this took 0.79 of the time of the loads of single elements
  for 256 × 256 Float64, but its code, inlined into every tile, added 4.2 MB
  to the package image.
- the side, the direction, the diagonal and the rows of a tile are run-time
  values, and the solve of side 'L' is a loop over the rows. With all of
  them as types and the solve unrolled, the package image grew from 56 MB to
  105 MB; as values, it grows by 7 MB, most of it the compiler's debug
  information for the inlined helpers of the tiles.

The tests compare every algorithm bitwise with `Reference` for every order up
to three blocks of the tiles, and with Inf and NaN in `A` and `B`, except
for the sign and payload of NaNs.

Measured on the Skylake-AVX512 machine, one thread
(`doc/measurements/trsm_unpacked_skylake-avx512_20261005`): InnerBLAS takes
0.3 to 0.8 of the time of OpenBLAS below 512 in Float64, but MKL is two to
five times as fast as OpenBLAS there, and InnerBLAS takes 1.5 to 3.9 times
MKL's time from 16 to 256 in Float64 and 1.8 to 3.7 in ComplexF64, faster
only at 8 (and 16 for real types on the right side). The gap is that of the
budget tile of `gemm!`, plus the solves of the tiles. From 512 on it is
3.1 to 6.4 times in Float64 and 3.1 to 10.6 in ComplexF64: the tiles read their
panels from beyond L2, with cache-set conflicts for power-of-two leading
dimensions. `bench/budget.jl` measured the package image at 56.3 MB without
the tiles and 63.6 MB with them, both sides, triangles, flags and diagonals
precompiled for the four element types.

Packed driver (`src/level3/trsm/packed.jl`), `Packed{W,R,NR,KU}(mc, kc, nc)`
with a workspace of `trsm_workspace_size(T, side, m, n, alg)` bytes: the
blocks of `kc` rows (side 'L') or columns (side 'R') of `B` in the order of
the substitution. Each block is solved with the unpacked tiles and then
subtracted from the later rows or columns of `B` by update tiles
(`trsm_tile_update!`): the tiles of `gemm!` on micro-panels packed by
`pack_a!` and `pack_b!`, with accumulators loaded from `B`, products
subtracted and the sums stored. A block of terms subtracted one at a time
from `B` keeps the order of every element, so the bits are those of
`Reference` for every `mc`, `kc`, `nc` and tile. `α` multiplies each element
at its first read, by the solve or the update of the first block. A backward
substitution packs through views with decreasing ranges. The diagonal blocks
are solved on copies with a leading dimension that is not a power of two:
side 'L' copies the triangle of `op(A)`, conjugated and transposed, so that
the tiles read it as vectors for every flag; side 'R' copies the block of
`B` and copies it back. Solved in place, the diagonal blocks of a 2048 × 2048
Float64 problem took twice as long, from cache-set conflicts.

The default is `Sided(left, right)`, which runs `left` for side 'L' and
`right` for side 'R': on the left the `BySize` of `gemm!`, and on the right a
`BySize` of the same budget of registers as 2 vectors of rows by 3 columns
(`TRSM_RIGHT_TILES`). On the Xeon the right side took 0.60 to 0.81 of the
time of the tile of 1 vector by 6 columns from 8 to 256 columns unpacked,
and with a workspace 0.70 to 0.90 in Float64 and 0.80 to 1.02 in ComplexF64
from 64 × 64 to 1024 × 1024 and the panels of 64 and 256; compiled for Haswell,
the tiles and updates of both shapes keep their accumulators in registers.
`Sided` passes the side to the drivers as a type, so that each algorithm
compiles the drivers of its side only; the package image grew from 80.9 MB
to 83.5 MB, where with the side as a value it grew to 98.7 MB.
Each `BySize` with a workspace takes the packed driver for an order of `A`
above its `kc` and for a `B` that reaches its `TrsmThreshold` for the flag of
`op(A)`, `trsm` for `op(A) = A` and `trsm_transposed` otherwise, and the
unpacked tiles otherwise: small squares took up to 1.5 times as long packed,
for the copies. A `TrsmThreshold(size, span, aliased, unaligned)` packs `B`
that reaches the `PackThreshold` `size`, `B` that reaches `aliased` and for
which the order of `A` times the largest power of two that divides the
stride of its columns in bytes is at least `span`, and `B` that reaches
`unaligned` and whose first element or column stride is not a multiple of
64 bytes, with the rows and columns of `B` and the order of `A` as `k`
(`trsm_packs`). The unpacked tiles read the columns of a block of rows of
`B` again for each group of columns that they solve. Columns `2^p` bytes
apart fall into a part of the cache sets that shrinks as `p` grows, and `k`
of them overflow it once `k 2^p` approaches the size of the cache; columns
that do not start at a multiple of 64 bytes split vectors of 64 bytes
across two cache lines. The packed driver solves its blocks on a copy whose
columns are not a power of two apart. `trsm_workspace_size` does not know
the layout of `B`, so it gives the workspace for any layout. The
thresholds of the default algorithm and of the profiles are those of
`TRSM_THRESHOLDS` (`doc/measurements/trsm_left_skylake-avx512_20261008`,
`doc/measurements/trsm_thresholds_skylake-avx512_20261007` and
`doc/measurements/trsm_stride_skylake-avx512_20261007`). On the left, more
than `256^3` multiply-adds, except that with `op(A) = A` Float32 never packs
below `kc` and ComplexF64 packs from an order of 224 with 200 columns, and
with `op(A)` transposed ComplexF32 from 64 columns and ComplexF64 never
below `kc`; on the shapes of the first record the default chose within
1.002 to 1.005 of the time of the faster algorithm on average and up to
1.12 times as long. On the right, real types pack
by stride only, from a span of 1 MiB in Float32 and 512 KiB in Float64 and
an order of 64; with columns an odd multiple of 64 or 256 bytes apart,
packing took 0.92 to 1.45 times the unpacked time from an order of 96.
Complex types pack from 256 rows and an order of 64, and from a span of
64 KiB and an order of 48. With columns that do not all start at a
multiple of 64 bytes, Float64 also packs from 64 rows and an order of 96
with `op(A) = A` and from 8 rows and an order of 128 with `op(A)`
transposed, ComplexF64 from an order of 96 with `op(A) = A` and ComplexF32
from an order of 64 with `op(A)` transposed
(`doc/measurements/trsm_right_skylake-avx512_20261008`). On the shapes of
the second record, its sweep
and its validation, the default chose for the right side
within 1.001 to 1.008 of the time of the faster algorithm on average and
up to 1.22 times as long, where the choice by size took 1.014 to 1.065 and
up to 2.67 times as long. Without a workspace it runs the unpacked tiles,
with the same bits. The precompile workload holds the packed driver: the
package image grew from 63.6 MB to 66.7 MB. Measured on the Skylake-AVX512
machine (`doc/measurements/trsm_packed_skylake-avx512_20261005`), with a
workspace InnerBLAS takes 1.8 to 2.9 times MKL's time in Float64 from 512 on,
where the unpacked tiles took 3.5 to 15.8, and 2.5 to 3.5 in ComplexF64,
where they took 3.2 to 18.4; `gemm!`'s default tile accounts for most of it.

## 4. After `gemm`

After a matrix product is available, benchmark results can guide these
extensions:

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
4. **Other level 3 kernels and factorizations.** `syrk!` and `herk!` are
   present (section 3.11), and `trsm!` on the tiles and packed operands of
   `gemm!` (section 3.12). Cholesky, LU with partial pivoting and QR
   follow with their own reference implementations, tests and benchmark
   suites. Each uses caller-owned workspace and the completed level 3 kernels.

## 5. Design choices and open questions

The settled choices below define the current API. The remaining questions need
measurements or an implementation before they can be resolved.

- **API shape and transpose representation.** BLAS names,
  not exported and marked `public`; matrix operands given either with a BLAS
  character flag or as a `LinearAlgebra` wrapper; internal flag types below
  the entry points (section 3.2). `mul!` methods can be added on top later without
  changing these entry points.
- **How the vector width reaches the kernels.** The default
  width is fixed in bytes, the same on every target: 64 (`DEFAULT_VECTOR_BYTES`,
  `default_width`), or 32 (`narrow_width`) for a kernel whose operands and
  scalar broadcasts of one vector exceed the register budget at 64: the complex
  `axpby!` and `rot!`, and the complex `nrm2` and `asum`, whose vectors hold
  twice as many components as elements (section 3.4). LLVM splits the vectors
  into the hardware's (section 3.3). A width detected at run time would make
  every call dispatch on a run-time value.
- **Tuned parameters as an input.** Default parameters are
  the same on every machine, so a default call gives the same bits everywhere.
  A caller can pass measured parameters as the algorithm argument. Passing
  the same parameters on another machine repeats the arithmetic order; a
  measurement record stores the values used by each call. The kernels detect
  nothing and keep no process state; a convenience layer above them may keep
  a process-wide profile. A default computed from
  the host at compile time is not used because a package image captures it
  once and a multi-target image carries it to other CPUs, and one computed at
  run time is not used because it describes the host, not the code variant
  that Julia loaded, and because it would give a default call different bits
  on different machines.
- **`scal!` with `alpha == 0`.** `x` is set to zero
  without being read, by the rule for `beta == 0`, although the reference
  BLAS multiplies.
- **`iamax` with NaN entries.** The result is the index of
  the first NaN key.
- **The argument order of `copy!` and `swap!`.** Julia's
  order: `copy!(y, x)` with the destination first, as `copy!(dst, src)`,
  although the BLAS `copy(x, y)` takes the source first; `swap!(x, y)` is
  symmetric.
- **Scalar conversion.** Scalars are converted at entry to
  `real(T)` if real and to `T` otherwise, where `T` is the promotion of the
  array element types (section 3.2).
- **Allocation with allocating element types.** The
  allocation-free contract covers element types whose arithmetic does not
  allocate. For a type whose arithmetic allocates, such as `BigFloat`, a
  kernel allocates only what that arithmetic allocates, and results also
  depend on the type's own global settings, such as the `BigFloat` precision.
  Such types are supported for correctness, for example as higher-precision
  references.
- **The register budget of the complex `axpy!`.** With a complex
  `α`, the default complex `axpy!` holds per vector `x` and `y`, 128 bytes of
  interleaved components each, and two broadcasts of the parts of `α`, 512
  bytes in all, above the budget of 384 bytes counted at full vector size. The
  AVX2 code has no spills, because LLVM keeps one register per broadcast. A
  narrow width with `U = 3` measured on a Xeon W-2145 (Skylake-SP) took
  0.88-1.03 of the time on AVX2 code but up to 1.22 on AVX-512 code in L1;
  the M1 is unmeasured. Decide whether the budget counts broadcasts at the
  size of one hardware register, or the default width of the complex `axpy!`
  becomes `narrow_width`.
- **Element types with fast paths.** The reference kernels are
  generic and run on `BigFloat` in tests (rule 1). Decide which
  types beyond the four BLAS types, such as double-double numbers, get
  optimized paths.
- **Minimum Julia version: settled.** Julia 1.13, the oldest version that CI
  tests (section 1.8). The assembly tests check the code that LLVM
  generates, and each supported version adds an LLVM to pass them: with
  Julia 1.12 (LLVM 18), AVX2 code for `znver3` unrolled the column loop of
  the complex 'N' `gemv!` eight times and spilled, and code for `znver2`
  spilled in it without unrolling; Julia 1.13 does neither for any of
  `haswell` and `znver2` to `znver4`. The kernels spell out their floating-point
  operations, so the bits do not depend on the version.
- **A relaxed algorithm beside the reproducible one (proposed).** A `Fast`
  algorithm could use host-tuned parameters from the profile of section
  3.10; it would have no machine-independent defaults. `Vectorized` stays the
  reproducible algorithm, with defaults that are the same on every machine,
  and would be the test oracle of `Fast`. `Fast` would keep error bounds
  computed with the largest depth over its choices, allocation-free and
  thread-free kernels, and determinism for the same data, address,
  parameters and machine; it would give up bitwise equality across layouts,
  addresses and machines, so that it may peel for alignment in reductions,
  take accumulator counts and widths per target, and sum vectors in pairs.
  It must not make results depend on timing or thread count or change the
  floating-point environment. The measured costs that motivate it, on a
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

  The current `Reference` result depends on the data and the floating-point
  environment. `Vectorized` and `Streaming` also depend on their explicit
  parameters. A proposed `Fast` result could additionally depend on layout
  and address alignment. A caller could obtain tuned parameters at setup time
  and pass them to either `Vectorized` or `Fast`; the parameters would remain
  explicit inputs of every kernel call.
- **Defaults of `Vectorized`.** The defaults are chosen to be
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
- **Sizes between the grid points.** On a Xeon W-2145,
  `doc/measurements/sizes_skylake-avx512_20261008` times every size of one
  dimension from 1 to 160 and from 480 to 560 of the level 2 and level 3
  kernels. The paths for the rows and columns left after the tiles and
  vectors took up to 4.2 times as long as a size one larger: single columns
  of `gemm!` below `NR`, which takes tiles of that many columns since
  `doc/measurements/gemm_narrow_skylake-avx512_20261008`, and of `syrk!` and
  `herk!` below `max(W, NR)`, which take such tiles since
  `doc/measurements/syrk_small_skylake-avx512_20261008`, the
  widths 6, 3 and 1 of the left `trsm!`, which takes one group of the
  columns left since `doc/measurements/trsm_columns_skylake-avx512_20261009`,
  tiles of fewer vectors after those
  of `R` vectors of the tuned `gemm!` tiles, which take one tile masked in
  its last vector with `A` by columns since `doc/measurements/gemm_rows_skylake-avx512_20261009`,
  and the vectors of halving width
  of `gemv!` with `'N'`, which takes them in one pass since
  `doc/measurements/gemv_rows_skylake-avx512_20261008`, and of `op(A)*B`
  with `op(A)` transposed. Columns
  that do not start at multiples of 64 bytes took up to 1.4 times as long in
  the unpacked right `trsm!` and up to 2.1 times in `gemv!`, and the packed
  right `trsm!` does not depend on them; the `BySize` of the right `trsm!`
  packs such columns by thresholds of their own
  (`doc/measurements/trsm_right_skylake-avx512_20261008`), for the default
  Float64, ComplexF64 and ComplexF32. Each change needs a record on the
  same sizes. The thresholds of `BySize`, chosen on grids of powers of two,
  chose the slower algorithm on up to 47% of the sizes of a group, by up to
  4.1 times; they were chosen again on random shapes and on these sizes
  (`doc/measurements/bysize_thresholds_skylake-avx512_20261008`), with
  thresholds of `syrk!` and `herk!` of their own and none of the fixed rule
  of the left `trsm!`. A change of the paths for the rows and columns left
  over moves the sizes where packing pays, and the thresholds with it: after
  the tiles of fewer columns of `gemm!`, `syrk!` and `herk!`, those of
  `gemm!`, `syrk!` and `herk!` were chosen again
  (`doc/measurements/bysize_thresholds_skylake-avx512_20261009`).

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
