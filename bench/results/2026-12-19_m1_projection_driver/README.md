# Tall GEMM on Apple M1

The [projection study](../2026-12-19_m1_projection/README.md) isolates three
costs. A six-column packed tile computes two unused sums per row when four
columns remain. A single complex inner step spends much of its time in the
general tile machinery. For some tall real products, the copy of A costs
more than the reuse it buys.

The AArch64 packed driver now uses a four-column tile for this edge when
the row vector is full, the tile has one row vector and no inner unrolling,
and C is a column panel of the compute type. The packed pitch stays at six.
Fast also streams tall complex rank-one products and skips packing in a
limited range of real products. See the [selection rules](../../../doc/src/fast_policy.md#matrix-products-and-triangular-kernels).
The changes leave the x86 policy alone.

## Complete projection

Median microseconds per projection, including the output reset, panel
copy, coefficient gathering, two 32-step products and the single-step tail.
Each row compares the public Fast call in separate processes. OpenBLAS
uses one thread and is shown from the candidate process. Two callers
measure the slower completion of two independent projections in each round.

| Type | Rows | Callers | Baseline | Candidate | OpenBLAS | Repeat baseline | Repeat candidate |
|:--|--:|--:|--:|--:|--:|--:|--:|
| Float64 | 4,096 | 1 | 345 | 270 | 274 | 346 | 274 |
| Float64 | 4,096 | 2 | 360 | 301 | 289 | 372 | 297 |
| Float64 | 16,384 | 1 | 1,607 | 1,408 | 1,161 | 1,573 | 1,404 |
| Float64 | 16,384 | 2 | 2,055 | 1,825 | 1,510 | 1,964 | 2,030 |
| ComplexF64 | 4,096 | 1 | 1,283 | 1,091 | 1,097 | 1,289 | 1,076 |
| ComplexF64 | 4,096 | 2 | 1,474 | 1,194 | 1,187 | 1,480 | 1,197 |
| ComplexF64 | 16,384 | 1 | 6,175 | 5,319 | 5,092 | 6,342 | 5,118 |
| ComplexF64 | 16,384 | 2 | 6,856 | 5,990 | 5,951 | 6,731 | 5,801 |

The first comparison ran the baseline first. The second reversed the
order and changed the inputs. Only the 16,384-row Float64 case with
two callers changed direction, from 11.2% faster to 3.3% slower.
A third comparison ran projections alone, with the candidate first.
In table order the reductions were 19.0%, 20.6%, 5.4%, 12.4%, 16.9%,
14.4%, 8.5% and 15.6%. Calibration moved by at most 1.3% in that run,
but the large one-caller ComplexF64 OpenBLAS control took 5,938 µs in
the candidate process, which ran first, and 5,022 µs in the baseline
process. Treat the exact percentages as estimates.

At 4,096 rows both types are close to OpenBLAS. At 16,384 rows the
largest remaining gap is Float64. In the first run the candidate took
21% longer than OpenBLAS with one caller and 21% longer with two.

## Isolated products

With one caller, 16 columns and scalars of the matrix type, the complex
rank-one time fell from 120 to 59 µs and 472 to 237 µs for ComplexF64 at
4,096 and 16,384 rows. ComplexF32 fell from 72 to 29 µs and 294 to 115 µs.
Real rank-one calls keep the previous schedule.

At 32 inner steps, Float64 fell from 148 to 123 µs and 619 to 522 µs.
ComplexF64 fell from 543 to 499 µs at 4,096 rows but rose from 2,360 to
2,414 µs at 16,384. The projection improvement does not imply that every
individual product got faster.

## Related products and full tiles

The first baseline's calibration fell by 7.4% for arithmetic and 14.4%
for copies during the related products. Use the reverse-order repeat
for these comparisons. Its calibration changed by at most 3.2% during
this group. Across two types, two row counts and one or two callers,
the median reduction in Fast time was 13.2% for weighted GEMM, 5.3% for
the left-associated triple product, 13.4% for the A pullback and 16.2%
for right SYMM or HEMM. Seven of eight weighted cases and all cases in
the other three groups improved. These comparisons include the other
work in each call.

At 4,096 rows and 32 inner steps, the packed controls with 12, 18, 24
or 48 columns fill every six-column tile. Across those widths and two
leading dimensions, median changes by type were within 0.3%. Individual
changes ranged from an 8.0% increase to a 7.3% reduction. Copy calibration
changed by 7.2% in the candidate width run. This grid rules out a large
common slowdown more convincingly than small changes at a single width.

## Compilation and validation

With the same dense GEMM workload, the Julia 1.13.0 native package
library grew from 63,609,008 to 63,708,992 bytes (+0.16%). One build
per revision took 48.85 and 50.20 seconds respectively. These are focused
images, excluding debug symbols. [run.sh](run.sh) prints the build time and
the library size to the terminal; the archived files do not hold them. One
sample cannot establish a compilation time change. The full package image and native x86 performance remain
unmeasured here.

The [driver sweep](check.jl) compares all nine flag pairs, 31–33 rows,
1–19 columns and inner dimensions 1, 32 and one past the block size.
All 6,156 comparisons matched the direct schedule with `isequal`.
The study checks numerical agreement and zero warmed allocations before
timing. It uses four warmup rounds and 11 measured rounds in randomized
method order. The CSV ratios compare methods within a process. Compare
the `fast` medians across files for the implementation change.

## Reproduction

Use an instantiated root environment on macOS with Julia 1.13 and
single-threaded OpenBLAS. Run from the repository root at the commit
introducing this report. Each build uses a separate depot in front of the
existing Julia depot. Only the precompile workload is replaced.

```sh
out=$(mktemp -d)
dir=bench/results/2026-12-19_m1_projection_driver
sh "$dir/run.sh" "$out" base 4ee38281
sh "$dir/run.sh" "$out" new HEAD
for name in new base; do
    JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:" \
        julia +1.13 --startup-file=no --compiled-modules=existing --project="$out/$name" \
        -t2,0 bench/results/2026-12-19_m1_projection/study.jl related,projection,width 1982 \
        > "$out/${name}2.csv" 2> "$out/${name}2.log"
done
for name in new base; do
    JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:" \
        julia +1.13 --startup-file=no --compiled-modules=existing --project="$out/$name" \
        -t2,0 bench/results/2026-12-19_m1_projection/study.jl projection 1983 \
        > "$out/${name}3.csv" 2> "$out/${name}3.log"
done
julia +1.13 --project=. "$dir/check.jl"
```

The local `records` branch holds the CSV samples and calibration logs
under this directory. Use `dev/records.sh fetch` with the directory path.
