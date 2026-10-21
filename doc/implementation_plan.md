# Implementation and measurement guide

This guide describes the current API, its numerical contracts, the measurement
harness, and the open work. Section 3 describes the implemented kernels;
section 4 lists the open work; section 5 states the rules for changing a
kernel. Performance targets are acceptance criteria, not claims that every
kernel meets them.

The package implements the operations listed below, with optimized paths for
four BLAS types and generic reference paths. Accepted numerical limits include
algorithm-dependent norm saturation bounds, first-NaN IAMAX selection, and
storage rounding in mixed-precision triangular solves. Complex triangular
division can overflow internally for extreme divisors. A statement about speed
needs a measurement of the current source with the harness of section 1;
records describe the revision they measured and are not kept in the
repository. The structural limits of the defaults are the portable register
tile of large GEMM, SYRK and TRSM products, the generic matrix layouts, the
NEON edge masks, and the scalar panels of the factorizations.

## Conventions and scope

Use **kernel** for the numerical operation, **driver** for the loops that
select and visit blocks, **microkernel** for the computation of a register tile,
and **profile** for an explicit collection of algorithm parameters. A **lane**
is one element of a SIMD vector. `W` counts elements; for a complex tile,
each real or imaginary component vector has `W` lanes. `R` is the number of
vectors of rows, `NR` the number of columns, `KU` the inner-loop unroll count,
and `KB` the row-load block size. Cache block sizes are `mc`, `kc`, and `nc`.
The row-load block `KB` changes data access; the inner block `kc` changes the
association of GEMM and rank-k updates.

`op(A)` denotes the stored matrix, its transpose, or its conjugate transpose,
selected by `'N'`, `'T'`, or `'C'`. Dimensions refer to `op(A)` unless stated
otherwise. Use bytes for storage, elements for dimensions, seconds per call
for latency, and a stated ratio of times for comparisons. A ratio below one
means that the numerator takes less time. KiB and MiB mean powers of two.

The public operations are:

| Family | Operations | Default for matching BLAS element types |
| --- | --- | --- |
| Vector movement and updates | `copy!`, `swap!`, `fill!`, `scal!`, `axpy!`, `axpby!`, `rot!` | `Vectorized`; `Streaming` for `copy!` and `fill!` |
| Vector reductions | `dot`, `dotc`, `dotu`, `asum`, `iamax`, `nrm2`, `sumsq`, `axpy_dot!` | `Vectorized` |
| Scalar rotation | `rotg` | `Reference` |
| Matrix–vector operations | `gemv!`, `symv!`, `hemv!`, `ger!`, `geru!`, `gerc!`, `syr!`, `her!`, `syr2!`, `her2!`, `trsv!`, `trmv!` | `Vectorized` |
| Matrix products | `gemm!`, `gemmt!`, `symm!`, `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!` | `BySize` |
| Triangular matrix solve | `trsm!` | `Sided` containing two `BySize` algorithms |
| Triangular matrix product | `trmm!` | `Vectorized`, that of `trmv!` |
| Factorizations | `potrf!`, `getrf!`, `geqrf!` | `Blocked` composing the defaults of `herk!` or `gemm!` and `trsm!`; `Unblocked` composing the reference `nrm2` and `gemv!` and the default `gerc!` |
| Inverses and solves | `trtri!`, `potri!`, `potrs!`, `getrs!` | `Blocked` composing the defaults of `gemm!`, `trsm!` and `trmm!`; the default `Sided` of `trsm!` for the solves |
| Batches | `nrm2_batch!`, `gemv_batch!`, `ger_batch!`, `gerc_batch!`, `trsv_batch!` | the default of the kernel of one problem |
| Triple products | `sycong!`, `hecong!`, `sy2cong!`, `he2cong!`, `pocong!`, `gemm3!`, `gemmw!`, `syrkw!`, `herkw!`, `sygst!`, `hegst!` | `BySize`, that of `gemm!`, for the composed kernels |
| Pullbacks | `gemm_pullback_a!`, `gemm_pullback_b!`, `trsm_pullback!`, `trmm_pullback!`, `symm_pullback_a!`, `symm_pullback_b!`, `hemm_pullback_a!`, `hemm_pullback_b!`, `syrk_pullback!`, `herk_pullback!`, `potrf_pullback!`, `potrs_pullback!`, `getrf_pullback!`, `getrs_pullback!`, `trtri_pullback!`, `potri_pullback!`, `geqrf_pullback!` | that of `gemm!`; `Unblocked`, that of `geqrf!`, for `geqrf_pullback!`, which also takes `Blocked` |

The BLAS element types are `Float32`, `Float64`, `ComplexF32`, and
`ComplexF64`. Other supported types and mixed element types use the generic
reference implementations by default. Public names are qualified, as in
`InnerBLAS.gemm!`, to avoid clashes with Base and LinearAlgebra.

## Rules

1. Kernels run on the calling thread, allocate nothing beyond element
   arithmetic, and read no mutable process state. Scratch memory belongs to
   the caller. The `Tuned()` convenience layer resolves process state before
   entering a kernel; allocation-sensitive callers pass its resolved algorithm.
2. Each operation has a plain-loop reference in `src/reference/`. Explicit
   real operations fix complex arithmetic, fusion, and summation order.
3. Parameters that affect arithmetic are explicit inputs. Defaults are the
   same on every machine. Reproducibility assumes the same inputs, algorithm
   parameters, and floating-point environment; arithmetic NaN signs and
   payloads are unspecified.
4. Performance claims require reproducible inputs, source and environment
   metadata, accuracy checks, and stable calibration. Measurements from a
   different source revision describe that revision, not the current tree.
5. Benchmark outside `Pkg.test`, without forced bounds checks. Run correctness
   tests with `--check-bounds=yes`. Measure before optimizing and record
   compilation costs as well as steady-state time.

## 1. Measurement harness

### 1.1 Layout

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
| `bench/sweep_defaults.jl` | Measure and compare level 1 `Vectorized` candidates |
| `bench/suites/` | `level1`, `level2`, `gemm`, `syrk`, `symm`, `triangular`, `factorization`, and `composed` case grids |
| `dev/asm.jl` | LLVM and native-code inspection |
| `dev/hash_outputs.jl` | Hashes of the output bits of every public kernel over a fixed grid |
| `doc/measurements/` | Default output directory of records; ignored by git |

Each command's header lists its options. `bench/tune_gemm.jl` is a reserved
command that raises an explicit error; the proposed cache-block sweep is in
section 4. Measurement-specific scripts are separate from the general harness.

From the repository root, for example:

```sh
julia --startup-file=no --project=bench -e 'using Pkg; Pkg.instantiate()'
julia --startup-file=no --project=bench bench/compare.jl level1 --quick --callers=1 --out=/tmp/innerblas-records
julia --startup-file=no --project=bench bench/report.jl /tmp/innerblas-records
```

A quick run checks harness operation. It does not establish sustained performance.

### 1.2 Machine calibration

Calibration runs before and after a suite on reused buffers. It measures:

- real and split-complex FMA throughput over independent accumulator chains;
- load throughput from L1 relative to the measured FMA rate;
- bandwidth over working-set sizes for read, copy, update, scale, and fill
  access patterns, with one or several callers;
- dependent pointer-chase latency over working-set sizes;
- empty-call latency, which sets the latency-bound classification threshold.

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
memory. A missing or nonfinite comparison also marks the run as disturbed.
Earlier cache levels are excluded; L2 is included when it is the last level.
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
Linux SMT control and OS release. CPU counts do not establish affinity or a
container's CPU quota. No hostname is collected. A record without these fields
does not identify the machine; treat its missing values as `unknown`.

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

`machine_settings` records the resulting turbo, uncore and huge-page state.
Record core placement, clock controls, page settings and competing
activity separately where these observations do not describe it. On heterogeneous
machines, calibration can detect a throughput change but cannot prove which
core executed each call. Do not infer a machine's constants from its name.

Calibrate the access pattern and caller count of the workload. Shared-cache
capacity and memory bandwidth available to one caller can fall as other
callers become active. Split long measurements into batches if calibration
cannot remain stable.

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
references and the deterministic bounds of section 3.1. GEMM checks up to 24
rows and 24 columns spaced across the output; this samples entries and is not
an exhaustive large-matrix correctness test. Depth flags are `ok`, `loose`
(`D u > 0.1`), `inconclusive` (`D u >= 1`), or `diagnostic` when a backend's
bound is not justified. The probabilistic estimate is diagnostic only.
Nonfinite errors fail even when a bound is inconclusive or diagnostic. Rank-k
checks inspect the entire untouched triangle for exact preservation and require
an exactly real HERK diagonal, independently of numerical sampling.

Cold-cache operand rings and random-projection checks are proposed, not part
of the current timing protocol. They need separate cache-state and accuracy
validation before their results can support claims.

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

Generated measurements are excluded from the source fingerprint. A dirty-tree
record is useful for exploration but needs its exact source preserved before
it supports a reproducible claim. Raw records are evidence tied to their
recorded source, so they are not kept with the source: a change to a kernel
makes its records stale, and a statement about the current code needs a
current record. Reports must not present their observations as guarantees
about another revision or machine.

Package-image partitioning can affect generated code and instruction placement.
Use a consistent `JULIA_IMAGE_THREADS` setting for comparisons and verify the
recorded count of the loaded image. A value of one is the standard comparison
setting; `bench/run.jl` warns when the loaded image has another count. The
report rejects comparisons with incompatible partition counts.

### 1.6 Code inspection

`dev/asm.jl <kernel> <eltype>` writes LLVM and native listings to `dev/asm/`
and summarizes vector arithmetic, loads, stores, stack accesses, and scalar
instructions in inner loops. The summary is heuristic; inspect the complete
listing to distinguish spills from deliberate memory access. Check the actual
compiled target, which may be narrower than the host's instruction set.
`all` for the kernel or the element type lists every public kernel, the
internal functions of `INTERNAL_KERNELS` (drivers, packers, tile forms) or
every BLAS element type. `--outdir=DIR` selects the directory, and
`--normalize` removes the serial numbers and addresses that differ between
sessions, so that `diff -r` of two directories compares the code of two
checkouts. The script inspects the running session, not the package image.
`julia --project=bench dev/hash_outputs.jl out.tsv` hashes the output bits of
every public kernel over a fixed grid of element types, algorithms, flags,
layouts, scalar kinds, sizes and exceptional inputs, with every NaN mapped to
one value; `diff` of the outputs of two checkouts names each case whose bits
differ. Section 5 states how a change uses both tools.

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
and four threads, split on six independent runners, because one process
keeps the code it compiles for every item it runs, the products and the
structured kernels together exceed the memory of one runner, and a job
has 90 minutes: the matrix products (the items of `gemm`, `syrk`, `herk`
and the profiles), the structured products, factorizations, inverses and
solves (the items of `symm`, `trmm`, `trsm`, the factorizations, `trtri`,
`potri`, `potrs` and `getrs`), the compositions (the pullbacks, the
congruences and the reductions), the Enzyme rules in two groups, those of the Cholesky and LU
factorizations and of the triple products and the others (the items named
`Enzyme rules`, which compile the rules and the differentiated test
functions), and the remaining tests;
documentation-only changes skip it. Weekly and manual runs cover the minimum Julia 1.13.0
with one and four threads and the current release with one thread. Each
configuration uses the same complementary groups, so every default test item runs once.
Native-code quality items are excluded and run explicitly as described in section 1.6.
Every run also starts a one-thread job on a generic x86 target with
`--check-bounds=auto`; it runs the `arithmetic:`, `precompiled kernels` and
`Aqua` items, which cover scalar fusion without hardware FMA, package-image
reuse and the package checks without forced bounds checks. A weekly and
manual job runs the items whose names mention allocation with
`--check-bounds=auto` and four threads, against the package image that users
load. The test runner prints the duration and the peak resident memory of the
test process, which includes compiling the test code and kernel
specializations outside the package image.

The weekly/manual harness job runs `level1`, `level2`, `gemm`, `syrk`, and `composed` with
`--quick`, InnerBLAS and OpenBLAS, and one and two callers. It runs the standalone
calibration command with two callers, measures the specialization budget and
prints reports. Unit tests cover timing policies, summaries, case records,
failure records and small calibration sweeps. Jobs have a 90-minute limit.
CI does not measure performance targets
or run AArch64 jobs; AArch64 correctness and generated code need local checks.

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

Composed cases divide row chunks across persistent callers and combine partial
results in fixed chunk order. Workers start once outside the timed rounds;
phase barriers and the reductions are inside them. `--rounds` controls the
sample count (three with `--quick`), including the one-caller comparison.
Records use `policy = "composed-rounds"`, so they are not pooled with timings
that include task creation per call. The allocation flag checks the one-caller
workload and excludes worker orchestration; `allocation_scope` records this
limit. Accuracy checks inspect the workers' final outputs directly. Callers
may share read-only inputs. Restrict comparisons
to caller counts supported by the intended core class and record scheduling
controls and calibration.

## 2. Comparison with other libraries

### 2.1 Backends

The general harness implements `innerblas`, `openblas`, and `mkl` (x86 only)
in `bench/backends.jl`. Library backends run with one BLAS thread. Reference
kernels provide higher-precision correctness results, not a separate selectable
backend. Accelerate, BLIS, Octavian, and StaticArrays adapters are proposed;
measurement-specific scripts do not imply general harness support.

### 2.2 Process isolation

`bench/compare.jl` runs one process at a time per backend and caller count.
Its default two passes reverse backend order. Processes set library thread
controls before loading the library; a failed process does not prevent other
backends from running. Records share a comparison identifier and state pass
and position. Backend adapters report and validate their configuration.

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
  and HER2 on squares with both triangles. TRSV and TRMV have no suite.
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
- `symm`: SYMM for every type and HEMM for the complex ones, both sides and
  both triangles, on squares from 1 to 64 and multiples of 32 through 1024
  and 2048, with `α = 1, β = 0.5`; orders 7 and 96 also cover `β = 0` and,
  for complex SYMM, nonreal scalars.
- `triangular`: TRMM on squares of the same orders with both sides, both
  triangles, every transpose flag and both diagonals.
- `factorization`: POTRF with both triangles on Hermitian positive definite
  matrices `B B^H / n + I`, and GETRF and GEQRF on normal matrices, on the
  same orders. The InnerBLAS backend passes the blocked GEQRF with the
  vectorized panel and records it.
- `composed`: `h = V'*x`, `y = x - V*h`, followed by `dot(y,y)` and `nrm2(y)`.
  Matrix sizes use `n` in {1024, 16384}, `k` in {4, 16}, and row chunks in
  {64, 256}. Chunk norms combine through another `nrm2`, and partial sums
  combine in chunk order.

Each suite has a smaller `--quick` grid; product scalar variants keep orders
7 and 96. Test grids additionally cover all remainders and degenerate sizes.

### 2.5 Report

`bench/report.jl` groups compatible records by comparison, operation, element
type, and caller count. It prints time or throughput by performance class,
roofline fractions, calibration, accuracy flags, and geometric-mean time ratios.
Failed checks, allocations, unjustified or undefined bounds, disturbed records
and different timing protocols exclude pairs from performance summaries. The report counts exclusions and flags pass drift.
Do not average ratios across incompatible sources, machines, or input seeds.

## 3. Kernel design and test requirements

### 3.0 Scope

All operations listed in the scope table have reference implementations and
numerical tests. SIMD implementations cover the four BLAS element types,
except scalar `rotg`; the factorizations compose the vectorized kernels around
scalar panels. Section 4 lists the open work. Numerical guarantees follow the
arithmetic; performance criteria require measurements on the relevant machine
and workload.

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

For an element type that `LinearAlgebra.BLAS` does not support, the test
against the library takes a substitute. Float16 and ComplexF16 compare with
the library on Float32 or Float64 copies of the operands, with the bound
`storage_bound` of the test utilities, which composes `γ(D)` of the compute
type with the storage roundings of the output type. Integer types compare
exactly with a reference in `Int128` for integers of at most 32 bits and in
`BigInt` for wider ones (`reference_type`). Dual numbers compare by value with
the library on the values and by tangent with the library's result for
`dA*B + A*dB`, in the same bound as the values. The output that a kernel must
not read is filled with `poison_value(T)`: NaN in every component of a
floating-point type, and in the value and every partial of a dual number, and
`typemin` of an integer type. `bits_equal` compares numbers component by
component (`components`), so the sign of a zero and the bits of a NaN count
in every component, including the partials of a dual number. The comparison
with the reference kernel is the same for every element type.

Use explicit local seeds for randomized regression cases. The main, tile, packed and BySize
GEMM, main and view GEMV, GER, rank-k and main triangular suites use
`StableRNG` and explicit component samplers; complex normal inputs
are built from alternating real-component draws. This fixes input generation
independently of Julia's complex sampler. Matrix stride, workspace and
concurrency tests, profile-edge sweeps and randomized Tuned checks use the
same convention. Scalar, Float16 arithmetic, SIMD, vectorized and tuning tests also use stable seeds,
with explicit real components for complex samples. Review regression inputs are
pinned, and structural layout, wrapper and argument-error fixtures are deterministic. Harness fixtures also use StableRNG and explicit real components.
A local seed alone is not a cross-version stability claim; the RNG and component
sampling convention are part of the fixture.

#### Products and reductions

For a product with inner dimension `k`, the elementwise check is

    |Ĉ - C| <= K γ(D) S + μ η,
    S = |α| |op(A)| |op(B)| + |β| |C₀|,
    γ(D) = D u / (1 - D u),   u = eps(real(T)) / 2,   η = nextfloat(zero(real(T))).

The depth `D`, factor `K` and underflow allowance `μ` follow the actual
operations, as derived in `doc/theory/chapters/error_analysis.tex`.

- Compute `C` and `S` in higher precision: Float64 for Float32 data, and
  BigFloat for Float64 data. Float64 reference calls use the default algorithm;
  BigFloat calls use the plain-loop reference of rule 2 on converted operands. The reference error must be negligible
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
  with `k = 2`, each output being a sum of two products; `trsv!` and `trsm!` use residual bounds (section 3.12). For Float32 the library bound becomes loose near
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

The underflow weights of `axpy!`, `axpby!` and `scal!` are zero for empty
operations. Dimension and scalar validation still applies to these queries.

#### Reproducible test inputs

Randomized regression inputs use explicit StableRNGs seeds and draw only
through samplers that StableRNGs keeps stable: real normal and uniform values,
integer ranges and index draws, never Julia's complex samplers or samples from
a tuple. `TestUtils.test_randn` builds complex arrays from alternating real
component draws in column-major order, normalized by `sqrt(real(T)(2))`.
Error tests whose result does not depend on element values use fixed inputs.

#### Floating-point environment

Accuracy and reproducibility checks use round-to-nearest, ties-to-even and
gradual underflow on every calling thread. The caller establishes this
environment; kernels neither inspect nor change it. Both settings are
per-thread hardware state: flush-to-zero is set by `set_zero_subnormals`, and
the rounding mode, which Julia's public interface does not change for
`Float32` and `Float64`, can still be changed through
`Base.Rounding.setrounding_raw`. The public `check_environment` checks
`get_zero_subnormals() == false` and `rounding(T) == RoundNearest` for both
types on the calling thread, and with `threads = true` on every thread of
the default pool. The test utilities call it with `threads = true` before
the accuracy, reproducibility and concurrency tests, and the benchmark
harness before it measures. Reproducibility compares the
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

- **Triangular solves** (`trsv!` and `trsm!`) are checked by a residual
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
  `(a, b)`: `c² + |s|² = 1`, and the rotation applied to `(a, b)` gives
  `(r, 0)`. Real output, identity and residual bounds follow the scaling,
  sum of squares and divisions, including underflow (theory, real rotation
  bounds). Complex bounds cover zero inputs, common and separate input
  scales, and both core division branches. Error intervals determine which
  formulas can be selected at a boundary; the test uses the largest bound
  among them. Every finite accuracy-grid case must obtain a bound under
  its stated range conditions. Overflowing norms have separate checks.
  Cross-library comparisons use conditional bounds for safe-scaling and
  modulus/phase evaluations on moderate inputs (theory, library comparison
  bounds). Each implementation is checked against higher precision before
  comparing them with the sum of their bounds. Other library evaluations
  need their own derivation. All randomized rotation tests use stable streams
  and construct complex samples from real component draws. Trivial zero and axis-aligned cases and
  sign conventions follow LAPACK 3.10 `drotg` and `zrotg`, and are checked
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
  as a `Vector{UInt8}` or a `Memory{UInt8}`, or a contiguous view of either,
  and has a companion
  function `<kernel>_workspace_size(T, dims..., params)` that returns the
  required length in bytes. Workspace axes must be one-based. The call writes
  this storage: it must not alias an operand or another active call's workspace,
  and the caller must not access it until the call returns.
- A query checks the algorithm as its kernel does for arrays of element type
  `T`, by the kernel's own check on an empty matrix type of that element type,
  and raises the kernel's `ArgumentError` for an algorithm that the kernel
  rejects, also when the kernel would need no workspace. `Sided` checks the
  types of its two algorithms when it is built; the element types are checked
  by the call and the query of the side.
- A query without dimensions, `<kernel>_workspace_size(T[, params])`, returns
  the largest size of the query over all dimensions, for a caller that sizes
  one workspace per task: the query at dimensions beyond every block of the
  packed algorithm. The products, `trsm!` and the factorizations composed of
  them have it; the queries of `gemv!`, `symv!` and `geqrf!` grow with the
  dimensions and have none.
- The size covers every buffer at its padded size and the worst-case alignment
  slack. For `gemm`: a packed `A` block of `cld(min(mc, m), mr) * mr` rows by
  `min(kc, k)` columns, a packed `B` block of `min(kc, k)` rows by
  `cld(min(nc, n), nr) * nr` columns, and `align - 1` bytes per buffer, where
  `align = 64` is the alignment of a packed buffer, independent of the host cache line. The size does
  not depend on the address of the workspace, so any buffer of that length
  works.
- The kernel checks workspace axes, stride, and length before it writes anything,
  including the output. A size error states the required and given lengths.
- Results do not depend on the address or on any length beyond the required
  one. Tests: a buffer of exactly the required length, at every byte offset from
  0 to `align - 1` within a larger allocation, gives bitwise identical results; a
  buffer one byte shorter raises the error and leaves the output unchanged; and
  the bytes before and after the workspace are filled with a guard pattern that
  must be unchanged after the call. `test/workspace_tests.jl` applies this to
  `Packed` and forced-packed `BySize` GEMM, `Packed` SYRK and HERK and their
  default `BySize` forced to pack, `Packed` TRSM and its default `Sided`
  forced to pack on both sides, `Streaming` GEMV and the default GEMV column
  form. A zero-filled workspace holds data after each of these calls, which
  shows that the call took the path that uses it. With `alpha == 0` and
  NaN- and Inf-filled operands, the same algorithms check the workspace and
  return `beta*C`, or zero for TRSM.

#### Concurrent callers

Every public kernel that reads arrays has a concurrency test; `rotg` reads only
its two scalars. `2 × Threads.nthreads()` tasks call the kernel repeatedly on
shared read-only inputs, each task with its own output and workspace. Each
result must be bitwise identical to the result of the same call made alone, and
the shared inputs must be unchanged afterwards. CI runs these tests with four
threads (section 1.8).


### 3.2 Common kernel contracts

Entry points check flags, dimensions, one-based axes, concrete element types,
algorithm compatibility, scalar conversion, and output representation before
computation. Aliasing is unsupported unless a kernel documents it; it is not
checked. Matrix wrappers are accepted where an overload is documented; they
are not a universal replacement for every kernel's flag arguments. `gemv!`
and `gemm!` take `Transpose` and `Adjoint` in place of the flags, and
`trsv!`, `trmv!`, `trsm!` and `trmm!` take the triangular wrappers of
LinearAlgebra, of a matrix or of its transpose or adjoint, and their
transpose or adjoint, in place of `uplo`, `trans` and `diag`; each gives the
bits of the flag form on the stored matrix. A conjugate without
transposition raises an `ArgumentError`.

Arithmetic uses the promotion `T` of array element types. Real scalars convert
to `real(T)` and complex scalars to `T`. A complex scalar with nonzero imaginary
part for real data is rejected. A complex result cannot be stored in a real
output. Mixed array types use the generic path and convert at the output store.
Copy and fill convert directly to the destination type. The explicit algorithm
`Widened{F}(inner)` is the one exception: it computes in
`promote_type(F, T)`, which keeps a complex `T` complex, converts the scalars
to that type, returns it from a reduction, and rounds each store of a result
once into the output; every kernel stores each result once, except `syr2k!`
and `her2k!`, which store each element after each of their two products,
and the blocked `gemm!`, which stores each block of `kc` steps, and
`storage_roundings` counts these roundings beside `rounding_depth`. Value reductions return the compute type, complex for the
complex dot products and real for ASUM and NRM2; IAMAX returns an index whose
keys are computed in the compute type, so that a key that overflows or ties in
the storage type can select another index. The inner algorithm is `Reference` for every kernel,
`Vectorized` for `dot`, `dotc`, `dotu`, `gemv!`, `trsv!`, `trmv!` and
`trmm!`, `Streaming` for
`gemv!`, and `Packed` and `BySize` for `gemm!`, `symm!`, `hemm!` and the rank-k products, whose vectorized bodies take the compute type: the loads convert Float16 and
ComplexF16 elements exactly to it, the lanes and the scalar tails compute in
it, no arithmetic runs on `Vec{N,Float16}`, and the store rounds once. The
packed `gemm!` converts while it packs `op(A)` and `op(B)`, one element at a
time, and its tiles convert the elements of `C` they read and round their
stores, so each block of `kc` steps is the widened reference on the block;
`BySize` runs the unpacked tiles on the same blocks when it does not pack,
which read `A` and `B` through panels whose loads convert the stored
elements (`ConvertedPanel`). The widened reference of `trsm!` reads each
unknown from `B`, rounded to its storage type; the unpacked and packed
`trsm!` solve copies of `A` and `B` in the compute type in their workspace,
and their tiles round each unknown as they solve it (`RoundingPanel`), so
the partial sums stay in the compute type, as in a register of the
reference, and the bits are those of the reference; at order 1024 a Float16
solve took 14 ms packed against 1.2 s, and at order 300 0.61 ms unpacked
against 15 ms. `BySize` without a workspace runs the widened reference.
The widened vectorized `trmm!` copies the triangle of `A` and all of `B`
into its workspace in the compute type, runs `Vectorized` on the copies and
stores each element once; a Float16 product of order 300 with 300 columns
took 1.1 to 1.8 ms against 43 ms in the widened reference, and Float32 in
Float64 1.5 to 2.5 ms against 15 to 16 ms. The widened vectorized `trsv!`
and `trmv!` copy only `x` into their workspace and read `A` by loads that
convert its elements, since a copy of `A` costs as much as the product: the
column form of `trsv!` rounds each unknown to the element type of `x` as
it solves it, so that its bits are those of the widened reference, which
the transposed `trsv!` and the column forms with an `A` without unit stride
run instead. At order 2000 a Float16 `trmv!` took 0.17 to 0.19 ms and the
column form of `trsv!` 0.18 ms against 6.5 ms in the widened reference;
with a copy of `A` they took 3.7 ms. A 256-cube Float16 product computed in Float32
took 0.43 ms packed against 18 ms in the widened reference on a Xeon
W-2145, and a 128-cube one 0.11 ms unpacked against 2.3 ms. The
entry point then reads the storage of the arrays by `storage_layout`, which
classifies strided storage independently of its arithmetic. No default
algorithm widens.

Integer element types compute in the promoted machine integer type with its
wrapping arithmetic: the products and updates run the reference kernels, and
so do `asum` and `iamax`, whose keys are the absolute values of the promoted
type, where `abs(typemin)` wraps to a negative key; `nrm2` returns the
floating-point norm. The solves need floating-point components, the
widening algorithm takes a floating-point `F`, and a narrower integer output
is rejected at the entry, because its conversion could fail only after the
sum is known. `Rational` types run the reference with their checked
arithmetic: the errors of the entry checks precede every write, and an
`OverflowError` raised by the arithmetic can leave a partial output. Checked
and saturating integer arithmetic would be algorithms of their own, with
their own references, since a saturating sum depends on its association.
An integer SIMD path is an option for the products only, with a
measurement; none exists.

Dual numbers run the reference kernels, which apply their documented
operations to the dual type; the rounding of the partials is that of the
scalar operations of the type, in the order of the reference kernels. A
kernel tests a scalar with `exact_zero` and `exact_one`, which read every
field of a dual, so that a scalar with a zero value and nonzero partials
takes no quick path, and `drops_components` rejects a dual scalar whose
partials the compute type cannot hold, before any write. The value bits of
a dual call are not promised equal to a separate value-only call: a scalar
with a zero value and nonzero partials computes `0 * y`, whose zero can be
negative where the value-only call writes a positive zero. The package
extension for ForwardDiff defines these three functions recursively for
nested tags, the solves and the factorizations of real duals on the
reference, whose branches read the value (`branch_value`), and the
rejection of `rotg`; `nrm2`, the QR factorization and the complex dual
solves stay rejected, and so do the vectorized algorithms.

Layout selection checks strides once and dispatches on a tag. `UnitStride`
requires matching BLAS element types, unit first stride, and component
alignment. Other strided arrays use `NonUnitStride`; other arrays use
`GenericLayout`. Paths preserve the arithmetic of the selected algorithm.
Transposed vectorized TRMV, for example, loads other layouts into the same
reduction lanes; an explicit Reference call uses a different order.

Type parameters control generated code: vector width, tile shape, and unroll
count. Fields control loop bounds and thresholds. Constructors validate both.
SIMD parameters obey `MAX_VECTOR_LANES`, `MAX_UNROLL`, and
`MAX_ITERATION_LANES`; register tiles have their own bounds. These limits keep
specialization and generated tuples manageable. A parameter can change speed
without changing arithmetic; sections 3.6–3.12 identify these invariants.
Accumulator tuple maps and replacements expand fixed positions, including
tuples longer than 32 entries, to keep their result types inferred and avoid
allocations. Replacements preserve the element type and validate the index.

`src/precompile.jl` covers common default calls for the four BLAS element types
on vectors and matrices. Explicit profiles and other argument types can compile
on first use. `bench/budget.jl` measures package-image size, compilation, loading,
and first-call costs in fresh processes. Native section records use the
platform size tool, with explicit unknown status if it is unavailable or
ambiguous. Section sizes can include zero-fill memory and omit file metadata;
they are not file-byte totals or a direct census of inferred Julia IR.
Keep type specialization where it
improves the hot loop, and use run-time flags where specialization only duplicates
code. The transposed GEMM output store and real-scalar column stores emit fixed
indices in generated code to limit inference through nested tuple closures. It keeps the same
arithmetic, row masks and scalar edge stores. First-call probes must separate
compilation of a profile-selecting caller from compilation of the chosen kernel;
use a top-level call or an explicit inference boundary. Fresh-process tests check reuse of default calls for all four types,
including non-unit and zero scalars, public workspace-size queries, GEMV with
a workspace, rank-k kernels and real dot products on misaligned vector views.

The budget harness accepts `--eltypes` and a `--kernels` regular expression for
its first-call and retained-instance workload. These filters do not reduce the
package's precompile workload. Records identify the selected cases and distinguish
requested image partitions from the count read from a loaded child image; zero
means the count could not be read. Image-byte totals include regular compiled
files and exclude debug-symbol bundle directories. Its versioned specialization scope includes
package-defined methods, constructors and closures, plus external methods whose
retained signatures contain package-owned types, deduplicated by instance.
The nested `inferred_code` inventory follows retained CodeInstance cache chains
and reports compressed inferred-code payload bytes, deduplicated by Julia
object identity. Method-name groups count payload references, which can share
objects and therefore are not additive unique bytes. Absent, uncompressed and
unknown payload representations have separate counts. This diagnostic excludes
method source, object headers, referenced constants/types, other compiler
caches, native code and unreachable instances; it is not an image-size breakdown.
This is not a native-code census or an attribution of external scalar-only
instances. The count includes image-loaded instances; compare counts only between
records with the same `scope` value. Workload
`default8_matrix64_v2` keeps the original order-eight default cases and adds
order-64 geru!, triangular-vector, GEMV column-form workspace, and level-3
cases. Each of GEMM, SYRK, HERK and TRSM has separate default, explicit `:neon`
profile, forced-packed workspace and cold `Tuned()` cases. Level-3 added cases
use character flags with no transpose. GEMV uses `Streaming` with a zero
threshold so the small matrix exercises the column form. Setup allocates
operands and workspaces and constructs explicit profiles before timing; cold
`Tuned()` cases resolve their profile inside the first call. The second call
reuses that profile. These are top-level call timings, including dynamic
dispatch, rather than steady-state kernel benchmarks. The retained-instance
workload shares a process and therefore resolves each tuned type only once.

For an explicit non-default GEMM algorithm, run-time character flags can infer
all four real or nine complex operation pairs at the first call. Matrix wrappers
carry the operation in their types, so each pair compiles when used. Literal
flags in a specialized caller can also benefit from constant propagation;
first-call measurements must state the entry form. `Tuned()` parses flags before
dispatching dynamically to the resolved algorithm, limiting that kernel call to
the requested pair. Profile measurement still compiles its candidate workloads.

`Tuned` bound queries need no measurement. They take the larger bound of the
portable blocked profile and `Reference`, since the compute type alone does
not distinguish homogeneous inputs from the mixed-type reference fallback.
Pass the resolved explicit algorithm for its tighter bound.

The source map follows these contracts: `algorithms.jl`, `defaults.jl` and
`tuning.jl` define explicit parameter choices; `checks.jl`, `layout.jl`,
`flags.jl`, `slices.jl` and `workspace.jl` handle inputs and storage;
`arithmetic.jl`, `depth.jl` and `simd/` define arithmetic primitives and bounds.
`reference/` contains scalar specifications; `level1/`, `level2/` and
`level3/` contain public entries and optimized drivers.

`test/support/guard_pages.jl` provides Linux and macOS mappings with
inaccessible pages before and after the accessible storage. The subprocess in
`test/read_safety_tests.jl` places each tested operand or workspace against
either boundary, so a pointer overread or overwrite fails the test without
corrupting the test runner. It covers default level 1 kernels; GEMV and GER
matrix operands; HERK operands and outputs; GEMM operands for every pair of
flags with the default, the default forced to pack and its `Packed`
algorithm; TRSM operands on both sides for every flag with the default
`Sided` and the `Packed` algorithms of both sides; TRSV and TRMV operands for
every flag, with strided vectors and matrices with longer columns; and GEMV,
GEMM, rank-k and TRSM workspaces. It does not detect reads of interleaved
elements inside a strided operand's parent storage. Other algorithms, such as
explicit tiles and profiles, are not placed at the boundaries. The separate
realigned-dot subprocess covers default and non-default widths and accumulator
counts, all lane offsets, threshold and tail lengths, and protected storage
boundaries. Aligned copies use the same explicit algorithm as the operands.
Read-only mappings verify no-write quick paths for scaling, axpby!, GEMV and
GEMM: even a store of the existing value fails in the subprocess.
Matrix layout tests compare reversed rows, reversed columns and repeated input
columns with dense copies under the same algorithm. They cover GEMV, GER,
GEMM, rank-k updates and triangular kernels. Repeated-column outputs remain
unsupported because their entries alias.

`test/profile_edges_tests.jl` checks GEMM against the scalar reference for
every distinct tuning tile, whole-vector row loads and every table-selected
row block. The sweeps cover all BLAS types and transpose flags, zero and
nonzero beta, tile remainders and packed block boundaries. Packed results
use the reference applied to successive reduction blocks.

The rank-k bitwise tests sweep each listed algorithm through three row and
column tiles and cross two reduction blocks. A deterministic candidate sweep
also covers every tuning tile and row-block setting, both triangles and all
valid transpose flags. It compares the entire output with the scalar rank-k
reference, applied block by block for packed algorithms, including the
untouched triangle and the real HERK diagonal. The tests call `Packed`
directly, so packing coverage does not depend on the `BySize` thresholds.

The TRSM profile tests cover both solve sides, every triangular flag and
all BLAS types. They sweep the table-selected `Sided` profiles and every
distinct unpacked and packed tuning candidate against the scalar reference,
including the separate left-solve tiles and solves spanning three diagonal
blocks. Candidate selection is deterministic and does not run timings.
Separate `Tuned()` wrapper checks cover all four BLAS types and valid level-3
flags, with and without workspace.
Allocation checks cover all four BLAS types, reversed vectors and GER views,
and the product and triangular-solve algorithms selected by each register-file
profile. `geru!` has its own public-entry check.

Direct GEMM tile checks compare full, edge and lane-masked calls with the
reference tile, including column, row-block and split-complex input panels,
both broadcast and output layouts, multiple row vectors, and `KU` in `1:8`.
Lane ranges include empty columns and ranges starting after the first row.
NaN padding and comparisons of the entire output owner check inactive lanes
and surrounding storage. Stable random inputs cover every inner size through
three unroll groups, row-block boundaries and a larger size.

Workspace tests apply the exact-size and guard protocol to packed GEMM,
rank-k updates, both TRSM sides and the GEMV column form for all four BLAS
types. GEMM `BySize` uses explicit thresholds that select packing at small
test sizes; every transpose pair runs with zero and nonzero beta at all 64
byte offsets. Invalid workspace axes, strides and lengths must leave the
output and workspace storage unchanged.

Level-2 layout sweeps cover full groups and their remainders with explicit
vector widths and accumulator counts. They compare strided, offset, reversed
and generic layouts with dense calls of the same algorithm, including all
BLAS types and transpose flags.

Source layout: `src/InnerBLAS.jl` holds the module contract and includes the
rest. `algorithms.jl` defines the algorithm types and their parameter limits,
`defaults.jl` the reference defaults, `tuning.jl` the tile and threshold tables
and profiles, and `tuned.jl` the measured profile and `Tuned()`. `checks.jl`,
`flags.jl`, `layout.jl`, `slices.jl` and `workspace.jl` validate arguments,
convert flags, classify strides, slice operands without copying indices, and
check workspaces; `arithmetic.jl` holds the fixed-evaluation scalar operations
and `depth.jl` the rounding depths and underflow weights. `simd.jl` and
`src/simd/` hold the vector primitives, the lane shuffles and the vector forms
of the scalar orders. `src/reference/` holds the reference
kernel of every operation, and `src/level1/`, `src/level2/` and `src/level3/`
the entry points (`<kernel>.jl`) and optimized kernels (`*_vectorized.jl` and
the `gemv/`, `gemm/`, `syrk/` and `trsm/` drivers); `src/level3/` also holds
the scalar kinds (`scalars.jl`), block schedules (`blocks.jl`) and packers
(`packing.jl`) that the GEMM, rank-k and TRSM drivers share. `precompile.jl`
holds the package workload.

`test/testutils_testsetup.jl` supplies reference calculations, tolerances,
layout fixtures and allocation helpers to the ReTestItems test files. Matrix
operation wrappers, blocked GEMM references and residual ratios share those
definitions. `dev/check_helpers.jl` supplies the reference precision and complex
scalar factor to both the tests and benchmark checks; a scalar with zero
imaginary part uses the real-scalar factor regardless of its storage type. For
development, the PrecompileTools preference `precompile_workload = false`
can disable the package workload; restore it before checking image reuse or
first-call performance. Julia 1.13 is the minimum supported compiler version:
earlier compilers spill in the complex `gemv!` loop of AVX2 code for znver2
and znver3 targets.

CI also checks scalar fused arithmetic, image reuse and the Aqua checks on
generic x86 with automatic bounds checks, covering the software-FMA path
(section 1.8). Dependency
automation uses the repository token; its new commits do not trigger other
workflows automatically. CI retains at most two compiled-image variants per
package and saves its dependency cache only after successful jobs.

For conditional complex loads, select each real component against its scalar
constant before constructing the complex value. Selecting between a loaded
complex value and a composite constant can introduce address selections in
partitioned package images. Inspect the emitted code for the actual image
partition count when changing these paths. The stores of the GEMM tile and
of GEMV go through `finish` with its loader types
(`src/simd/arithmetic.jl`), which load the output only for a nonzero `β` and
select each component.

### 3.3 Vector primitives

`src/simd/` implements loads, stores, address wrappers, complex arithmetic, and
explicit reduction trees through SIMD.jl. Lane operations and explicit shuffles
preserve arithmetic when LLVM splits a wide vector into hardware vectors.
Reassociating floating-point reductions are not used.

The portable vector width is `DEFAULT_VECTOR_BYTES = 64`; `narrow_width`
uses 32 bytes where register pressure requires it. Width counts use the real
component size. Complex interleaved loads can therefore hold twice as many
real components as the algorithm's element count. A widening algorithm
counts the bytes of the compute type: `Widened{F}(Vectorized{W,U}())` holds
`W` lanes of `real(F)` per vector, so its width at 64 bytes is
`default_width(F)`, 16 for `Float32`, and the default parameters of the
policy are those of the default algorithm of the compute type. Defaults and
accumulator counts are defined beside the kernel implementations, not
inferred from the host. Caller-supplied widths remain subject to
constructor limits.

The register model budgets 384 bytes, leaving one quarter of the 512-byte
AVX2 or NEON register file for loop overhead and temporaries. This is a
selection heuristic, not a measured live-register ceiling. ComplexF64 dot
uses a recorded 512-byte exception. Complex GEMV and TRSV use two groups
beyond the nominal budget; TRSV's transposed register block also exceeds it.
ComplexF64 IAMAX's search loop has an estimated 448-byte live set. Complex AXPY uses 128-byte interleaved data vectors at its 64-byte nominal
width. With complex alpha, x, y and two full logical broadcasts total
512 bytes, or 640 including the swapped x. Complex SCAL uses 384 bytes for
its input and two such broadcasts, or 512 including the swapped input.
These counts do not imply simultaneous live registers: broadcasts can occupy
one hardware register, and temporaries can reuse dead values. Both defaults
retain a 64-byte nominal width; narrowing either requires performance evidence. GEMM counts
its 384 bytes of accumulators separately from operand and broadcast registers.

Loads into reduction lanes preserve their grouping across supported layouts.
Elementwise kernels can use scalar loops for strided data without changing
association. Tail handling depends on the operation: halving vector widths,
masked loads, scalar tails, or overlapping vectors when repeated values cannot
change the result. Inspect both generated code and remainder tests when
changing one of these paths.

### 3.4 Level 1 kernels

Elementwise kernels use the scalar reference evaluation independently in each
lane. Complex updates keep components interleaved where possible, using explicit
products and FMAs in the reference order. `copy!(y, x)` takes the destination
first. `scal!(0, x)` fills without reading `x`; `axpy!(0, x, y)` leaves `y`
unchanged without reading `x`.

`dot` and `dotc` conjugate the first complex argument; `dotu` does not.
Vectorized reductions use `U` accumulators of `W` lanes, fixed trees over
accumulators and lanes, and their documented tail order. Changing `W` or `U`
can change the bits. Real dot products can reconstruct misaligned vectors from
aligned loads and shuffles without changing which values enter each lane.

For complex input, `asum` and `iamax` use `abs(real(x)) + abs(imag(x))`.
`iamax` returns the first maximum, the first NaN key if any, or zero for an
empty vector. Its overlapping final vector preserves the first-index rule.

`nrm2` uses separate small, medium, and large scaled accumulators, with transfers
that prevent intermediate overflow on long vectors. Its partial final vector
has zero-filled missing lanes. `Nrm2Sequential{W,U}` changes load scheduling,
not the arithmetic of `Vectorized{W,U}`. The reference also supports types such
as `Float16` and `BigFloat`; arithmetic allocation remains type-dependent.
`sumsq(x, alg)` returns the three accumulators of the kernel before the
combination, with the depth of the norm, as a `SumOfSquares`, and `nrm2` of
it gives the bits of `nrm2(x, alg)`. `sumsq(a, b)` combines the sums of two
parts of a vector: each operand first moves an accumulator above
`2^(e_max - 2)` into the next larger one by the exact power-of-two scaling of
the kernel, and the accumulators are then added, so none overflows, and the
depth grows by three. The combination is commutative, not associative; a
caller with parts on several threads fixes the order of the combinations.
`axpy_dot!(α, x, y, z)` runs the loop of `dotc` over `z` and `y` and
updates each vector of `y` by the operations of `axpy!` before it enters
the accumulators, so `y` has the bits of `axpy!` and the result those of
`dotc` on the updated `y` with the same algorithm, and its default is that
of `dotc`. Several dot products of one vector in one pass are the
transposed forms of `gemv!`, whose elements have the bits of
`Vectorized{W,1}` dot products.
`rotg` constructs a safe scalar rotation; `rot!` applies it to vectors.

`Streaming{W,U}(min_bytes)` is accepted by copy and fill and by GEMV. For copy
and fill it selects non-temporal stores when all relevant arrays are unit-stride
and their combined size reaches the threshold. The default is 16 MiB. Ordinary
stores handle the alignment head; a final store fence preserves ordinary caller
synchronization semantics. Cache bypass and write-allocation savings depend on
the target instruction set and its lowering of non-temporal stores.
Other kernels reject this algorithm; `Nrm2Sequential` is specific to NRM2.

Performance criteria distinguish short-call latency from sustained bandwidth.
Compare reduction throughput with the load-port limit as well as FMA peak.
Changes to reduction defaults require measurements across x86 and AArch64 and
an explicit acknowledgement that the default arithmetic changes.

### 3.5 Level 2 kernels

GEMV without transpose accumulates each output in reference order. Small and
medium matrices use register blocks of rows. A unit-stride remainder whose
row count is not a power of two uses one pass over the columns, including
remainders of three whole vectors; only a partial final vector needs a mask.
The column-streaming path visits
groups of columns over output accumulators when the matrix reaches
`GEMV_COLUMNS_BYTES = 1 MiB` and `GEMV_COLUMNS_MIN = 32` columns. With beta zero
and an output of the compute type, `y` supplies the accumulators; otherwise
that path needs caller workspace. The accumulators never live in an output
narrower than the compute type: a widening call keeps them in the
workspace, which holds `m` elements of the compute type, and stores each
result once. Without workspace, the register-blocked path remains available
with the same bits. `Streaming` supplies an explicit size threshold
independent of column count. `gemv_workspace_size` states the buffer
requirement in the compute type.

Transposed GEMV computes dot products along stored columns, with explicit lane
reduction. Width affects association; the algorithm's documentation states the
tail order. Transposed and column-streaming GEMV process leftover columns
one at a time; one group for the leftover columns is open (section 4).
GEMV carries the matrix load layout separately from vector addressing, so
strided vectors retain contiguous real matrix loads; ComplexF64 keeps
two-component loads when the vector loop gathers. Automatic column streaming
requires all three operands to have unit stride; explicit Streaming permits
strided x with contiguous A and y. Parameters and arithmetic order are
unchanged. The row tail is one masked pass: unmasked pieces dispatched at run
time would multiply the generated code for a small gain on isolated tails.

GER reads vector operands and updates columns; `geru!` leaves the
second complex operand unconjugated and `gerc!` conjugates it. Like GEMV, it
loads and stores the matrix by its own layout and loads `x` by its own, so a
contiguous matrix keeps vector access and column groups with a strided or
reversed `x` or `y`.

SYMV and HEMV multiply a symmetric or Hermitian matrix given by one stored
triangle with a vector: the reference is the GEMV reference with a
symmetric element access, the other triangle read from the stored one,
conjugated for HEMV after the conversion to the compute type, and the
diagonal of HEMV its real part with a zero imaginary part, the complex
number of the dense matrix, so the bits are those of `gemv!('N')` on
the dense matrix for every algorithm and layout. The vectorized path takes the stored triangle column by
column: the rows of a column beside the diagonal update their accumulators
as the column form of GEMV does, and the column's own element sums the
products of the same rows one at a time, which keeps the order of the
reference; a lane-grouped sum of that half would be another algorithm. The
accumulators are `y` when `β == 0`, `y` has unit stride and holds the
compute type, and otherwise a `symv_workspace_size` buffer, without which
the call runs the reference loops with the same bits. The depth and the
underflow weight are those of the reference GEMV with `n` columns.

SYR and HER update one stored triangle of a square matrix with the rank-one
product of a vector with its transpose, or its conjugate transpose with a
real scalar: each column of the triangle is one column update of GER on
the rows of the column in the triangle, so the bits are those of `ger!`
(`gerc!` for `her!`) on those elements, for every algorithm and layout. The
diagonal of a complex `her!` takes the rule of `herk!`, the real part with
a positive-zero imaginary part, on the update path. An exactly zero `α`
returns after the entry checks without a read or a write, the diagonal
bits included, as the reference `zher` does. The vectorized path calls the
column update of `ger!` with the addresses offset to the first row of the
triangle; the columns are taken one at a time, and groups of columns are
open (section 4). The depth and the underflow weight are those of
`ger!` on an `n × n` matrix. SYR2 and HER2 apply the two rank-one updates of
the rank-two product one after the other, each the column update of GER,
so each element of the triangle receives the operations of two calls of
`ger!`; the depth and the underflow weight are twice those of `ger!`. The
BLAS of Julia wraps no rank-two level-2 update, so the tests compare with
two of its rank-one updates.

TRSV uses substitution in a fixed order, identical to a one-column left TRSM.
The untransposed SIMD path solves groups and applies their columns in order;
the transposed path loads contiguous blocks and transposes them in registers.
The defaults remain an exception to the nominal register budget: narrower
column groups slow the untransposed solves, and narrower complex transposed
tiles are an explicit option rather than a default.
TRMV preserves input values while overwriting its vector. Its untransposed SIMD
path matches the reference; its transposed path reduces the off-diagonal inner
product in lanes and adds the diagonal term. The transposed vectorized path
uses that lane grouping for every layout, while an explicit Reference call
uses serial accumulation. TRMV starts accumulations from positive zero, so an
exact negative-zero product can become positive zero; its zero sign need not
match an external BLAS.

Triangular kernels read only the specified triangle and do not read a unit
diagonal. TRSV requires floating-point components and does not test singularity:
a read zero diagonal produces the result of division by zero. TRMV also accepts
integer components. Tests cover both triangles, all flags, unit diagonals,
strides, remainders, and exceptional values.

For large GEMV and GER, the target is bandwidth appropriate to the access
pattern and caller count. Triangular dependencies need a separate latency and
load model.

The serial batches `ger_batch!`, `gerc_batch!`, `trsv_batch!`,
`gemv_batch!` and `nrm2_batch!` take the problems as slices of strided
arrays with the batch index last (`A[:, :, i]`, `X[:, i]`); `gemv_batch!`
multiplies one matrix by the columns of `X`, and `nrm2_batch!` gives the
norms of the columns of `X`. One call checks the arrays, the dimensions, the
algorithm, the compute type, the scalars and the workspace once and then runs
the kernel of the single call on the views of each problem in the order of
the batch index, so every problem gives the bits of the single call, with
its quick paths. For small problems the checks and the dispatch dominate a
single call; a batch pays them once. The batch runs on the calling thread;
a caller splits a batch into ranges of views to spread it over threads.

### 3.6 `gemm` microkernel

`src/level3/gemm/tile.jl` implements a register tile of `R W` rows by `NR`
columns. Each inner step loads the vector operand and broadcasts elements of
the other operand. Each output lane receives terms in increasing inner-index
order. `KU` unrolls consecutive steps without reassociation.

Real tiles use one accumulator per vector and column. Complex tiles use separate
real and imaginary accumulators and the explicit four-FMA product order of
`fma_dot`. `TileProduct` carries conjugation and operand order; preserving factor
order matters when the driver computes the transpose of a complex output.
`ScalarParts` shares compiled tile code between scalar kinds. GEMM and rank-k
entry points also pass these parts to the tiled drivers, so real and complex
scalar arguments share driver specializations. Generic layouts restore the
original scalar kinds before reference evaluation.

Accumulators start at zero. The store applies alpha and beta in the reference
order; beta zero never reads the output. Full, masked, and triangle stores
share this arithmetic. The tile and inner-loop unroll change speed only.
Full row tiles in a partial GEMM column group load without a row mask; column
ranges still restrict stores. Actual row edges retain masked loads. The
scalar-store fallback uses vector indexing; tuple indexing showed no gain on
complete products.

The portable tile is one vector by six columns: 64-byte vectors for real types
and 32-byte component vectors for complex types. Profile tiles are explicit
inputs (section 3.10). Register pressure includes accumulators, operands,
broadcasts, and transpose temporaries. A useful performance target is 90% of
calibrated arithmetic peak for suitable panels; reaching it depends on the
compiled target, tile, and panel size and is not a correctness requirement.

### 3.7 Unpacked `gemm`

`Unpacked{W,R,NR,KU,KB}` applies register tiles directly to unit-stride matrix
columns. A strided `C` whose rows are not contiguous, with unit-stride
columns of `A` and `B`, takes the same tiles, which load and store its
elements one at a time. Other layouts use reference loops. It accumulates the entire inner
dimension before storing and gives the reference result for every tile.
The four-parameter constructor sets `KB = W`.

- With `op(A) = A`, vector loads read columns of A. B may be stored or
  transposed. With the default tile the NN form takes longer than NT at
  small and medium orders on x86 and AArch64; advancing column pointers and
  row-first broadcast scheduling do not remove the difference, and its cause
  is not isolated (section 4).
- With A transposed and B stored, row panels supply A. `KB` consecutive elements
  of each row can be loaded and transposed in registers, retaining step order.
- With both operands transposed, the driver computes `transpose(C)` with swapped
  operands and stores into rows of C. Complex product forms retain the original
  arithmetic order and conjugation.

`KB` is a power of two no larger than `W`. The effective load block is clamped
for narrower edge tiles. Scalar row loads handle short inner tails and complex
tiles where block transposes would need too many registers: multiple vectors,
vectors of complex elements wider than 64 bytes, and ComplexF64. The portable default
uses 32-byte row blocks for Float64 and whole-vector settings for the other
types; scalar fallbacks still apply. `GEMM_ROW_BLOCK_BYTES` defines profile
settings. KB does not alter association.
ComplexF64 profiles use the default's KB, clamped to W, because full and edge
tiles both use scalar loads. ComplexF32 keeps the requested KB: an edge tile
can use block loads even when the full tile falls back to scalar loads.

Column-panel row edges use a tile with a masked final vector. Row-panel edges
use smaller tiles and vector widths. Column edges use a full-width tile with
restricted stores when the input columns are available; narrow products use
specialized smaller column counts. Edge loads must stay within the input or
allocated padded panel. Edge tests check all remainders and guard regions.

A dot-form microkernel for skinny transposed products is a possible extension.
It would reduce across the inner dimension in lanes and therefore require a
separate explicit algorithm and error-depth contract.

### 3.8 Packing and workspace

`Packed{W,R,NR,KU}(mc, kc, nc)` copies operands into caller-owned byte workspace.
A is stored as column-contiguous micro-panels of `R W` rows; B as row-contiguous
micro-panels of `NR` columns. Partial panels are zero-padded. Packing handles
transpose, conjugation, and generic input layouts; complex A uses split real
and imaginary parts. A strided output whose rows are not contiguous takes the
same tiles, which load and store its elements one at a time, so a `C` stored
by rows or every second row runs within a few percent of a contiguous one;
an output of the generic layout uses reference loops over the same inner
blocks.

`pack_b(transB, B, buffer, alg)` packs the whole of `op(B)` once into
caller-owned bytes (`packed_b_size`): the `kc × nc` blocks of the driver in
its reading order, each laid out as `pack_b!` writes it into a call's
workspace, so `gemm!(transA, α, A, PB, β, C, ws)` runs the same loops
without packing `B` and gives the bits of the flag form with `alg`. Its
workspace holds the block of `op(A)` only (`gemm_workspace_size(PB, m)`).
The packed operand holds the bytes, not `B`; calls only read it, so tasks
can share one, and it is valid while the bytes are not written. A strided
`C` whose rows are not contiguous takes the tiles; a `C` of the generic
layout reads it element by element in the reference loops.

`pack_triangle(side, uplo, transA, diag, A, buffer, alg)` packs what the
packed `trsm!` driver copies from `A`, once (`packed_triangle_size`): for
each block of `kc` unknowns in the order of the substitution, the triangle of
`op(A)` of its diagonal block and the update operand of the later unknowns,
the rest of its columns of `op(A)` packed as `pack_a!` packs them (side `'L'`)
or the rest of its rows packed as `pack_b!` does (side `'R'`). Both sides
hold `op(A)`, so `trsm!(α, PA, B, ws)` runs the loops of the driver with the
plain form of the tiles and gives the bits of the reference, as every
`trsm!` algorithm does. The workspace holds the blocks of `X` and `B` of the
solve (`trsm_workspace_size(PA, n)`). A non-unit-stride `B` runs the
reference kernel on an element view of the packed triangle.

`gemm_workspace_size(T, m, n, k, alg)` includes the packed A and B blocks,
rounded up to tile dimensions, plus 63 bytes of alignment slack for each.
The alignment is always 64 bytes, not the host cache-line size. The packed
blocks hold the compute representation, so the byte counts of every
workspace query are those of the compute type: a query with the storage type
and a widening algorithm (`Widened{F}(inner)`) counts the bytes of
`promote_type(F, T)` with `inner`. Dimensions and
sizes must fit the checked representation. A supplied buffer is validated before
output writes, including quick paths. `Packed` requires a workspace; `Unpacked`
and `Reference` accept but do not use one.

Workspace queries for `BySize` cover any supported flag combination that can
pack. A query can return zero when no combination packs. Rank-k and triangular
queries use their own selection rules; do not substitute the GEMM query for
them. Workspace address and unused extra bytes do not affect results.

### 3.9 Blocked `gemm`

The packed driver visits blocks of `nc` output columns, `kc` inner steps,
and `mc` output rows, then register tiles. B is packed once per column/inner
block; A once per row/inner/column block. The first inner block applies beta;
later blocks use beta one. Alpha is applied to each block sum, and the sum
is stored into `C` after each block. Therefore `kc` changes the bits, while
`mc`, `nc`, and tile shape do not. Under a widening algorithm each of these
stores rounds to the element type of `C`, so a result takes one storage
rounding per block of `kc` steps (`storage_roundings`), beside the rounding
depth of the compute type.

`BySize` is the default for matching BLAS types. With workspace it packs when
the threshold for the operand form is met; otherwise it applies the unpacked
driver to the same blocks of `packed.kc` steps. Workspace presence and thresholds
change speed only. The default `kc` is `PROFILE_KC = 256`; a product with
`k <= 256` matches the single reference accumulation.

A `PackThreshold(rows, cols, k, work)` requires all four lower bounds, including
`rows * cols * k >= work`. Its row and column coordinates follow the unpacked
tile orientation. For both-transposed GEMM they are the columns and rows of C,
respectively. `GEMM_THRESHOLDS` has separate entries for column A, row A,
both-transposed products, and the two rank-k forms. Keep numerical values in
that table and measurement records rather than duplicating them in prose.

### 3.10 Profiles and setup-time tuning

`GemmProfile` supplies `unpacked`, `packed`, `bysize`, and `trsm` algorithms.
`gemm_profile(T, register_file)` uses the first tile in `GEMM_TILES` for
`:avx2`, `:avx512`, or `:neon`, and `gemm_profile(T, :default)` is the
profile of the default algorithms. These names describe register files, not a
run-time CPU detector. `default_algorithm(kernel, T...)` gives the default
from element types alone, by the kernel's method on empty arrays of those
element types. Row blocks come from `GEMM_ROW_BLOCK_BYTES`, packing
thresholds from `GEMM_THRESHOLDS`, and triangular choices from
`TRSM_LEFT_TILES` and `TRSM_THRESHOLDS`; `gemm_tiles`, `trsm_left_tile`,
`gemm_row_block_bytes`, `gemm_thresholds` and `trsm_thresholds` return the
entries of these tables for one element type and register file.

`measure_gemm_profile(T; register_files, rounds)` times candidate tiles on packed
panels, selects the fastest per multiply-add, then times distinct row-block
settings from the requested register files and the portable default. It does
not sweep every possible KB, tune cache blocks, or measure packing thresholds.
Equivalent ComplexF64 settings collapse to one candidate, which needs no
row-panel timing. Full-tile timing does not distinguish the cost of ComplexF32
edge loads when the full tile uses scalar loads. The optional `row_shapes`
argument supplies `(m, n, k, weight)` tuples: positive dimensions and relative
call frequencies for complete unpacked `transpose(A) * B` products. Row-block
selection minimizes their weighted least seconds per call. Weights are finite
positive Float64 values, normalized by their maximum; tiny relative weights can
round to zero. Shapes affect only KB, not packed-tile selection or thresholds.
The inputs are deterministic dense matrices reused between calls, with alpha
one and beta zero. They do not model cold data, other scalar values, conjugation
or non-unit strides. Caller records must retain shapes, weights and the profile;
the returned `seconds` vector still reports only packed-tile timings. One
smaller tile is not a reliable predictor: the KB that it prefers can lose on
actual transposed-A products. Caller-weighted shapes can include short depths
and narrow outputs. A profile still needs held-out performance validation for
its intended workload, with a setup-compilation budget; supplying many or
large shapes costs seconds of setup and gigabytes of allocation at the first
use, an optional setup cost rather than a per-kernel cost.
Thresholds and the left TRSM tile use the caller's `threshold_file` when
specified. Otherwise they use `:neon` on AArch64 and the first requested
register file containing the winning tile on other architectures. This setup
policy is independent of tile selection: duplicate tiles in different tables
do not select x86 thresholds on AArch64. All requested tile candidates remain
in the timing sweep. The returned profile is labeled `:measured`.

All profiles use `PROFILE_KC = 256`. Their unpacked algorithm matches Reference;
their packed and BySize algorithms match reference accumulation in those inner
blocks. Tile selection and row-block measurement therefore preserve results.
Packed A targets about 384 KiB and `nc` is 2048; these are table choices,
not a measurement of each caller's available cache.

`tuned_profile(T)` caches one measured profile per element type and process,
using a process-local slot initialized by `Base.OncePerProcess` and a lock
that serializes measurements. Only a successful measurement fills the slot;
failed or interrupted initialization can be retried. Loading the package
performs no measurement. `Tuned()` resolves to the profile's BySize
algorithm for GEMM/rank-k and its Sided algorithm for TRSM. The slot stores
both algorithms already boxed, so repeated calls reuse those boxes. This
convenience layer can still allocate small scalar boxes and dispatch dynamically. Allocation-sensitive code resolves
and passes the concrete algorithm through a function barrier outside its loop.
Profile kernels may compile on first use; warm the actual signatures at setup.

The tables rest on measurements of earlier revisions, which need repeating
after a change to the kernels they select:

- The x86 tiles, blocks and thresholds come from a Xeon W-2145 with AVX2 and
  AVX-512 code. They do not establish optimality across all AVX2 and AVX-512
  CPUs.
- The NEON tiles, row blocks, and GEMM and rank-k thresholds come from an
  Apple M1, with one caller and dense operands. The NEON profile uses
  one-element Float64 loads and 16-byte Float32 blocks.
- The NEON and AVX2 TRSM thresholds are the portable table, not tuned for
  those register files. Complex profiles with NEON thresholds, named or
  measured, use the 2x4 unpacked right solve because ComplexF64 is slower with
  1x6 there.

### 3.11 `syrk`, `herk`, `gemmt`, `syr2k`, `her2k`, `symm` and `hemm`

These kernels update one triangle of C with a symmetric or Hermitian rank-k
product. They leave the other triangle untouched. For complex A, SYRK accepts
N/T and HERK N/C; for real A, both accept N/T/C. HERK takes real scalars.
HERK uses only the real part of an existing diagonal and writes zero imaginary
parts, including its scaling quick path.

The arithmetic on the selected triangle follows GEMM with the corresponding
operand flags and algorithm, except for HERK's real diagonal rule. The unpacked
driver visits groups of columns, using full GEMM tiles away from the diagonal
and restricted stores across it. Small triangles use smaller column groups or
one-column tiles according to panel layout. The packed driver skips tiles
outside the triangle and uses padded panels for partial tiles. Crossing tiles
use two-vector complex groups when the micro-panel has rows in both vectors; other crossings
use one-vector pieces and skip pieces wholly outside the triangle; grouping
every wide tile adds padded work and register pressure. Packed crossings and complete unpacked diagonal rows use plain input loads;
genuinely partial rows retain masks or row-panel edge handling. Output masks
always restrict stores to the requested triangle.

GEMM and rank-k share the `ProductBlocks` reduction schedule: identical block
extents, beta for the first block, and real one for later blocks. This includes
the generic reference fallback. HERK's quick scaling and product paths share
real-diagonal handling. Named-profile thresholds remain inputs. NEON's
Float32 transposed rank-k threshold is `PackThreshold(64, 0, 0, 96^3)`; its
row floor limits extrapolation to tiny triangles with long reductions.

`BySize` uses `rank_k` and `rank_k_transposed` thresholds. Without workspace it
still applies the same inner blocks as the packed algorithm, with the same
store of each block sum, scaled by alpha, into `C`, and under a widening
algorithm the same one storage rounding per block. The workspace
query is `syrk_workspace_size(T, n, k, alg)` for both operations: for Packed it
has GEMM's buffer size; for BySize it uses rank-k thresholds, which can differ
from GEMM thresholds. Tests compare selected entries bitwise with corresponding
GEMM entries, check HERK diagonals separately, and protect the unused triangle.

GEMMT, the `gemmt` extension of OpenBLAS and MKL, computes one triangle of
`α op(A) op(B) + β C` with independent flags for `A` and `B`. The rank-k
drivers take the second operand and its flag as arguments, and SYRK and
HERK pass `B = A` with the flag of the second factor, so the three kernels
share one compiled driver per flag pair. The contract is the bits of GEMM
with the same flags, algorithm and workspace on the triangle, without a
real diagonal. The unpacked driver takes the panels of the unpacked GEMM
for each flag pair; with both flags transposed it computes the other
triangle of `transpose(C) = op(B)ᵀ op(A)ᵀ` and stores into rows of C, as
GEMM does for the whole matrix. The packed driver packs `op(B)` from `B`.
`BySize` selects by the rank-k threshold of the flag of `op(A)`, and
`gemmt_workspace_size` equals `syrk_workspace_size`. A call with character
flags compiles the drivers of every flag pair, as for GEMM, so the precompile
workload holds them all: GEMMT, SYR2K and HER2K added 18 rank-k drivers, 140
masked tiles and 80 tile stores, and about 7% to the package image.

SYR2K and HER2K are two GEMMT calls on the same triangle with the same
algorithm and workspace: `α op(A) op(B)ᵀ + β C`, stored, and then
`α op(B) op(A)ᵀ` added with `β = 1`, with `conj(α)` and adjoints for HER2K,
whose diagonal is then made real. The contract is the bits of that
composition. The terms of the first call pass through the store of the
second once per block of steps, so the rounding depth is that of GEMM plus
one rounding per block for a real type and two for a complex one, and the
underflow weight is twice that of GEMM. A single pass over the `2k` terms
would round less but needs both operand pairs in one driver.

SYMM and HEMM multiply a symmetric or Hermitian matrix given by one stored
triangle with a dense matrix on either side. The contract is
the bits of GEMM on the dense matrix: the kernels call the drivers of GEMM
on `SymmetricView`, a read-only view of the stored triangle whose element
access mirrors the other triangle, conjugated with a real diagonal for
HEMM, so that the same algorithm with the same workspace gives the same
bits as `gemm!('N', 'N')` on the dense copy, and the other triangle of `A`
is never read. The view has the generic layout: the packed driver packs
it with the structured packers of the view, which split the steps of each micro-panel into the stored region, packed
by vectors as the stored matrix, the mirrored region, packed by vectors
from the transposed positions with the packer of `'T'`, or of `'C'` for a
Hermitian view, and the steps that cross the diagonal, packed through the
view's element access; a stored matrix without unit-stride columns and a
partial last micro-panel are packed through the view. The unpacked
driver reads the view through `SymmetricPanel`, whose loads of a piece of a
column take one vector in the stored triangle, one stored element per lane
along a row in the other triangle, and single elements across the
diagonal, for a stored matrix with unit-stride columns, of the compute
type or, for a widened algorithm, of the storage type through a
`ConvertedPanel`, whose loads convert the stored elements exactly; other
matrices take the reference loops. Without a workspace a widened Float16
product of order 200 took 1.0 ms (0.72 ms with `A` on the right) against
0.24 ms packed and 15 ms in the widened reference loops. The packed driver is faster at
every size, so `BySize` with a workspace runs its packed algorithm at
every size: both drivers of `BySize` run the same blocks of `kc` steps, so
the bits do not change. At order 32 a Float64 product took 1.8 μs packed,
4.4 μs unpacked and 48 μs in the reference loops, and at order 200 0.25,
0.63 and 12 ms; the unpacked product with `A` on the right, whose
broadcast elements take the branch of the view one at a time, took twice
as long as with `A` on the left. The tiles of the panel on either side, in
the package image for the precompiled calls without a workspace, added
19 MB to it (221 to 240 MB with bounds checks). The default is the `BySize` of GEMM, and
`symm_workspace_size` is the query of GEMM for the product's shape with
the packed algorithm of a `BySize`.

### 3.12 `trsm` and `trmm`

TRSM overwrites B with the solution of `op(A)*X = α*B` on the left or
`X*op(A) = α*B` on the right. It reads only the indicated triangle and skips a
unit diagonal. Alpha zero fills B without reading A or B. Components must be
floating-point; a read zero diagonal follows division-by-zero semantics.

Each element starts from alpha times its input, subtracts solved terms one at
a time in substitution order, and divides by its diagonal when required.
Complex division uses the explicit `divide` implementation. All drivers retain
this sequence, so tile and cache-block sizes preserve the reference bits.
An update that first sums a block and then subtracts it would violate this rule.

TRSV and TRSM store each solved unknown in the output element type before
later unknowns read it, with every algorithm: a widening algorithm rounds
each unknown to the storage type at its store and reads the rounded value
for the later unknowns, and the packed driver also stores each element of
`B` after each block of `kc` solved unknowns has been subtracted, so an
element takes one storage rounding per block (`storage_roundings`). If the
output is narrower than the promoted compute type, those stores add rounding
that a compute-type-only error bound does not cover, and their propagation
through later unknowns is not counted. Use an output of the compute type
when that bound is required.
Smith complex division has no general rescaling for extreme divisors: its
denominator can overflow although the quotient is representable, and infinite
components can produce NaN. Its stated error bounds exclude intermediate
overflow and include only the documented underflow allowances.

Unpacked tiles load accumulators from B. Left solves transpose vectors into
rows of columns and solve those rows in order. One-column tiles and tiles
whose real-component vectors exceed 64 bytes solve by lanes; the loop avoids
quadratic growth of generated row-solve code for wide custom tiles.
Right solves advance by columns, with independent vectors of rows. Exact-width
remainder groups are used except for Float32 NR=3 and complex NR>3, where
single-column tails are faster on an Apple M1. Backward
substitution uses panels with negative strides. Transposed left TRSM reads
single row elements, except that a one-column tile over a whole block of rows
uses TRSV's block transpose; its remaining steps and a partial last block read
single elements.

The unpacked driver specializes on `RegisterTile{W,R,NR,KU}`. It omits GEMM's
row-load parameter KB, which TRSM does not use, so algorithms differing only
in KB share the driver body. Public algorithm values and defaults retain their
parameters; small checked entries can still specialize on their concrete types.

Packed TRSM solves blocks of `kc` unknowns and updates the unsolved region with
packed operands. Partial column panels use one exact-width update tile while
retaining the full packed panel stride; row edges use masked stores. A copy
with `rows` rows has leading dimension
`8*cld(rows, 8) + 8`: padding breaks power-of-two strides for power-of-two
row counts of at least 16, but not for every row count. The remaining cases
cost nothing measurable on a Xeon W-2145: a right-side copy of 116 or 120
rows, leading dimension 128, and a left-side `kc` of 244 or 248, leading
dimension 256, ran within the variation of their neighbours (Float64,
order 2048), and `gemm!` on operands of leading dimension 4096 ran within
4 percent of 4112 for every pair of flags at orders 512 and 1024. The left side copies
the triangle, the right side copies a block of B and reads its diagonal
triangle directly from A; a transposed copy of the diagonal triangle gave no
gain. Alpha is applied on each element's first read. Other output layouts take
the reference loops.

One right-hand side, a `B` of one column on the left or of one real row of
unit stride on the right, takes the vectorized kernel of `trsv!` in the
unpacked driver: `trsv!` gives each element the operations of `trsm!` for
one column, and a real row solves `op(A)^T x = α b` with the same terms in
the same order. A tile of `NR` columns solves its columns together, so one
column took about twice as long as `trsv!` at orders 64 to 256.

The default `Sided(left, right)` uses separate BySize algorithms: the portable
GEMM tile on the left and two vectors by three columns on the right. A profile
uses `TRSM_LEFT_TILES` on the left and its GEMM tile on the right, except that
complex profiles with NEON thresholds use 2x4 on the right. With workspace,
BySize packs above order `kc` for left solves wider than one packed column
panel and for right solves of `B` with at least 32 rows and 1 MiB of a real
type or 16384 elements of a complex type, or when the appropriate
`TrsmThreshold` matches. Narrower solves need a matching threshold, since
packing them was slower in shape sweeps on both sides; a power-of-two column
stride of B still packs by the stride threshold.
The threshold combines size, a stride-based cache-span estimate, and a condition
for columns not aligned to 64 bytes. This constant is a selection heuristic,
not a machine query. Without workspace the driver is unpacked.

`trsm_workspace_size(T, side, m, n, alg)` covers the selected side and every
layout that could need packing. Negative dimensions, an invalid side or a
required byte count above `typemax(Int)` raise `ArgumentError`. Workspace
errors name the TRSM query; dimension errors report the caller's side, m and n.
A short buffer errors before output changes.
Tests check bitwise agreement with Reference across algorithms and flags,
higher-precision residuals, and BLAS solutions on well-conditioned matrices.
For the stated arithmetic, real and complex residual depths are `k + 1` and
`2k + 4`, with the local underflow allowances derived in the theory.
The BLAS comparison has a separate assumed residual depth: `k + 3` for real
and `2k + 6` for complex data, reserving two extra roundings for a reciprocal
and multiply. This model is conditional on the library evaluation and on no
underflow or overflow; it is not a bound for every BLAS implementation.
Tests first check each library residual directly, then carry both residual
bounds through `abs(inv(op(A)))` to compare solutions.

The generated TRSM row solves and the accumulator and store boundaries of the
GEMM tile remain inline: non-inline forms lower the first-call allocation but
enlarge the native image and slow warm calls. The GEMM column stores are
generated straight-line code. The inferred code of the inline helpers, with
`trsm_solve_left!` the largest group, is the larger part of the package image;
reducing it without slowing kernels is open (section 4).

TRMM, the triangular matrix product `B = α op(A) B` or `α B op(A)`, is
the product of TRMV on each column of `B` for the left side, with the
bits of TRMV with the same algorithm: the reference order for `'N'` and
the inner products in lanes for the transposed flags. The right side is
the reference order of TRMV on each row with the transposed flag, and for
the conjugate transpose the row conjugated before and after a product
with `'N'`, which gives the operations of the direct product with `A^H`;
the vectorized algorithms run it as a column form, each column of the
product accumulating the columns of `B` with the elements of the column
of `op(A)` from the diagonal outward, in place, with `axpy!` for a real
type, so the right side gives the reference bits for every algorithm.
Then the scaling by `α`. TRMM takes the algorithms of TRMV, needs no
workspace, and reads only the stored triangle. A tiled form over the stored
triangle, with masked updates on the diagonal blocks, is open (section 4).

### 3.13 Factorizations

The factorizations follow LAPACK's names and conventions: the status of
POTRF and GETRF is an index as LAPACK's `info`, GETRF records its
interchanges in `ipiv` as LAPACK does, and GEQRF stores its reflectors and
their scalars as LAPACK does. A blocked factorization composes the kernels of
the package with a stated block width `nb` and stated inner algorithms
(`Blocked(nb, update, solve[, panel])`), and its reference reproduces the
blocks and the stores: the association of the blocks changes the values and
can change the pivots of LU and the failure of Cholesky near a boundary, so
`nb` and the inner algorithms are inputs that a record states. The
term-by-term rule of TRSM (section 3.12) does not bind the factorizations.
The composed kernels run on disjoint views of the matrix, which do not
alias. The kernel contract table of the tests (`test/contracts_testsetup.jl`)
lists every public kernel, and the generated items of
`test/contract_tests.jl` apply the cross-cutting rules of section 3.1 to
every entry.

POTRF, the Cholesky factorization of one triangle, takes the triangle column by column
in a stated order: the pivot of a column is the real part of its diagonal
less the sum of the squared moduli of the factor's row, accumulated from
zero with `fma_dot` and subtracted as one term, the store of the reference
HERK; the pivot is tested before the square root, and a value that is not
positive, zero, negative or NaN, returns the column's index as the status;
the elements of the column below the diagonal take the operations of the
reference TRSM, the start at the element, one `fma_dot` per term of the
factor's rows in increasing order, and the division by the conjugate of
the pivot. The upper triangle exchanges rows and columns. The `Blocked`
algorithm factors the triangle by block columns of `nb` columns: the
diagonal block by scalar loops in that order, the rows below it by `trsm!`
and the trailing triangle by `herk!` with `α = -1` and `β = 1`, which
subtracts each block's `nb` products as one term, so the association is
that of the blocks; with `nb` within the `kc` of a packed
update, every accepted inner algorithm gives the bits of the reference
kernels on the same blocks, which the scalar `potrf_reference!` with the
same `nb` reproduces, and `nb >= n` gives the bits of the reference. The
element types are the four BLAS types, Float16 and ComplexF16
(`factorization_supported`). A Float16 matrix is factored in Float16 in the
same order: every intermediate store rounds to the storage type, and the
inner algorithms are the reference, since widening inner algorithms are
rejected; the bounds hold with the unit roundoff of Float16 while `D u < 1`.
Real dual numbers of ForwardDiff over these types are factored with the
reference inner algorithms, and every data-dependent branch, the pivot tests
and the pivot search of `iamax`, reads the value (`branch_value`), since the
comparisons and `iszero` of ForwardDiff also read the partials; the values are
then those of the value-only call. `geqrf!` rejects duals, whose norms `nrm2`
does not compute. Integer and rational types are rejected, since a
factorization needs values outside their storage. The workspace is the maximum over the block columns of the queries
of the composed kernels. The default is `Blocked` with `DEFAULT_FACTORIZATION_NB = 64` columns, within
`PROFILE_KC`, and the defaults of `herk!` and `trsm!`. The depth is that of
the reference TRSM of the order plus two for the square root, and one per
group store of the blocked form beyond the first.

GETRF, the LU factorization with partial pivoting by rows, takes the columns in increasing order: the elements of `U` above the
diagonal and the candidates on and below it start at the element and
subtract the products of the earlier columns one at a time with
`fma_dot`, the operations of the reference TRSM with a unit diagonal; the
pivot row is the first row with the largest key of `iamax`, the first NaN
included; rows are interchanged over all columns, recorded in `ipiv` as
LAPACK records them; and the elements below the pivot are divided by it
with `divide`. A zero pivot sets the status to its column, the first one,
and the factorization completes with that column unscaled, as LAPACK
does. The `Blocked` algorithm shares its form with POTRF: the panel of
each column block by scalar loops over all its rows, the rows of the block
to the right by `trsm!` with the unit lower block, and the trailing matrix
by `gemm!` with `α = -1` and `β = 1`, one term per block; the scalar
`getrf_reference!` with the same
`nb` reproduces the bits of every accepted inner algorithm, and `nb >=
min(m, n)` gives the bits of the reference. The element types, the
workspace rule, the default block width and the depth are those of POTRF
without the square root.

GEQRF, the Householder QR factorization, computes one reflector per column
in a stated order, composed of `nrm2` for the norm
of the column below the diagonal, the reflector of LAPACK's `larfg`
without its rescaling of tiny columns, `scal!` for the scaling of the
reflector, `gemv!('C')` for the products of the reflector with the columns
to its right, with the leading one of the reflector as a separate term of
the product, and `gerc!` for their update, with the leading row updated
by a separate term; the leading one is never written into the reflector's
storage. The `Unblocked(norm, product, update)` algorithm names the inner
algorithms: with reference inner kernels the bits are those of the
scalar reference, and the vectorized `nrm2` and `gemv!('C')` accumulate in
lanes, so their bits differ. The default takes the reference `nrm2` and
`gemv!` and the default `gerc!`, whose bits are those of its reference, so
that a default call gives the bits of the reference with or without a
workspace, as the cross-cutting rules require; `vectorized_geqrf(T)` is
the vectorized composition, an explicit choice. The products of a
reflector live in a workspace of `geqrf_workspace_size` bytes, without
which the reference runs. The reflector scalars are an
output vector of the element type. The depth is a stated bound of the
residual of the computed factors, `4 k (m + 4)` roundings for a real type
and twice that for a complex one, which the tests check columnwise with
the exact product of the computed reflectors. The blocked form,
`Blocked(nb, update, solve, panel)`, factors the panel of each block with
the algorithm `panel`, forms the triangular factor of the block's
reflectors by `gemv!('C')` and `trmv!` with the leading one of each
reflector as a separate term, the `larft` of LAPACK, and applies the
block to the columns to its right by `trmm!` with `solve` and `gemm!` with
`update` on views, the `larfb` of LAPACK, with the factor and the
products in the workspace; its bits are those of the composition with
the stated inner algorithms. Without a workspace the blocked form runs the
reference, so it is an explicit choice and not the default:
`blocked_geqrf(T)` gives blocks of `DEFAULT_QR_NB = 16` columns, the
fastest of 8 to 64 columns at order 256 in a sweep on a Xeon W-2145, with
the vectorized panel. Below order 96 the unblocked vectorized form is faster
than every block width (section 4).

TRTRI, the inverse of a triangular matrix, takes the order of LAPACK's
`trti2`: for an upper triangle the columns in increasing order, the
reciprocal of the diagonal element with `divide`, and each element above
it, in increasing row order, the product of the row of the inverse of the
leading block with the column above the diagonal, accumulated from zero in
the order of the reference TRMV, scaled by the negated reciprocal with
`scale`; a unit diagonal is neither read nor written, and the lower
triangle takes the columns in decreasing order. A zero diagonal element
returns its index as the status before any write, as LAPACK does. The
vectorized algorithm computes the products with the vectorized TRMV and the
scaling with SCAL, which keep these bits. The `Blocked(nb, update, solve,
panel)` algorithm is LAPACK's `trtri`: the block column beside the
diagonal block is multiplied by the inverse of the blocks before it with
TRMM and the algorithm `panel`, solved from the right with the diagonal
block by TRSM with `α = -1` and the algorithm `solve`, and the diagonal
block is then inverted with `panel`; `update` is the algorithm of the
product of POTRI. Since TRSM gives the bits of its reference and TRMM and
TRMV with `'N'` the reference order, the bits depend on `nb` only, and the
default is `Blocked` with `DEFAULT_FACTORIZATION_NB` and the defaults of
GEMM, TRSM and TRMM, with the same bits with and without a workspace. The
bound is that of the theory, chapter "Factorizations, inverses and
solves": the left residual `X A - I` at the depth `max(Dy, 2)` for a real
and `Dy + 6` for a complex type, `Dy` that of the TRMV of order `n - 1`,
and for a block column the sum of the depths of its TRMM and TRSM. The
tests add the error of the scaling to the underflow weight, multiplied by
the largest diagonal element. Up to order 256 the default takes less time
than OpenBLAS on a Xeon W-2145; from order 512 it takes up to four times as
long, because TRMM has no register tiles (section 4.2).

POTRI, the inverse of a Hermitian positive definite matrix from its
Cholesky factor, composes TRTRI with the same algorithm and the product of
the inverse with its adjoint in the order of LAPACK's `lauum`: for the
upper triangle the columns in increasing order, the elements of a column
in increasing row order with the diagonal last, each the sum of
`X[i, p] conj(X[j, p])` over `p >= j` accumulated from zero from the
diagonal term on, the real part on the diagonal; the lower triangle takes
the adjoint order. A zero diagonal element of the factor returns its index
before any write. The blocked product is LAPACK's: per block column, TRMM
with the adjoint of the diagonal block and the algorithm `panel`, the
reference product of the diagonal block, and GEMM and HERK with `β = 1`
and the algorithm `update` for the columns beyond the block. Its bits are
those of the composition: they depend on `nb`, on the `kc` of `update` and
for the lower triangle on `panel`, whose vectorized TRMM with the adjoint
from the left accumulates in lanes. The bound is the forward bound of the
theory from the residual of TRTRI and the error of the product, whose
depth is that of the reference product of a block or its TRMM plus that of
GEMM over the columns beyond it. On a Xeon W-2145 the default takes up to
1.5 times as long as OpenBLAS up to order 256 and up to 4.5 times as long
at order 1024, for the reason of TRTRI.

POTRS and GETRS solve with the factors of POTRF and GETRF for a matrix of
right-hand sides, as LAPACK does: POTRS by two TRSM calls with the factor
and its adjoint, GETRS by the interchanges of the rows of `B` in the order
of `ipiv`, TRSM with the unit lower and the upper triangle, and for the
transposed flags the transposed solves in the other order followed by the
interchanges in reverse. Their algorithm is that of TRSM, so the bits do
not depend on it. Pivots that are not row indices raise an error before
any write; a zero diagonal element of a factor gives infinite or NaN
elements, as in TRSM. The bound is the residual of the theory against the
factors at the sum of the depths of the two solves, with the result of the
first solve, which a test computes by that solve alone; with the residual
of the factorization it bounds the residual against the matrix.

## 4. Open work

Each item keeps the bits of the existing algorithms unless it says otherwise;
an item that changes association is a new explicit algorithm with its own
reference, depth bound and tests (section 5). Performance items are measured
with the harness before and after the change.

### 4.1 Measurements to repeat

- Compare every kernel with OpenBLAS and MKL on an x86 host and with OpenBLAS
  on an Apple M1, at one thread and with several callers, and restate the
  results in the README; no current record exists.
- Re-measure the profile tables of `src/tuning.jl` (tiles, row blocks, GEMM,
  rank-k and TRSM thresholds) on the current kernels, and extend the NEON
  sweeps to strides, alignments, scalars and transpose variants, to a second
  AArch64 CPU and to concurrent callers. Validate caller-weighted ComplexF32
  row blocks on held-out shapes. A profile needs held-out shapes, numerical
  checks and a bounded worst-case slowdown.
- Implement the reserved cache-block sweep of `bench/tune_gemm.jl` for `mc`,
  `kc`, `nc` and the thresholds, with several caller counts; `kc` stays
  explicit because it changes the association. Report image size and
  first-call compilation alongside throughput.

### 4.2 Performance

- **Factorization panels.** The blocked `potrf!` computes the elements
  below each pivot of its panel (lower) or to its right (upper) by vectors,
  in the order of the scalar panel: at order 64 a lower Float64
  factorization took 15 us against 39 us, where OpenBLAS took 12 us, and at
  order 256 269 us against 600 us; the upper panel loads its terms along the
  rows one element per lane and took 22 us against 34 us at order 64. The
  panel of `getrf!` computes the elements on and below the diagonal of each
  column and divides them by the pivot by vectors of rows: at order 512 a
  Float64 factorization took 4.9 ms against 9.1 ms, where OpenBLAS took
  3.3 ms; the elements above the diagonal, a triangular solve of the block,
  the pivot search and the row interchanges remain scalar.
- **QR.** The blocked form is slower than the unblocked vectorized form below
  order 96; a size rule between them is an explicit algorithm, since their
  bits differ.
- **TRMM.** The left product with `op(A) = A` runs the column form of TRMV
  on 4 columns of `B` at once, which reads `A` once per 4 columns: at order
  1024 a Float64 product took 49 ms against 168 ms, where OpenBLAS took
  16 ms. The right side accumulates blocks of 4 vectors of rows (2 for a
  complex type) of 4 output columns in registers over all their terms in
  the order of the column form: at order 1024 a Float64 product took 57 ms
  against 162 ms. The transposed left form runs the inner products of TRMV
  on 4 columns of `B` at once for a real type, 55 ms against 168 ms; for a
  complex type it took longer than one column at a time and still reads
  `A` once per column of `B`. No form reuses a block of
  the triangle in cache across blocks of `B`, as packing would, which
  requires blocks of the inner dimension and so another order. The blocked
  TRTRI spends most of its time in TRMM from order 512.
- **SYMM and HEMM.** The unpacked tiles load the other triangle of `A` one
  element at a time, and its broadcast elements on the right take the branch
  of the view one at a time: about 2.5 times the packed time on the left
  and 5 times on the right at order 200. A loader that transposes blocks of
  the stored rows in registers, as the transposed TRSM tiles do, would load
  it by vectors.
- **SYMV and HEMV.** The sequential sum of each column's own element runs one
  element at a time; a faster form must keep that order. Compare with `gemv!`
  on a dense copy and check spills.
- **SYR, HER, SYR2 and HER2.** The columns of the triangle are updated one at
  a time, but the update is bound by the bandwidth of the triangle: at order
  2000 a Float64 `syr!` took 1.0 ms, half of `ger!` and as long as
  OpenBLAS, and `syr2!` 1.2 ms; groups of columns would gain little.
- **Level 2 remainders.** The leftover columns of transposed and
  column-streaming GEMV run one at a time; one group of `n mod U` columns.
  TRSV with `op(A)` transposed and a strided `x` runs the reference loops,
  since the tiles of `trsm!` store `x` by its address.
- **Strided operands of products.** With a workspace that holds the packed
  blocks, the `BySize` of `gemm!` packs an `A` or `B` without unit-stride
  columns at every size; the rank-k products and `trsm!` still run the
  reference loops on such operands below their packing thresholds.
- **Small outputs with long inner dimensions.** One fused chain per element
  of `C` limits products whose output is smaller than a tile; overlapping the
  `kc` blocks would change the association and is a new algorithm.
- **Rank-k diagonal tiles.** Packed crossings use one lane tile only for
  complex tiles of two vectors; real tiles and other row counts still run
  one-vector pieces. Re-measure the x86 rank-k thresholds afterwards.
- **GEMM NN form.** With the default tile the NN form takes longer than NT at
  small and medium orders on x86 and AArch64; the cause is not isolated.
- **TRSM.** Multi-column transposed left tiles read `op(A)` one element at a
  time; a W×W register transpose, as TRSV uses, and a check of the AVX-512
  left row-solve spills.
- **Packing selection.** Both-transposed GEMM shapes are poorly modeled by one
  set of lower bounds; compare a small shape rule, and partial packing only
  where it removes measured excess copying.
- **Profile measurement.** `measure_gemm_profile` has no stability margin
  that favors the earlier tile, and times row blocks at power-of-two strides.
- **Smaller candidates, measured first.** The GEMV column form over row panels
  for tall `A`; lane-width masks in `rget_partial`; single loads in complex
  gathers; a bound on the `nrm2_has_small` scan; the complex IAMAX shuffles;
  shared B broadcasts for row-block tiles of several vectors; vectorized
  tails of the TRSV and TRMV column forms.
- **Compile cost and image size.** The inferred code of the inline helpers,
  with `trsm_solve_left!` the largest group, dominates the image; candidates
  are fewer inline forwarders in the tile code, one generated substitution
  direction, fewer narrow column tiles, and type parameters only for the
  costly forms. Profile first-call latency is open, and `bench/budget.jl` has
  no case per flag pair of a profile, no committed baseline and no failure on
  growth. Preferences that select the image contents are an option.

### 4.3 Kernels and interfaces

- Level 3 tails: `trsm!` with two to four right-hand sides on the left
  costs as much as with four, since a tile solves its columns together; a
  complex row on the right takes the tiles, since `trsv!` orders the
  factors of its products the other way. The complex left solve divides
  the columns of a tile in chunks of a power of two of lanes: a ComplexF32
  tile of 3 or 6 columns on vectors of 3 or 6 lanes took five times as long
  as one of 4. A ComplexF64 solve of two to four columns of order 256 and
  more took up to 1.5 times as long as `trsv!` on each column, which
  streams the columns of `A`, where a block of rows reads 64 bytes of each
  earlier column; a rule for it would depend on the cache sizes.
- Widening exists for the dot products, `gemv!`, the tiled products
  (`gemm!`, `symm!`, `hemm!` and the rank-k products), `trsm!` and
  `trmm!`, which copy `A` and `B` in their workspace, and `trsv!` and
  `trmv!`, which copy `x`; `trsv!` with `op(A)` transposed solves the copy
  with the tiles of `trsm!`, which read `A` through a converted transposed
  panel: for Float16 storage of order 1000 it took 84 us against 990 us for
  the widened reference, and 41 us for `op(A) = A`. `symm!` and `hemm!`
  with a workspace pack at every size, widened or not; without one the
  unpacked tiles read the symmetric panel converted. `Core.BFloat16`
  has no conversions in Base and BFloat16s.jl defines no `fma`, so with
  BFloat16s loaded the widened reference computes on BFloat16 arrays, which
  the tests check for the BLAS kernels with `Widened{Float32}`; the
  factorizations reject a BFloat16 compute type. BFloat16s rounds Float32
  to nearest even on every machine, and Float64 by the `fptrunc` of the
  target, which on x86-64 rounds through Float32. SIMD.jl has no BFloat16
  lanes, so the widened vectorized and tiled paths load them by integer
  shifts, exactly to Float32, and store them rounded to nearest even
  (`load_lanes`, `store_lanes`), with a compute type of Float32 only. The
  complex type of BFloat16 is not supported.
- Banded and packed-storage BLAS, each with its own storage mapping and a
  name without "Packed", when a caller needs them.
- Triple products, in this order of priority: the congruence update, the
  diagonal-weighted products, the cross-basis product and the products with
  a solve. Each is first a composition of existing kernels with a stated
  order, its intermediate in the compute type in the workspace; a fused or
  re-associated form is a separate explicit algorithm with its own bits.
  The names and contracts, which exist in the composition below, with a
  required workspace that holds the intermediate:
  - `sycong!(uploC, trans, uploA, α, A, U, β, C, ws[, alg])` and
    `hecong!(...)`: the congruence `C = α op(U) A op(U)ᴴ + β C` on the
    triangle `uploC` of `C`, with `A` symmetric (`sycong!`, transposes,
    also complex symmetric `A`) or Hermitian (`hecong!`, adjoints, real `α`
    and `β`, real diagonal of `C`) given by its triangle `uploA`. `trans =
    'N'` gives `U A Uᴴ`, the low-rank expansion `U D Uᴴ` of a density
    matrix, and `'T'`/`'C'` gives `Uᴴ A U`. The default composition is
    `Y = A op(U)ᴴ` by `symm!`/`hemm!` into an `m × n` intermediate of the
    workspace and the triangle `α op(U) Y + β C` by `gemmt!`, `2m²n + mn²`
    flops. Only one triangle is computed, so the result is exactly
    symmetric or Hermitian; `β == 0` does not read `C`, `α == 0` reads
    neither `A` nor `U`. A panel driver can later hold `m × b` columns of
    `Y` instead of all of them. The split `A = H + Hᴴ` with `H` the
    strict lower triangle plus half the diagonal gives `Uᴴ A U = Uᴴ Y + Yᴴ
    U` for `Y = H U`, a `trmm!` and a `syr2k!`/`her2k!`, `m²n + 2mn²` flops:
    fewer for a tall `U`, more for a wide one. It is an explicit algorithm
    only, measured against the composition, and never a stored half
    diagonal: in Float16, `A = [2⁻²⁴]` and `U = [2¹²]` give `Uᵀ A U = 1`,
    while `A/2` rounds to zero; halving after widening while packing, with
    a stated underflow policy, avoids this, and odd integer diagonals rule
    it out for integer types. `congruence!(α, A::Symmetric/Hermitian, U, β,
    C)` can forward to the flag forms.
  - `syrkw!(uplo, trans, α, A, d, β, C, ws[, alg])`, `herkw!(...)` and
    `gemmw!(transA, transB, α, A, d, B, β, C, ws[, alg])`, which exist: the
    diagonal-weighted products `op(A) D op(A)ᵀ` and `op(A) D op(B)` with
    `D = Diagonal(d)` along the inner dimension, for weighted least
    squares, quadrature and weighted overlaps, as the weighted copy
    `D op(B)` in the workspace, each element `scale(d[p], b)` rounded once,
    followed by `gemm!` or `gemmt!`; signed and, except for `herkw!`,
    complex weights are allowed, without square roots. Weighting while
    packing would remove the copy and keep these bits.
  - `gemm3!(order, transV, transU, α, V, A, U, β, C, ws[, alg])`, which
    exists: the cross-basis product `op(V) A op(U)`, as two `gemm!` calls
    with the intermediate in the workspace (`gemm3_workspace_size`). The
    association changes the bits, so it is the argument `order`, `'L'` or
    `'R'`, and `gemm3_order(m, p, q, n)` gives the order with fewer
    multiplications, a rule that depends only on the dimensions.
  - `sy2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws[, alg])` and
    `he2cong!`, which exist: the paired form `α Vᴴ A U + ᾱ Uᴴ A V + β C`
    for `he2cong!`, and `α Vᵀ A U + α Uᵀ A V + β C` with transposes and `α`
    on both terms for `sy2cong!`, the tangent of a congruence with fixed `A`
    for dual numbers, as
    `symm!`/`hemm!` into the workspace of `sycong_workspace_size` followed
    by `syr2k!`/`her2k!`.
  - `pocong!(uploC, uploF, α, F, U, β, C, ws[, alg])`, which exists: `α Uᴴ
    A⁻¹ U + β C` for a Cholesky factor `F` of `A`, as `Y = F⁻¹ U` (or
    `F⁻ᴴ U` for an upper factor) by `trsm!` on a copy of `U` in the
    workspace and `α Yᴴ Y + β C` by `herk!`, the Schur-complement update
    without forming an inverse.
  - `sygst!(itype, uplo, A, B, ws[, alg])` and `hegst!`, which exist: the
    two-sided triangular solve `L⁻¹ A L⁻ᴴ` of the generalized
    eigenproblem (`itype` 1) and the products `Lᴴ A L` (2, 3), with the
    LAPACK names, as two calls of `trsm!` or `trmm!` on the full matrix of
    `A` in the workspace. `hegst!` takes the factor of `potrf!`; the
    complex `sygst!` takes transposes, so its factor represents `B = L Lᵀ`
    or `Uᵀ U`, a factorization that `potrf!` does not compute, and with the
    factor of `potrf!` it does not reduce the problem with that `B`. The
    LAPACK reduction with `hemm!` and `her2k!` on the triangle halves the
    multiplications and would be a separate algorithm with its own bits.
- Typed intermediates. The compositions keep their intermediates of the
  compute type in the byte workspace (`workspace_matrix`), which cannot hold
  a type with references, such as BigFloat; they raise an `ArgumentError`
  for such a compute type before any write (`check_bits_intermediate`). A
  form that takes the intermediates as caller-owned arrays of the compute
  type, beside the byte scratch of packing, would lift this; it must not
  hide references from the garbage collector behind raw pointers.
- Derivatives. Dual numbers of ForwardDiff run the reference kernels, which
  gives forward mode at scalar speed and no reverse mode. The kernels for
  derivatives are, like the triple products, compositions of existing
  kernels with a stated order, so a gradient has the same bits on every
  machine, which differentiating the vectorized code by a tool would not
  give: the order of its sums would be the tool's.
  - Convention. For a real loss `L`, the cotangent `X̄` of an array `X`
    satisfies `dL = Re Σ conj(X̄[i, j]) dX[i, j]`, the convention of
    ChainRules, so that for `C = α op(A) op(B)` the cotangent of `op(A)` is
    `conj(α) C̄ op(B)ᴴ`. A conjugate without a transpose, which the flags
    of the BLAS cannot state, is applied by conjugating the operands or the
    output in place, which is exact, or by a transposed copy of the output
    in the workspace; the steps are part of the stated order.
  - Pullbacks for reverse mode, which accumulate into the cotangents of the
    inputs with a `β` as the BLAS products do, `β == 0` not reading them.
    These exist, with their workspace queries, and so do
    `symm_pullback_a!`, `symm_pullback_b!`, `hemm_pullback_a!`,
    `hemm_pullback_b!`, `syrk_pullback!`, `herk_pullback!`,
    `trmm_pullback!`, which takes the `B` of before the call,
    `potrf_pullback!`, `potrs_pullback!`, `getrf_pullback!`,
    `getrs_pullback!`, `trtri_pullback!`, `potri_pullback!`
    and `geqrf_pullback!`, whose docstrings state their compositions:
    `gemm_pullback_a!(transA, transB, α, B, C̄, β, Ā, ws[, alg])` and
    `gemm_pullback_b!(transA, transB, α, A, C̄, β, B̄, ws[, alg])`, one
    `gemm!` each with the algorithm `alg`;
    `trsm_pullback!(side, uplo, transA, diag, α, A, X, X̄, β, Ā, ws[, alg])`
    for `X` the result of `trsm!`: `Y = op(A)⁻ᴴ X̄` (`'L'`) or
    `X̄ op(A)⁻ᴴ` (`'R'`) by `trsm!` on `X̄` in place, the stored triangle of
    `Ā` plus the cotangent of `op(A)`, `-Y Xᴴ` or `-Xᴴ Y` mapped to `A`, by
    `gemmt!`, only the strict triangle for a unit diagonal, and then
    `X̄ = conj(α) Y`, the cotangent of `B`, scaled in the compute type of
    the call and rounded once. Its algorithm is
    one algorithm of `trsm!` and `gemmt!`, as for `pocong!`: every
    algorithm of `trsm!` gives the bits of its reference, so only the
    product's algorithm states an association. With `α == 0`, `A` is not
    read, as `trsm!` does not read it.
    The cotangents of the scalars are compositions that the guide states
    once, not kernels: for `C = α P + β C₀`, that of `α` is `dotc(P, C̄)`
    and that of `β` is `dotc(C₀, C̄)`, the real part for a real scalar; for
    `trsm!`, `P` is the solution with `α = 1`, `B op(A)⁻¹` on the right.
  - Cotangents of structured arrays and branches: a stored element off the
    diagonal of a symmetric or Hermitian matrix stands for two elements, so
    its cotangent collects both, and a Hermitian diagonal, of which the
    kernels read the real part, has a real cotangent; the pullbacks of the
    factorizations differentiate the branch of the forward call, the pivots
    held fixed, as dual numbers do.
  - The pullback of `geqrf!` takes the cotangents of the stored factors,
    `R` and the reflectors, and of `tau`, as Enzyme supplies them, and
    reverses the column steps with level 2 kernels, reconstructing the
    state of each step from `A = H_1 ⋯ H_k R`; a reflector with `tau[j] ==
    0`, the branch that leaves its column, stays the identity. A blocked
    form, in the compact representation of the blocks, is an optimization
    to measure. The pullback of a rectangular `getrf!` adds to that of the
    leading block the terms of the rows of `L` below it (`m > n`) or the
    columns of `U` right of it (`m < n`), one `trsm!` and two `gemm!`
    calls. The pullback of `potrf!` forms `Φ(Lᴴ L̄) + Φ(Lᴴ L̄)ᴴ`, whose
    diagonal is not halved, and halves only the diagonal of its result, a
    rounding that is exact unless the result is subnormal. The level 1 and
    level 2 pullbacks are short compositions, added when a caller needs
    them.
  - Tangents for forward mode on separate arrays: the value arrays and one
    tangent array per direction, for example `dC = α (dA B + A dB) + β dC₀`
    with `α` and `β` fixed, as two `gemm!` calls per direction in a stated
    order; active scalars add `dα A B + dβ C₀`. Several directions must keep
    a separate axis: concatenating them along the inner dimension sums
    them. A batch stacks directions along an output axis and combines the
    contributions of each direction apart; one product for all of them needs
    block structure or duplication and is an optimization to measure. Their
    bits differ from those of the dual numbers, which stay the reference of
    the tests.
  - An Enzyme extension with forward and reverse rules that call these
    kernels; it exists for the vector kernels, `iamax` inactive, the
    matrix–vector kernels, the batches, the matrix kernels, the triple
    products,
    `potrf!`, `potrs!`, `getrf!`, `getrs!`, `trtri!`, `potri!` and
    `geqrf!` (`InnerBLASEnzymeCoreExt`, on EnzymeCore), with active scalars, tested against finite differences
    by EnzymeTestUtils. A reverse rule saves the inputs that the call
    overwrites or that Enzyme reports as overwritten later and that its
    pullback reads, such as `C` for the cotangent of `β`; that memory
    belongs to the rule, above the kernels, which allocate nothing. Enzyme,
    not ChainRules: the kernels mutate, which Zygote does not support.
    Enzyme cannot differentiate the vectorized code itself: without a rule
    it fails to compile the derivative of `dot` and stops the process on
    `gemv!`, so every kernel that a caller differentiates needs one. The
    rules of the triple products differentiate their chains of factors by
    the product rule with `gemm!`, without public pullbacks: a pullback
    kernel of each with a stated composition follows when a caller needs
    one outside Enzyme. The wrapper forms take the rules of their flag
    forms, with the overwritten arguments mapped to the positions of the
    flag form. A width above one, several directions in one call, runs
    the rule of width one per direction, the arrays of the call restored
    between the runs: one call per direction, where a rule that took all
    directions at once could share the primal call and the products, an
    optimization to measure. `sumsq` returns scaled accumulators,
    whose derivative depends on the accumulator that takes each element,
    and its rule waits for a caller; the calls on the packed operands of
    `pack_b` and `pack_triangle`, which hold bytes, have no rules, and
    `rotg`, scalar code, needs none.
  - Tests: each pullback against its stated composition bit for bit, and
    the consistency of forward and reverse mode, `Re⟨C̄, J Ȧ⟩ = Re⟨J* C̄,
    Ȧ⟩`, with the tangent `J Ȧ` from dual numbers on the reference kernel,
    within the bounds of the composed kernels. Vectorized kernels on dual
    element types are not planned while the tangent kernels serve forward
    mode. Derivatives of eigendecompositions need an eigensolver, which the
    package does not have.

### 4.4 Tests

- Generate from the kernel contract table the remaining cross-cutting checks:
  the default call against the call with `default_algorithm`, allocation, GC
  frames, concurrent calls, the workspace offset and guard protocol, the
  exceptional values and the scalar rules. Until then, add the symmetric,
  triangular-product and factorization kernels to the guard-page reads, the
  workspace tests, the exceptional-value tests and the GC-frame items.
- Static checks: JET reports of method errors and runtime dispatch on the
  entry points, a lint of `src/` for `muladd`, `@fastmath`, `@simd` and
  reassociating sums, and IR checks of every reduction.
- A seeded differential fuzzing item behind a test argument, run weekly, over
  shapes, layouts, odd tiles, small blocks and scalars, with the NRM2
  group-kind oracle and `Nrm2Sequential` at other parameters.
- Committed digests of `dev/hash_outputs.jl`, checked in CI on x86 and on
  AArch64 and tied to a version of the arithmetic contract, so that the
  cross-machine promise has a test.
- More layouts in the test catalogue: complex reinterpretations of real
  matrices, `Memory`, read-only arrays, reversed and zero strides, with an
  allocation check per kernel over the variants.
- Projection checks of large products in the tests and the harness.
- A static check that default and table tiles fit the register budget or are
  listed exceptions.
- One table of precompiled calls that the workload and its reuse test share;
  a check of documentation links.
- A shorter push suite: a pinned profile in the per-push `Tuned` items and
  reduced tile grids on push, the full grids weekly.

### 4.5 Harness and CI

- Suites for `trsm!`, `trsv!` and `trmv!`: both sides, all flags, narrow and
  wide `B`, power-of-two and odd leading dimensions.
- The weekly smoke run of the `symm`, `triangular` and `factorization`
  suites, uploaded records and reports, and a budget gate.
- One declared output per benchmark kernel instead of per-method overloads
  of `output_bytes`; a record schema version with a validator and an
  end-to-end test of `bench/run.jl`; the stream kernels of
  `bench/calibration.jl` take pointers inside `GC.@preserve`; the library
  backend scales a complex vector by a real scalar with `zdscal`/`csscal`.
- Cold-cache operand rings and further backends in isolated processes with
  verified one-thread operation.
- CI jobs for the codegen items with named targets, an AArch64 tier, and a
  weekly run against the lower compatibility bounds of the dependencies.

### 4.6 Documentation and release

- The README states the supported platforms, the CI coverage and the
  floating-point environment rule.
- Deployment of the Documenter site: the Docs workflow deploys to the
  gh-pages branch on a manual trigger, which needs GitHub Pages enabled for
  that branch.
- Registration: a version, a NEWS file and citation metadata.

### 4.7 Research directions

Distinct arithmetic contracts (dot-form GEMM, compensated and binned sums,
an optional relaxed algorithm), each with its association, depth bound and
reproducibility limits stated and without changing the defaults; a
deterministic threading layer as a separate package; a per-caller
cache-blocking planner; machine-checked depth counts; a scaled complex
division option; matrix hardware such as Arm SME; small fixed-size products
with a portable contract; and package images without inlining-only IR in
Julia itself.

## 5. Rules for changing a kernel

The design uses explicit algorithms, fixed portable defaults, caller-owned
workspace and separate setup-time tuning. A change keeps these boundaries and
the following rules.

1. Every existing algorithm gives the same bits for every input, except the
   sign and payload of NaN results. A change of bits is a new explicit
   algorithm or parameter that states its association, its depth bound and
   its reproducibility limits, with a reference implementation and tests.
2. `default_algorithm` and `Tuned()` never return a widening algorithm or
   another algorithm whose bits differ from the documented default, and a
   call with the queried workspace gives the bits of the call without one.
3. The `β == 0` decision precedes every load of the output, and a complex
   store selects each real component against its constant (`finish`), never
   a composite constant against a loaded value.
4. No type parameter is added to `Unpacked`, `Packed`, `BySize`, `Sided` or
   `RegisterTile`, and matrix structure stays a run-time value below the
   entry points: further type parameters multiply the specializations of
   the largest compiled groups. Inside a kernel, composed kernels are called
   through their internal entries with flag objects, so that each call
   compiles only the flags it uses.
5. The package image and the first-call compilation do not grow without a
   measured gain. `test/specialization_tests.jl` bounds the specializations
   of the product drivers and tiles, and `bench/budget.jl` measures the
   image, the loading and the first calls.
6. Internal names that `test/`, `dev/` or `bench/` use keep their names and
   signatures, or change in the same commit as every user.

A change that must keep the arithmetic, such as a move of code or a new
caller of existing kernels, shows identical normalized listings of every
public kernel and of the internal kernels (`dev/asm.jl --normalize all all`
on the two checkouts, compared file by file) and identical output hashes
(`dev/hash_outputs.jl`). Two listings can differ only in the numbering of the
GC-root slots of a kernel that roots two views, with the same instructions.
A new kernel joins the listing tool (`KERNELS` and `kernel_code` in
`dev/asm.jl`), the precompile workload and its test, the kernel contract
table, a harness suite, and the tables of this guide, the README and the
docstrings, in the same commit.

Use `src/algorithms.jl` and kernel default methods as the source of truth for
parameters, and `src/tuning.jl` for profile tables. Documentation explains
units, selection rules and arithmetic consequences without duplicating every
threshold. The README introduces the API; docstrings define call contracts;
this guide maps implementation, measurement and open work; the theory derives
models and bounds, independently of machine-specific timings. A
documentation change checks API signatures, algorithm defaults, workspace
queries, harness options, CI coverage and theory assumptions against their
implementations, and describes the current system without its history.

Open design questions need evidence:

- Which workloads justify additional specializations or precompiled profiles?
  Measure first-call and package-image costs as well as steady-state gains.
- Can one portable register budget account for scalar broadcasts and compiler
  splitting consistently across x86 and AArch64? Use generated code and the
  multi-machine default sweep before changing reduction defaults.
- Can additional layout-specific fast paths preserve the same arithmetic?
  Require bitwise comparison with the selected algorithm across layouts,
  including transposed TRMV's lane grouping.
- Which additional element types justify optimized paths? Preserve generic
  correctness and the arithmetic-dependent allocation contract.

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
