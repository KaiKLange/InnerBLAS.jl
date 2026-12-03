# M1 TRMM callers and layouts, 2026-10-29

The explicit `Fast(trmm_pack_columns=32)` setting improves every tested case
where it changes selection, with one and two callers on dense matrices and
two callers on padded matrices. Four-caller Float32 results agree. Four-caller
Float64 remains provisional: its first run barely passed calibration and its
repeat failed the drift gate. Portable defaults are unchanged.

## Method and limits

These runs measure `cf2d12b` with the caller benchmark and its test
uncommitted (diff hash
`26224488f25cb0bd2303da849243ce9a22713d3fbffde60d8a90b5d7efed3bfd`).
No source changed during measurement. The machine was an Apple M1 on AC power,
with low-power mode disabled, Julia 1.13.0, native `apple-m1` image, automatic
bounds checks, one BLAS thread, and no explicit CPU affinity. The benchmark
manifest hash was `db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.

Each process tests one caller count, layout and element type: both triangles,
orders 191/384/767, columns 31/32/48/96, left transpose, non-unit diagonal,
alpha 0.75. Each worker owns its operands and algorithm-sized workspace.
Variants are prewarmed before calibration. Three shuffled passes each use
30 synchronized rounds, with restoration outside the timer. Every worker's
output is checked on every pass; allocation checks are serialized across workers.
All 2,304 rows in the 16 runs pass numerical and allocation checks.

Padded views start at row and column two, with extra leading-dimension storage.
Row-strided views use every second row of A, B or both. Actual strides are
recorded. The Fast packing override requires unit row stride in both operands;
all row-strided cases are therefore controls using the same arithmetic path.
Changing the setting can still change the workspace size allocated at setup.

The table reports candidate/current Fast slowest-worker median time: first
pair variants within each pass, then take the median of three ratios per case,
then the geometric mean across cases. Each changed-selection group has 12
cases. Lower is better. These aggregates are not application-weighted speedups.
The accompanying [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-29_m1_trmm_callers.csv) also records pooled median
time and aggregate throughput ratios for every case. It selects the latest
non-disturbed run for each configuration; the four-caller Float64 entry retains
the borderline first run and must be read with the repeat limitation below.

| Layout | Callers | Float32 mean / worst | Float64 mean / worst |
|:--|--:|--:|--:|
| Dense | 1 | 0.543 / 0.784 | 0.638 / 0.841 |
| Dense | 2 | 0.551 / 0.781 | 0.637 / 0.843 |
| Dense | 4 | 0.552 / 0.782 | 0.637 / 0.839 (provisional) |
| Padded | 2 | 0.559 / 0.796 | 0.669 / 0.867 |

Unchanged dense/padded controls have geometric-mean ratios from 0.998 to 1.001.
Row-strided control means range from 0.999 to 1.008, with a worst individual
case of 1.140. Same-path variation reinforces the need to avoid deriving
thresholds from isolated timing differences. These measurements do not cover
other CPUs, compilers, complex types, right-side or non-transposed products.

## Calibration records

Each record contains 144 rows. IDs are the eight-character filename suffixes;
raw TOML records are in the ignored `doc/measurements/` directory. Dates are
October 30 UTC, October 29 locally. Every record is complete and source-stable.
The drift limit is 5%.

| Callers | Layout | Type | ID | Drift |
|--:|:--|:--|:--|--:|
| 1 | dense | Float32 | cb2be7b7 | 2.263% |
| 1 | dense | Float64 | d67e7167 | 1.595% |
| 2 | dense | Float32 | cdab16bc | 0.482% |
| 2 | dense | Float64 | d898f7f4 | 0.450% |
| 4 | dense | Float32 | 4f7828a3 | 1.896% |
| 4 | dense | Float64 | dfa517bf | 4.995% |
| 2 | padded | Float32 | e395c200 | 2.422% |
| 2 | padded | Float64 | d50eb813 | 0.719% |
| 2 | strided-a | Float32 | fe785a5c | 3.490% |
| 2 | strided-a | Float64 | d83ac96a | 3.810% |
| 2 | strided-b | Float32 | 051ccc41 | 4.229% |
| 2 | strided-b | Float64 | 862aa455 | 13.271% (excluded) |
| 2 | strided-ab | Float32 | 6f77ab6f | 0.203% |
| 2 | strided-ab | Float64 | f85d4c0c | 4.678% |
| 2 | strided-b | Float64 repeat | 76724442 | 1.873% |
| 4 | dense | Float64 repeat | b703dbe8 | 6.980% (excluded) |

The strided-B repeat replaces the disturbed original. The four-caller Float64
repeat does not establish stable calibration, so no broader profile adoption
is justified by that configuration yet. Failed calibration is not a numerical
failure, but its timings are excluded from performance claims.

## Reproduction

Instantiate the benchmark environment, then run each configuration serially,
with competing heavy work stopped. For example:

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 caffeinate -i \
  julia +1.13 --threads=2 --startup-file=no --check-bounds=auto \
  --project=bench bench/trmm_callers.jl 2 padded Float32
```

Use callers 1/2/4 for `dense`, and two callers for `padded`, `strided-a`,
`strided-b` and `strided-ab`; repeat each for Float32 and Float64. Each process
calibrates before and after its bounded 24-case batch. The focused test items
`harness: TRMM caller` and `harness: concurrent timing` check private storage,
view preservation, numerical results and every worker's allocation status.
