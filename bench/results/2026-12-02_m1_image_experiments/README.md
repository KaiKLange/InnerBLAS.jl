# Smaller package images on Apple M1, December 2, 2026

Precompiling just Float64 saved 395.35 MB and kept dense Float64 GEMM free of
first-call compilation. Two changes that preserve the four-type workload
saved 12.30 MB and 3.67 MB. Both changes slowed kernels on M1 shapes that
use the affected remainders.

| Image built from `49dc08e2` | Native library (MB) | Saved vs. baseline | Retained inferred IR (MB) |
| --- | ---: | ---: | ---: |
| Current four-type workload | 484.44 | — | 228.06 |
| Split left-TRSM remainders of width 3 and 5 | 472.14 | 12.30 MB (2.54%) | 219.93 |
| GEMM dot remainders in groups of one | 480.77 | 3.67 MB (0.76%) | 225.72 |
| Float64-only workload | 89.09 | 395.35 MB (81.61%) | 31.51 |

Sizes use decimal MB. Each row is a separate build. The Julia cache was
1.98–1.99 MB in every build. The baseline also had a separate 121.89 MB
`.dSYM` bundle. A distributor can package those debugging symbols separately
while keeping the same runtime library and precompile coverage.
[Sizes, digests and retained-IR counts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/images.csv)

## Remainder kernels

**Left TRSM.** For a tile with a wider nominal column count, the candidate
solves three remaining columns as 2 + 1 and five as 4 + 1. Full tiles keep
their original width. Inferred IR attributed to `trsm/tile.jl` fell from
51.35 MB to 43.72 MB. Within three helpers (`trsm_solve_left!`,
`trsm_tile_accumulate` and `trsm_tile_sum`), width-three and width-five
specializations fell from 10.64 MB to 4.39 MB. Other call paths still use
those widths. Splitting a group can read the same matrix panel twice across
the narrower solves. [TRSM patch](split.patch)

**GEMM dot products.** After each full row or column group, the candidate
handles the remainder one row or column at a time. This removes intermediate
group widths. It also gives up some reuse of loaded inputs on short edges.
Inferred IR attributed to `gemm/dots.jl` fell from 14.25 MB to 12.14 MB.
[GEMM patch](dots.patch)

### Warm M1 results

Keep the existing remainder kernels on this M1. Splitting TRSM increased
the median Fast time by 31% on affected widths in each trial. Handling GEMM
remainders one row or column at a time saved 0.76% of the library, but a
7 × 9 Float64 output with untransposed A and explicit Vectorized GEMM took
42% and 35% longer at inner dimension 129.

Each table entry is the median of per-case candidate/baseline time ratios for
one input seed. A ratio above one means the candidate took longer. The last
column counts cases whose time increased by more than 10% on **both** seeds.

| Operation and inputs | Cases per seed | Seed 18731 | Seed 20117 | Over 10% slower on both |
| --- | ---: | ---: | ---: | ---: |
| Left TRSM, six-column tile, split remainders | 64 | 1.255 | 1.259 | 50 |
| Left TRSM, six-column tile, control widths | 32 | 1.001 | 1.000 | 8 |
| Left TRSM, Fast, split remainders | 64 | 1.312 | 1.312 | 53 |
| Left TRSM, Fast, control widths | 32 | 1.005 | 1.010 | 12 |
| GEMM, Vectorized, changed remainders | 24 | 1.140 | 1.043 | 5 |
| GEMM, Vectorized, original grouping | 16 | 1.014 | 0.979 | 0 |
| GEMM, Fast, changed remainders | 6 | 1.136 | 1.063 | 0 |
| GEMM, Fast, other cases | 34 | 1.004 | 0.943 | 0 |

For TRSM, the affected groups have 3, 5, 9 or 11 right-hand sides. The
controls have 6 or 7 and use the original column grouping. Control medians
were within 1% of baseline to the precision shown, although individual
control cases moved in both directions. The largest repeated slowdown for the
explicit tile was the Float32 lower-triangle solve of order 37 with three
right-hand sides. Its time went from 234 to 845 ns and from 237 to 849 ns.

For explicit Vectorized GEMM, the changed shapes are 3 × 3, 6 × 7 and
7 × 9. The 4 × 5 and 8 × 10 outputs retain their grouping. Fast enters the
dot driver for the real transposed-A cases in this grid. Its other cases
include tile-driver calls and dot products with the original grouping.
Their median was 5.7% faster on the second seed. Small GEMM
differences are therefore uncertain. The repeated losses for 6 × 7 and
7 × 9 real untransposed-A outputs with the explicit algorithm outweigh the
size saving for a general-purpose build. [All paired case times](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/paired.csv)

Eight of 18 completed warm sessions qualified, four per kernel family.
Within-session drift was 1.64–4.75% for the accepted sessions. Comparing calibration
counters between images at the same stage (before or after the timed work)
gave differences up to 5.21% on TRSM and 3.88% on GEMM. One earlier baseline session switched to battery.
All accepted sessions stayed on AC with Low Power Mode off. All 544 paired
outputs matched bit for bit, passed the BLAS comparison and used zero
warmed kernel allocation. The GEMM candidate built on battery, so its build
time is unsuitable for comparison. These timings cover one caller on one
M1 and the shapes listed below. [Session qualification](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/sessions.csv)

## Float64-only precompilation

Keeping the Float64 workload alone cut 395.35 MB (81.6%) from the library.
Across eight fresh processes per image, the median time for
`using InnerBLAS` fell from 0.96 s to 0.20 s. The Float64-only build took
90 s on this run. The other three element types still produced the correct
matrix. They paid the following compilation cost on their first ordinary
GEMM in each new process.

| Storage type | Full image, first-call compile time | Float64-only, two trials |
| --- | ---: | ---: |
| Float64 | 0 s | 0 s in both |
| Float32 | 0 s | 4.40–4.44 s |
| ComplexF32 | 0 s | 11.72–12.20 s |
| ComplexF64 | 0 s | 9.62–9.76 s |

A Float64-only application can benefit immediately from a smaller workload.
For an application that regularly starts fresh processes and uses complex
GEMM, the first compilation costs several times the package-load saving.
The patch fixes the build workload to one type for this comparison. A user
preference would need to select the workload before precompilation and test
image reuse for each configured type. These first-call figures cover dense
GEMM only. [All load, first-call and second-call measurements](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/cold.csv)

## Correctness and image reuse

Both kernel candidates passed the repository's full precompile-reuse item.
The split-TRSM build passed 828 assertions in the Float32 six-column
left-tile edge sweep. The GEMM build passed 25,718 assertions across the
vectorized GEMM bitwise, accuracy and allocation items. Those checks compare
against the GEMV arithmetic schedule and an independent numerical reference.
The Float64-only candidate was checked by the 16 cold sessions across both
images, including all four element types. It intentionally omits the other
three types from the build workload. [Workload patch](f64.patch)

To repeat the focused tests, use the candidate checkout's benchmark project
and add its test dependencies to the Julia load path. The pinned test
environment below must be instantiated. Run after building the images with
the environment variables shown in the reproduction commands.

```sh
for arm in split dots; do
    tree="$scratch/$arm"
    testenv="$tree/bench/results/2026-11-28_m1_ad_budgets/environment"
    candidate_test() {
        env JULIA_LOAD_PATH="@:$testenv:@stdlib" JULIA_DEPOT_PATH="$scratch/$arm-depot:$depots" \
            "$julia_bin" --startup-file=no --compiled-modules=existing \
            --project="$tree/bench" -t2 "$tree/test/runtests.jl" "$@"
    }
    candidate_test 'precompiled kernels run without compiling'
    if [ "$arm" = split ]; then
        candidate_test --sweep 'trsm!: candidate edges Float32 Unpacked W8 R2 NR6 KU1 KB8 L'
    else
        candidate_test 'gemm!: Vectorized'
    fi
done
```

## Methods and reproduction

The baseline was the native Apple M1 library built for the December 1 weighted
GEMM study. The initial checkout was `49dc08e2`. The resumed baseline used
`e0259822`, which added the image study. Both used the identical native
library by SHA-256, and their `src/` trees match `e816ad43`. Each candidate changed one part of the baseline in an isolated
checkout and built into a fresh depot. All builds used Julia 1.13.0, the
benchmark manifest, a native CPU target and one image thread. Library sizes
are on-disk bytes for the Mach-O dylib. The Julia cache and separate debug
bundle are excluded. The census counts inferred-IR strings reachable from
code instances whose addresses fall in the serialized package image. Its
source-file counts measure those strings alone. [Exact sizes and image digests](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/images.csv)

Each cold measurement starts a fresh Julia process and loads the same standard
libraries before timing `using InnerBLAS`. The first plain GEMM multiplies a
64 × 64 seeded random matrix by the identity. The probe checks the output
exactly and checks that a second identical call spends zero time compiling.
Both trials use the same input and reverse the image order. These measurements
include process-local first use with the operating system file cache available.
[Cold calls](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/cold.csv)

The TRSM grid uses orders 37 and 97, both triangles, and 3, 5, 6, 7, 9
and 11 right-hand sides. Transposing real matrices and adjointing complex ones
exercises left substitution in both directions. The two algorithms are a
six-column unpacked tile and Fast. The GEMM grid takes inner dimension 129,
five output shapes, `N` and `T` for A, and an explicit four-row vectorized
algorithm or Fast. B is adjointed for complex inputs. All grids use all four
BLAS element types. Each comparison uses identical seeded operands.

Warm measurements use one caller and one BLAS thread. For each case the
driver restores the output outside the timer, checks its error against BLAS
and asserts zero warmed allocation. It times nine shuffled passes in each
process. A ratio is the candidate median divided by the baseline median for
one case and one seed. The second seed reverses image order. Power readings
bracket each process and repeat every four seconds. A warm session qualifies
on AC with Low Power Mode off and at most 5% drift between its two full
calibrations. The archive includes every completed timing attempt.
[Session qualification](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/sessions.csv)

### Reproduce

Run from a clone that contains the study. Set `scratch` to an empty directory,
`julia_bin` to the Julia 1.13.0 executable and `depots` to a Julia depot
path with the benchmark dependencies installed. Run the builds and probes
serially on an Apple M1 with AC power and Low Power Mode off.

```sh
study="$PWD/bench/results/2026-12-02_m1_image_experiments"
for arm in base split dots f64; do
    git clone --quiet --no-hardlinks . "$scratch/$arm"
    git -C "$scratch/$arm" checkout --quiet --detach 6f40756d
    if [ "$arm" != base ]; then
        git -C "$scratch/$arm" apply "$study/$arm.patch"
    fi
done
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 JULIA_DEPOT_PATH="$depots"
mkdir -p "$scratch/records"
for arm in base split dots f64; do
    mkdir -p "$scratch/$arm-depot"
    env JULIA_DEPOT_PATH="$scratch/$arm-depot:$depots" /usr/bin/time -lp \
        caffeinate -is "$julia_bin" --startup-file=no --project="$scratch/$arm/bench" \
        -t1 -e 'using InnerBLAS'
    env JULIA_DEPOT_PATH="$scratch/$arm-depot:$depots" \
        "$julia_bin" --startup-file=no --compiled-modules=existing \
        --project="$scratch/$arm/bench" -t1 "$study/census.jl" \
        "$scratch/records/$arm-census.toml"
done
for mode in cold split dots; do
    python3 "$study/run.py" "$scratch/base" "$scratch" "$scratch/base-depot" \
        "$julia_bin" "$mode"
done
python3 "$study/summarize.py" "$scratch/records" "$scratch/tables"
```

To regenerate the published tables on any machine with Python 3.11 or newer,
extract [the raw records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_image_experiments/records.tar.gz) into an empty directory and run
`python3 "$study/summarize.py" "$scratch/records" "$scratch/tables"` from the
repository root. Published hashes identify the exact images used for these
runs. Rebuilds in different paths can produce different binary hashes.
