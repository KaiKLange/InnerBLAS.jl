# Xeon fused SYMV by blocks of rows, December 3

The fused `symv!` of `Fast` for `Float32` and `Float64` on x86-64 takes the
rows of each pair of columns by blocks of one vector of rows that are the
same for every pair (`fused_by_blocks`, src/level2/symv_fused.jl). This
record compares it with the form that starts the vectors of rows at the
first row of each pair, and sets the orders from which `Fast` takes the
fused columns (`FAST_SYMV_DEFAULT_ORDERS`).

## Environment

- Intel Xeon W-2145 (Skylake-SP, AVX-512, 8 cores, 16 threads), Linux 6.8,
  Julia 1.13.4, native package image with automatic bounds checks.
- Before: the tree of `d919b2fa`. After: the tree of the commit that adds
  this record.
- One Julia process per run, one thread, pinned with `taskset` to one
  logical CPU of an otherwise idle machine. Each number is the least of
  eleven repeats of a loop of calls, in nanoseconds per call. `A` and `x`
  start at a multiple of 64 bytes; `y` starts at such a multiple or 32 bytes
  after one (`offset`).

```
LABEL=blocks SEED=1 taskset -c 5 julia --startup-file=no --project=. -t1 bench/results/2026-12-03_xeon_symv_blocks/symv_fast.jl
LABEL=blocks LIB=mkl SEED=1 taskset -c 5 julia --startup-file=no --project=. -t1 bench/results/2026-12-03_xeon_symv_blocks/symv_fast.jl
SEED=1 taskset -c 5 julia --startup-file=no --project=. -t1 bench/results/2026-12-03_xeon_symv_blocks/symv_crossover.jl
```

`symv_fast.jl` times `symv!` with `Fast()` without a workspace (`plain_ns`)
and with one (`workspace_ns`), and the `symv` of the BLAS of the session at
one thread (`lib_ns`), for both triangles, β = 0 and β = 0.5, both offsets
of `y` and 31 orders from 8 to 512. Each tree has two runs in a session
with OpenBLAS (`SEED=1` and `SEED=2`) and one in a session with MKL
(`symv_fast_before_*.csv`, `symv_fast_after_*.csv`). The tables take the
least time of a tree over its three runs, and the least time of a library
over its runs of both trees.

## Cause

The fused kernel keeps one accumulator per row in memory, in `y` or in a
buffer. Every pair of columns loads the accumulators of its rows by vectors,
adds the products of the two columns and stores them. When the vectors start
at the first row of the pair, the vectors of one pair lie two rows after
those of the pair before it, so each load covers parts of two stores that
are still in the store buffer, and the processor cannot forward them: the
load waits until both stores have reached the cache. With blocks at the
same rows for every pair, a load reads the bytes of one earlier store.

The blocks are counted from row 1 for the upper triangle, whose pairs take
the rows 1 to j - 1, and back from row n for the lower one, whose pairs
take the rows j + 2 to n, so only the end of the range at the pair lies
inside a block. That block loads its rows of `A` under a mask, which keeps
the other triangle unread, and stores the whole vector of accumulators with
the other rows unchanged. A masked store of the accumulators in its place
does not forward to the load of the next pair and loses the gain. The rows
of a triangle outside its blocks, fewer than one vector, take one vector of
rows of the range at that end.

## Times

β = 0, `y` at a multiple of 64 bytes, without a workspace, in nanoseconds.
`Ratio` is after over before.

Float64, lower triangle:

| Order | Before | After | Ratio | OpenBLAS | MKL | After / MKL |
|--:|--:|--:|--:|--:|--:|--:|
| 20 | 140 | 113 | 0.81 | 129 | 92 | 1.23 |
| 24 | 153 | 132 | 0.86 | 148 | 96 | 1.38 |
| 32 | 237 | 178 | 0.75 | 192 | 119 | 1.50 |
| 33 | 277 | 207 | 0.75 | 209 | 146 | 1.41 |
| 48 | 379 | 286 | 0.75 | 288 | 181 | 1.58 |
| 63 | 581 | 475 | 0.82 | 504 | 313 | 1.52 |
| 64 | 531 | 416 | 0.78 | 416 | 264 | 1.58 |
| 65 | 600 | 489 | 0.81 | 454 | 335 | 1.46 |
| 96 | 997 | 785 | 0.79 | 846 | 592 | 1.33 |
| 100 | 1087 | 970 | 0.89 | 853 | 704 | 1.38 |
| 127 | 1666 | 1544 | 0.93 | 1606 | 1141 | 1.35 |
| 128 | 1561 | 1220 | 0.78 | 1263 | 839 | 1.45 |
| 129 | 1683 | 1644 | 0.98 | 1522 | 1276 | 1.29 |
| 192 | 3117 | 2284 | 0.73 | 2499 | 1774 | 1.29 |
| 250 | 5280 | 5006 | 0.95 | 4594 | 3790 | 1.32 |
| 256 | 5211 | 3714 | 0.71 | 4152 | 2927 | 1.27 |
| 300 | 7146 | 6742 | 0.94 | 5119 | 4797 | 1.41 |
| 384 | 11256 | 8024 | 0.71 | 9106 | 6703 | 1.20 |
| 512 | 29153 | 27716 | 0.95 | 29231 | 28247 | 0.98 |

Float64, upper triangle:

| Order | Before | After | Ratio | OpenBLAS | MKL | After / MKL |
|--:|--:|--:|--:|--:|--:|--:|
| 20 | 128 | 123 | 0.96 | 147 | 94 | 1.31 |
| 24 | 147 | 141 | 0.96 | 180 | 103 | 1.37 |
| 32 | 216 | 185 | 0.86 | 247 | 129 | 1.43 |
| 33 | 220 | 189 | 0.86 | 280 | 145 | 1.30 |
| 48 | 333 | 283 | 0.85 | 393 | 197 | 1.44 |
| 63 | 460 | 419 | 0.91 | 713 | 322 | 1.30 |
| 64 | 462 | 395 | 0.86 | 571 | 290 | 1.36 |
| 65 | 475 | 424 | 0.89 | 656 | 321 | 1.32 |
| 96 | 801 | 720 | 0.90 | 1046 | 616 | 1.17 |
| 100 | 898 | 845 | 0.94 | 1101 | 720 | 1.17 |
| 127 | 1317 | 1322 | 1.00 | 2036 | 1136 | 1.16 |
| 128 | 1217 | 1139 | 0.94 | 1582 | 892 | 1.28 |
| 129 | 1399 | 1365 | 0.98 | 1862 | 1200 | 1.14 |
| 192 | 2301 | 2176 | 0.95 | 3065 | 1834 | 1.19 |
| 250 | 4288 | 4283 | 1.00 | 5741 | 3714 | 1.15 |
| 256 | 3667 | 3518 | 0.96 | 5113 | 3046 | 1.16 |
| 300 | 5779 | 5728 | 0.99 | 6679 | 4754 | 1.20 |
| 384 | 7991 | 8210 | 1.03 | 11476 | 6748 | 1.22 |
| 512 | 28796 | 29113 | 1.01 | 33998 | 30906 | 0.94 |

Float32, lower triangle:

| Order | Before | After | Ratio | OpenBLAS | MKL | After / MKL |
|--:|--:|--:|--:|--:|--:|--:|
| 20 | 127 | 128 | 1.01 | 135 | 99 | 1.29 |
| 24 | 151 | 146 | 0.97 | 159 | 105 | 1.39 |
| 32 | 189 | 190 | 1.00 | 210 | 136 | 1.40 |
| 33 | 276 | 210 | 0.76 | 233 | 168 | 1.25 |
| 48 | 339 | 287 | 0.85 | 333 | 193 | 1.48 |
| 63 | 763 | 427 | 0.56 | 561 | 270 | 1.58 |
| 64 | 433 | 397 | 0.92 | 475 | 268 | 1.48 |
| 65 | 604 | 432 | 0.72 | 527 | 321 | 1.35 |
| 96 | 832 | 646 | 0.78 | 865 | 426 | 1.52 |
| 100 | 885 | 735 | 0.83 | 931 | 578 | 1.27 |
| 127 | 1253 | 1128 | 0.90 | 1637 | 866 | 1.30 |
| 128 | 1195 | 970 | 0.81 | 1381 | 700 | 1.39 |
| 129 | 1311 | 1168 | 0.89 | 1546 | 991 | 1.18 |
| 192 | 2191 | 1738 | 0.79 | 2695 | 1274 | 1.36 |
| 250 | 3414 | 3176 | 0.93 | 4706 | 2539 | 1.25 |
| 256 | 3450 | 2698 | 0.78 | 4390 | 1985 | 1.36 |
| 300 | 4589 | 4246 | 0.93 | 5847 | 3301 | 1.29 |
| 384 | 6813 | 5123 | 0.75 | 8962 | 3827 | 1.34 |
| 512 | 12478 | 10027 | 0.80 | 16811 | 7922 | 1.27 |

Float32, upper triangle:

| Order | Before | After | Ratio | OpenBLAS | MKL | After / MKL |
|--:|--:|--:|--:|--:|--:|--:|
| 20 | 116 | 119 | 1.03 | 143 | 101 | 1.18 |
| 24 | 144 | 143 | 0.99 | 173 | 112 | 1.28 |
| 32 | 193 | 204 | 1.06 | 227 | 144 | 1.42 |
| 33 | 247 | 193 | 0.78 | 263 | 154 | 1.25 |
| 48 | 344 | 280 | 0.81 | 353 | 207 | 1.35 |
| 63 | 731 | 393 | 0.54 | 614 | 268 | 1.47 |
| 64 | 439 | 374 | 0.85 | 482 | 268 | 1.40 |
| 65 | 498 | 388 | 0.78 | 558 | 287 | 1.35 |
| 96 | 754 | 593 | 0.79 | 807 | 430 | 1.38 |
| 100 | 785 | 647 | 0.82 | 889 | 492 | 1.32 |
| 127 | 1071 | 959 | 0.90 | 1609 | 828 | 1.16 |
| 128 | 1050 | 877 | 0.84 | 1214 | 739 | 1.19 |
| 129 | 1096 | 998 | 0.91 | 1448 | 887 | 1.12 |
| 192 | 1756 | 1525 | 0.87 | 2149 | 1234 | 1.24 |
| 250 | 2789 | 2755 | 0.99 | 3927 | 2390 | 1.15 |
| 256 | 2734 | 2467 | 0.90 | 3311 | 1970 | 1.25 |
| 300 | 3717 | 3698 | 1.00 | 4540 | 3200 | 1.16 |
| 384 | 5044 | 4673 | 0.93 | 6358 | 3836 | 1.22 |
| 512 | 8454 | 9050 | 1.07 | 11433 | 6557 | 1.38 |

Over both values of β and both offsets of `y`, at the orders from the new
crossover (17 for Float64, 33 for Float32) to 384:

| Type, triangle | After / before, orders that are multiples of the vector | Other orders | After / MKL | Before / MKL | After / OpenBLAS | Before / OpenBLAS |
|:--|:--|:--|:--|:--|:--|:--|
| Float64 lower | 0.69 to 0.99 | 0.75 to 0.98 | 1.20 to 1.66 | 1.32 to 2.17 | 0.88 to 1.32 | 1.03 to 1.45 |
| Float64 upper | 0.85 to 1.04 | 0.86 to 1.06 | 1.07 to 1.54 | 1.13 to 1.79 | 0.59 to 0.93 | 0.64 to 0.95 |
| Float32 lower | 0.74 to 0.95 | 0.56 to 0.93 | 1.14 to 1.58 | 1.27 to 2.82 | 0.57 to 0.97 | 0.73 to 1.36 |
| Float32 upper | 0.77 to 0.95 | 0.54 to 1.01 | 1.12 to 1.48 | 1.16 to 2.73 | 0.60 to 0.89 | 0.67 to 1.19 |

The library ratios are for `y` at a multiple of 64 bytes. With a workspace
the ratios of after to before are 0.69 to 1.01 for the Float64 lower
triangle and 0.84 to 1.04 for the upper one, and 0.55 to 0.94 and 0.53 to
0.99 for Float32.

- The gain is largest for the lower triangle, where every pair has
  the stalled loads over all of its rows: 0.69 to 0.81 for Float64 at the
  multiples of 8 from 32 to 384.
- An order that is not a multiple of 8 gains less for Float64 (0.82 to 0.98
  at 100, 127, 129, 250 and 300): the columns of `A` then start at different
  offsets within a cache line, most loads of a column cross a line in both
  forms, and the libraries lose as much at these orders.
- At orders that keep the default algorithm on both trees (up to 16 for
  Float64 and 32 for Float32), the two images differ by 0.93 to 1.09 on the
  same code. A ratio within that range is not by itself a difference
  between the forms. The upper triangle gains 0.85 to 1.00 for Float64 at
  the orders 28 to 112 and 0.93 to 0.97 at the multiples of 8 from 128 to
  256; its other orders from 127 (0.95 to 1.03), and the Float32 upper
  product at orders 250, 300 and 512 (0.92 to 1.07), are within the range.
- The ratios of the two offsets of `y` differ by at most 0.08 below order
  384.
- The Float32 orders 33 to 63 gain most (0.54 to 0.90) because they took the
  default algorithm before.

## Crossover

`symv_crossover.jl` times the default algorithm and the fused columns as
explicit algorithms by order (`symv_crossover_seed1.csv`,
`symv_crossover_seed2.csv`). Fused over default, the least of two runs:

| Type, triangle, β | 14 | 16 | 18 | 20 | 22 | 24 | 26 | 28 | 30 | 32 | 34 | 36 | 40 | 48 | 64 |
|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Float64 lower, 0 | 0.85 | 0.95 | 0.74 | 0.78 | 0.70 | 0.96 | 0.67 | 0.68 | 0.65 | 0.80 | 0.62 | 0.68 | 0.74 | 0.71 | 0.64 |
| Float64 lower, 0.5 | 1.04 | 1.12 | 0.87 | 0.90 | 0.78 | 0.95 | 0.76 | 0.78 | 0.72 | 0.86 | 0.69 | 0.72 | 0.79 | 0.74 | 0.67 |
| Float64 upper, 0 | 1.01 | 1.10 | 0.88 | 0.95 | 0.84 | 0.94 | 0.79 | 0.83 | 0.71 | 0.81 | 0.70 | 0.91 | 0.72 | 0.69 | 0.60 |
| Float64 upper, 0.5 | 1.15 | 1.23 | 0.97 | 1.00 | 0.90 | 1.01 | 0.84 | 0.88 | 0.78 | 0.85 | 0.72 | 0.73 | 0.75 | 0.73 | 0.64 |
| Float32 lower, 0 | 1.18 | 1.24 | 0.89 | 0.94 | 0.82 | 1.00 | 0.84 | 0.92 | 0.81 | 1.02 | 0.73 | 0.76 | 0.81 | 0.83 | 0.92 |
| Float32 lower, 0.5 | 1.33 | 1.42 | 1.02 | 1.06 | 0.93 | 1.11 | 0.94 | 1.00 | 0.88 | 1.09 | 0.79 | 0.82 | 0.86 | 0.88 | 0.94 |
| Float32 upper, 0 | 1.25 | 1.19 | 1.04 | 1.04 | 0.90 | 1.09 | 0.96 | 0.98 | 0.86 | 0.94 | 0.78 | 0.77 | 0.84 | 0.80 | 0.86 |
| Float32 upper, 0.5 | 1.37 | 1.45 | 1.14 | 1.09 | 0.99 | 1.19 | 1.02 | 1.04 | 0.91 | 1.04 | 0.81 | 0.82 | 0.88 | 0.81 | 0.87 |

`Fast` keeps the default up to order 16 for Float64 and up to order 32 for
Float32 on x86-64 (24, and 64 upper and 80 lower before). The default of
Float32 takes whole blocks of rows at the orders 16 and 32, where it is
equal or faster. The complex types keep their orders: their kernel is the
form by the rows of each pair, and the files hold their ratios.

## Limits

- One machine and one microarchitecture. The other architectures keep the
  form by the rows of each pair and their orders.
- The lower Float64 product still takes 1.2 to 1.7 times the time of MKL.
  The rows of a pair itself are updated one element at a time before the
  first block of the pair is loaded, so that load still waits for those
  stores once per pair.
