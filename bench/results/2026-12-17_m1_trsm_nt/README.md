# Sharing the N and T diagonal solve in complex TRSM on Apple M1

The [experimental patch](nt.patch) saves **2.53 MB (0.52%)** in the
four-type package library. Public `Fast()` calls took 0.9951–1.0003 times
the original time across four paired grids. The patch keeps conjugate
transpose (C) specialized, and these grids do not show the [5% slowdown of the fully shared solve](../2026-12-17_m1_compilation_followup/README.md#sharing-the-complex-trsm-solve)
at orders 33 and 37. Both experiments have one build per tree, so neither
result separates the solve from code placement. The M1 results support
trying the patch on x86.
The production kernel still uses separate solves.

## What shares code

For a left solve with one vector of rows, the diagonal block has no later
vectors to update. Its scalar loads can use two strides. After accumulating
the products, the patch converts the diagonal address for N (stored) and
T (transpose) to the same `ColumnAddress` type. It reuses the existing
generated solve. The accumulators retain their original panel types.
C still uses a transposed panel and compile-time conjugation.

The change requires multiple columns, at most 64 bytes per real-component
vector, ordinary column-major output and the plain product form. A packed
solve already copies the requested triangle of `op(A)` and conjugates
during packing for C. All three packed flags therefore reach the N solve.
The packed timings include this copy.

## Image size

The native images use Julia 1.13.0, macOS 14.4.1, an 8 GB Apple M1,
one image partition and the default four BLAS types. The baseline is the
unmodified source at `706cad02` (source tree `19b18e2d`). Both images
use the same benchmark manifest. The candidate was built in a separate
directory and depot with only the patch applied.

| Bytes | Original | N/T shared | Change |
|---|---:|---:|---:|
| Library | 485,085,856 | 482,560,352 | −2,525,504 |
| Serialized Julia heap | 453,986,556 | 451,490,444 | −2,496,112 |
| Inferred code | 228,043,530 | 225,941,865 | −2,101,665 |
| Machine instructions | 24,705,656 | 24,705,884 | +228 |
| Separate Julia metadata | 2,019,833 | 2,039,688 | +19,855 |
| Separate debug bundle | 121,914,588 | 123,525,640 | +1,611,052 |

The library includes the heap and machine instructions. The heap includes
the inferred code. Counting the library, metadata and debug bundle once
gives a net disk saving of 894,597 bytes. Debug data can depend on build
paths. One forced build and load per image took 832.70 and 832.19 seconds.

The [image census](../2026-12-17_m1_compilation/census.jl) attributes
the entire inferred-code change to `trsm_solve_left!`. Its string references
fell from 139 to 126 and their bytes from 11,794,992 to 9,693,327.
The eligible complex solves had 13 different combinations of element type,
vector width and column count. Each went from three cached signatures to
two. The 13 conjugated signatures matched exactly. The counts and inferred
bytes of `trsm_tile_sum` and `trsm_tile_accumulate` were unchanged.

## Warm performance

Each row compares two fresh processes. Each entry is the median across
504 case ratios, computed as candidate time divided by original time.
A case time is the median of nine shuffled rounds. The last two columns
isolate the previous regression in public `Fast()` calls with ComplexF32,
lower triangle, conjugate transpose and nonunit diagonal.

| Seed | Unpacked driver | Public Fast | Public Packed | Fast, 33 × 6 | Fast, 37 × 6 |
|---:|---:|---:|---:|---:|---:|
| 18731 | 0.9948 | 0.9951 | 0.9864 | 0.9952 | 0.9998 |
| 20118 | 0.9981 | 0.9981 | 0.9983 | 0.9947 | 0.9960 |
| 31415 | 0.9988 | 0.9997 | 0.9985 | 1.0013 | 0.9963 |
| 27182 | 0.9999 | 1.0003 | 1.0012 | 0.9983 | 1.0022 |

For the same two cases the internal driver ratios ranged from 0.9926
to 1.0058. Across all three entry points, no individual case took over
3% longer in two or more pairs. The results do not establish a speedup.

| Seed | Fast N excluding TRSV | Fast T | Fast C | Fast 10th–90th percentiles across all flags |
|---:|---:|---:|---:|---:|
| 18731 | 0.9943 | 0.9951 | 0.9958 | 0.9776–1.0011 |
| 20118 | 0.9988 | 0.9978 | 0.9978 | 0.9865–1.0041 |
| 31415 | 0.9993 | 1.0000 | 0.9994 | 0.9905–1.0049 |
| 27182 | 1.0002 | 1.0003 | 1.0003 | 0.9931–1.0052 |

The grid crosses ComplexF32 and ComplexF64, orders 33, 37 and 96,
2–7 and 11 right-hand sides, both triangles, N/T/C and both diagonal
flags. For ComplexF64, 28 public N cases use TRSV columns with two or
three right-hand sides or at 96 × 4. The first column of ratios above
excludes these cases. The driver always calls the six-column tile with one
32-byte vector per component and one inner step. Explicit `Packed` uses
the same tile with block dimensions 64, 64 and 96. The public Fast call
has no workspace. Packed uses the queried workspace. Each timed call
starts from a restored right-hand side. The copy that restores it and
the allocation of the workspace are outside the timer.

The [measurement script](measure.jl) reuses the
[original fixtures and timer](../2026-12-17_m1_compilation_followup/probe.jl).
Every case matched `Reference()` exactly. Output hashes agreed across
all three entry points and both images within each seed. Warm calls
allocated zero bytes. With one BLAS thread, the greatest relative
Frobenius errors against BLAS were 3.23 × 10⁻⁷ for ComplexF32
and 5.91 × 10⁻¹⁶ for ComplexF64. The bound was eight times
the order times the component type's epsilon. Unit diagonals stored NaNs.

### Measurement stability

The original image went first on odd seeds. Each process used one Julia
thread. Power checks required AC and Low Power Mode off. The first grid
with complete calibration and at most 5% drift was retained in each arm.
The comparison includes all cases in that grid. The average of the two
endpoint FMA peaks differed by less than 1% between images in each pair.

| Seed | Original attempts | Original drift | N/T attempts | N/T drift |
|---:|---:|---:|---:|---:|
| 18731 | 1 | 3.32% | 9 | 3.24% |
| 20118 | 3 | 3.06% | 1 | 1.89% |
| 31415 | 15 | 2.29% | 5 | 2.94% |
| 27182 | 1 | 4.43% | 1 | 1.86% |

Of 36 grids, 28 exceeded the drift limit, often on memory bandwidth.
After five consecutive misses the next attempt used a fresh process.
In one rejected process the ComplexF32 two-column T and C driver calls
were unusually slow. For example, the median time of 33 × 2 lower T with
unit diagonal was 414–427 ns in its five grids against 314 ns, while that
of public Fast was 319–322 ns against 318 ns.
The median driver ratio across the 24 such T and C cases was 0.982–1.001
in the four qualifying pairs. The cause of the isolated effect is unknown.
All processes used the same two native images. Independent builds and
other processors can have different code placement and performance.

## First calls

Images built with `precompile_types = []` expose compilation of the
unpacked driver. Each entry sums Julia's compilation counter over the
first calls for three flags with 37 × 11 right-hand sides. Second calls
compiled nothing. These samples exclude loading and input preparation.

| Seed | Flag order | ComplexF32 original (s) | ComplexF32 N/T (s) | ComplexF64 original (s) | ComplexF64 N/T (s) |
|---:|---|---:|---:|---:|---:|
| 18731 | N T C | 10.73 | 10.67 | 4.44 | 4.23 |
| 20118 | C T N | 11.11 | 12.24 | 4.47 | 4.21 |
| 31415 | N T C | 10.67 | 10.29 | 4.41 | 4.13 |
| 27182 | C T N | 11.00 | 10.64 | 4.37 | 4.26 |

ComplexF64 took less compilation time in every pair. ComplexF32 had
a lower median and one 10% increase. These first calls have no throughput
calibration. The diagonal solve's JIT cache shrank from 45 entries to 32.
Counting the first cached code instance of each specialization across the
measured helpers gave 5,148,195 inferred bytes, down from 6,440,148.

## Reproduction

Use public commit `cf8c8267` for the rebuild. It contains the study scripts
and the exact `src` tree checked by the runner. From a full clone, run

```sh
work=$(mktemp -d)
git worktree add --detach "$work/source" cf8c8267
cd "$work/source"
julia +1.13.0 --startup-file=no --project=bench -e 'using Pkg; Pkg.instantiate()'
```

Use Julia 1.13.0,
Python 3.11 or later, macOS command line tools and native Apple M1 code.
Run the commands below from the root of that worktree.
The [runner](run.sh) builds both images and the two empty workloads in
separate depots. It runs one process at a time and checks power around
each probe. Use a new output directory for each study.

```sh
here="$PWD/bench/results/2026-12-17_m1_trsm_nt"
out=$(mktemp -d)
j=$(julia +1.13.0 --startup-file=no -e 'print(joinpath(Sys.BINDIR, "julia"))')
bash "$here/run.sh" "$out" "$j"
```

To inspect the archived inputs to the [comparison](compare.py), use the
local `records` branch. The archive contains both image censuses, the
empty-workload censuses, all warm attempts and the first-call data.

```sh
here=bench/results/2026-12-17_m1_trsm_nt
dev/records.sh fetch "$here/measurements.tar.gz"
archive=$(mktemp -d)
tar -xzf "$here/measurements.tar.gz" -C "$archive"
python3 "$here/compare.py" "$archive"
```

The candidate passed 14,575 assertions in six repository test items.
They cover exceptional diagonals, narrow row blocks, packed remainder
groups, transposed right solves, package image preferences and reuse of
precompiled kernels. To repeat them after the build, instantiate the
[pinned test environment](../2026-11-28_m1_ad_budgets/environment/Project.toml)
and use the build output directory.

```sh
pkg="$out/candidate/InnerBLAS.jl"
cp -R test "$pkg/"
mkdir -p "$pkg/dev"
cp dev/check_helpers.jl "$pkg/dev/"
export JULIA_DEPOT_PATH="$out/candidate/depot:$HOME/.julia:" JULIA_CPU_TARGET=native
export JULIA_LOAD_PATH="@:$PWD/bench/results/2026-11-28_m1_ad_budgets/environment:@stdlib"
"$j" --project="$pkg/bench" --startup-file=no -t1 --compiled-modules=existing \
  "$pkg/test/runtests.jl" 'trsm!: (default zero, subnormal|left blocks of few rows|packed remainder groups|right solves of few rows)|precompiled kernels run without compiling|package image element type preference'
```
