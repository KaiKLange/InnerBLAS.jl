# Measurement harness

Use this harness to compare algorithms on the same inputs and to check
numerical error, allocations and timing stability. Start with a short
[comparison](#11-layout). For a particular question, use the relevant
section below.

- [How to calibrate a machine](#12-machine-calibration) and [interpret timings](#13-timing-protocol)
- [How to read and retrieve records](#15-records)
- [What CI runs](#18-continuous-integration) and [how to run multiple callers](#19-concurrent-callers)
- [Which algorithms and libraries each backend uses](#21-backends)
- [How to measure startup and compilation](#27-compilation-phases-and-budgets)
- [How to run a study on a rented machine](#3-rented-machines)

Benchmark outside `Pkg.test` with automatic bounds checks. Run correctness
tests separately with `--check-bounds=yes`. Report the source, environment,
inputs, accuracy checks and calibration along with the timing. Compare
the observed difference with the uncertainty of the measurement. Separate
first-call compilation from steady-state execution.

## Evidence and open work

[Measurement reports](results/README.md) contain results, reproduction commands,
source revisions and calibration limits. Use a report only for the workload and
revision it measured. Keep failed calibration and numerical checks visible when
reporting a comparison. [The implementation plan](../doc/implementation_plan.md)
contains the remaining experiments and validation work.

## 1. The harness

### 1.1 Layout

Run these commands from a checkout with Julia 1.13 or later. The example
compares explicit reproducible algorithms (`innerblas`) with OpenBLAS.
Use `--backends=innerblas-plain,openblas` for ordinary calls that omit
the algorithm and use automatic workspace selection.

```sh
julia --startup-file=no --project=bench -e 'using Pkg; Pkg.instantiate()'
out=$(mktemp -d)
julia --startup-file=no --project=bench bench/compare.jl level1 --quick --callers=1 --out="$out"
julia --startup-file=no --project=bench bench/report.jl "$out"
```

The quick grid checks the setup. Use the full grid for sustained performance.

`bench/Project.toml` and its committed manifest define the benchmark
environment. `bench/common.jl` loads record handling, argument parsing, machine
queries, and barriers. `bench/harness.jl` loads the performance model, backend
adapters, generated inputs, numerical checks, timing, and calibration.

| Command or directory | Purpose |
| --- | --- |
| `bench/calibrate.jl` | Arithmetic throughput, bandwidth, and latency |
| `bench/run.jl` | One suite and backend, with recorded seeds and caller count |
| `bench/compare.jl` | Separate processes for backend comparisons |
| `bench/report.jl` | Tables and geometric-mean time ratios from records |
| `bench/budget.jl` | Precompilation, package-image size, loading, and first calls |
| `bench/placement.jl` | Public Level 3 timings on operands at fixed addresses, padded rebuilds, and the acceptance rule for changes that keep the bits (section "Same-bits changes") |
| `bench/plain_calls.jl` | `gemm!` without an algorithm: the first call, warm calls, the workspace of the task, concurrent callers and the choice of the timed tile (section "Calls without an algorithm") |
| `bench/sweep_defaults.jl` | Compare Level 1 `Vectorized` candidates |
| `bench/level1_study.jl` | Calibrated short/long reduction candidates, alignment peeling, and a cross-column norm prototype, with three shuffled passes and validation before calibration |
| `bench/level2_study.jl` | Calibrated GEMV accumulators and layouts, SYMV/HEMV widths and lane reductions, fused rank-2 updates, shared-A batching and GEMV/TRMV peeling |
| `bench/fast_policy.jl` | Compare default, Fast and explicit QR/TRMM algorithms, including workspace choices |
| `bench/trmm_pack.jl` | Compare packed and default real TRMM across transposed shapes and column counts |
| `bench/congruence_routes.jl` | Compare Fast congruence routes, panel compositions and split products across shapes |
| `bench/congruence_small_routes.jl` | Compare congruence tiles and complex compositions with dense `gemm3!`, through order 64 |
| `bench/sycong_profiles.jl` | Validate and compare public congruence policies in bounded batches with quick before/after calibration and optional CPU sampling |
| `bench/alignment_peeling.jl` | Compare default and Fast alignment heads for reductions and transposed GEMV/TRMV |
| `bench/fast_tuned.jl` | Compare `Fast()`, `Fast(Tuned())`, `Fast(tuned_profile(T))` and `Tuned()` for `sycong!`, `hecong!`, `gemm!` and `trsm!` |
| `bench/trmm_thresholds.jl` | Compare current Fast with the explicit 32-column packing candidate on held-out real TRMM shapes and boundary cases |
| `bench/trmm_callers.jl` | Compare the 32-column TRMM candidate with independent callers and dense, padded or row-strided matrices |
| `bench/trsm_callers.jl` | Validate right-solve candidates with concurrent callers and dense, padded or row-strided matrices |
| `bench/trsm_profiles.jl` | Compare portable, profile (`--profile=`, by default the host's register file), packed and unpacked TRSM algorithms, one type/side/transpose batch per process |
| `bench/trsm_left_thresholds.jl` | Time the packed against the unpacked left TRSM of a profile over orders and column counts, and compare the choice of `TRSM_THRESHOLDS` with the faster of the two |
| `bench/m1_focus.jl` | Default algorithms on a fixed single-caller set of GEMM, GEMV, SYMV, POTRF, GEQRF, SYRK and TRMM cases |
| `bench/m1_variants.jl` | Explicit public algorithms (GEMM profiles, SYMV and TRMM with and without workspace, blocked GEQRF) on identical inputs; its runner is shared by the policy, TRMM and TRSM scripts |
| `bench/derivative_chains.jl`, `bench/compare_derivative_chains.jl` | Warm timings and allocations of the Enzyme triple-product chains (section 2.6) |
| `bench/compilation_ad.jl` | Package and Enzyme loading and the first differentiated dot calls, in an environment with Enzyme (section 2.7) |
| `bench/suites/` | `level1`, `level2`, `gemm`, `syrk`, `symm`, `triangular`, `trsm`, `factorization`, and `composed` case grids, the bounded `level1_focus`, `level1_long`, `level2_focus`, `symv_focus` and `level3_focus` grids, `compositions` (congruences, `gemm3!`, `pocong!`, the weighted products `gemmw!`, `syrkw!` and `herkw!`, and `sygst!`/`hegst!` against the libraries' compositions and LAPACK) and `factorization_extended` (tall and wide factorizations, orders 1 to 8, solves with many right-hand sides) |
| `dev/asm.jl` | LLVM and native-code inspection |
| `dev/hash_outputs.jl` | Output hashes for the Level 1, Level 2 and Level 3 cases in the digest catalogue. Reference files belong in `dev/digests/` |
| `dev/run_queue.py` | The resumable queue of one machine: setup, correctness, digests, calibration, comparisons and studies (section "Rented machines") |
| `doc/measurements/` | Default output directory of records; ignored by git |

Each command's header lists its options. Measurement-specific scripts are
separate from the general harness.

Run the policy comparison with
`julia --startup-file=no --check-bounds=auto --project=bench bench/fast_policy.jl`.
It uses one caller and one BLAS thread, three shuffled passes, restored inputs,
numerical and allocation checks, and calibration before and after the run.
The record includes each algorithm and whether workspace was supplied. Each
variant is compiled and warmed before the first calibration; use
`bench/budget.jl` separately for compile costs.

To split a long comparison into separately calibrated runs, pass
`--case-shard=i/n` to `compare.jl` or `run.jl`. Run each shard from 1
through n with the same element types and seeds. Shard i contains the
original suite indices i, i+n, and so on, in their full-suite shuffled order.
The record identifies the shard and the total number of suite cases.

`level1_focus` is a bounded comparison suite with the same kernels and scalars
as `level1`, unit stride, stride two and offset views, and 17 lengths from zero
through 65,536. It includes short-vector boundaries and cache-sized operands;
the exhaustive `level1` suite reaches 2^24 elements. For longer inputs on a
memory-limited machine, `level1_long` measures the same kernels at 65,537,
131,071, 262,144 and 524,289 elements with strides one and two. On such a
machine, run `level1_long` with one element type and one caller count per
comparison. `level1_focus` can take several of each in one command.
For example, compare all four BLAS types with one and two callers:

```sh
JULIA_IMAGE_THREADS=1 julia --startup-file=no --project=bench bench/compare.jl level1_focus --eltypes=Float32,Float64,ComplexF32,ComplexF64 --callers=1,2
```

Add `--backends=innerblas,openblas,mkl` on an x86 host. Run measurements on a
host one process at a time. `bench/level1_study.jl reductions Float64` compares
explicit widths and unroll counts, the default and Fast, plus Nrm2Sequential
for norms, at short and long lengths with strides one and two. Replace
`reductions` with `peeling` or `batch` for the alignment or cross-column
experiments, and repeat for the other three BLAS types. These runs compile,
validate and check allocation before full before/after calibration. The batch
prototype gathers across columns and transfers scaled accumulators after each
component; it supports only the benchmark's BLAS types, matching real output
type, nonaliasing arrays and at most 64 rows. It is not a public algorithm.
The study records both minimum and median times of finite batches, restoring
mutable inputs outside each sample. Its timings use a non-inlined call and
must not be compared directly with the separate-process suite's timings.
The `norms` part checks the 16-byte, four-accumulator and 32-byte,
one-accumulator NRM2 candidates on 15 held-out lengths from 2 through 32,768,
at strides one and two, alongside the default, Fast and Nrm2Sequential.
The `iamax` part compares the maximum and select forms on identical vectors
with the shipped width and unroll. It covers powers of two from 16 to 8192,
remainders on either side of the search threshold, and strides one and two.
Use `iamax-short` for lengths below the search threshold and `iamax-search`
for the remaining lengths. Both selections reuse the full grid's input draws. The
[M1 measurements](results/2026-11-27_m1_iamax/README.md) report the qualified
comparisons, calibration failures and package-image cost.

### 1.2 Machine calibration

Calibration runs before and after a suite on reused buffers. It measures:

- real and split-complex FMA throughput over independent accumulator chains;
- load throughput from L1 relative to the measured FMA rate;
- bandwidth over working-set sizes for read, copy, update, scale, and fill
  access patterns, with one or several callers;
- dependent pointer-chase latency over working-set sizes;
- empty-call latency, which sets the latency-bound classification threshold;
- the clock tick, the resolution of `time_ns` (`clock_tick_seconds`): the
  smallest positive step between consecutive readings when some are equal,
  41.67 ns on Apple M1 and 40 ns on Neoverse N1 machines with a 25 MHz
  generic timer; otherwise the smallest difference between two observed
  steps, 1 ns on x86, where one reading takes about 20 ns.

Every row of a run states its timed sample, the calls of one Chairmarks
sample or of one round (`sample_seconds`), in clock ticks (`clock_ticks`).
A sample of fewer than 50 ticks (`CLOCK_TICK_FLOOR`) has a quantization error
above 2 %, and the row is marked `clock_resolution_limited`; `bench/report.jl`
leaves it out of the time ratios. On a coarse timer this marks the in-place
Level 1 rows of 2 to 16 KiB, which the protocol times in small batches of
at most 16 KiB of timed storage (section 1.3).

`bench/calibrate.jl` calibrates every caller count from 1 to the number of
Julia threads. On a host with many cores, each count is another bandwidth
sweep and each caller holds a buffer of at least eight times the last cache
level; name the counts of the comparisons instead, as
`julia -t 2 --project=bench bench/calibrate.jl --callers=1,2`.
`bench/run.jl` calibrates its own caller counts before and after each run.

Load calibration records an achieved source-vector rate from unsigned sums
over 8 KiB. It sweeps 4, 8 and 16 independent chains, retains every candidate
rate and selects the fastest. Its `method`, `chains`, `buffer_bytes`,
`rate_scope` and `peak_verified = false` fields identify that scope. Arithmetic,
register pressure and loop overhead can constrain the result; wide vectors
can split into multiple hardware loads. The measured loads/FMA ratio is not
a verified upper bound on kernel throughput.

The bandwidth sweep uses integer accumulation for its read pattern to avoid
measuring a floating-point dependency chain. The scale pattern negates values
so repeated calls preserve their magnitudes. Copy and fill calibration use
ordinary stores; non-temporal kernel stores can therefore exceed that model's
bandwidth by avoiding write allocation.

The default drift limit is 5%, a fixed convention: no record measures the
distribution of calibration drift between quiet runs. The drift check compares FMA throughput for
every recorded caller count and bandwidth at the last cache level and in
memory. A missing or nonfinite comparison, unknown cache hierarchy, or changed cache metadata
also marks the run as disturbed. The exception is a last cache level that
both calibrations report unmeasured for a caller count, because the share of
one caller holds no working set of the sweep above the previous level: with
8 or 16 callers on a Xeon W-2145, 11 MiB of L3 give each caller 1.375 MiB
beside 1 MiB of L2. That level is not compared, and memory bandwidth and FMA
throughput decide. Records written before this rule store infinite drift for
such caller counts. Unknown cache sizes cannot identify memory
bandwidth: the per-level summary is unmeasured, while the full working-set
spectrum is retained. Calibration records retain cache-discovery diagnostics;
on macOS the benchmark process must be permitted to query `sysctl`. On Linux
the sizes come from `/sys/devices/system/cpu/cpu0/cache`; when an index lacks
one of its files, as in some containers and virtual machines, they come from
`lscpu -C`, with each level shared by the physical cores divided by its
number of instances, and `cache_discovery.source` names the source.
`dev/run_queue.py` checks this metadata before any job.
Earlier cache levels are excluded; L2 is included when it is the last level.
This flag describes measurement conditions, not numerical accuracy or the
significance of a time difference. Keep correctness, allocation and source
identity checks as hard requirements. A flagged calibration does not by
itself erase a large paired speedup, and an unflagged calibration does not
establish a small one. For relative performance, report the time ratio,
uncertainty, absolute times and calibration flag separately. Existing report
filters retain their conservative drift gate; the paired analysis below
retains flagged runs and evaluates the ratios explicitly.
For a performance claim, use AC power and a stable performance setting, close
competing CPU- and memory-heavy work, warm the code, and allow temperature to
stabilize. Run paired backends under the same conditions and inspect the
before/after calibration. The harness records power mode and Julia options.
On Linux, `machine_settings` records CPU 0's scaling driver, governor, energy
performance preference (EPP), and configured and hardware frequency limits in
kHz. Missing fields are `unknown`. The run warns for macOS low-power mode,
ACPI `powersave`, EPP `power`/`balance_power`, or a configured maximum below
the reported hardware maximum. A `powersave` name alone is not evidence of a
cap under active [Intel P-state](https://docs.kernel.org/admin-guide/pm/intel_pstate.html)
or [AMD P-state](https://docs.kernel.org/admin-guide/pm/amd-pstate.html).
The limits use the [CPUFreq policy fields](https://docs.kernel.org/admin-guide/pm/cpufreq.html).
CPU 0 does not describe every policy on a heterogeneous system; absence of a
warning does not establish absence of thermal or power throttling. Budget
records also include these machine settings.
Each calibration records `load_before` and `load_after`: UTC timestamps and
system-wide load averages over 1, 5 and 15 minutes. These include the harness
itself and, on Linux, uninterruptible tasks; they do not isolate competing CPU
work. The first snapshot follows any allocation of calibration buffers.
Unavailable or invalid readings are `unknown`. Record headers include
`machine_identity`: reported CPU models, visible logical CPUs, physical cores,
Linux SMT control and OS release, the CPUs and memory nodes that the process
may use (`cpus_allowed_list` and `mems_allowed_list` of `/proc/self/status`,
which `taskset` and `numactl` set), and on AArch64 Linux the `CPU
implementer`, `CPU variant`, `CPU part` and `CPU revision` of
`/proc/cpuinfo`, which name the core where `/proc/cpuinfo` has no model name
(`0x41`/`0xd40` is a Neoverse V1, `0x41`/`0xd4f` a Neoverse V2). The CPU
lists do not establish a container's CPU quota. No hostname is collected. A
record without these fields does not identify the machine; treat its missing
values as `unknown`. The settings of a record also hold `JULIA_LLVM_ARGS`
and `JULIA_IMAGE_THREADS`. The package image is not keyed on
`JULIA_LLVM_ARGS`: a run with other LLVM options, such as
`-x86-branches-within-32B-boundaries`, needs its own `JULIA_DEPOT_PATH`, or it
loads an image compiled without them.

On Linux x86, a measurement for a performance claim fixes the clocks and the
page size, each until the next reboot (the commands need root):

- the frequency governor `performance`, with
  `cpupower frequency-set -g performance`;
- turbo off, with `echo 1 > /sys/devices/system/cpu/intel_pstate/no_turbo`
  (or `0` to `cpufreq/boost`), so that the core clock is the base clock under
  every load;
- the uncore clock, which runs the L3 cache and the on-chip network, fixed at
  its maximum by writing `max_freq_khz` to `min_freq_khz` under
  `/sys/devices/system/cpu/intel_uncore_frequency/`; on a Xeon W-2145, a
  varying uncore clock raised the L2 `copy` bandwidth by 20% within a second
  of steady load;
- transparent huge pages `always`, with
  `echo always > /sys/kernel/mm/transparent_hugepage/enabled`, so that buffers
  of 2 MiB and more do not depend on the physical placement of 4 KiB pages,
  which changed the L2 bandwidth by up to 16%;
- each caller pinned to one core, for example with `taskset -c 2`.

On AMD CPUs with the `amd-pstate` driver, `/sys/devices/system/cpu/amd_pstate/status`
names its mode. In the `active` (EPP) mode the governor is `performance` or
`powersave` and the preference is set in `energy_performance_preference`;
`/sys/devices/system/cpu/cpufreq/boost` turns boost off where the kernel
exposes it (`echo 0`), and `cpupower frequency-info` reports both. Where
boost cannot be turned off, rely on the drift gate and keep the callers on
one CCD (one L3), for example `taskset -c 2,3`. AMD has no uncore control in
sysfs: the Infinity Fabric clock is a firmware setting. On a host with two
sockets or several NUMA nodes, bind the process to one node with
`numactl --cpunodebind=0 --membind=0`. AWS Graviton and other Neoverse
servers run at a fixed clock without boost and need no clock control; the
governor and huge-page settings still apply.

`machine_settings` records the resulting turbo, uncore and huge-page state.
Record core placement, clock controls, page settings and competing
activity separately where these observations do not describe it. On heterogeneous
machines, calibration can detect a throughput change but cannot prove which
core executed each call. Do not infer a machine's constants from its name.

Calibrate the access pattern and caller count of the workload. Shared-cache
capacity and memory bandwidth available to one caller can fall as other
callers become active. Split long measurements into batches if calibration
cannot remain stable.

Concurrent study exports retain individual-call latency and synchronized-round
ratios separately. The headline for rounds is the minimum slowest-caller time;
the median slowest-caller time describes typical round completion. A missing
round statistic is an export error, not a reason to substitute pooled latency.

### 1.3 Timing protocol

Single-caller warm cases use Chairmarks samples, keeping minimum, median, and
sample count. Inputs use StableRNGs and recorded seeds; complex inputs are
formed from separate real draws with a stated normalization and input-scheme
version; case order is shuffled
with a separate recorded seed. Subnormal inputs belong in correctness tests,
not ordinary throughput measurements.

A call that reads an output it mutates must not repeatedly consume changed
values. The harness uses `evals = 1` with either restoration before each sample
or a prepared batch of independent copies. A batch records its larger timed
footprint. The copy count depends only on the case and limits a small case
to 16 KiB of timed storage (at most 256 copies); larger cases use one copy.
Backends do not select different protocols from their own pilot timings.
Calls whose output is not read may repeat on the same storage.
Timed calls go through a function barrier and are checked for allocation.

Accuracy checks run on restored operands. The harness uses higher-precision
references and the deterministic bounds of `doc/design.md`, section 1. GEMM, GEMMT and rank-k and rank-2k updates check up to 24 evenly spaced
indices per axis plus both sides of the first, middle and last full portable
packed register tiles. For outputs with a dimension above 24, a separate
fixed-seed sign projection checks every stored row against reassociated
higher-precision matrix-vector products. It sums the componentwise bounds
and allows for rounding in the reference projection. A single projection can
miss cancelling errors. The probabilistic ratio and term count describe the
sampled entries. Depth flags are `ok`, `loose`
(`D u > 0.1`), `inconclusive` (`D u >= 1`), or `diagnostic` when a backend's
bound is not justified. The probabilistic estimate is diagnostic only.
Nonfinite errors fail even when a bound is inconclusive or diagnostic. Rank-k
checks inspect the entire untouched triangle for exact preservation and require
an exactly real HERK diagonal, independently of numerical sampling.

The protocol measures warm caches.

### 1.4 Metrics

Nominal flops describe the mathematical operation: `2mnk` for real GEMM and
`8mnk` for complex GEMM. Useful bytes count each input once and each output
write, plus an output read when required. Packing, striding, and repeated
blocked updates can move more data; report modeled traffic separately.

The roofline uses calibrated arithmetic throughput and the bandwidth of the
case's access pattern, interpolated in log working-set size. The timed
footprint includes prepared copies. Cases are latency-bound when their
roofline time is below `max(50 ns, 5 t_empty)`, otherwise compute-bound or
bandwidth-bound according to arithmetic intensity. Report time per call for
latency-bound cases and throughput with a roofline fraction for sustained
cases. A ratio to another library complements the roofline comparison.

### 1.5 Records

For older measurements, use the [revision index](results/revisions.md)
to find the public checkout corresponding to a recorded commit. The
original identifiers in raw data are part of the measurement.


Harness records are TOML files with run metadata and `[[rows]]` tables.
`bench/records.jl` defines the serialized fields. Metadata identifies the
source commit and dirty-tree fingerprint, dependency manifest, Julia and
backend versions, machine, code-generation settings, package-image partition
count and target names, caller count, seeds, and calibration. OpenBLAS records
its runtime configuration and core name; backend dispatch environment variables
are recorded as well. A multi-target image lists available targets, not proof
of which variant was selected. Rows identify dimensions, flags,
scalars, layouts, algorithm parameters, evaluation policy, timing samples,
footprints, performance class, and accuracy status.

The harness captures source identity before loading kernels and backends, then
checks it again after measurement. A changed tree marks the record disturbed.
Once measurement starts, an interrupt or a final-calibration failure writes
the collected rows with `complete = false` and the error. Such a record cannot
support a performance comparison. Records include the input-generation scheme
so comparisons do not silently mix complex random-data constructions.

The source fingerprint excludes the generated files under
`doc/measurements/`. A dirty-tree record needs the corresponding source diff
and untracked inputs for reproduction.

A published study is a record under `bench/results/`: a report that
identifies the source revision and the host, the scripts and environment
files of the runs, and the measured data. `main` holds the report, the
scripts and the environment files. The data files (samples, tables, logs
and listings, with the extensions in `bench/results/.gitignore`) are on
the branch `records` of this repository under the same paths, so the current
`main` tree excludes these data files. A full clone also downloads historical
objects and the other branches.
A report links to its data files by their addresses on that branch.
`dev/records.sh` moves the files without checking the branch out:

```sh
dev/records.sh fetch bench/results/2026-12-03_xeon_symv_blocks  # data beside the scripts
dev/records.sh status                                           # data not yet on the branch
dev/records.sh archive "Add the data of the record" bench/results/<record>
```

`fetch` replaces data files of the same paths in the working tree.
`archive` commits to the local branch `records` and pushes nothing; the
links of a report resolve once the branch is on the remote. The paths are
literal paths under `bench/results`, without `..` components or patterns.
An `archive` that another one overtakes fails without a change of the
branch and is run again.

Package-image partitioning can affect generated code and instruction placement.
The package builds its own image with one image thread (`src/precompile.jl`),
so on Julia 1.13 the loaded image has one partition whatever
`JULIA_IMAGE_THREADS` holds; Julia 1.14 divides the module by its size.
Verify the recorded count of the loaded image: one is the comparison
setting, `bench/run.jl` warns when the loaded image has another count, and
the report rejects comparisons with incompatible partition counts.

### 1.6 Code inspection

`dev/asm.jl <kernel> <eltype>` writes LLVM and native listings to `dev/asm/`
and summarizes vector arithmetic, loads, stores, stack accesses, and scalar
instructions in inner loops. The summary is heuristic; inspect the complete
listing to distinguish spills from deliberate memory access. Check the actual
compiled target, which may be narrower than the host's instruction set.
For the kernel, `all` emits listings for the entries of `KERNELS` and
`INTERNAL_KERNELS` (including drivers, packers and tile forms). For the
element type, `all` selects every BLAS element type. `--outdir=DIR` selects the directory, and
`--normalize` removes the serial numbers and addresses that differ between
sessions, so that `diff -r` of two directories compares the code of two
checkouts. The script inspects the running session, not the package image.
`julia --project=bench dev/hash_outputs.jl out.tsv` hashes the outputs of the
Level 1, Level 2 and Level 3 digest cases over selected types, algorithms, flags,
layouts, scalar kinds, sizes and exceptional inputs, with every NaN mapped to
one value; `diff` of the outputs of two checkouts names each case whose bits
differ. `doc/design.md`, section 14, states how a change uses both tools.

Native-code quality checks carry the `:codegen` tag and run separately from
the default correctness and allocation suite. Run them explicitly with
`Pkg.test(test_args=["--codegen"], julia_args=["--check-bounds=auto"])`.
Additional test arguments filter names within that group. For a named target,
also pass `--cpu-target=apple-m1` (AArch64) or `--cpu-target=haswell` (x86-64)
in `julia_args`, using a machine that supports the target's instructions.
Record the Julia/LLVM versions and target alongside results. Loop parsing and
spill thresholds are inspection heuristics; a failure calls for inspecting
the listing, not a conclusion about numerical correctness. The AArch64 norm
thresholds use M1 measurements and are not validated on every NEON CPU.
CI does not run these checks; run them on the target of interest.
Arithmetic-order IR checks remain in that suite because reassociation affects
the kernel contract.

### 1.7 Profilers

Sampling can separate packing, tile computation, and edge handling. Hardware
counters, where available, can test cache and instruction models. Keep
instrumentation outside kernels so it does not change the measured hot loop.

### 1.8 Continuous integration

`.github/workflows/CI.yml` defines the configurations. Pushes and pull requests
run the correctness and allocation suite on Linux with the current Julia release
and four threads. Eighteen parallel jobs cover the seven test domains, with
a 90-minute limit per job. The `other` domain uses six shards, `structured`
and `enzyme` use three each, `products` and `enzyme_factorizations` use two
each, and `compositions` and `contracts` use one each. The test name
determines its shard.
To reproduce one selection locally, pass, for example,
`test_args=["--workers=1", "--group=structured", "--shard=2/3"]` to
`Pkg.test`. Changes to documentation and to archived measurement records
(`bench/results`) alone skip the push and pull-request suite.

`ruby dev/check_workflow.rb` checks the workflow against the test
selection: the push and weekly matrices hold every domain with a complete
set of shards, the sweeps job holds every shard, each job that restores an
image cache waits for the image job and restores a cache that it builds,
and the image job passes `--load-only`. The generic-x86 job runs it on
every trigger, and the test item "test metadata: the CI workflow
partitions the domains and shares the images" runs it on a host that has
Ruby. Run it after a change of the workflow.

One job builds the package image for each Julia version and bounds-check
setting. Its `--load-only` argument stops the test runner after package
loading. The job caches the depot and resolved manifest for that run.
Each test job restores the cache or builds the image if the cache is missing.
The shared x86-64 builds use `JULIA_CPU_TARGET=haswell` so that a cache built
on one runner can load on another. The generic-x86 job tests a separate
target. For code generation specific to AVX-512, run locally on a compatible
host.

The restart policy comes from measurements under an 8 GB memory limit.
On a Xeon W-2145, a single ComplexF64 congruence item used about 4 GB of
retained memory after a full collection, plus about 3 GB of temporary
storage before collection. The domain jobs set
`RETESTITEMS_MEMORY_THRESHOLD=0.35` to restart workers between items
under memory pressure. `JULIA_HEAP_SIZE_HINT=4G` encourages earlier
garbage collection. To reproduce the memory limit on Linux, adjust the
CPU numbers below to match your host.

```sh
JULIA_NUM_THREADS=4 RETESTITEMS_NWORKER_THREADS=4 \
RETESTITEMS_MEMORY_THRESHOLD=0.35 JULIA_HEAP_SIZE_HINT=4G \
systemd-run --user --scope -p MemoryMax=8G -p MemorySwapMax=4G taskset -c 1,9 \
julia --project -e 'using Pkg; Pkg.test(test_args=["--workers=1", "--group=other", "--shard=3/6"], julia_args=["--check-bounds=yes"])'
```

On the measurement host, CPUs 1 and 9 were hardware threads of one core.
Julia reads the limit of the group as the memory of the host. The group
counts the file cache, so the worker restarts earlier there than on a runner.
Weekly and manual runs cover the minimum Julia 1.13.0
with one and four threads and the current release with one thread. Each
configuration uses the same domain shards as a push, so every default test item runs once per configuration;
the metadata test checks that every item has exactly one domain tag.
`--group=products` selects a domain and `--tag=allocation` selects an
independent property. AD items carry `:ad`, including those outside the
`Enzyme rules` naming convention.
Native-code quality items are excluded and run explicitly as described in section 1.6.
Weekly and manual runs also compare the reproducible kernel output digests
from x86-64 and AArch64 Linux on Julia 1.13.0. Both artifacts must identify
the same source and contain the same nonempty set of cases and output hashes.
Every run also starts a one-thread job on a generic x86 target with
`--check-bounds=auto`; it runs the `arithmetic:`, `precompiled kernels` and
`Aqua` items, which cover scalar fusion without hardware FMA, package-image
reuse and the package checks without forced bounds checks. Its package
image holds the `Float64` workload only (`precompile_types`), and the
image-reuse item checks the types of the image. The job also runs the Python
tests of `dev/` and `bench/`. Weekly and
manual jobs run the default and sweep items tagged `:allocation` with
`--check-bounds=auto`, the default tier in four shards and the sweep tier in
two. Each Julia driver has four threads and its single
ReTestItems worker uses the default of two. Twelve further weekly and manual jobs run the parameter sweeps
(`test_args=["--sweep"]`) with four threads in one worker process each, one
shard of the items per job (`--shard=k/12`). The runner assigns an item to a
shard by a hash of its name, and `dev/shard_loads.jl` computes the minutes
of each shard from the logs of a run. The reported duration and peak resident memory include compilation of the
tests and any kernel specializations missing from the package image.

The weekly sweep includes the cross-batch norm prototype, Level 2 lane
reductions and fused rank updates, and the four-type grids in the Level 2 and
Fast study scripts. Run these items locally with `test_args=["--sweep", "^harness:"]`.
The default suite covers benchmark input restoration, detection of corrupted
outputs, calibration and reporting. Both tiers tag checks of measured
allocations with `:allocation`.

GEMM/TRSM profile and candidate sweeps have separate items for each element
type and algorithm, and each solve side. A candidate item is named by the parameters of
its algorithm, as in `gemm!: candidate edges Float64 Unpacked W8 R1 NR6 KU1 KB4`
or `trsm!: candidate edges Float32 Packed W16 R1 NR6 KU1 mc384 kc256 nc2048 L`,
so a name selects the same algorithm when other table entries change. On memory-limited hosts, run them in
fresh serial processes with one Julia test thread and a per-item timeout.
Children retain the parent's CPU target, compiler/bounds flags and heap-size
hint, and do not load a startup file:

```julia
using Pkg
Pkg.test(test_args=["--sweep", "--isolate-profiles", "--timeout=900",
                    "--log-dir=/tmp/innerblas-sweeps", "^trsm!: profile edges Float64"])
```

Use `--list` with the same arguments to list matching items without running
them. Name patterns are regular expressions; multiple patterns are combined
with OR. A failure or timeout stops the runner and leaves its log. This mode
covers the GEMM/TRSM profile catalogue only; ordinary `--sweep` also includes
the other families. Regenerate the literal test items after changing tuning
tables with `julia --project=. dev/generate_profile_items.jl`; a default test
checks that the generated file matches the catalogue. All numerical grids,
flags and workspace variants remain in the individual items. Process
isolation bounds accumulated compilation memory, but a single wide-vector
candidate may still require a larger host.

Two weekly and manual jobs exercise the harness. One runs `level1`, `level2`
and `gemm`. The other runs `syrk` and `composed`, tests the Python queue and
study export, runs standalone calibration with two callers and measures
the specialization budget. Each job compares InnerBLAS and OpenBLAS with
`--quick` for one and two callers and reports its own records.
Unit tests cover timing policies, summaries, case records,
failure records and small calibration sweeps. Jobs have a 90-minute limit.
CI does not measure performance targets. Its only AArch64 job is the weekly
and manual digest comparison; the AArch64 test suite and generated code need
local checks. The branches of the kernels that apply on AArch64 only
therefore run in no CI job.

`.github/workflows/Coverage.yml` measures line coverage of `src` and `ext`
in a separate weekly and manual workflow. Coverage instrumentation prevents
the reuse of the package image, so 24 jobs with a 120-minute limit each run
one shard of the default suite (`--shard=k/24`) with four threads and one
worker. A job fails when its shard executes no source line. The report job
merges the line counts of the shards, writes the covered fraction to the
run summary and saves the merged `lcov.info` as the `line-coverage` artifact.
On `main`, a separate job submits that report to Codecov using GitHub's
OpenID Connect token. The artifact remains available if submission fails.

Test items that assert on
GC frames or on LLVM memory copies skip those assertions under coverage,
which changes the generated code. A worker that restarts at the memory
threshold writes its line counts when it exits: in a local run with a
restart before each of 36 test items, every worker process wrote its
count files.

### 1.9 Concurrent callers

Real dot products with strides ±2 read only their operand elements. The SIMD
loads do not read interleaved elements owned by another caller. Concurrent
writes to the operand elements themselves remain unsupported.

Kernels create no tasks. The harness starts callers on Julia threads, with
private outputs and workspaces. Independent cases use timing rounds: restore,
barrier, timed batch, barrier. No caller restores while another is timing.
The slowest caller determines each round's aggregate throughput. The warm
headline is the minimum of these round maxima, while the minimum over all
individual calls remains a separate latency statistic. A one-caller
round uses the same protocol for a fair scaling comparison.

Before its first timed round each caller runs the case untimed on restored
operands until `--busy-seconds` (0.03) have passed since the start of its
warm-up round, and a caller that is ready spins at the barrier. A Julia
thread without work sleeps, and a core that was idle can run below its full
clock frequency for longer than all rounds of a case of a few microseconds
take; the minimum over the rounds is then a time at the lower frequency.
On a Xeon W-2145 that was three times the usual time of a `gemm!` of order
32 in 143 of 240 calls with 8 pinned callers after 10 ms or more of sleep,
and in none with the busy period
([measurements](results/2026-12-24_xeon_caller_remedies/README.md#busy-period-of-the-timed-rounds)).
Callers that are not pinned kept slow results in 1 to 3% of the calls with
the busy period there: pin the callers (`JULIA_EXCLUSIVE=1`) for cases of a
few microseconds. The busy period also puts the timed rounds after the
time in which a processor lowers its clock frequency under sustained wide
vector arithmetic. On that machine `gemm!` of order 128 takes 5 to 12%
longer after it than in 20 rounds that end within 3 ms of the start, so
times with and without a busy period are not comparable.
`--busy-seconds=0` starts the timed rounds directly after the warm-up round.
A row of the policies `rounds` and `composed-rounds` stores `busy_seconds`.
A row without the field was measured without a busy period, and the report
pairs only rows with equal busy periods. `time_rounds` and
`time_composed_rounds` take the keyword `busy_seconds`. The longest busy
period is 3600 s.

Composed cases divide row chunks across persistent callers and combine partial
results in fixed chunk order. Workers start once outside the timed rounds;
phase barriers and the reductions are inside them. Untimed rounds warm the
workers: one, and further ones until the busy period has passed. `--rounds`
controls the sample count (three with `--quick`), including the one-caller
comparison.
Records use `policy = "composed-rounds"`, so they are not pooled with timings
that include task creation per call. The allocation flag checks the one-caller
workload and excludes worker orchestration; `allocation_scope` records this
limit. Accuracy checks inspect the workers' final outputs directly. Callers
may share read-only inputs. Restrict comparisons
to caller counts supported by the intended core class and record scheduling
controls and calibration.

## 2. Comparison with other libraries

### 2.1 Backends

The general harness implements these backends in `bench/backends.jl`:

| backend | kernels |
|---|---|
| `innerblas` | the reproducible default algorithms (`default_algorithm`), passed explicitly |
| `innerblas-fast` | `Fast()` on every kernel, including the Level 1 and Level 2 selections, and the timed tile of `gemm!` on x86-64, which the configuration of the record names for each type; a call without an algorithm runs the same. Records before December 21, 2026 ran the default tile in this mode |
| `innerblas-plain` | calls without an algorithm and without a workspace: `Fast()` with the workspace of the task, and the timed tile of `gemm!` on x86-64, which the configuration of the record names for each type; the compositions that require a workspace keep it |
| `innerblas-tuned` | `Fast(tuned_profile(T))` for the four BLAS types, `Fast()` for others |
| `innerblas-profile` | the same-bits algorithms of `tuned_profile(T)` for the kernels that `Tuned()` serves, defaults otherwise |
| `openblas` | OpenBLAS, the library that Julia loads |
| `mkl` | MKL through MKL.jl; x86 only |
| `aocl` | AMD AOCL-BLAS and AOCL-LAPACK through AOCL.jl; Linux x86-64 only |
| `armpl` | Arm Performance Libraries, forwarded from the path in `ARMPL_LIB` |
| `blis` | BLIS through BLISBLAS.jl, with the reference LAPACK of LAPACK_jll |

The `innerblas-tuned` and `innerblas-profile` processes measure
`tuned_profile(T)` once for each element type before their calibration, store
the profiles in the backend so that every call takes a concrete algorithm,
and name the profile parameters (register file, tiles, solve algorithms) in
`backend_config`; each row names its algorithm. Explicit-algorithm backends prepare the workspace their selected algorithm
requires. Plain mode passes a workspace to compositions that require one. The
library packages load only in the process of their backend. ArmPL has no
Julia package: download it from Arm, and set `ARMPL_LIB` to its ILP64 library,
for example `/opt/arm/armpl_24.10_gcc/lib/libarmpl_ilp64.so`;
`backend_version` reads `armplversion` from it. A library without `gemmt` or
a LAPACK routine fails those rows, which the report leaves out. Library
backends run with one BLAS thread. Reference kernels provide higher-precision
correctness results, not a separate selectable backend. Real scaling of complex vectors uses `csscal`/`zdscal`; complex
scalars use `cscal`/`zscal`. The adapter preserves the library's arithmetic,
including its exceptional-value behavior. Measurement-specific scripts do
not imply general harness support.

### 2.2 Process isolation

`bench/compare.jl` runs one process at a time per backend and caller count.
Its default two passes reverse backend order. Processes set library thread
controls (`OPENBLAS_NUM_THREADS`, `OMP_NUM_THREADS` and `BLIS_NUM_THREADS` 1,
`MKL_THREADING_LAYER=SEQUENTIAL`) before loading the library; a failed process
does not prevent other backends from running. Records share a comparison
identifier and state pass and position. Backend adapters report and validate their configuration.
Children inherit the launcher's Julia compilation settings, including
`--compiled-modules=existing`, bounds checks and optimization level. Use
the same settings for every backend in a comparison.

### 2.3 Fairness rules

Use identical inputs, flags, scalars, layouts, and evaluation policies. Compare
one-thread libraries with one-thread kernels, then repeat at the same caller
counts. Report empty-call overhead for short cases and calibration for sustained
throughput. An accelerator-backed library path requires its own hardware model;
its throughput is not a SIMD-core target. A backend without a justified
arithmetic bound remains diagnostic.

### 2.4 Size and shape grids

The suite source files are the executable definitions of the grids:

- `level1`: short lengths, powers of two and neighboring lengths, unit stride,
  stride two, and an offset view.
- `level2`: GEMV on small squares, larger powers of two and tall matrices,
  transpose/conjugation variants and several beta values; GER on squares and
  tall matrices, including GERC for complex types; SYMV, HEMV, SYR, HER, SYR2
  and HER2 on squares with both triangles. TRSV and TRMV cover both triangles,
  every transpose and diagonal flag, and unit-stride and stride-two vectors
  with padded matrices. Unused triangular storage and unit diagonals contain
  NaNs. Solves use scaled off-diagonal entries and are checked by their
  higher-precision residuals; products use higher-precision reference products.
  At orders 7, 31, 64, 127 and 512, GEMV, GER, SYMV, SYR and SYR2 also take
  stride-two vectors at offset one and generic vectors (`GenericVector`, a
  vector without strides, which InnerBLAS reads through its generic path and
  the libraries through the strided array it wraps), and TRSV and TRMV
  generic vectors. GEMV also takes the stored shapes 64 × 7, 127 × 7,
  64 × 15, 64 × 31, 127 × 33 and 96 × 200, whose transposed forms end in an
  odd column remainder.
- `level2_focus`: the same operation and flag coverage at orders 0, 7, 32,
  127 and 512, plus rectangular GEMV/GER shapes 257 × 7 and 1024 × 16,
  strided and generic vectors at orders 7 and 127, and the odd GEMV shapes
  64 × 7, 64 × 15 and 127 × 33.
  It is a bounded comparison, not a substitute for the full size grid.
- `gemm`: squares from 1 to 64 and multiples of 32 through 2048; rectangular
  products with long dimension 256, 1024, or 4096 and short dimensions 1, 2,
  4, ..., 64; all transpose pairs. Products use `α = 1, β = 0.5`, and
  small-inner-dimension updates use `β = 1`. Squares of order 7, 96 and 384
  also cover `β = 0` and nonreal alpha/beta for complex types. InnerBLAS
  receives workspace.
- `syrk`: SYRK/HERK for both triangles and every supported transpose flag;
  squares from 1 to 64 and multiples of 32 through 2048, small triangles
  with long inner dimensions, and updates with `α = -1, β = 1`. Squares of
  order 7, 96 and 384 also cover `β = 0`; complex SYRK additionally uses
  nonreal alpha/beta. HERK scalars remain real. GEMMT takes every pair of
  flags with both triangles on squares of order 7, 64, 96, 256 and 1024.
  SYR2K, and HER2K for the complex types, take the lower triangle and every
  supported transpose flag on the same orders, with `α = 1, β = 0.5`.
- `symm`: SYMM for every type and HEMM for the complex ones, both sides and
  both triangles, on squares from 1 to 64 and multiples of 32 through 1024
  and 2048, with `α = 1, β = 0.5`; orders 7 and 96 also cover `β = 0` and,
  for complex SYMM, nonreal scalars.
- `triangular`: TRMM on squares of the same orders with both sides, both
  triangles, every transpose flag and both diagonals. InnerBLAS receives the
  workspace of its default algorithm. Match records by their workspace field.
- `trsm`: TRSM on squares of orders 1 through 1024 with eight flag
  combinations that cover both sides, both triangles, op(A) as stored and
  transposed or conjugated, and unit diagonals, every combination at order
  64, and right-hand sides of 512 × 16 and 16 × 512. InnerBLAS receives
  workspace.
- `factorization`: POTRF with both triangles on Hermitian positive definite
  matrices `B B^H / n + I`; GETRF and GEQRF on normal matrices; TRTRI of
  both triangles with a stored diagonal; POTRI from both Cholesky factors;
  POTRS with both factors and GETRS with every flag, for one right-hand side
  and as many as the order. The order grid is the union of the `symm` grid
  and 1536. GEQRF compares the blocked algorithm with a vectorized panel
  against the default algorithm (`form = "default"`). Each row records its
  algorithm.
- `level3_focus`: a bounded comparison of the Level 3 kernels. GEMM takes
  the pairs NN, TN, NT and TT for real types and NN, TN, NT, CN and NC for
  complex types on squares of orders 8, 24, 32, 64, 100, 128, 256, 512
  and 1024, NN at 2048, and NN and TN products with long dimension 1024 or
  4096 and short dimension 16 or 8: a small square with a long inner
  dimension, a tall product with a short inner dimension, and a large square
  update of inner dimension 16 or 8 with `β = 1`. SYRK takes both triangles
  with N and T for real types and with N for complex types, HERK with N and
  C, and SYMM and HEMM take both sides and triangles, at orders 32, 128, 256,
  512 and 1024; SYR2K, HER2K and GEMMT take orders 64 and 512. TRMM and TRSM
  take eight flag combinations at orders 32, 128, 256, 512 and 1024, and TRSM
  also the shapes 512 × 16 and 16 × 512. POTRF, TRTRI
  and POTRI take both triangles; GETRF, the blocked GEQRF, POTRS and GETRS
  take orders 32 through 1024, GETRS also one right-hand side. It is not a
  substitute for the full grids.
- `composed`: `h = V'*x`, `y = x - V*h`, followed by `dot(y,y)` and `nrm2(y)`.
  Matrix sizes use `n` in {1024, 16384}, `k` in {4, 16}, and row chunks in
  {64, 256}. Chunk norms combine through another `nrm2`, and partial sums
  combine in chunk order.

Each suite has a smaller `--quick` grid; product scalar variants keep orders
7 and 96. Test grids additionally cover all remainders and degenerate sizes.

The explicit-algorithm backends normally pass workspace sized for the selected
algorithm. `--no-workspace` requests omission where a kernel has that entry
point. A blocked `geqrf!` case then takes the default form, because an explicit
`Blocked` algorithm requires a workspace. Plain calls and explicit `Fast` can borrow task-local scratch. Some
compositions require a supplied workspace. For example, the GEMM3 adapter
always passes its intermediate buffer even when the row reports
`workspace = "none"`. The row label records the CLI request in that case.
Exclude such rows when comparing the cost of supplying a workspace.

### 2.5 Report

`bench/report.jl` groups compatible records by comparison, operation, element
type, and caller count. It prints time or throughput by performance class,
roofline fractions, calibration, accuracy flags, and geometric-mean time ratios.
Failed checks, allocations, unjustified or undefined bounds, disturbed records
and different timing protocols exclude pairs from performance summaries. The report counts exclusions and flags pass drift.
A bandwidth-bound row whose timed footprint lies between 3/4 and 3/2 of the
capacity of a cache level after the first (`placement_sensitive` in `bench/model.jl`) is
marked `≈` and excluded from ratios. Physical page placement can change cache
conflicts at these sizes, making cross-process comparisons sensitive to the
allocation. The motivating observations are retained in
[the harness notes](results/prose_harness_notes.md).
Do not average ratios across incompatible sources, machines, or input seeds.

### 2.6 Derivative chains

Run `julia --project=bench bench/derivative_chains.jl`
to measure the triple-product rules' saved factors, tangents and cotangents.
The fixed seeded cases use a 192 × 64 weighted operand with eight output
columns and an inverse congruence of order 64, for Float64 and ComplexF64.
The script reports allocated bytes and the minimum of 25 warm timings
after two warmup calls and a garbage collection. These allocations belong to the derivative rules
above the kernels. The cases are exploratory measurements of those shapes;
they do not replace the calibrated comparison suites.

For a paired comparison with the dense-chain implementation at
`22bb8858` (recorded as `61b4fca`),
run `julia --project=bench bench/compare_derivative_chains.jl`.
Use a full clone. The script reads the baseline helpers from that commit
and loads them in a separate module. The
[M1 measurements](results/2026-10-29_m1_derivative_chains.md) record the shapes,
protocol and limits.

### 2.7 Compilation phases and budgets

The core call descriptions in `src/precompile/workloads.jl` are shared by
package-image construction, the fresh-process reuse test and the core Fast
budget probes. The optional first-use catalogue lives in
`bench/compilation_probes.jl`. The `--kernels` and `--eltypes` options select
which calls to measure. Set `precompile_types` in `bench/LocalPreferences.toml`
to change the build workload.

The parent process checks the compiler flags without importing InnerBLAS.
One child builds the package in a temporary depot. A second child checks the
floating-point environment, verifies that the image came from that depot,
and records its target, partition count and configured `precompile_types`.
All probes require existing compiled modules so a missing cache fails the
run before a rebuild can enter the timings. The `--repeats` option controls
the number of fresh load measurements. Each first-call case runs once in
its own process.

`budget.jl` records setup wall time and compilation, then first- and second-call
wall time and compilation. A `profile_resolution` row measures tuning alone;
`selection_and_kernel` includes cold `Tuned()` selection; a prepared profile
moves selection into the separately reported setup. These are public-call
latencies, not warmed throughput measurements.

Limits are optional and explicit: `--max-image-mib`,
`--max-precompile-seconds`, `--max-load-seconds` and
`--max-first-call-seconds`. Zero disables a limit. The image limit sums regular
cache files excluding debug bundles. The load limit applies to the minimum
of the requested fresh-process samples. First-call limits apply to every
selected type/case. A failed limit saves a record with `budget_pass = false`
and the violations, then raises an error. Derive limits from comparable
measurements, rather than applying a time from another machine.

Run `bench/compilation_ad.jl` separately in an environment containing InnerBLAS
and Enzyme, with `--check-bounds=auto`. It prints a TOML record of package and
AD loading, primal preparation and two differentiated dot calls. Enzyme is not
added to the ordinary benchmark environment. Its LLVM work is included in wall
time but not necessarily in Julia's cumulative compilation counter. This small
probe does not characterize differentiation of every matrix kernel or caller.

The [M1 image breakdown and first-use experiments](results/2026-12-17_m1_compilation/README.md)
compare the four-type, real-only and empty workloads, including the cost of
stepped operands and complex congruences. The [follow-up measurements](results/2026-12-17_m1_compilation_followup/README.md)
cover explicit `Split`, the budget harness, heap compression, view types,
Enzyme rules and sharing the diagonal solve in complex TRSM.
The [N/T comparison](results/2026-12-17_m1_trsm_nt/README.md) measures
image size, first calls and warmed public TRSM calls with a separate
conjugate-transpose solve.

The [M1 catalogue comparison](results/2026-10-29_m1_compilation.md) records
image-build time and cache size before and after sharing the core workload.
The [explicit-choice first-use probes](results/2026-10-30_m1_choice_latency.md)
separate setup and call compilation for the measured TRSM and TRMM choices
with the existing image cached.
The [bounded real triangular coverage](results/2026-11-04_m1_performance_fixes.md#triangular-setup-and-first-use)
records fresh first calls, package-image size and build costs for the catalogue at that revision, together with the setup-probe provenance.

### TRSM profile batches

`julia --project=bench bench/trsm_profiles.jl Float64 L N` compares existing
solve algorithms on well-conditioned lower triangles of orders 191/384/767
and right-hand-side widths 8/32/96, with alpha 0.75 and a non-unit diagonal.
Use `ComplexF64`, side `R` or transpose `T` for separate batches. The
profile variant is the `trsm` algorithm of `gemm_profile(T, file)` for
`--profile=<file>`, by default the register file of the host: `neon` on
AArch64, `avx512` on x86 with AVX-512F and `avx2` on other x86 CPUs
(`default_register_file`). `trsm_callers.jl`, `audit_followup.jl trsm`,
`sycong_profiles.jl`, `simplification_study.jl row_shapes` and
`m1_variants.jl` take the same option. Matrices are
dense; these batches do not establish stride or upper-triangle performance.
Variants use their own workspace sizes and are warmed before calibration.
No kernel starts threads or selects a profile from the host.

The numerical check evaluates the residual `alpha*B0 - op(A)*X` or
`alpha*B0 - X*op(A)` in reference precision on the harness's checked lines.
It uses the algorithm's TRSM depth and underflow weight, including the
maximum diagonal magnitude that carries division underflow into the residual.
This is a backward-error check, not a condition-independent forward-error
claim. A zero scalar requires every output element to be exactly zero without
consulting input values. External BLAS checks assume the reference solve bound,
as the other external-library numerical checks assume an arithmetic model.
The operation count is the conventional order-squared count per right-hand
side, multiplied by four for complex arithmetic; it is an estimate rather
than a count of instructions in robust complex division.

`bench/trsm_callers.jl 2 padded Float64 N`, run with `--threads=2`, compares
portable TRSM with the profile of `--profile` for Float32, Float64 and
ComplexF32, and portable unpacked for ComplexF64 on
right solves of orders 255/513 and row counts 7/16/48. Its four arguments are
caller count, layout, element type and transpose flag N or T. Layouts are
`dense`, `padded`, `strided-a`, `strided-b` and `strided-ab`.
It shares the matrix caller runner with `trmm_callers.jl`: every worker owns
its inputs, output and algorithm-sized workspace, and every worker's residual
and allocation status is checked on every pass. Three shuffled passes use
30 synchronized rounds after the busy period of section 1.9, which the
record header stores as `busy_seconds`; actual strides and slowest-worker
timing are recorded.
Run one configuration per process and retain the calibration gate.

### Cholesky diagonal panels

`julia +1.13 -t1 --project=bench bench/cholesky_panels.jl Float64 L full`
compares the default nb=64 factorization with the same update and solve using
an explicit `Vectorized{4,1}()` diagonal panel. Use `Float32`, `ComplexF32`,
`ComplexF64` or `U` for the other batches. Three shuffled passes time complete calls with input restoration
outside each timer; factor-bit equality and warmed allocations are checked.
The optional `full` argument selects full rather than quick calibration.
[M1 results](results/2026-11-01_m1_cholesky_panels.md) include passing and disturbed
batches, raw timings and metadata. Consult that report for the measured scope
before choosing a panel width.

### Repeated triple products

`julia +1.13 -t1 --project=bench bench/triple_reuse.jl Float64 T` compares
right-associated triple products with eight changing middle matrices and fixed
outer matrices. Use `ComplexF64 C` or `ComplexF64 T` for complex adjoint or
unconjugated-transpose batches. Variants include ordinary packed GEMM, public
persistent right packing, a dense left-packing prototype, and Fast. The driver
checks independent reference results, exact packed-result equality and warmed
allocations before three shuffled timing passes and full calibration.
[M1 results](results/2026-11-02_m1_triple_reuse.md) record setup and reuse times,
storage costs and the prototype's missing public-validation overhead. The
prototype is not a general prepared-operand API.

### Level 2 schedule experiments

Run `julia -t1 --project=bench bench/level2_study.jl PART TYPE`, with `PART`
one of `gemv`, `symv`, `rank`, `batch` and `peeling`, and `TYPE` one of the
four BLAS element types. An optional third argument sets seconds per variant
per pass (default 0.01). Run one process at a time. All variants compile and
pass numerical and zero-allocation checks before full calibration, followed
by three shuffled passes and a second full calibration. Every timed sample
makes exactly one call on restored operands. Compilation time is retained
separately. The full 5% calibration gate applies.

`gemv` compares column groups and dot kernels with two or four accumulators
per output, with contiguous x and unit-stride or stride-two y. The dot
prototype rereads x per output; that traffic is part of its cost. `symv`
compares explicit widths, workspace choices with zero and nonzero beta,
and a row reduction across SIMD lanes. That prototype gathers from the
specified triangle and reads each off-diagonal entry twice. `rank` compares
two rounded rank-one updates fused into a single store with the public
SYR2/HER2, and GER with dense, strided and generic y. The prepared contiguous
y comparison excludes the cost of copying and is not an end-to-end packing
recommendation. `batch` compares shared-A GEMV batches with GEMM, including
its packing cost and caller-owned workspace. `peeling` places every column
at a known cache-line offset for GEMV and TRMV and compares default with Fast.

Prototypes in `level2_prototypes.jl` are benchmark-only, for homogeneous BLAS
types and nonaliasing inputs; the fused rank-2 prototype requires unit-stride
matrix rows. Their numerical checks use the harness's higher-precision
reference or residual with a conservative classical envelope of eight
roundings per term plus sixteen for scaling and combination. This envelope
is validation of the prototypes, not a new public accuracy contract. Tests
also check exact intermediate rounding for fused updates and poisoned
triangular storage. Public algorithms retain their documented bounds.

For separate-process library comparisons, run
`julia --project=bench bench/compare.jl level2_focus --eltypes=Float64 --callers=1,2`.
Repeat for the other types and the full `level2` grid. On x86, add
`--backends=innerblas,openblas,mkl`; use the same source, seeds, caller counts
and calibration gate for each backend.

Inspect real SYMV column groups with `julia --project=bench bench/level2_codegen.jl`.
It writes LLVM and native listings under `dev/asm/level2` and summarizes inner
loops for widths 2, 4 and 8 and both triangles. The instruction counts are
static diagnostics, not measured cache traffic or cycle counts.

### Fast algorithm comparisons

Run `julia -t1 --project=bench bench/fast_changes.jl PART TYPE [seconds]`
for a bounded comparison of the public Fast choices in the checkout. Parts are `symv`,
`triangular`, `batch`, `gemm`, `trsm`, `lu`, `potri` and `qr`; types are the
four BLAS types. Each part runs separately using the full calibration,
three shuffled passes, restored single-call samples and pre-timing
numerical/allocation checks of `level2_study.jl`. The record includes the
algorithm, workspace bytes, source, seeds and compilation time. Run parts
sequentially, and retain the 5% drift flag.

The grids include neighbors of selection thresholds and fallback cases.
SYMV/HEMV and batched GEMV include calls with and without workspace;
triangular vectors include stride two and padded matrices. GEMM uses small
outputs and long inner dimensions, TRSM both sides and triangles, LU square
and tall inputs, and POTRI both triangles. QR compares Fast with the same
outer algorithm without panel peeling, separating this change from the
existing blocked-QR choice. Its accuracy queries are empirical budgets,
and its records mark that limitation. All paths use their public accuracy
queries; batched GEMV uses the GEMV bound for each output column. These are
one-caller studies, not library comparisons. The grids
are executable in `fast_changes.jl`; broader layouts, exceptional values and
concurrent callers remain covered by tests or separate measurements.

### Cache blocks and packing thresholds

Run the GEMM sweep with explicit register profile, cache blocks and caller counts:

```sh
julia -t2 --project=bench bench/tune_gemm.jl Float64 --profile=neon --callers=1,2 --quick
julia -t2 --project=bench bench/tune_gemm.jl ComplexF32 --profile=neon --mc=96,192 --kc=128,256 --nc=128,256 --thresholds=profile,packed,unpacked,work:262144 --flags=N/N,T/N,C/N --shapes=17x23x513,32x32x1024,256x256x256 --callers=1,2
```

`--quick` supplies a smaller default grid; explicitly supplied blocks and
shapes take precedence. `--dry-run` validates the configuration and prints
the algorithms without calibration or timing. `--layout` is `dense`, `padded`,
`strided-a`, `strided-b` or `strided-ab`. Blocks and dimensions are positive
integers; `--flags` lists operation pairs. `--rounds`, `--study-passes`,
`--seconds` and `--busy-seconds` control the synchronized round count,
shuffled passes, target seconds per round and the busy period before the
rounds of a case (section 1.9). Each caller count runs sequentially in the same process;
compilation fields therefore describe incremental first use in case order.
Use separate processes for independent first-use measurements.

`--profile` names a register file of `GEMM_TILES`, `default`, or `measured`:
`measure_gemm_profile(T)` runs once, before calibration, and the record
holds its tile, packed blocks, tile times, the time of the measurement and
the threshold families whose entries it took. `--row-span` and
`--column-span` list spans of the unpacked traversal (`Unpacked`); without
them the candidates keep the spans of the profile, and with them the names
of the candidates carry `rs` and `cs`.

The baseline is the unchanged profile. Candidates retain its register
tile and row block and vary `mc`, `kc`, `nc`, the spans and the packing cutoffs.
`profile` retains the named cutoffs, `packed` and `unpacked` force a driver
for practical sizes, and `work:N` packs from N multiply-adds. Changing `kc`
changes arithmetic association and remains an explicit algorithm input.
Every caller owns its operands and algorithm-sized workspace. Numerical and
allocation checks precede calibration and are repeated after timing. Records
include first-call and worker-preparation compilation, per-caller and aggregate
workspace capacity, loaded cache/native image bytes when available, load time,
source identity and full calibration. The load field includes harness loading;
it is not an isolated package-load or image-build measurement. Compare image
builds with `budget.jl`. Check held-out shapes, worst slowdowns, layouts and
caller counts before adopting a measured candidate.

`tune_gemm.jl` varies one work cutoff for every layout. To refit the
threshold families of `GEMM_THRESHOLDS` on a host, run
`bench/fit_thresholds.jl` on one caller:

```sh
julia --project=bench bench/fit_thresholds.jl Float64 --profile=avx512 --out=fit_f64.tsv
julia --project=bench bench/fit_thresholds.jl ComplexF64 --profile=measured --families=strides --quick
```

For each family (`a_columns`, `a_rows` and `both` of `gemm!`, `rank_k` and
`rank_k_transposed` of `syrk!` or `herk!`, whose shapes give the entries
`rank_k_small` below the rows of a small triangle and `rank_k_transposed`
from them, and `strides`, the
`StrideThreshold`s on blocks of a parent with leading dimensions of 512
bytes to 32 KiB, odd and dense), it times the profile's `BySize` forced to
its packed driver and to its unpacked driver over a grid of shapes, in
alternating rounds, and keeps the least time of each. Stored rank-k products
whose order or column stride selects the driver independently of the
threshold are omitted from timing and replay. Every third remaining shape
is held out. The fitter selects the threshold of least
total regret, the sum of `log(chosen / least time)`, among those whose packed
shapes are at most `--max-loss` (1.10) times slower than unpacked. The
script prints the regret and worst loss of the table entry and of the
candidate on the training and held-out shapes, and the candidate entry.
Adopt an entry only when it lowers the held-out regret without a held-out
loss. Thresholds change the speed only, so a refitted table keeps the bits
of every profile. The dense grids use dimensions from 8 to 512 and target
`--shapes` cases per family (400 by default). Use `--quick` for a short grid.

`--out` saves the times and the measurement headers. `--from` reads saved
times and takes the minimum for each driver on each repeated case. The input
files must agree on their recorded host, Julia version, element type, profile
and tiles. New files also record a source fingerprint, timing parameters,
the threshold family and the triangle orders. For earlier files the fitter
excludes the triangle orders of the recorded threshold family. A measured
profile requires a recorded threshold family for replay. Replays retain
the measurement identity and name the refit host separately. Use a distinct
output path. The fitter replaces its destination only after fitting succeeds.
If the selected families have no eligible measurements, the fitter raises an
error and leaves the destination unchanged. The tables of `default` and `:avx512` follow
[two repeats and a check on the Xeon W-2145](results/2026-11-22_gemm_thresholds.md).

`bench/trsm_left_thresholds.jl` measures the left thresholds of
`TRSM_THRESHOLDS` in the same way, without fitting:

```sh
julia --project=bench bench/trsm_left_thresholds.jl Float64 --profile=avx512 --out=left_f64.tsv
julia --project=bench bench/trsm_left_thresholds.jl Float64 --profile=avx512 --from=left_f64.tsv
```

For `op(A) = A` and for `op(A)` transposed, it times the left `BySize`
algorithm of the profile's `trsm!` forced to its packed driver and to its
unpacked driver, at orders 64 to 2048 and 8 to 1024 columns (`--orders`,
`--columns`), on operands with `--pad` (8) more parent rows. It prints, for
the orders up to `kc` and above it, the range of the packed time over the
unpacked time where the table packs and where it does not, the largest
ratio of the time of the table's choice to the lesser time, and for the
orders above `kc` the ratios by column count. `--from` prints the summary
of saved times, with the least time of each case over the files and the
table of the current source. The files of one replay must share the host,
the Julia version, the source, the type, the profile and the algorithms
of their headers; the output keeps that source and adds `table_source`,
the source of the deciding table. A file must hold every case once and the
same cases for both flags of `op(A)`, so a table with repeated rows or one
cut short is rejected.
[Xeon W-2145 record](results/2026-12-04_xeon_trsm_left/README.md).

### Explicit Fast choices and triangular preparation

`bench/fast_selections.jl [seconds] [blocks] [order_seed]` compares portable
Fast with explicit `gemv_batch_rows` and `gemm_dots_max` choices. It retains
neighboring shapes where the portable choice gains, uses balanced adjacent
AB/BA blocks, and checks numerical results, zero allocations and source identity.
Run it twice with different order seeds, for example 721 and 722.

`bench/symv_focus.jl rows Float32 0.01` compares the current no-workspace
SYMV/HEMV row driver with the scalar-store/scalar-remainder baseline and
benchmark alternatives. Replace Float32 with another BLAS type. Every variant
must match the baseline bytes before numerical and allocation validation.

Include `bench/profile_preparation.jl` to prepare caller-owned triangular
choices outside timed work. `prepare_trsm!(...; register_file=:neon)` obtains
the named profile, allocates its workspace and warms the exact arrays and
flags. `prepare_trmm!(...; policy=Fast(trmm_pack_columns=32))` does the same
for the explicit TRMM policy. Both restore the output after warming and
return `(alg, ws)`; use separate preparation for each concurrent caller.
The measured benefits depend on type, flags and layout. No helper detects
the machine. Run `bench/profile_preparation.jl Float64 neon output.toml`
for fresh-process setup and first/second-call compilation records.

### Paired time ratios

Run `julia -t1 --project=bench bench/paired_fast.jl 701 0.01`, then repeat
in a fresh process with seed `702`. This bounded confirmation grid uses
30 blocks per case, each containing adjacent baseline and Fast measurements.
Every case has 15 AB and 15 BA blocks in seeded shuffled order; case order
is shuffled within each block. Validation and compilation precede full
calibration. Every timed call restores its inputs outside the timer. The study does not change kernel selection.

Export clean-source records with Python 3.11 or later:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 bench/export_studies.py COMMIT OUTPUT_DIR PREFIX
```

The exporter scans the top level of `doc/measurements/` for the supported
study filenames and the requested commit prefix. It writes JSON for the
matching completed runs, including calibration flags. Timing rows and paired
comparisons each produce a compressed CSV, with a header even when the table
is empty. Reusing a prefix replaces both tables and the run list. For each
case the exporter pairs observations by pass or block and computes
`exp(mean(log(Fast_time / baseline_time)))`. Its two-sided 95% interval is
the exponentiated Student-t interval for that mean log ratio, using 2 or 29
degrees of freedom. [NIST describes the paired-mean interval](https://www.itl.nist.gov/div898/handbook/prc/section3/prc312.htm).
An upper limit below 1 supports a speedup; a lower limit above 1 supports a
slowdown; crossing 1 is inconclusive. Report absolute times and the size of
the gain as well. These intervals estimate the geometric mean ratio, not a
ratio of arithmetic mean times or a range for individual calls.

Three shuffled passes are exploratory: the alternatives are not adjacent,
the sample is small, and thousands of cases are compared without a multiple
comparison correction. The 30-block medians provide stronger within-session
evidence for selected cases. The unit of replication is the block, not each
Chairmarks sample. Inspect the AB/BA and first/second-half ratios, and repeat
in another process. The interval assumes independent, approximately normal
log ratios; it does not cover serial dependence, systematic interference,
other machines, or all possible inputs. Selecting cases from an earlier
screen does not make the intervals simultaneous guarantees for that screen.

Both minimum and median timing summaries are exported. Zero times and
intervals below the harness latency floor are marked unresolved; the floor
applies to the whole timed batch before division by its call count. Intervals
within ten times that floor are flagged for clock-resolution sensitivity.
Constant observed ratios are marked as having unresolved spread rather than
claimed to have zero uncertainty. Use the median-based paired results for
confirmation; minimum-based results retain comparability with older screens.

### Same-bits changes

A change that keeps the bits of every call is judged by time alone, between
two package images. The addresses at which an image places the kernels
move the time of a call with the same instructions, so two images of one
source differ, and a comparison case by case mistakes placement for the
change. On the Xeon W-2145, two builds of one source that differ only in
padding code at the head of the module differ by more than 3% and 2 ns in
5 to 10% of the 1,974 cases of the grid below in each direction, by up to
26% in one case, by up to 11% in the median of the orders of one kernel,
type and flags, and by up to 4.5% in the geometric mean of all cases of one
kernel and type ([measurements](results/2026-11-20_placement.md)).

`bench/placement.jl` measures and judges such a change:

- **Grid.** `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`,
  `syr2k!`, `her2k!`, `trmm!` and `trsm!` with every flag, for the four BLAS
  types at orders 2 to 128 in powers of two, with the default algorithm and
  a workspace: 1,974 cases.
- **Process.** The operands lie at fixed offsets in one allocation that
  starts at a multiple of 2 MiB and asks for huge pages, so that their
  alignment, their distances modulo 4 KiB and their sets of the second-level
  cache are the same in every process; `setarch -R` gives the code the same
  addresses in every process; the entry point is called out of line, so that
  it is the code of the image; the process is pinned, with the governor
  `performance` and turbo off. Without the fixed operands and addresses, two
  processes of one image differ by more than 3% in 14 to 25% of the cases;
  with them, in about 2%. Each case keeps the smallest of nine samples of
  about 3 ms in each of two passes in opposite order.
- **Builds.** Each tree is built `K` times, at least twice: the tree and
  clones with padding of different lengths (`placement.jl pad TREE K`), each
  in a depot of its own, and each build is timed in two processes. A build
  takes about 11 minutes and 26 GB, a timing run about 4 minutes.
- **Times.** The time of a case for a build is the smallest over its
  processes; for a tree, the geometric mean over its builds.
- **Rule.** `placement.jl compare` accepts the change unless a ratio of the
  time of the new tree to that of the old one exceeds the limit of the
  number of builds per tree (`LIMITS`):

  | Builds per tree | Family: geometric mean over a kernel and type | Group: median over the orders of a kernel, type and flags | Case, if also more than 2 ns |
  | --- | --- | --- | --- |
  | 2 | 1.05 | 1.09 | 1.24 |
  | 3 | 1.04 | 1.07 | 1.16 |
  | 4 | 1.03 | 1.07 | 1.12 |

The limits are the largest ratios between two sets of builds of one source
(`placement.jl null`, eight builds), rounded up, so the rule did not reject
placement alone in the measured splits. They are its resolution: a slowdown
within them is not distinguished from placement by this comparison, and a
change that needs a finer answer for one kernel takes more builds or the
adjacent measurements of "Paired time ratios" on that kernel. A rejection
names the families, groups and cases; a case that only one build of the new
tree shows is placement. The limits belong to this CPU and grid.

### Calls without an algorithm

The `innerblas-plain` backend omits the algorithm argument. It also omits
the workspace for kernels that support that form. Compositions with a
required workspace receive the buffer prepared for the case. The
`innerblas-fast` backend passes `Fast()` explicitly and supplies the case
workspace where the kernel accepts it. An eligible GEMM of either backend
on x86-64 can use the tile selected by the process (`PLAIN_WIDE_TILE`).
Both backends resolve that choice for each measured BLAS element type
before calibration, with a call without a workspace, and record it.

`bench/plain_calls.jl` measures what the suites do not: the first call of a
process for each element type, with scalars of the element type and with
integer scalars (`first`, `first-int`, each in a new process); warm calls
against `Fast()` and the default algorithm with a workspace (`warm`); the
bytes that calls of growing and shrinking orders allocate in a new task
(`growth`); the time of a call with 1 to 16 tasks calling at once, which
warm their own task workspace before starting each round together, then call
until all have finished
(`callers`, with `-t N`); the ratio of the tiles on the timed product with
each tile measured first, and the choice (`order`, in several processes);
the wide against the default tile for 532 shapes, flags and layouts
other than the timed product (`shapes`); and both tiles for every
combination of 13 values of each dimension from 1 to 200 and of the flags,
with the choice of the rule (`grid`, about 20 minutes per element type).

On the Xeon W-2145 ([measurements](results/2026-11-21_plain_calls.md)) the
first call takes 0.3 to 2.2 ms, and 7 to 11 ms with integer scalars, whose
entry point the process compiles; the choice is the wide tile in every
process, at ratios of 0.48 to 0.64 against the limit of 0.9, which the
order of the measurement moves by at most 0.04; a warm call takes 0.80 to
1.01 of the time of the default tile with a workspace, which `Fast()` ran
in that record, for output columns of at most 64 bytes, which keep the
default tile, and 0.37 to 0.77 with the wide
tile; a task allocates only when a product needs more than its
workspace holds. The eight-caller results in that report used the earlier
caller setup. The current runner warms each newly created caller before
the barrier. The post-refit tile rule had a geometric-mean time ratio of
1.010 against the faster tile across 35,152 Xeon cases, with 587 ratios
above 1.15. The ComplexF32 case with both operands transposed applies the
inner-dimension cutoff of eight to the recorded tile times.
[Shape measurements](results/2026-11-22_plain_shapes.md)

The separate profile experiment can be run with
`julia --project=. bench/plain_kernels.jl Float64 32,128,512`. It compares
explicit wide-product and default Fast profiles, including rectangular LU
and QR and both triangles of the inverses. Factorization, inverse and
triangular-operation timings include restoring the overwritten input. The
accumulating product cases reuse their output buffers across calls.

### Audit follow-up measurements

`audit_followup.jl` uses public entries, restored outputs, numerical and
allocation validation, full calibration, and 30 adjacent balanced AB/BA blocks.
It accepts `routes`, `batch`, `symv`, or `trsm`, a BLAS type, input and order seeds,
and a per-block timing budget. For `routes`, an optional final integer sets
the candidate `gemm_dots_max` (zero by default, to isolate the dot route).
Cache discovery must succeed before the run.
The routes grid checks dense, padded and stepped inner operands; SYMV/HEMV
separates beta, workspace and vector stride; TRSM compares explicit portable
and NEON profiles over flags, RHS widths and matrix strides. For example:

```sh
julia +1.13 --startup-file=no --compiled-modules=existing -t1 --project=bench bench/audit_followup.jl routes Float64 811 821 0.003
julia +1.13 --startup-file=no --compiled-modules=existing -t1 --project=bench bench/audit_followup.jl symv ComplexF32 812 822 0.003
julia +1.13 --startup-file=no --compiled-modules=existing -t1 --project=bench bench/audit_followup.jl trsm Float64 813 823 0.003
julia +1.13 --startup-file=no --compiled-modules=existing --project=bench bench/compare.jl symv_focus --eltypes=Float32,ComplexF32 --callers=1 --seconds=0.01 --passes=2
```

The separate-process `symv_focus` suite compares the public default with
workspace against library backends. It does not measure Fast. Use the paired
study for Fast comparisons; do not divide ratios from distinct timing protocols.
On x86 add `--backends=innerblas,openblas,mkl` to the library comparison and
repeat the paired studies with the same grids. Report calibration flags and
held-out regressions with every selection decision.

`prepare_trsm!(...; register_file, resolve_unpacked=true)` in
`profile_preparation.jl` can retain the exact unpacked algorithm for right
solves whose flags and layout select it. This avoids reserving unused packed
scratch. The preparation is specific to the supplied dimensions, types,
flags, layout and address alignment; prepare again when those change. Packed choices and left
solves retain the full profile and its conservative workspace query.

`calibration_stability.jl` runs back-to-back full calibrations with reused
buffers at every caller count up to `Threads.nthreads()`. Its record retains
all spectra and the same drift gate as the throughput studies.
`trsm_phase_profile.jl TYPE output.txt` samples right solves independently of
those studies. Its inclusive stack counts overlap; they are qualitative
attribution, not additive packing, update and solve durations.

`ad_matrix_budget.jl trsm|sycong forward|reverse TYPE [order] [columns]`
runs complete Enzyme calls in an environment containing the test dependencies.
Run each case in a fresh process. It checks directional derivatives or adjoint
identities for all four BLAS types. The reference solve and products use at
least double precision. The record gives the reference type and numerical
tolerance alongside first-use and warm latency, allocations and peak RSS.
The probe also compares copied and read-only dense cotangent inner products. The symmetric
congruence forward probe also validates caller-owned shared intermediates,
including triangle expansion on each call and separate setup storage. The retained
inferred-code groups are not a decomposition of native package-image bytes.
These probes measure compilation and allocations, not calibrated throughput.

### 2.8 Optional setup APIs

`bench/simplification_study.jl triangle Float64 0.03` compares ordinary packed
TRSM, Fast TRSM and a persistent `PackedTriangle` over 1, 2, 4, 8 and 16
solves, on both sides and with normal and transposed operands. The persistent
variant includes packing once inside every timed sample. All variants receive
caller-owned buffers; allocating those buffers is outside the interval, and
persistent and scratch byte counts are recorded. Inputs are identical across
variants and restored before each sample. Shared fixtures bound setup memory.

`bench/simplification_study.jl row_shapes ComplexF32 0.03` compares the portable
profile and that of `--profile` (by default the host's register file) with two
measured profiles: micro-panel row selection and
weighted complete-product row selection. Training shapes and weights, selected
algorithms and setup times are retained. Timed shapes are held out. The public
measurement can choose a different register tile on each run, so differences
must be interpreted with the recorded algorithms, not attributed to row blocks
alone. Neither study changes portable defaults.

Both commands accept any of the four BLAS element types and use three shuffled
passes, numerical and allocation checks, and full calibration before and after
timing. Runs outside the drift gate are retained as disturbed evidence.

For a serial overnight M1 run, use Python 3.11 or newer and an absolute Julia
executable with `caffeinate -is python3 dev/run_m1_audit.py --julia /path/to/julia`.
The runner precompiles, validates the affected kernels and rules, runs the
optional setup studies, paired Fast probes and Level 1–3 library comparisons
with one and two callers, then validates the extended sweeps. It saves command
lines, exit status, durations, logs and record qualification in
`doc/measurements/m1-simplification/status.json`. `--list` prints the commands;
`--resume` skips successful commands when the source, command and recorded
environment match and every retained TOML file matches its saved SHA-256 digest.
A failed check, timeout or source change stops the queue. A completed process
is distinct from qualified performance evidence: disturbed records remain
listed with `qualified = false`. The runner neither commits nor pushes. It
holds the M1 job list only; its job loop is that of `dev/run_queue.py`, and
it assumes installed environments, as it runs offline.

## 3. Rented machines

Use a different CPU to test whether the tuning tables transfer, compare
with vendor libraries and verify reproducible results. For throughput
measurements, choose a dedicated bare-metal host. Shared cores and hidden
cache topology can make virtual-machine timings hard to interpret. The
[measurement plan](../doc/implementation_plan.md#measurements-by-machine)
groups the experiments by CPU.

### 3.1 Before renting

1. Choose a clean source commit and record its full hash. The queue records
   HEAD and a fingerprint of local changes and stops if the tree changes.
2. Generate the full Xeon and M1 digests with `--with-source` on that revision.
   Save the files together in a baseline directory outside the measured tree.
3. Transfer the source and baselines to the rented host. Check out the measured
   revision and pass the baseline directory to the queue. It verifies the full
   source identity, case set and results against every matching file.
   [Digest generation and comparison](../dev/digests/README.md)

### 3.2 Provisioning

On Ubuntu 24.04, set `revision` to the full public commit ID chosen above.

```sh
sudo apt-get install -y git binutils numactl python3 linux-tools-common linux-tools-$(uname -r)
curl -fsSL https://install.julialang.org | sh -s -- -y
juliaup add 1.13.2 && juliaup default 1.13.2
git clone https://github.com/KaiKLange/InnerBLAS.jl.git
cd InnerBLAS.jl
git switch --detach "$revision"
```

`binutils` provides `nm`, without which records cannot state the partitions
of the package image. On Arm, download ArmPL from Arm and
`export ARMPL_LIB=/opt/arm/<armpl>/lib/libarmpl_ilp64.so`. Set the clocks and
pages as section 1.2 states for the vendor: governor `performance`, boost off
where the kernel exposes it, transparent huge pages `always`. Pick two cores
of one CCD or NUMA node for the timed jobs, for example CPUs 2 and 3 of node
0 (`lscpu -e` lists them), away from CPU 0, which serves interrupts.

### 3.3 The queue

```sh
tmux new -s queue
python3 dev/run_queue.py --julia "$(which julia)" --machine-label zen4-c7a \
    --digest-reference-dir /path/to/baselines \
    --backends innerblas,innerblas-fast,innerblas-tuned,openblas,mkl,aocl \
    --workers 8 --cpus 2,3 --numa-node 0
```

On Arm, `--backends innerblas,innerblas-fast,innerblas-tuned,openblas,armpl`.
`--list` prints the jobs; `--phases` selects some of the phases; `--resume`
continues an interrupted queue on the same source tree. A passed job is
skipped when its command, settings and recorded environment match and every
retained record matches its saved SHA-256 digest. Resume also requires the
same host, CPU, Julia executable and version, and dependency manifests.
Record paths in the status file are relative to the queue directory. The
queue copies external tuning records into its bundle. A comparison must
retain one record per backend, caller count and pass. The environment includes
thread counts, library selection, the Julia depot and test workers. The
digest phase also compares its retained file with the current baselines.
A changed or missing local digest runs again. `status.json` holds
`complete = false` from the start of a resumed run until its last job has
finished. Each attempt of a job writes its own log (`<name>.log`, then
`<name>.attempt<k>.log`). The output directory,
`doc/measurements/queue-<label>/`, holds `status.json` (each job's command,
exit status, duration, log and retained records with their qualification),
one log per job, the records and the digests.

The preflight runs on every start and is saved as `preflight-<time>.json`:
the sysfs cache metadata of CPU 0 (with `lscpu -C` as the fallback), the
frequency driver, governor, energy preference, boost, `intel_pstate`
and `amd_pstate` state, transparent huge pages, SMT control, `lscpu`,
`lscpu -C`, `numactl -H`, the memory and the tools `nm`, `taskset` and
`numactl`. Missing cache metadata, a missing `nm` or a missing `taskset`
stops the queue before any job (`--allow-preflight-problems` overrides it).

| phase | jobs | network |
|---|---|---|
| `setup` | instantiate the root and bench environments with their manifests printed, precompile the bench environment with one image partition, install the test dependencies by running the item `test metadata` (its log records the resolved test environment) | yes |
| `correctness` | the default suite with `--workers=N` and forced bounds checks; the codegen checks with automatic bounds checks, whose failures are data (`failed_allowed`) | no |
| `digests` | `dev/hash_outputs.jl` into `digests/<commit>_<cpu>.tsv`, compared by case name with the matching baselines in `--digest-reference-dir` (default `dev/digests/`); missing baselines, invalid files, missing or extra cases and changed results stop the queue | no |
| `calibrate` | `bench/calibrate.jl --callers=1,2` | no |
| `compare` | `bench/compare.jl` on `level1_focus`, `level2_focus`, `level3_focus`, `factorization`, `compositions` and `factorization_extended` with the four BLAS types, the backends, one and two callers and two passes | no |
| `tuning` | `measure_gemm_profile` of each BLAS type, `tune_gemm.jl --quick`, `trsm_profiles.jl`, `level1_study.jl`, `level2_study.jl`, `fast_changes.jl`, `sweep_defaults.jl run` and `budget.jl` | no |

Every job runs with `JULIA_IMAGE_THREADS=1`, one BLAS and OpenMP thread, and,
after the setup, `JULIA_PKG_OFFLINE=true`. Timed jobs (calibration,
comparisons and studies) run with `--compiled-modules=existing`. The runner uses `taskset` when
`--cpus` is supplied and `numactl` when `--numa-node` is supplied. A timed
job fails the image check if a retained calibration, calibrated performance
or tuning record reports a partition count other than one or omits the count. A failed setup, correctness or digest job stops the queue; a
failed measurement does not. The study scripts take the profile of the host's
register file (`--register-file` overrides it). For the branch-alignment
decision on x86, run the alignment studies again in a second checkout with
`JULIA_LLVM_ARGS=-x86-branches-within-32B-boundaries` and its own
`JULIA_DEPOT_PATH` (section 1.2).

Durations measured on the Xeon W-2145 at 4c7bbc7, which scale with the core:
the package image with one partition 10 min 12 s (395.8 MB), the
bounds-checked test image about as long again, the digests about 30 minutes,
the comparisons with three backends, four types, one caller and two passes
about 32 min (`level1_focus`), 33 min (`level2_focus`) and 75 min
(`level3_focus`), each further backend about a third more. On the M1 the 19
jobs of `dev/run_m1_audit.py` took 5.1 h. Plan for about 2.5 h of setup,
correctness and digests, 5–8 h of comparisons and 4–6 h of studies per
machine.

### 3.4 Retrieval

```sh
tar czf queue_<label>_<date>.tgz doc/measurements/queue-<label>
scp <host>:InnerBLAS.jl/queue_<label>_<date>.tgz .
```

Do not commit or push from the rented host. At home, read `status.json` for
job exits and retained record paths. Check numerical failures, allocations,
calibration and case coverage in the records themselves. A timing record must
be complete and undisturbed, with at least one row. Every row must pass its
numerical and allocation checks, and the header must report no failures or
source change. The report checks each
comparison pair separately, so a passing case can still contribute a ratio
when another case fails. Compilation uses the budget result. Standalone
calibration uses the snapshot’s completeness flag. Use `julia --project=bench bench/report.jl
<records>` for the tables and ratios, `bench/sweep_defaults.jl summarize` for
the default choice across machines, and copy the digests of the host into
`dev/digests/` when they agree.
