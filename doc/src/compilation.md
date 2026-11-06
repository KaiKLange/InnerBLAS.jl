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
flags and scalar kinds, and a bounded set of `Fast()` entries for dot, norm,
AXPY, GEMV, GEMM and TRSM. For Float32 and Float64 it also covers right-side
TRSM with the explicit NEON profile and normal or transposed flags, and
workspace-backed transposed left TRMM with `Fast()` and
`Fast(trmm_pack_columns=32)`. These algorithms remain explicit inputs on every
target. It also covers the default calls on views that inner kernels of
threaded code receive: GEMV and `dotc` on matrix columns, GEMM with a range of
whole columns, SYRK, POTRF and GETRF on block views, `Fast()` GEMM on block
views, and the default TRMM with a workspace. SYR, HER, SYR2, HER2, TRSV and
TRMV with a workspace are covered on vectors and on rows of a matrix, the
strided vectors that they copy into the workspace; other strided vector
types, such as views by step ranges, compile at their first call. The tests use non-unit scalars and short dimensions
to check reuse beyond the build inputs. This is a signature coverage promise,
not a promise that every method of every public function is precompiled.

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

A setup measurement can allocate and compile many candidates. `Fast()` does
not perform that measurement. `Tuned()` is the convenience entry that measures
lazily and caches a profile per process; passing it inside a small-call loop
can also incur dynamic dispatch and boxing. On a Xeon W-2145, an order-8
`gemm!` took 92 ns with `Tuned()` and 52 ns with the concrete
`tuned_profile(Float64).bysize`, and allocated 32 bytes; reading the cached
profile took 4 ns of the difference, the dynamic call of the kernel with the
boxed algorithm about 20 ns, and mostly the boxes of the scalar arguments the
rest. `trsm!` at order 16 took 35 to 42 ns longer and allocated 16 bytes.
Removing that cost needs the algorithm's type at compile time, which only the
caller has. Explicitly resolve its concrete algorithm before that loop. Warm
every entry form the worker will use; warming a character-form GEMM does not establish coverage for all wrapper,
view, precision or derivative signatures.

For persistent application-specific coverage, place representative calls in a
local startup package's PrecompileTools workload. Use explicit profiles there;
do not measure a host during precompilation and save its winner into an image
intended for another host. The package image holds no register-file profile,
because one costs more than the rest of the image: on a Xeon W-2145, a
dependent package whose workload calls `gemm!` with a workspace and the
`bysize` algorithm of `gemm_profile(T, :avx512)` for the four BLAS types has
an image of 124 MB and adds 0.11 s to loading, and one that calls `trsm!` with
its `trsm` algorithm 176 MB and 0.07 s, against 434 MB for the package image.
They remove first calls of 16 to 22 s for `gemm!` and 18 to 111 s for `trsm!`
per element type. An application that uses one profile and one or two element
types can take these calls into its own workload at a fraction of that size. A custom application sysimage is another option
when package versions are stable. Ordinary session warmup does not by itself
save newly JIT-compiled code for the next process.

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
