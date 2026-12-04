# Xeon left TRSM packing thresholds, December 4

The packed against the unpacked left solve of `trsm!` with a workspace, at
orders 64 to 2048 and 8 to 1024 columns, with the default tiles and with
those of the `:avx512` profile, compared with the choice of the table
`TRSM_THRESHOLDS`, and the left thresholds refitted from these timings and
checked at other orders and column counts. The thresholds change the time
of a solve and not its bits.

## Environment

- Intel Xeon W-2145 (Skylake-SP, AVX-512, 8 cores, 16 threads), Linux 6.8,
  Julia 1.13.4, native package image with automatic bounds checks.
- Source: `src/` of `60e45061`, whose table the sections on results and
  findings describe; the section on the refit gives the thresholds that
  replace it. The timings of the forced drivers do not depend on the
  table.
- One Julia process per element type and profile, one thread, pinned with
  `taskset` to one logical CPU of an otherwise idle machine; one process at
  a time.

```
taskset -c 4 julia --startup-file=no --project=bench --check-bounds=auto -t1 \
    bench/trsm_left_thresholds.jl Float64 --profile=default --out=default_Float64_padded_1.tsv
```

The files `<profile>_<type>_padded_1.tsv` and `_padded_2.tsv` are two runs
of this command for each BLAS type and for `--profile=default` and
`--profile=avx512`; `_dense.tsv` is one run with `--pad=0`. The files
`_heldout_padded.tsv` and `_heldout_dense.tsv` are one run each with
`--pad=16` and `--pad=0` and
`--orders=32,48,80,160,224,320,448,640,896,1280,1792
--columns=10,20,28,40,56,80,112,160,320,640`, and the Float64 files
`_narrow_padded.tsv` and `_narrow_dense.tsv` one run each with
`--orders=1280,1408,1536,1664,1792,1920,2048 --columns=8,9,10,11,12,14`.
The summary of a set of files is printed again, with the table of the
current source, by

```
julia --project=bench bench/trsm_left_thresholds.jl Float64 --profile=default \
    --from=default_Float64_padded_1.tsv,default_Float64_padded_2.tsv
```

## Method

`bench/trsm_left_thresholds.jl` times the left `BySize` algorithm of the
profile's `trsm!` forced to its packed driver and forced to its unpacked
driver, for a lower triangle with `op(A) = A` and with `op(A)` transposed
(conjugated for a complex type), `α = 0.75`, orders 64, 96, 128, 192, 256,
384, 512, 768, 1024, 1536 and 2048 and 8, 12, 16, 24, 32, 48, 64, 96, 128,
192, 256, 384, 512, 768 and 1024 columns. The two drivers alternate in five
rounds of at least 2 ms; the least time of each is kept, and the least time
of the copy that restores `B` before each call is subtracted. In the padded
runs `A` and `B` are the leading rows of parents with 8 more rows; in the
dense run they are whole matrices, whose columns are a power of two of
bytes apart at orders 64, 128, 256, 512, 1024 and 2048.

The ratio is the packed time over the unpacked time. The loss of a case is
the time of the driver that the table selects over the lesser time. The
padded columns give the least times of the two padded runs. The thresholds
`size` decide the orders up to `kc = 256`, and the thresholds `large` the
orders above it. A Float32 solve of 9 to 448 rows and at least 32 columns
takes the row form with every threshold and is left out, which leaves 198
Float32 cases of 330.

## Results with the table of `60e45061`

| Type, `op(A)` | Orders | Packs: cases, ratio | Keeps: cases, ratio | Largest loss, padded | Largest loss, dense |
|:--|:--|:--|:--|:--|:--|
| Float32, A | 64 to 256 | 0 | 20, 1.29 to 2.03 | 1.00 at 64 × 8 | 1.00 at 64 × 8 |
| Float32, A | 384 to 2048 | 51, 0.65 to 1.03 | 28, 0.79 to 1.68 | 1.27 at 2048 × 12 | 1.62 at 2048 × 12 |
| Float32, Aᵀ | 64 to 256 | 0 | 20, 1.07 to 1.53 | 1.00 at 64 × 8 | 1.00 at 64 × 8 |
| Float32, Aᵀ | 384 to 2048 | 50, 0.38 to 0.88 | 29, 0.71 to 1.77 | 1.42 at 1024 × 32 | 1.18 at 1536 × 32 |
| Float64, A | 64 to 256 | 0 | 75, 1.00 to 1.71 | 1.00 at 64 × 8 | 1.00 at 192 × 1024 |
| Float64, A | 384 to 2048 | 62, 0.63 to 1.07 | 28, 0.80 to 2.13 | 1.25 at 2048 × 12 | 1.32 at 1536 × 12 |
| Float64, Aᵀ | 64 to 256 | 35, 0.80 to 0.92 | 40, 0.88 to 1.61 | 1.14 at 128 × 96 | 1.14 at 96 × 96 |
| Float64, Aᵀ | 384 to 2048 | 66, 0.31 to 1.12 | 24, 0.75 to 2.00 | 1.34 at 2048 × 24 | 1.16 at 384 × 32 |
| ComplexF32, A | 64 to 256 | 0 | 75, 1.00 to 1.29 | 1.00 at 256 × 768 | 1.01 at 256 × 512 |
| ComplexF32, A | 384 to 2048 | 68, 0.47 to 0.92 | 22, 0.86 to 1.40 | 1.17 at 2048 × 16 | 1.14 at 384 × 48 |
| ComplexF32, Aᴴ | 64 to 256 | 0 | 75, 0.86 to 2.37 | 1.16 at 192 × 1024 | 1.17 at 192 × 1024 |
| ComplexF32, Aᴴ | 384 to 2048 | 60, 0.62 to 1.21 | 30, 1.29 to 2.76 | 1.21 at 384 × 48 | 1.22 at 384 × 48 |
| ComplexF64, A | 64 to 256 | 0 | 75, 1.00 to 1.69 | 1.00 at 192 × 768 | 1.07 at 256 × 384 |
| ComplexF64, A | 384 to 2048 | 62, 0.49 to 1.02 | 28, 0.93 to 1.75 | 1.07 at 384 × 128 | 1.03 at 1536 × 16 |
| ComplexF64, Aᴴ | 64 to 256 | 0 | 75, 0.96 to 3.14 | 1.05 at 96 × 384 | 1.06 at 256 × 512 |
| ComplexF64, Aᴴ | 384 to 2048 | 36, 0.63 to 1.13 | 54, 0.85 to 2.80 | 1.18 at 384 × 384 | 1.14 at 2048 × 32 |

### Tiles of the `:avx512` profile

| Type, `op(A)` | Orders | Packs: cases, ratio | Keeps: cases, ratio | Largest loss, padded | Largest loss, dense |
|:--|:--|:--|:--|:--|:--|
| Float32, A | 64 to 256 | 0 | 20, 1.36 to 3.27 | 1.00 at 64 × 8 | 1.00 at 64 × 8 |
| Float32, A | 384 to 2048 | 59, 0.53 to 0.96 | 20, 0.87 to 2.12 | 1.15 at 1024 × 16 | 1.19 at 1024 × 16 |
| Float32, Aᵀ | 64 to 256 | 0 | 20, 1.29 to 2.49 | 1.00 at 64 × 8 | 1.00 at 64 × 8 |
| Float32, Aᵀ | 384 to 2048 | 35, 0.45 to 0.80 | 44, 0.63 to 2.43 | 1.58 at 1536 × 96 | 1.30 at 2048 × 96 |
| Float64, A | 64 to 256 | 36, 0.78 to 0.97 | 39, 0.89 to 2.05 | 1.13 at 256 × 48 | 1.10 at 192 × 48 |
| Float64, A | 384 to 2048 | 78, 0.41 to 0.99 | 12, 0.99 to 2.11 | 1.01 at 512 × 16 | 1.10 at 512 × 16 |
| Float64, Aᵀ | 64 to 256 | 28, 0.70 to 0.93 | 47, 0.85 to 2.03 | 1.17 at 192 × 96 | 1.17 at 192 × 96 |
| Float64, Aᵀ | 384 to 2048 | 54, 0.45 to 0.90 | 36, 0.89 to 2.33 | 1.12 at 768 × 48 | 1.07 at 1536 × 48 |
| ComplexF32, A | 64 to 256 | 0 | 75, 0.97 to 1.56 | 1.03 at 256 × 48 | 1.00 at 64 × 8 |
| ComplexF32, A | 384 to 2048 | 68, 0.23 to 0.76 | 22, 0.75 to 1.59 | 1.33 at 1536 × 8 | 1.33 at 384 × 512 |
| ComplexF32, Aᴴ | 64 to 256 | 0 | 75, 0.81 to 3.74 | 1.23 at 256 × 1024 | 1.21 at 128 × 1024 |
| ComplexF32, Aᴴ | 384 to 2048 | 42, 0.42 to 0.96 | 48, 0.78 to 5.87 | 1.29 at 2048 × 96 | 1.18 at 2048 × 96 |
| ComplexF64, A | 64 to 256 | 9, 0.84 to 1.11 | 66, 0.99 to 1.81 | 1.11 at 256 × 64 | 1.05 at 256 × 48 |
| ComplexF64, A | 384 to 2048 | 88, 0.23 to 1.00 | 2, 1.10 to 1.20 | 1.00 at 768 × 8 | 1.05 at 2048 × 8 |
| ComplexF64, Aᴴ | 64 to 256 | 5, 0.94 to 1.24 | 70, 0.90 to 5.26 | 1.24 at 256 × 256 | 1.10 at 64 × 1024 |
| ComplexF64, Aᴴ | 384 to 2048 | 40, 0.46 to 1.08 | 50, 0.69 to 5.17 | 1.45 at 2048 × 96 | 1.45 at 2048 × 96 |

With the tiles of the `:avx512` profile and `op(A)` transposed, at orders
384 to 2048, the ratio by the column count of `B` (padded runs; "packs"
where the table packs every order):

| Columns | Float32 | Float64 | ComplexF32 | ComplexF64 |
|--:|:--|:--|:--|:--|
| 8 | 2.08 to 2.43 | 1.99 to 2.33 | 4.66 to 5.87 | 3.80 to 5.17 |
| 12 | 1.74 to 1.92 | 1.68 to 2.15 | 2.97 to 3.50 | 2.18 to 3.11 |
| 16 | 1.51 to 1.69 | 1.56 to 2.00 | 2.67 to 3.15 | 2.11 to 2.96 |
| 24 | 1.06 to 1.27 | 1.09 to 1.28 | 1.98 to 2.28 | 1.53 to 2.22 |
| 32 | 1.01 to 1.21 | 1.08 to 1.23 | 1.59 to 1.87 | 1.24 to 1.87 |
| 48 | 0.81 to 0.99 | 0.89 to 0.97 | 1.19 to 1.43 | 0.96 to 1.49 |
| 64 | 0.73 to 0.95 | 0.82 to 0.90 (packs) | 0.96 to 1.20 | 0.82 to 1.32 |
| 96 | 0.63 to 0.85 | 0.70 to 0.83 (packs) | 0.78 to 1.07 | 0.69 to 1.13 |
| 128 | 0.60 to 0.80 (packs) | 0.64 to 0.79 (packs) | 0.67 to 0.96 (packs) | 0.62 to 1.08 (packs 5 of 6) |
| 192 | 0.55 to 0.76 (packs) | 0.57 to 0.73 (packs) | 0.59 to 0.93 (packs) | 0.56 to 0.99 (packs 5 of 6) |
| 256 | 0.52 to 0.74 (packs) | 0.54 to 0.72 (packs) | 0.52 to 0.84 (packs) | 0.53 to 0.92 (packs) |

## Findings with the table of `60e45061`

- The packed solve of a narrow `B` is slower at every order above `kc`:
  with 8 columns, 0.94 to 2.13 times the unpacked time with the default
  tiles and `op(A) = A`, 1.2 to 2.8 times with `op(A)` transposed, and 2.0
  to 5.9 times with the tiles of the `:avx512` profile and `op(A)`
  transposed. With those tiles and `op(A)` transposed, a `B` of 8 to 32
  columns takes 1.0 to 5.9 times the unpacked time, and the packed solve is
  the faster one from 48 columns for the real types, from 64 to 128 columns
  for ComplexF32 and from 48 to 192 columns, by the order, for ComplexF64.
- Over both layouts the choice of the table takes at most 1.62 times the
  lesser time with the default tiles and 1.58 times with those of the
  profile. The cases with a loss above 1.10 in the padded and in the dense
  runs are 39 of 1188 with the default tiles and 42 of 1188 with those of
  the profile.
- The largest losses are solves that the table keeps unpacked:
  - default tiles, real types: 12 columns at orders 1536 and 2048 with
    `op(A) = A` (1.05 to 1.62), and 24 to 32 columns at orders 768 to 2048
    with `op(A)` transposed (up to 1.42 padded and 1.18 dense);
  - `:avx512` tiles, Float32 with `op(A)` transposed, which that table
    packs from 128 columns: 96 columns at orders 768 to 2048 (1.48 to 1.58
    padded, 1.21 to 1.30 dense) and 64 columns (1.30 to 1.37 padded, at
    most 1.10 dense);
  - `:avx512` tiles, ComplexF64 with `op(A)` conjugated: 96 columns at
    orders 1536 and 2048 (1.22 to 1.45) and 64 columns at order 2048
    (1.20);
  - `:avx512` tiles, ComplexF32 with `op(A) = A`: 8 columns at orders 1024
    to 2048 (1.13 to 1.33) and 12 to 16 columns at order 512 (1.17 to
    1.30).
- Below `kc`, ComplexF32 with `op(A)` conjugated and 384 to 1024 columns is
  kept unpacked by both tables at a loss of 1.06 to 1.23; the packed solve
  takes 0.81 to 0.94 of the unpacked time there.
- With the default tiles, ComplexF32 with `op(A)` conjugated packs 48
  columns above `kc` at 1.08 to 1.22 times the unpacked time.
- The padded and the dense runs agree on which driver is faster except
  near the crossovers. They differ most for the real transposed solves of
  24 to 96 columns that the tables keep unpacked, which lose more in the
  padded runs.

## Refit

The thresholds `size` and `large` of each BLAS type and flag of `op(A)`
were chosen from the ratios of the grid, in both layouts, as the simplest
`PackThreshold(rows, cols, k, work)` that packs where the packed solve is
the faster one in both layouts and keeps the other shapes unpacked; the
work of a left solve of order `m` with `n` columns is `m² n`. They were then
checked on the held-out orders and column counts, and the Float64
thresholds with `op(A) = A` on the narrow shapes. The cases count the
padded and the dense layout separately: 2376 grid cases and 1564 other
shapes per tile set.

### Default tiles

| Type, `op(A)` | `size` | `large` | Grid: cases above 1.10, largest loss | Other shapes: cases above 1.10, largest loss |
|:--|:--|:--|:--|:--|
| Float32, A | (512, 64, 0, 0) | (512, 12, 0, 60e6) → (512, 12, 0, 48e6) | 7, 1.62 → 4, 1.17 | 4, 1.30 → 4, 1.30 |
| Float32, Aᵀ | (0, 64, 0, 32768) → (0, 48, 0, 32768) | (0, 48, 0, 0) → (768, 32, 0, 0) | 10, 1.42 → 4, 1.18 | 12, 1.35 → 6, 1.17 |
| Float64, A | never | (384, 16, 0, 24e6) → (384, 9, 0, 20e6) | 4, 1.32 → 1, 1.14 | 10, 1.66 → 6, 1.40 |
| Float64, Aᵀ | (0, 128, 0, 32768) → (0, 64, 0, 32768) | (0, 32, 0, 32768) → (0, 24, 0, 8e6) | 15, 1.34 → 1, 1.11 | 19, 1.42 → 2, 1.24 |
| ComplexF32, A | never | (0, 24, 0, 8e6) → (0, 16, 0, 3e6) | 5, 1.17 → 0, 1.05 | 6, 1.19 → 0, 1.04 |
| ComplexF32, Aᴴ | never → (48, 128, 0, 0) | (0, 48, 0, 6e6) → (0, 96, 0, 0) | 61, 1.22 → 0, 1.06 | 25, 1.16 → 0, 1.09 |
| ComplexF64, A | never | (0, 16, 0, 20e6) | 0, 1.07 → 0, 1.07 | 1, 1.13 → 1, 1.13 |
| ComplexF64, Aᴴ | never | (0, 8, 0, 128e6) → (0, 64, 0, 96e6) | 4, 1.18 → 1, 1.18 | 3, 1.11 → 2, 1.11 |

### Tiles of the `:avx512` profile

| Type, `op(A)` | `size` | `large` | Grid: cases above 1.10, largest loss | Other shapes: cases above 1.10, largest loss |
|:--|:--|:--|:--|:--|
| Float32, A | never | (512, 12, 0, 18e6) → (512, 12, 0, 16e6) | 3, 1.19 → 1, 1.17 | 4, 1.23 → 0, 1.08 |
| Float32, Aᵀ | (256, 256, 0, 0) | (0, 128, 0, 0) → (0, 64, 0, 24e6) | 18, 1.58 → 4, 1.24 | 21, 1.50 → 5, 1.22 |
| Float64, A | (96, 64, 96, 0) → (96, 48, 96, 0) | (384, 12, 0, 6e6) → (384, 9, 0, 6e6) | 4, 1.13 → 1, 1.10 | 8, 2.05 → 2, 1.15 |
| Float64, Aᵀ | (96, 128, 0, 0) → (96, 80, 0, 0) | (0, 64, 0, 0) → (0, 56, 0, 0) | 8, 1.17 → 2, 1.12 | 18, 1.25 → 2, 1.11 |
| ComplexF32, A | (448, 48, 448, 0) → (384, 64, 0, 0) | (512, 12, 0, 4.5e6) → (512, 8, 0, 3e6) | 21, 1.33 → 1, 1.10 | 11, 1.61 → 4, 1.36 |
| ComplexF32, Aᴴ | (384, 128, 0, 0) → (48, 160, 0, 0) | (384, 128, 0, 0) → (384, 96, 0, 18e6) | 45, 1.29 → 0, 1.05 | 26, 1.29 → 1, 1.11 |
| ComplexF64, A | (256, 0, 256, 4.096e6) | (384, 12, 0, 0) | 1, 1.11 → 1, 1.11 | 2, 1.15 → 2, 1.15 |
| ComplexF64, Aᴴ | (256, 256, 0, 0) → (384, 192, 0, 0) | (448, 128, 0, 0) → (0, 64, 0, 100e6) | 13, 1.45 → 5, 1.18 | 7, 1.41 → 1, 1.15 |

Over all types, the cases with a loss above 1.10 fall from 106 to 11 on the
grid and from 80 to 21 at the other shapes with the default tiles, and from
113 to 15 and from 97 to 17 with those of the profile. The largest loss
falls from 1.62 to 1.18 and from 1.66 to 1.40 with the default tiles, and
from 1.58 to 1.24 and from 2.05 to 1.36 with those of the profile.

Float64 with `op(A) = A` and 8 to 14 columns, packed over unpacked time in
the padded and the dense run:

| Order | Default tiles: 8, 9, 10, 11, 12, 14 columns | `:avx512` tiles: 8, 9, 10, 11, 12, 14 columns |
|--:|:--|:--|
| 1280 | 1.06/1.06, 1.07/1.05, 1.02/1.03, 1.01/1.11, 0.94/1.05, 0.83/0.78 | 1.23/1.13, 1.21/1.10, 1.09/0.99, 1.04/0.96, 0.96/0.90, 0.93/0.85 |
| 1408 | 1.06/1.01, 1.02/1.00, 1.10/0.99, 1.04/0.96, 1.07/0.91, 0.81/0.79 | 1.30/1.14, 1.16/0.99, 1.01/0.93, 0.74/1.01, 0.94/0.89, 0.64/0.90 |
| 1536 | 1.00/0.91, 0.81/0.84, 0.78/0.83, 0.65/0.70, 0.63/0.71, 0.59/0.63 | 0.83/0.90, 1.02/0.80, 0.66/0.82, 0.65/0.72, 0.68/0.67, 0.60/0.64 |
| 1664 | 0.73/0.77, 0.61/0.69, 0.68/0.71, 0.51/0.59, 0.50/0.56, 0.48/0.52 | 0.65/0.71, 0.62/0.66, 0.60/0.63, 0.62/0.62, 0.55/0.55, 0.54/0.55 |
| 1792 | 0.60/0.74, 0.60/0.72, 0.61/0.70, 0.45/0.55, 0.42/0.52, 0.42/0.48 | 0.57/0.67, 0.54/0.62, 0.51/0.58, 0.49/0.56, 0.49/0.48, 0.47/0.46 |
| 1920 | 0.60/0.67, 0.58/0.64, 0.58/0.63, 0.44/0.48, 0.42/0.46, 0.40/0.44 | 0.57/0.59, 0.52/0.54, 0.50/0.49, 0.48/0.48, 0.46/0.46, 0.45/0.44 |
| 2048 | 1.21/1.42, 0.86/0.99, 0.84/1.02, 0.87/0.99, 0.83/0.98, 0.72/0.82 | 1.03/1.08, 0.74/0.76, 0.72/0.76, 0.73/0.75, 0.72/0.76, 0.60/0.62 |

The unpacked solve of five or more Float64 columns takes the column form
from order 2048 (`TRSM_COLUMN_ORDERS`); below it, from order 1536, the
packed solve of 9 to 14 columns takes 0.40 to 1.02 of the unpacked time, so
both tables now pack from 9 columns. With 8 columns the packed solve takes
0.57 to 1.00 of the unpacked time at orders 1536 to 1920 and 1.03 to 1.42
times at order 2048; a threshold of 8 columns would need an upper order,
which `PackThreshold` does not have, and the tables keep 8 columns unpacked
(a loss of up to 1.77 at orders 1664 to 1920).

## Remaining losses

- Float64 with `op(A) = A` and 8 columns at orders 1664 to 1920, as above.
- Shapes at single orders that the neighboring orders do not share:
  Float64 with `op(A) = A` at order 448 and 40 to 80 columns with the
  default tiles (packed 0.71 to 0.97 of unpacked; the table packs that
  order from 100 columns), Float32 with `op(A) = A` at order 640 and 28
  to 56 columns (0.77 to 0.93), and ComplexF32 with `op(A) = A` at order
  448 with the `:avx512` tiles (0.74 to 1.41 below 64 columns).
- Transposed Float32 solves just below the column threshold, where the
  padded and the dense layout disagree: with the default tiles, 24
  columns from order 768 (packed 0.85 to 0.89 of unpacked padded, 1.06 to
  1.34 dense) and 28 columns from order 896 (0.85 to 0.88 and 0.90 to
  0.92); with the `:avx512` tiles, 48 columns from order 768 (0.81 to
  0.84 and 1.02 to 1.19) and 56 columns from order 640 (0.82 to 0.90 and
  0.91 to 1.04).
- The other types were not timed between the columns of the two grids at
  large orders, where the Float64 solves changed most.
