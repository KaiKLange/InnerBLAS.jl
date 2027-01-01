# Compilation and startup

InnerBLAS separates code generation from algorithm selection. Julia compiles
native code for the configured target. An InnerBLAS algorithm describes the
arithmetic schedule, tile and blocking parameters; a named profile or an
explicit measurement chooses those parameters.

## When work happens

| Stage | Work |
|:--|:--|
| Package precompilation | Compile the core calls for the configured element types (all four BLAS types by default). The x86-64 workload exercises the tile timer but saves no choice. |
| Package loading | Load a compatible image. No workload or profile measurement runs. |
| Application setup | Choose an algorithm, allocate workspace, optionally prepack operands, and warm the actual signatures. |
| Kernel entry | Check arguments and select from existing drivers using explicit parameters, dimensions, layout and workspace. On x86-64 a plain GEMM without a workspace can time two tiles once per BLAS type. |
| Inner loops | Execute a concrete implementation without tuning or profile lookup. |
| First use outside the core set | Compile the missing argument or algorithm specialization. |

Julia may rebuild an absent or incompatible package cache during loading.
Changes to source, dependencies, compilation preferences and code-generation
settings can require a different cache. InnerBLAS does not initiate tuning at load time, but Julia may still need to
compile code during `using InnerBLAS`.

With an explicit profile, a workspace and literal flags, the `trsm!` entry
passes the side and transpose operation to the solver as types. A caller
can warm the combination it uses. Calls with flags known only at run time
can compile additional combinations. Triangle and diagonal flags are values
shared by both cases.

For a real 64-byte tile with four vectors per column, six columns and
two inner steps, left substitution uses one vector per column in the final
group of fewer than six columns. A full group still uses the original tile.
This limits the number of compiled row counts for each group width and
keeps the substitution order. A 16-column single-vector left tile with one
inner step uses groups of up to eight columns after the full groups. This
avoids compiling separate solves for widths nine to fifteen.

## Core coverage and optional compilation

The [precompile workload](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/src/precompile/workloads.jl)
lists the exact calls compiled into the package image. Fresh-process tests
exercise the same signatures with other dimensions and scalar values.
A new combination of array types, flags, scalars or policies can still
require compilation.

| Calls | Examples of covered signatures |
|:--|:--|
| Vectors | Dense reductions and updates, `sumsq`, `axpy_dot!`, and selected operations on matrix rows and columns |
| Matrix–vector operations | GEMV on whole columns and column views, SYMV and HEMV, and workspace-backed rank updates and triangular operations on vectors and matrix rows |
| Matrix operations | Dense products, triangular solves and factorizations, GEMM, SYRK, POTRF and GETRF on selected views, and TRMM with workspace |
| Explicit `Fast()` | Selected dot products, NRM2, ASUM, AXPY, GEMV, SYMV, HEMV, TRSV, TRMV, GEMM, TRSM, GETRF and POTRI |
| Float32 and Float64 | Right TRSM with the explicit NEON profile, transposed left TRMM with `Fast()` and `Fast(trmm_pack_columns=32)`, SYCONG, GEMM3, SYGST (problem types 1 and 2) and the POTRF pullback |
| Float64 only | Untransposed `gemmw!` with workspace, Float64 weights and Float64 scalars |

Several Level 3 operations share compiled drivers. Compositions use a common
strided representation for matrices, unit-range views and matrices in a
workspace. Level 3 entry points can use that same representation when an
operand is a view or workspace matrix. Calls on plain matrices retain their
`Matrix` drivers. A new view type, such as a view with a step range, can
therefore compile an entry wrapper on first use even if its inner kernel
is already available.

Fixtures and factor copies are prepared outside the compiled kernel calls.
Private build scopes clear their fixture bindings before the image is saved,
so the image does not retain operand arrays.
Each call runs at top level under PrecompileTools; the catalogue does not
produce a large specialized function containing the whole workload.

The same catalogue supplies budget probes for the explicit triangular choices,
other profiles, profile measurement, widening and a triple product. Optional
probes beyond the declared core are not added to the package image.
Generic element types, additional layouts,
profiles, precision combinations and differentiated callers may compile on
first use. Loading the EnzymeCore or ForwardDiff extension does not run a
measurement or warm its entire method set.

To precompile only selected element types, add the following to the active
application project's `LocalPreferences.toml` and start a new Julia process.

```toml
[InnerBLAS]
precompile_types = ["Float64"]
```

The list accepts `Float32`, `Float64`, `ComplexF32` and `ComplexF64` in any
order. An empty list skips all type workloads. Remove the key to restore the
four-type default. Julia selects a compatible cache for the preference and
builds one when necessary. Other types still compile on demand.

Julia can keep separate images for different compiler settings. For
example, changing the bounds checks, debug level, inlining or CPU target
can require another build. On Julia 1.13, `Pkg.test` inherits the current
session's bounds setting unless you override it in `julia_args`. A test
run with forced bounds checks can therefore require its own image.

The preference above also applies when a package that depends on InnerBLAS
runs its tests. In a [generic x86-64 test on a Xeon W-2145](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/doc/history/ci_runtime_observations.md#linux-push-run-on-2-december-2026),
the Float64-only image took 236 seconds to build and occupied 133 MB.
The complete test command peaked at 2.6 GB of resident memory. The default
image for the four types took about 17 minutes on the same machine, with a
peak of 9.7 GB of resident memory and a library of 0.67 GB
([record](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-20_x86_fast_gemm/README.md#builds)).
Build costs depend on the target, Julia version and source revision.

For development, the existing PrecompileTools preference
`precompile_workload = false` disables the core workload. Restore it before
checking image reuse. Preferences affect cached coverage; they do not change
numerical defaults or choose a measured profile.

## Preparing an application

Resolve expensive selection before the worker that makes repeated calls.
Pass the concrete algorithm across a function boundary so Julia can
specialize the worker on its type.

```julia
using InnerBLAS
const IB = InnerBLAS

function product!(alg, A, B, C, ws)
    IB.gemm!('N', 'N', one(eltype(A)), A, B, zero(eltype(C)), C, ws, alg)
end

# This example explicitly requests the NEON table. Select a table appropriate
# to the intended code, or opt in to measurement with IB.tuned_profile(Float64).
profile = IB.gemm_profile(Float64, :neon)
alg = profile.bysize
A, B, C = ones(64, 64), ones(64, 64), zeros(64, 64)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, 64, 64, 64, alg))
product!(alg, A, B, C, ws) # Warm the actual entry, layout, scalars and algorithm.
```

Profile measurement can allocate and compile candidate kernels. `Fast()`
selects schedules without measuring them. `Tuned()` measures lazily, caches a
profile per process and resolves it at each call; that resolution can require
dynamic dispatch and scalar boxing. Resolve the concrete algorithm before a
repeated loop and pass it through a function boundary.

Warm each signature the application will use. A warmed character-form GEMM
can still require compilation for a new wrapper, view, precision or derivative
signature. For example, `view(A, 1:2:m, 1:n)` and `view(A, 1:2:m, 1:1:n)`
select the same elements but have different column index types. If both
steps vary, using a step range for both indices can let calls reuse one
specialization across step values. Unit ranges can take a faster path when
the layout permits it. Warmup only compiles code for the current process.

For persistent application-specific coverage, put representative calls in a
local startup package's PrecompileTools workload. Use explicit profiles there:
a profile measured during precompilation describes the build host, which can
differ from the host that later loads the image. Select only the element types,
layouts and algorithms the application needs, then measure the resulting image
size, loading time and first-call latency. A custom application sysimage is
another option when package versions are stable. Historical examples of these
costs are recorded in the [manual measurement notes](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/prose_manual_notes.md#tuned-dispatch-and-application-images).

## Specialization and CPU targets

Keep compute/storage types, vector widths and register tiles specialized where
that improves the inner loop. Keep dimensions, cache block sizes, thresholds
and scalar values as runtime data. A value such as the inner block size can
change rounding without needing to be a type parameter. Scalar kinds and
triangle/diagonal flags share compiled drivers where the existing runtime
branches suffice. Do not multiply these dimensions through every wrapper.

Julia's `JULIA_CPU_TARGET` controls image generation; `-C` controls session JIT
targeting. A host feature query does not identify every code variant in use.
Julia handles compatible native-code selection. InnerBLAS leaves algorithm
selection to the supplied algorithm, with first-use selection for lazy policies and plain x86-64 GEMM. Tuning parameters and native-code
caches have different validity requirements.

Runtime character flags can cause an explicit GEMM algorithm to compile all
operation pairs. Typed matrix wrappers can limit it to the requested pair.
A function boundary alone does not guarantee that inference stops at that
boundary. Keep any deliberate dynamic dispatch outside the hot loop, and
check compilation as well as warmed execution before changing the boundary.

## The package image

InnerBLAS sets one image thread for its own precompilation. The workload,
Julia version, target, debug information and bounds-check setting affect
image size and build cost. Heap compression can trade file size for work and
resident memory at load time. A debug-level change can require a separate
cache for applications using another setting. For measured costs, see the
[workload comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/prose_manual_notes.md#xeon-precompile-workload-costs-in-november-2026) and the
[Xeon image study](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-11-26_image_size.md).
The [M1 compression comparison](https://github.com/KaiKLange/InnerBLAS.jl/blob/main/bench/results/2026-12-17_m1_compilation_followup/README.md#heap-compression)
measures disk size, loading time and resident memory separately.

`JULIA_MAX_NUM_PRECOMPILE_FILES` limits the number of cached instances of
a package. The default is ten.

## Measuring the costs

`bench/budget.jl` records image construction and size, loading, fixture/setup
time, first and second call times, and Julia's cumulative compilation counters.
The parent starts the build in a temporary depot without importing InnerBLAS.
The record reports the image's configured `precompile_types` separately from
the `--eltypes` selected for the probes.
Its rows distinguish profile resolution, combined selection and execution,
and calls with an already prepared profile. Second-call timings include
public dispatch overhead and are not throughput benchmarks.

The optional `bench/compilation_ad.jl` probe runs in an environment containing
Enzyme. It separates package loading, Enzyme loading, primal preparation and
the first and second differentiated calls. Julia's compilation counter does
not account for every Enzyme LLVM pass; the wall times include that work.
Application AD workloads need their own probes for modes, activity annotations,
tangent widths and caller functions.

Budget limits are explicit command-line inputs. Zero disables a limit. A run
writes its record before reporting a failed limit; an exceeded budget is not
a successful performance result. Set limits from comparable records on the
same target and settings. Forced bounds checks, coverage and different CPU
targets can select different package images, so correctness-test latency is
not a substitute for a normal-startup measurement.

References: [Julia package images](https://docs.julialang.org/en/v1/devdocs/pkgimg/),
[CPU targets](https://docs.julialang.org/en/v1/manual/environment-variables/#JULIA_CPU_TARGET),
[PrecompileTools workloads](https://julialang.github.io/PrecompileTools.jl/stable/),
and [application sysimages](https://julialang.github.io/PackageCompiler.jl/stable/sysimages.html).
