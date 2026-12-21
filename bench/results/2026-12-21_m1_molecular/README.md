# Molecular contraction shapes on Apple M1

These measurements isolate three dense contractions using synthetic
Float64 or ComplexF64 inputs. They exclude integral generation, density
packing, Cholesky decomposition and other work in a molecular solver.
The benchmark uses only this repository.

## Results

The table gives median times in microseconds for the first one-caller
batch. The last column gives the range of the paired Fast/OpenBLAS time
ratios across two batches of the revised code. A ratio below one favors
Fast. OpenBLAS times in the table come from the revised run.

| Operation | Fast at `84ea321f` | Revised Fast | OpenBLAS | Revised Fast/OpenBLAS |
| --- | ---: | ---: | ---: | ---: |
| Real GEMM, 600 × 55 × 55 | 95.6 | 84.4 | 88.3 | 0.955–0.956 |
| Real GEMM, 1,310 × 55 × 55 | 210.8 | 185.2 | 192.6 | 0.961 |
| Real GEMV, 1,681 × 1,681 | 780.9 | 467.7 | 534.0 | 0.854–0.872 |
| Complex rotation, 240 outputs | 514.1 | 493.2 | 531.4 | 0.930–0.931 |

In the repeat, the original and revised one-caller GEMV medians were
692.5 and 503.0 µs. With two callers the revised GEMV took 0.996 and
1.048 of OpenBLAS time. The previous ratios were 1.288 and 1.154.
The two-caller result is close enough that either library can win.

The original rotation was slower than two explicit InnerBLAS GEMMs,
as in the application. Its reported 16–19% deficit against OpenBLAS
did **not** reproduce here. The original Fast/OpenBLAS ratios were
0.971 and 0.952. The original and revised measurements used separate
Julia processes. Comparisons within a process help isolate the effects
of layout and scheduling from changes in machine load or compiled code.

## Pair weights

The operation is `C = 0.5 * A * transpose(B)` with `β = 0`. The panel of A
has 600 or 1,310 rows and 55 columns. B is 55 × 55. In the first batch
at 600 rows the original packed call took 95.5 µs. Packing B ahead of
time reduced it to 94.6 µs, while reading both matrices directly took
84.2 µs. Prepacking B leaves the copy of A and the last tile in place.

The general packed schedule computes six columns at a time. For 55
columns the last tile needs only one column. The revised eight-lane
Float64 driver keeps the packed pitch of six and computes only the
remaining columns. The packed and prepacked calls took 89.0 and 88.1 µs.
Unprofiled Fast skips both copies when the layout and dimensions allow
it. The explicit NEON profile also took 84.4 µs for this shape.

Across the 39 additional shapes, the median ratio to OpenBLAS fell from
1.064 to 0.959 for one caller and from 1.066 to 0.963 for two. Fast won
30 and 27 of those 39 comparisons. The grid includes all six column
remainders and inner dimensions from 48 to 64. The smaller gain at
2,048 rows limits the case for extending this rule to taller matrices.

## Dense Coulomb product

The matrix is stored by columns. The input is a contiguous vector,
as after copying a transposed density. The call has `α = 1`, `β = 0`
and no transpose. The 1,681-square matrix occupies about 21.6 MiB,
while the output occupies about 13 KiB.

The ordinary loop reads four matrix columns together. A single column
per pass trades more accesses to the small output for a contiguous
stream through the matrix. In the first revised batch at order 1,681,
one, two, four and eight columns per pass took 463, 551, 713 and 656 µs.
The arithmetic order within each row stays fixed. On smaller matrices
the four-column loop can be faster. The [selection limits](../../../doc/src/fast_policy.md)
keep that loop below 16 MiB.

Of 18 additional shapes, 13 met the new conditions. The median ratio
to the four-column loop was 0.693 with one caller and 0.840 with two.
The ratios to OpenBLAS were 0.854 and 1.000. These are warmed timings
of repeated reads of the same matrices.

## Occupied–virtual rotations

Each product is `V' * L * U`, with V of size 24 × 5, L of size 24 × 24
and U of size 24 × 19. There are 144 single factors and 48 pairs.
Each pair contributes its stored matrix and an implicit adjoint.
Left association uses a 5 × 24 intermediate. Right association uses
24 × 19 and took 841 µs in the first revised batch.

Previously, the first GEMM received the lazy middle operand with an
explicit N flag. This required generic indexing. A single transpose or
adjoint on strided BLAS storage now becomes a flag on the stored
matrix, in either product order. No copy or extra workspace is needed.

| Inputs for 240 outputs | Original GEMM3 | Original two GEMMs | Revised GEMM3 | Revised two GEMMs |
| --- | ---: | ---: | ---: | ---: |
| 240 stored, no adjoints | 455.2 | 488.6 | 496.5 | 542.2 |
| 192 stored, 48 adjoints | 514.1 | 489.4 | 493.2 | 529.7 |
| 120 stored, 120 adjoints | 574.1 | 479.6 | 483.9 | 518.4 |

The first one-caller batch shows the cost of increasing the fraction
of adjoints within each process. The revised call no longer slows as
the fraction grows. The stored-only and explicit calls also changed
between processes, so the absolute improvement on the mixed workload
is less certain. Two explicit GEMMs with a lazy operand and an N flag
still paid the generic access cost, taking 583.2 µs in the revised
mixed case. With separate calls, pass the stored matrix and the C flag.

## Reproduction and limits

The [study](study.jl) uses the [paired timing loop](../2026-12-19_m1_projection/study.jl).
Julia 1.13.0 ran on Apple M1 on AC power with Low Power Mode off.
OpenBLAS 0.3.30 used one thread. Two Julia callers use separate arrays,
start together and report the slower completion. Four warm-up rounds
precede eleven measured rounds in randomized order. Setup and reset
are outside the timer. Every timed method passed the size-scaled BLAS
comparison and allocated zero bytes after warm-up. Fast also matched
the explicit unpacked product, four-column GEMV or pair of flagged
GEMMs under `isequal` on these finite inputs.

From the repository root, use the checkout for the revised run.
For the baseline, extract the original package beside a copy of the
same manifest. Keep the study script in the revised checkout.

```sh
d=bench/results/2026-12-21_m1_molecular
old=$(mktemp -d)
git archive 84ea321f src ext Project.toml | tar -x -C "$old"
cp Manifest.toml "$old/"
export OPENBLAS_NUM_THREADS=1
run_study() {
    julia +1.13 --startup-file=no --compiled-modules=existing -t2,0 \
        --project="$1" "$d/study.jl" "$2" "$3" >"$4.csv" 2>"$4.log"
}
for label in old new
do
    project=.
    if [ "$label" = old ]; then project="$old"; fi
    run_study "$project" focus 21721 "${label}focus"
    run_study "$project" grid 21722 "${label}grid"
    run_study "$project" focus 21724 "${label}repeat"
done
```

The archived runs shared one Julia process per revision. After the
first group, `campaign("grid", 21722)` and `campaign("focus", 21724)`
ran in that process with separate output files. The commands above
isolate each group. Odd seeds run one caller first. Each CSV records
the eleven times in microseconds. For rotations, the three dimensions
in the CSV count singles, pairs and outputs. The ratio column is the
median of the method's time divided by Fast in each round. For other
comparisons divide the individual times within each round, then take
the median. Each grid shape contributes one median.

Median calibration samples ranged from 49.0 to 50.3 GF/s and 68.5 to
86.1 GB/s. In the revised grid, the median absolute difference of
Fast/control from one was 0.1% and 0.2% for one and two callers.
Individual differences reached 6.3% and 11.2%. Close results should
be repeated on the application data. The comparison does not measure
first-call compilation, image size or other CPU families.
