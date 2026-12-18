# M1 compilation, package images and first calls

The two changes on `main` remove an extra package build from the budget
harness and keep the explicit `Split` choice visible to Julia's compiler.
The experiments below leave the default image, TRSM algorithms and Enzyme
rules unchanged.

These measurements use `fb2e5223` on an 8 GB Apple M1, macOS 14.4.1, Julia
1.13.0, native target, one image partition and one Julia and BLAS thread.
The regular image was built on AC. The other builds and initial experiments
ran on battery in Low Power Mode. The Split and TRSM repeats used the same
images on AC with Low Power Mode off. Other applications were running.
The build times span different power states and cannot measure the cost of
compression. Sizes use decimal MB.

## Explicit Split

An explicit `Split` passes `Val(:split)` to the congruence driver. Julia can
discard the panel and small-matrix branches before compiling them.
Automatic `Fast` keeps its runtime choice. Against the
[baseline](../2026-12-17_m1_compilation/README.md), the four-type library
shrank by 592 bytes. Both images contained 94,139 code instances and 64,023
distinct inferred strings. The only change in the inferred byte counts was
128 fewer bytes attributed to `congruence_kernel!`.

| First-call compilation in two fresh processes (s) | Baseline on AC | Rebuilt on AC | Rebuilt on battery | Compressed on battery |
|---|---:|---:|---:|---:|
| Dense Float64 GEMM | 0, 0 | 0, 0 | 0, 0 | 0, 0 |
| Float64 Split SYCONG | 0.057, 0.059 | 0.060, 0.058 | 0.091, 0.094 | 0.090, 0.092 |
| ComplexF64 Split SYCONG | 4.49, 4.37 | 0.318, 0.297 | 0.512, 0.476 | 0.454, 0.468 |

The [same order-37 calls](../2026-12-17_m1_compilation/cold.jl) use
`Split(Fast())`, caller workspace and real scalars. Neither new library
required second-call compilation or warmed allocation. The maximum relative
error was 5.58e-16. On AC, mean ComplexF64 compilation fell from 4.43 s
to 0.31 s (93%). Float64 stayed near 0.06 s.

[Public calls](split_warm.jl) on both revisions agreed bit for bit for
32 combinations of SYCONG and HECONG, Float64 and ComplexF64, both orientations,
and orders 2, 16, 37 and 97. All were allocation-free after warmup. The
baseline ran on AC. None of four battery attempts and only one of nine AC
attempts with the rebuilt image met the 5% calibration drift limit. The
retained AC runs had 3.81% and 4.53% drift. The median across cases of
the ratios of the two 11-sample medians was 0.998. These separate runs
were several hours apart.

The [paired check](paired.jl) instead runs the old and new update functions
on the same arrays in one process, alternating order for 16 rounds per case.
It includes argument and workspace checks and excludes the outer character
flag conversion. The two methods share all numerical kernels. All 32 results
again matched, with maximum relative error 9.17e-16 and zero warmed allocation.
On battery the median across cases of the median paired new/old time ratio
was 0.999, with a range of 0.962–1.005 and 3.45% drift. On AC, one of
16 attempts met the limit. Its median was 1.001 with 4.25% drift. Three
order-2 ComplexF64 cases were 12–22% slower in that process.

The `--public` variant pairs the full character wrappers on the same
buffers. It loads the old wrapper, update and driver under private names
from `1beb5537` and calls the installed entry point for the new path.
Two of eight attempts in three fresh processes met the drift limit. Each
cell below is a ratio of elapsed times, so values above one favor the old
path. The range covers the 24 cases at orders 16, 37 and 97.

| AC process | Drift | Median over 32 cases | Range at orders 16–97 | ComplexF64 order 2 SYCONG N | ComplexF64 order 2 HECONG C |
|---|---:|---:|---:|---:|---:|
| 2 | 1.81% | 0.9995 | 0.992–1.008 | 0.967 | 0.890 |
| 3 | 1.68% | 1.0030 | 0.989–1.015 | 1.277 | 1.337 |

The larger cases show little change. Order 2 remains sensitive to the
process. For example, median HECONG C time for the new path was 168 ns
in both processes, while the old path took 189 and 125 ns. A slowdown at
this order cannot be attributed to the tag from these measurements alone.

## The budget harness

At `110225bc`, the parent reads the workload descriptions and checks compiler
flags without loading InnerBLAS. Only the child with a fresh first depot
builds the package. A separate child verifies the cache location and
floating-point environment, then reports the target, partition count and
configured element types. Later probes require existing compiled modules.

A cold smoke run with `precompile_types = []`, `--eltypes=Float64`,
`--kernels=^dot$` and `--repeats=1` recorded the empty workload, one
partition and `apple-m1`. The child built in 4.85 s. The parent still had no
loaded InnerBLAS module or package cache in its first depot. The full image
also reported its four configured types and one partition. The 12 harness
and image test items passed 252 assertions, including reuse of the core calls.

## Heap compression

| Four-type native build | Library | Julia metadata | Machine instructions | Mach-O data section |
|---|---:|---:|---:|---:|
| Regular | 485.09 MB | 2.02 MB | 24.71 MB | 454.18 MB |
| `--compress-sysimage=yes` | 57.29 MB | 2.02 MB | 24.71 MB | 29.71 MB |

Compression saved 427.79 MB (88.2%) of the library. Sizes exclude the
separate debug bundle. Forced builds including process startup and loading
took 833 s and 1,183 s, respectively. Both caches loaded with ordinary Julia
flags. Their SHA-256 digests start with `381942a4d6d6dd3a` and
`e6dd8c76f8593c87`. Every fresh process checked its cache location and digest.

[Eight pairs of fresh processes](load.jl) alternated the order of the two
libraries. The OS file cache was available. Each process loaded the same
standard libraries first, measured `using InnerBLAS` separately and reported
zero compilation in that interval. RSS includes Julia itself. The baseline
before loading was about 229 MB. The peak is `Sys.maxrss()` through load,
and the snapshot uses macOS `ps` immediately afterwards.

| Median per image | Regular | Compressed |
|---|---:|---:|
| Load time | 0.810 s | 0.852 s |
| Load time when first in the pair | 0.765 s | 0.810 s |
| Load time when second in the pair | 0.908 s | 0.945 s |
| Peak RSS | 732 MB | 729 MB |
| RSS after load, first in the pair | 735 MB | 737 MB |
| RSS after load, second in the pair | 442 MB | 426 MB |

Order affected residency far more than compression. The disk saving is
useful for distributing images. These measurements give no reliable memory
saving or reason to enable compression for every developer build.

## Stepped operands

[The view probe](views.jl) varies only the left input of order-37 products
with dense output and, for GEMM and GEMMT, a dense right input. Each row
uses two processes. Both start with unit ranges, then try the two stepped
signatures in opposite orders. Times are cumulative Julia compilation
seconds for the indicated call, excluding fixture construction.

| Operation | Unit ranges | Step rows first | Step both first | Second distinct stepped type |
|---|---:|---:|---:|---:|
| Float64 GEMM | 0.19 | 2.37 | 2.38 | 1.94–2.13 |
| ComplexF64 GEMM | 0.41–0.42 | 6.89 | 7.89 | 6.80–6.88 |
| Float64 SYRK | 0.22–0.23 | 3.31 | 3.01 | 2.55–2.83 |
| ComplexF64 SYRK | 0.21 | 3.36 | 3.98 | 3.32–4.28 |
| Float64 GEMMT | 0.56–0.58 | 2.55 | 2.84 | 2.62 |
| ComplexF64 GEMMT | 2.30–2.34 | 9.48 | 10.28 | 9.05–9.73 |

A `UnitRange` paired with a `StepRange` gives a different view type from two
`StepRange` indices. Both types bypass canonical addressing. After the latter
type had compiled, a column step of one and two negative steps both needed
zero compilation in all 12 processes. The column step of one selected the
same elements as the row-only view. All 60 cases passed the numerical,
NaN-overwrite, second-call compilation and warmed allocation checks.
The triangle operations left the upper triangle untouched. Maximum relative
error was 1.38e-16. For applications with varying steps, try keeping the
index types consistent before adding more workload signatures.

## Enzyme

[The rule experiment](ad.jl) keeps the annotation-dependent result and
reverse tape visible while calling the numerical updates through
`Base.inferencebarrier`. The comparison uses a 2 × 2 `sycong!` with
`Split(Fast())`, duplicated arrays, constant real scalars and one direction.
The forward mode returns the primal and its tangent. Reverse mode seeds the
output and checks the gradients of the stored inputs with the real
Frobenius pairing. Complex SYCONG uses transpose, including for the
symmetric completion of the upper triangle.

| First differentiated call | Original (s) | Experiment (s) | Original warm bytes | Experiment warm bytes |
|---|---:|---:|---:|---:|
| Forward Float64 | 262.5 | 134.1 | 35,840 | 36,128 |
| Forward ComplexF64 | 403.6 | 201.5 | 36,352 | 36,640 |
| Reverse Float64 | 108.1 | 91.2 | 35,504 | 35,568 |
| Reverse ComplexF64 | 140.6 | 107.4 | 36,016 | 36,080 |

Each cell is a single fresh process with Enzyme 0.13.216, EnzymeCore 0.8.23
and the regular image. The first wall time includes compilation of the caller
and excludes loading, setup and validation. The prototype went first in
each pair. All first calls and five warm repetitions per process passed
the independent primal and derivative checks. Each pair produced identical
output digests. All warm calls recorded zero compilation and a constant
allocation count, including 32,768 bytes for the wrapper's workspace.

The forward difference warrants testing in application workloads. The
experiment allocates another 288 bytes in forward mode and 64 in reverse
mode. Five short warm samples do not establish throughput. Before changing
the rules, check larger matrices, active scalars, multiple directions and
nested differentiation. The harness changes the rules in memory only.

## Sharing the complex TRSM solve

The [prototype](probe.jl) keeps the accumulation loops specialized and
gives the diagonal solve one strided address type and a runtime conjugation
flag. It applies to one row vector per tile with multiple right-hand sides,
at most 64 bytes per real component vector and ordinary column-major
output. The single vector has no later vectors to update.

Two pairs of fresh processes ran the unpacked left driver with a six-column
tile, one 32-byte vector per real component and one inner step per iteration.
Each pair started with a package image built with an empty workload.
The first pair compiled N, T and C in order, then the second reversed
both the flags and the order of the processes. Compilation seconds below
sum the first call of each flag on 37 × 11 right-hand sides.

| Type | Original (s) | Shared (s) |
|---|---:|---:|
| ComplexF32 | 18.00, 16.97 | 15.57, 15.60 |
| ComplexF64 | 6.96, 6.92 | 6.40, 6.41 |

Second calls compiled nothing. Across the five measured helpers, inferred
strings in the JIT cache fell from 6.44 MB to 3.86 MB in both orders. The
diagonal solve accounted for all of the reduction, from 45 specializations
to 19. These counts use the first cached code instance of each method
instance and measure a different workload from a full package build.

Each process also checked 504 cases against the scalar reference bit for
bit and against single-threaded BLAS within a precision-scaled tolerance.
The grid covered both complex types, orders 33, 37 and 96, 2–7 and 11
right-hand sides, both triangles, all three operations and unit and nonunit
diagonals. Warm driver calls allocated zero bytes. Output hashes matched
across variants. Nine shuffled rounds gave median shared/original time
ratios of 0.994 and 0.995 across the grid. Calibration drift was 7.7–10.2%,
so these small differences do not show a speedup.

A [separate four-type build](trsm_image.jl) with the same prototype reduced
the library from 485.09 to 480.27 MB, a 4.82 MB saving (0.99%). Inferred
strings fell by 4.18 MB. The original and shared diagonal helpers together
accounted for 7.60 MB, down from 11.79 MB. Machine instructions grew by
2,900 bytes. The debug bundle grew by 1.46 MB. The prototype duplicates
part of the generator for isolation. A production implementation would
need to share the generator as well.

The full images passed the same 504 cases per seed, with the same output
hashes as the process-local runs. We retained the first attempt with at
most 5% drift for each image and seed. On battery the regular image needed
a retry in the first pair. The shared image needed three retries in the second, so
both retained pairs measured the regular image first. The four retained
drifts were 2.42%, 2.20%, 0.53% and 0.43%.

On AC the retained runs used opposite process orders. For seed 18731 the
regular and shared images passed on the first attempt (2.43% and 2.18%
drift). For seed 20118 the shared image passed on attempt two (3.80%),
then the regular image on attempt three (1.87%). All four grids matched
the earlier result hashes and allocated zero bytes in the warmed driver.

| Power | Seed | Median shared/original time | 10th–90th percentiles | ComplexF32, 33 × 6, L/C/N | ComplexF32, 37 × 6, L/C/N |
|---|---:|---:|---:|---:|---:|
| Battery | 18731 | 0.999 | 0.988–1.010 | 1.054 | 1.051 |
| Battery | 20118 | 0.997 | 0.985–1.009 | 1.052 | 1.046 |
| AC | 18731 | 1.002 | 0.993–1.016 | 1.051 | 1.059 |
| AC | 20118 | 1.000 | 0.988–1.014 | 1.056 | 1.046 |

Keep the existing solve. The lower-triangular conjugate-transpose cases
with six right-hand sides and a nonunit diagonal slowed by about 5% in
all four pairs. On AC the order-33 times rose from 863 to 908 ns and
from 859 to 907 ns. At order 37 they rose from 1,066 to 1,128 ns and
from 1,057 to 1,106 ns. All four pairs time the same two images, one
build per tree. They repeat the measurement and not the code placement, so
they do not separate a 5% cost of the shared solve from the placement of
one build. The [N/T experiment](../2026-12-17_m1_trsm_nt/README.md)
keeps C specialized and measures both the internal driver and public calls
on the M1.

## Reproduction

The branch `records` holds no data files of this study. The runs wrote
their output to the temporary directory `$out` on the measuring host.
Repeat the commands below to check a number of this report.

Use macOS with an Apple M1, the command line tools, Python 3.11 or newer
with assertions enabled, and Julia 1.13.0. The package source of this
report matches `fb2e5223`. Use a checkout that includes `1beb5537` for the
paired probe. Instantiate the root, benchmark and
[AD environment](../2026-11-28_m1_ad_budgets/environment/Project.toml)
projects. Run from the repository root. Use one power mode throughout a
comparison. Allow macOS to report process and cache information.
For AC repeats check `pmset -g batt` and `pmset -g live` before and after
each process. Require AC and `lowpowermode 0`. Use separate output directories
for different power modes so a previous stable run cannot enter a comparison.

```sh
study="$PWD/bench/results/2026-12-17_m1_compilation"
here="$PWD/bench/results/2026-12-17_m1_compilation_followup"
out=$(mktemp -d)
j=$(julia +1.13.0 --startup-file=no -e 'print(joinpath(Sys.BINDIR, "julia"))')
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
export JULIA_DEPOT_PATH="$out/depot:$HOME/.julia:"
mkdir -p "$out/depot" "$out/compressed/depot"
python3 "$study/run.py" "$out" "$j" build census --images all none
python3 "$here/run.py" "$out" "$j" plain views
"$j" --project=bench --startup-file=no -t1 --compiled-modules=strict \
    "$here/split_warm.jl" "$out/raw/public"
"$j" --project=bench --startup-file=no -t1 --compiled-modules=strict \
    "$here/paired.jl" "$out/raw/paired"
for run in 1 2 3; do
    "$j" --project=bench --startup-file=no -t1 --compiled-modules=strict \
        "$here/paired.jl" --public "$out/raw/paired-entry$run"
done

env JULIA_DEPOT_PATH="$out/compressed/depot:$HOME/.julia:" \
    /usr/bin/time -p "$j" --project=bench --startup-file=no -t1 --compress-sysimage=yes \
    -e 'Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS'
size -m "$out"/compressed/depot/compiled/v1.13/InnerBLAS/*.dylib
python3 "$here/run.py" "$out" "$j" compressed loads
python3 "$here/run.py" "$out" "$j" ad --modes forward --types Float64 --timeout 480
python3 "$here/run.py" "$out" "$j" ad --modes reverse --timeout 600
python3 "$here/run.py" "$out" "$j" ad --modes forward --types ComplexF64 --timeout 720
```

The [runner](run.py) sets the AD load path to the root project followed by
the pinned AD environment. The timeouts cover whole processes. Check for
a completed TOML record from every process before comparing results. To
repeat the independent baseline, run the original study's four-type build,
census and cold probes at `1beb5537` in another checkout and first depot.
Run this report's `split_warm.jl` there too. Match public cases by operation,
element type, order and flag. Compare `bits` before comparing times.
For each paired process take the first record with complete calibration,
the expected power mode at both ends and drift at most 0.05. Match the
image digest to `all.toml`. In each case take the median of the 16
roundwise ratios `new[i] / old[i]` before summarizing across cases.
Use a fresh prefix for each retry.

For the budget smoke check, use a temporary copy with the root
`Project.toml`, `src` and benchmark project, manifest and scripts. Set
`[InnerBLAS]` and `precompile_types = []` in its `bench/LocalPreferences.toml`
and start with an empty first depot. Run this command from the copy.

```sh
JULIA_DEPOT_PATH="$(mktemp -d):$HOME/.julia:" "$j" --project=bench --startup-file=no -t1 -e '
    include("bench/budget.jl")
    path = main(["--kernels=^dot\$", "--repeats=1", "--eltypes=Float64", "--out=" * mktempdir()])
    r = TOML.parsefile(path)
    @assert r["budget_pass"] && isempty(r["precompile_types"]) && r["image_threads_verified"]
    @assert !haskey(Base.loaded_modules, Base.identify_package("InnerBLAS"))
    @assert !isdir(joinpath(first(DEPOT_PATH), "compiled", "v1.13", "InnerBLAS"))'
```

Run the TRSM probes in the original checkout. The empty workload shares the
first depot with the regular build and has a separate cache key. The copy
for the experimental image has its own package source and depot.

```sh
probe() {
    "$j" --project="$out/none" --startup-file=no -t1 --compiled-modules=strict \
        "$here/probe.jl" "$1" "$2" "$out/raw/$1-$2.toml"
}
probe base 18731
probe shared 18731
probe shared 20118
probe base 20118
python3 "$here/report.py" "$out/raw/base-18731.toml" "$out/raw/shared-18731.toml" \
    "$out/raw/base-20118.toml" "$out/raw/shared-20118.toml"
"$j" --project=bench --startup-file=no -t1 --compiled-modules=strict \
    "$here/trsm_image.jl" "$out/trsm" > "$out/trsm-build.toml"
(
    export JULIA_DEPOT_PATH="$out/trsm/depot:$HOME/.julia:"
    mkdir -p "$out/trsm/depot"
    project="$out/trsm/InnerBLAS.jl/bench"
    "$j" --project="$project" --startup-file=no -t1 -e \
        'Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS; @assert isdefined(InnerBLAS, :probe_solve!)'
    "$j" --project="$project" --startup-file=no -t1 --compiled-modules=strict \
        "$study/census.jl" > "$out/raw/shared-image.toml"
)
```

The census reports the Git tree of the base checkout. For the experimental
copy, identify the edit by the tile hash in `trsm-build.toml` and match its
`probe_sha256` to the shared-process records.

For the [full-image grid](native.jl), use the following commands. If all
three attempts in one process exceed 5% drift, repeat that command with
`4` after the census path to retain the disturbed records. The
[comparison](compare_native.py) takes the first stable attempt per image and
seed and verifies every hash against the corresponding empty-workload run.

```sh
regular() {
    "$j" --project=bench -t1 --startup-file=no --compiled-modules=strict \
        "$here/native.jl" "$1" "$out/raw/all.toml"
}
candidate() {
    env JULIA_DEPOT_PATH="$out/trsm/depot:$HOME/.julia:" "$j" \
        --project="$out/trsm/InnerBLAS.jl/bench" -t1 --startup-file=no --compiled-modules=strict \
        "$here/native.jl" "$1" "$out/raw/shared-image.toml"
}
regular 18731
candidate 18731
candidate 20118
regular 20118
python3 "$here/compare_native.py" "$out/raw"
```
