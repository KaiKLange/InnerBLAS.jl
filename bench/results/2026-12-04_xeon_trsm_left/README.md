# Xeon left TRSM packing thresholds, December 4

The packed against the unpacked left solve of `trsm!` with a workspace, at
orders 64 to 2048 and 8 to 1024 columns, with the default tiles and with
those of the `:avx512` profile, compared with the choice of the table
`TRSM_THRESHOLDS`. The thresholds change the time of a solve and not its
bits. This record changes no threshold.

## Environment

- Intel Xeon W-2145 (Skylake-SP, AVX-512, 8 cores, 16 threads), Linux 6.8,
  Julia 1.13.4, native package image with automatic bounds checks.
- Source: `src/` of `60e45061`.
- One Julia process per element type and profile, one thread, pinned with
  `taskset` to one logical CPU of an otherwise idle machine; one process at
  a time.

```
taskset -c 4 julia --startup-file=no --project=bench --check-bounds=auto -t1 \
    bench/trsm_left_thresholds.jl Float64 --profile=default --out=default_Float64_padded_1.tsv
```

The files `<profile>_<type>_padded_1.tsv` and `_padded_2.tsv` are two runs
of this command for each BLAS type and for `--profile=default` and
`--profile=avx512`; `_dense.tsv` is one run with `--pad=0`. The summary of a
set of files is printed again, with the table of the current source, by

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

## Results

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

## Findings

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
