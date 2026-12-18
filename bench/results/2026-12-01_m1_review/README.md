# Apple M1 product, indexed-view and first-call measurements

## Padded Float32 TRMM

The table gives packed time divided by unpacked time for left, lower,
non-transposed TRMM. Each range covers two independent input seeds at each
of one and two simultaneous Julia callers. Each caller used one BLAS thread.
Both arms used the narrow diagonal tile from the [November 30 M1
study](../2026-11-30_m1_trmm/README.md). Each input passed the numerical
check, both arms gave identical bits, and each timed kernel allocated zero
bytes.

| Order | 6 right-hand sides | 7 right-hand sides | 8 right-hand sides |
|---:|---:|---:|---:|
| 112 | 0.678–0.694 | 0.815–0.820 | 0.768–0.784 |
| 128 | 0.688–0.694 | 0.803–0.811 | 0.770–0.778 |
| 132 | 0.894–0.910 | 1.007–1.011 | 0.956–0.965 |
| 135 | 0.972–1.005 | 1.062–1.066 | 1.008–1.042 |
| 136 | 0.911–0.922 | 1.017–1.024 | 0.963–0.974 |
| 137 | 0.971–0.976 | 1.059–1.066 | 1.008–1.043 |
| 140 | 0.932–0.947 | 1.030–1.070 | 0.979–0.985 |
| 144 | 0.690–0.711 | 0.870–0.875 | 0.824–0.850 |

At seven right-hand sides, packing saves 18–19% at order 112, costs 1.7–2.4%
at 136 and saves 12–13% at 144. The direction changes with both dimensions.
At order 136 six and eight right-hand sides favor packing. These observations
rule out a single minimum order for this region on the candidate tile.

Four of ten sessions met the power and 5% calibration-drift criteria.
Each case has 30 adjacent, order-balanced timing blocks. The same-arm control
ratios in qualifying sessions were 0.992–1.005, and the shortest timed batch
was 37.5 times the clock threshold. The case table retains the paired 95%
intervals, timing floors and disturbed sessions. Ratios refer to the recorded
inputs, compiler and candidate. They do not establish a portable default.

## First call with integer and native scalars

Each cell is the median elapsed time in milliseconds from three fresh Julia
processes. The process loaded InnerBLAS and prepared the arrays and workspace
before timing the first public call. The baseline is `e02cdb99`; `e447ef96`
added scalar conversion at the plain entry points. The array type is Float64.
Native scalars are Float64, and integer scalars are Int64. Weighted GEMM uses
a caller-owned workspace. The trial order was shuffled within each repetition.

| Operation | Integer, before | Integer, after | Native, before | Native, after |
|---|---:|---:|---:|---:|
| AXPY, length 16 | 3.84 | 2.79 | 0.12 | 0.13 |
| SYR, order 16 | 6.27 | 4.89 | 0.44 | 0.19 |
| Weighted GEMM, order 16 | 462.56 | 459.57 | 462.72 | 460.95 |

Integer AXPY and SYR had lower median first-call times after the change.
One baseline integer AXPY took 43.4 ms. The weighted GEMM ranges overlap for
both scalar types. Compilation accounts for nearly its entire first-call time.
All 36 numerical checks passed and every warm call recorded zero compilation
time. These are first calls inside an initialized process. Package loading and
image construction are outside the timer. With three repetitions, the absolute
times and ranges are more informative than a precise percentage improvement.
[Individual call and compilation times](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/latency.csv)

## Float32 batched GEMV workspace

Each arm used the same Fast GEMM route, inputs and output allocation. The
column-sized workspace ran unpacked. The larger workspace came from
`gemv_batch_workspace_size(Float32, n, n, b)` and enabled packing. Both arms
produced identical bits, passed the independent matrix-product check and
allocated zero bytes. Each range contains the median packed/unpacked time
from each of two independently seeded, power-stable sessions with calibration
drift under 5%. Two additional sessions exceeded the drift limit.

| Order | Right-hand sides | No transpose | Transpose |
|---:|---:|---:|---:|
| 512 | 8 | 1.758–1.762 | 1.000–1.006 |
| 512 | 16 | 1.392–1.447 | 0.775–0.776 |
| 768 | 8 | 1.592–1.648 | 1.000–1.002 |
| 768 | 16 | 1.438–1.446 | 0.774–0.777 |

For these dense squares, packing helped transposed batches with 16 columns.
The smaller workspace was faster on every non-transposed batch. At eight
columns the transposed times were close enough that these runs give little
reason to prefer either workspace. With four columns, the GEMM driver at these
orders uses no packing scratch, so the batch query returns the column size.
The results cover one Julia caller on this M1. [All batch sessions](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/batch.csv)

## Indexed output views

A public `axpy!` into a shuffled view checks for repeated indices on every
call. At length 30,000, median call time fell from 216.54 ms on `23d21f6d` to
0.0583 ms on `07896d10`. At 1,000 and 10,000 indices the corresponding
medians fell from 0.244 and 24.05 ms to 0.00158 and 0.0164 ms. Both revisions
allocated zero bytes, computed the expected output, and rejected a duplicate
inserted after timing. Each revision used seven warm calls on the same seeded
permutation in one AC-powered process. The index values here span a dense
range. Widely separated values can require additional passes through the
index vector. [Individual size results](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/indexed.csv)

## Small dense SYMM and HEMM

Warm task scratch reduced the time for every tested square at or above
the current minimum for its side and storage type. Both arms used native
real scalars, the upper stored triangle, and the same input and output
arrays. The plain arm used the workspace-free policy on revision
`55774b30`. The other arm borrowed already allocated task scratch.
Both SYMM and HEMM ran for all four types at orders 2, 4, 8, 16, 24, 32,
48 and 63. Ratios are borrowed time divided by plain time. Each range
covers both kernels and both qualifying seeds.

| Storage | Left minimum | At left minimum | Left, minimum through 63 | Right minimum | At right minimum | Right, minimum through 63 |
|---|---:|---:|---:|---:|---:|---:|
| Float32 | 16 | 0.332–0.404 | 0.295–0.486 | 24 | 0.702–0.864 | 0.702–0.904 |
| Float64 | 16 | 0.451–0.547 | 0.438–0.552 | 16 | 0.660–0.877 | 0.601–0.877 |
| ComplexF32 | 16 | 0.638–0.690 | 0.498–0.722 | 48 | 0.697–0.700 | 0.697–0.778 |
| ComplexF64 | 16 | 0.727–0.738 | 0.592–0.738 | 16 | 0.712–0.737 | 0.589–0.758 |

Two of four AC sessions met the 5% calibration limit, with drift of
2.1% and 4.8%. Same-arm control medians ranged from 0.978 to 1.012.
Both arms passed the dense product oracle and allocated zero bytes in
every qualifying case. Each measurement starts with warm scratch. The
cost of creating or growing the task buffer falls outside these times.
The measured grid supports the current cutoffs for these dense upper-triangle
inputs. Orders between grid points, lower triangles, rectangular shapes and
other machines need separate measurements. [Calibrated cases](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/small.csv)

The earlier integer-scalar pilot used real SYMM and complex HEMM. Its
borrowing wrapper reported 32 bytes and did not record calibration drift
or continuous power state. [Pilot cases](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/small-pilot.csv)

## Unchanged-precision comparisons

When `promote_type(F,T) == T`, ordinary Fast and `Widened{F}(Fast())`
compute in the same precision. This study compares the native Fast schedule
with the former widened fallback on revision `55774b30`, using identical
seeded values and separate outputs. The table gives native time divided by
fallback time. Each range spans the two tested sizes and both qualifying
seeds. ASUM, NRM2 and AXPBY used lengths 1,023 and 8,192. Matrix-vector
products used orders 64 and 193, an upper triangle, and zero output scale.
AXPBY also used zero output scale.

| Storage | ASUM | NRM2 | AXPBY | Real SYMV or complex HEMV |
|---|---:|---:|---:|---:|
| Float32 | 0.044–0.058 | 0.051–0.057 | 0.938–1.016 | 0.050–0.203 |
| Float64 | 0.086–0.103 | 0.127–0.128 | 0.956–1.043 | 0.109–0.142 |
| ComplexF32 | 0.043–0.048 | 0.050–0.053 | 0.968–1.025 | 0.094–0.269 |
| ComplexF64 | 0.085–0.091 | 0.128–0.128 | 0.933–1.034 | 0.156–0.260 |

Native Fast was faster for both reductions and for every matrix-vector
case. AXPBY depended on type and size. At length 8,192, native Float32 AXPBY
was faster on both seeds, while the Float64 comparison changed direction.
These results support the native reduction and matrix-vector routes and
give no general reason to switch AXPBY. Two of six AC sessions qualified,
with calibration drift of 2.0% and 2.3%. The same-arm control medians ranged
from 0.996 to 1.012. All qualifying calls passed their numerical oracle
and allocated zero bytes. [Calibrated cases](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/unchanged.csv)

Each session used Julia 1.13.0 and one BLAS thread on Apple M1. The harness
checked the clean kernel revision before and after timing. The package-image
target was recorded as `unknown`. Each case has 24 order-balanced paired
blocks and a same-arm control. The CSVs include sessions above the 5% drift
limit so the selection can be reproduced.

## Reproduction

Use Julia 1.13.0 on Apple M1, Python 3.11 or later and the pinned benchmark
environment. Set `JULIA_IMAGE_THREADS=1`, `JULIA_NUM_PRECOMPILE_TASKS=1` and
`OPENBLAS_NUM_THREADS=1`. Set `JULIA_DEPOT_PATH` to a depot with the benchmark
dependencies. Each command runs one Julia process at a time on AC power with
Low Power Mode off. The first-call comparison builds separate native package
images for the two local Git revisions. The TRMM comparison uses the native
candidate checkout and depot from the [narrow diagonal tile study](../2026-11-30_m1_trmm/README.md).

For a new run, use a separate clone with `scratch` outside the repository.
In that clone only, replace the recorded commit IDs in `run.py` and its
source checks in `verify.py` and `../2026-11-30_m1_structured_followup/verify.py`
using the [public revision index](../revisions.md). Keep the length of each
prefix. Leave the original scripts unchanged for the archived CSV checks
below. Run the following commands from this directory.

```sh
python3 run.py trmm "$julia_bin" "$scratch" --candidate "$candidate" --candidate-depot "$candidate_depot"
python3 run.py latency "$julia_bin" "$scratch"
python3 verify.py trmm "$scratch/trmm" --rebuilt-image
python3 verify.py latency "$scratch/latency"
python3 run.py batch "$julia_bin" "$scratch"
python3 run.py indexed "$julia_bin" "$scratch" --candidate-revision 146e230e
python3 verify.py batch "$scratch/batch"
python3 verify.py indexed "$scratch/indexed"
# Independent comparisons for small products and unchanged-precision widening
python3 run.py small "$julia_bin" "$scratch"
python3 run.py unchanged "$julia_bin" "$scratch"
python3 verify.py small "$scratch/small"
python3 verify.py unchanged "$scratch/unchanged"
```

The [raw records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/records.tar.gz) contain the individual trials and the power
samples from the monitored sessions. To reproduce the CSV files from those
records, extract the archive and invoke each verifier on its study directory:

```sh
mkdir -p "$scratch/archived"
tar -xzf records.tar.gz -C "$scratch/archived"
for study in trmm latency batch indexed small-pilot small unchanged; do
    python3 verify.py "$study" "$scratch/archived/$study" > "$scratch/$study.csv"
    cmp "$study.csv" "$scratch/$study.csv"
done
```

To verify the archived TRMM records, omit `--rebuilt-image` to check the
original native image digest. The verifier checks the candidate source,
harness revision, manifest, script, calibration, power, timing order,
allocation checks and numerical results. [Per-session TRMM comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-01_m1_review/trmm.csv)
