# Compilation and startup

InnerBLAS separates code generation from algorithm selection. Julia compiles
native code for the configured target. An InnerBLAS algorithm describes the
arithmetic schedule, tile and blocking parameters; a named profile or an
explicit measurement chooses those parameters.

## When work happens

| Stage | Work |
|:--|:--|
| Package precompilation | Compile the declared core calls for the four BLAS element types. No tuning runs. |
| Package loading | Load a compatible image. No workload or profile measurement runs. |
| Application setup | Choose an algorithm, allocate workspace, optionally prepack operands, and warm the actual signatures. |
| Kernel entry | Check arguments and select from existing drivers using explicit parameters, dimensions, layout and workspace. |
| Inner loops | Execute a concrete implementation without tuning or profile lookup. |
| First use outside the core set | Compile the missing argument or algorithm specialization. |

Julia may rebuild an absent or incompatible package cache during loading.
Changes to source, dependencies, compilation preferences and code-generation
settings can require a different cache. The load-time policy above concerns
work initiated by InnerBLAS, not a guarantee that Julia never compiles during
`using InnerBLAS`.

## Core coverage and optional compilation

`src/precompile/workloads.jl` describes the core calls used by package
precompilation and fresh-process image-reuse tests. The workload covers the
existing native default vector, matrix and factorization entries, with their
flags and scalar kinds, `sumsq` and `axpy_dot!`, and a bounded set of `Fast()`
entries for dot, norm, ASUM, AXPY, GEMV, SYMV (with and without a
workspace), HEMV, TRSV, TRMV, GEMM, TRSM, GETRF and POTRI. For Float32 and
Float64 it also covers right-side TRSM with the explicit NEON profile and normal or
transposed flags, and workspace-backed transposed left TRMM with `Fast()` and
`Fast(trmm_pack_columns=32)`. These algorithms remain explicit inputs on every
target. It also covers the default calls on views that inner kernels of
threaded code receive: the Level 1 reductions and updates (`dotc`, `dotu`,
`nrm2`, `asum`, `iamax`, `axpy!`, `scal!` and `copy!`) on columns and on rows
of a matrix, and on a row or a column with a `Vector`; `Fast()` `dotc` on
columns; GEMV on matrix columns, and on a range of whole columns with
`Vector` operands or parts of columns; GEMM with a range of whole columns;
SYRK, POTRF and GETRF on block views; `Fast()` GEMM on block views; and the
default TRMM with a workspace. For Float32 and Float64 it covers one call each
of `sycong!`, `gemm3!`, `sygst!` with both problem types and
`potrf_pullback!`, which compile the Level 3 drivers on the canonical
matrices of the compositions; the other real compositions share most of
these drivers. A composition converts its operands, a `Matrix` or a view of
one by unit ranges, and the matrices in its byte workspace to one canonical
strided type per element type before it calls the Level 3 kernels, so that
all compositions and all such array types share one set of compiled
drivers. The Level 3 entries convert in the same way when an operand is a
view by unit ranges or a matrix in a workspace, so that views, wrappers and
the pullbacks share these drivers; calls on plain matrices keep the drivers
of `Matrix`, which convert nothing. The complex compositions compile at their
first call, in 2 to 11 s at order 48 for ComplexF64. SYR, HER, SYR2, HER2,
TRSV and TRMV with a workspace are covered on vectors and on rows of a matrix,
the strided vectors that they copy into the workspace. Other strided vector
types, such as views by step ranges, compile at their first call; they share
the inner kernels of rows, so their Level 1 first calls take about 0.1 s. The
tests use non-unit scalars and short dimensions to check reuse beyond the
build inputs. This is a signature coverage promise, not a promise that every
method of every public function is precompiled.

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

For development, the existing PrecompileTools preference
`precompile_workload = false` disables the core workload. Restore it before
checking image reuse. Preferences affect cached coverage; they do not change
numerical defaults or choose a measured profile.

## Preparing an application

Resolve expensive selection before the worker that makes repeated calls.
Pass the concrete algorithm across a function boundary. For example:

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
does not establish coverage for every wrapper, view, precision or derivative
signature. Ordinary warmup compiles code for the current process; it does not
save that code for a later process.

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
selection explicit or measured at setup. Tuning parameters and native-code
caches have different validity requirements.

Runtime character flags can cause an explicit GEMM algorithm to compile all
operation pairs. Typed matrix wrappers can limit it to the requested pair.
A function boundary alone does not guarantee that inference stops at that
boundary. Keep any deliberate dynamic dispatch outside the hot loop, and
check compilation as well as warmed execution before changing the boundary.

## Coverage costs

Each group of the workload was measured against the package image without
it, on a Xeon W-2145 with Julia 1.13.2 and one image thread
(`JULIA_IMAGE_THREADS=1`). First calls are the time of one call in a fresh
process at order 64, Float64 and ComplexF64. Image sizes of the excluded
groups come from probe packages that precompile only those calls.

| Group | Image | Build | First calls without → with |
|:--|--:|--:|:--|
| Level 1 on columns and rows, `sumsq`, `axpy_dot!`, `Fast()` ASUM and column `dotc`; GEMV on column ranges; `Fast()` SYMV and HEMV without a workspace | +23.9 MB (6.0%) | +55 s | 0.05–0.81 s → 0 |
| Real compositions: `sycong!`, `gemm3!`, `sygst!` 1 and 2, `potrf_pullback!` | +46.1 MB (11.6%) | +125 s | 30–32 s → 0 (`sycong!`), 4.3–12 s → 0 (the others) |
| Real compositions outside the group, with it | | | `sy2cong!` 0.23 s, `pocong!` 0.14 s, `syrkw!` 1.4 s, `gemmw!` 0.66 s, `Fast()` `sycong!` 0.46 s (Float64, order 48, canonical operands) |
| Not covered: Level 1 on views by step ranges | 7.5 MB | 13 s | 0.1–0.6 s; 0.1 s with the rows covered |
| Not covered: `Fast()` TRTRI with a workspace | | | 0.03–0.05 s |
| Not covered: complex compositions | | | `hecong!` 9.0 s, `gemm3!` 2.6 s, `hegst!` 5.2 s, `potrf_pullback!` 4.1 s, `pocong!` 4.7 s (ComplexF64, order 48, canonical operands) |

With both groups the image was 468.0 MB instead of 398.0 MB (+17.6%), its
build took 875 s instead of 695 s, and loading the package took 0.83 s
instead of 0.73 s (0.78 s with the first group alone). With the canonical
operands of the compositions and of views at the Level 3 entries, the image
with both groups is 449.4 MB and its build takes about 660 s, since the
compositions and views share the drivers of one operand type.

## The package image

At `e2157bf` the image of the four element types takes 857 MB on a Xeon
W-2145 with Julia 1.13.4. Its build takes 24 minutes and 12.7 GB of memory
at its peak, and `using InnerBLAS` takes 1.3 s with the file in the page
cache and adds 220 MB to the resident memory of the process. The package
builds its image with one
image thread, which it sets for its own precompilation whatever
`JULIA_IMAGE_THREADS` holds: on Julia 1.13 a build of several partitions
takes 37 GB at its peak and gives 966 MB.

Two options of the session that precompiles make the file smaller:

- `julia --compress-sysimage=yes` stores the heap of the image compressed,
  40 MB in place of 702 MB. Every process then decompresses it when it loads
  the package: 0.13 s and 520 MB of memory of its own. A session without the
  option loads such an image.
- `julia -g0` omits the debug sections, 111 MB. Only a session started with
  `-g0` loads such an image; another builds its own.

Julia keeps up to ten images of a package, for different flags and
environments (`JULIA_MAX_NUM_PRECOMPILE_FILES`).

## Measuring the costs

`bench/budget.jl` records image construction and size, loading, fixture/setup
time, first and second call times, and Julia's cumulative compilation counters.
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

References: [Julia package images](https://docs.julialang.org/en/v1.13-dev/devdocs/pkgimg/),
[CPU targets](https://docs.julialang.org/en/v1.13-dev/manual/environment-variables/#JULIA_CPU_TARGET),
[PrecompileTools workloads](https://julialang.github.io/PrecompileTools.jl/stable/),
and [application sysimages](https://julialang.github.io/PackageCompiler.jl/stable/sysimages.html).
