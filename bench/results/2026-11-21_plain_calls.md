# Calls of `gemm!` without an algorithm

What a call of `gemm!` without an algorithm and without a workspace costs
and selects on one machine: the first call of a process, warm calls against
`Fast()` with a workspace, the workspace of the task, concurrent callers,
and the choice of the timed tile (`InnerBLAS.PLAIN_WIDE_TILE`) with the
order of its measurement and with shapes, flags and layouts other than the
timed product (`bench/plain_calls.jl`, [harness](../README.md), "Calls
without an algorithm").

## Scope and method

The host is a Xeon W-2145 (Skylake-SP, AVX-512, 8 cores) running Linux 6.8
and Julia 1.13.4, governor `performance`, turbo off, on an otherwise idle
machine. The source is `3ce51e5`, whose `gemm!` the commit of this report
does not change. Each part is one process of `bench/plain_calls.jl`,
pinned with `taskset -c 7`, except `growth` (`taskset -c 6,7`, two
threads) and `callers` (`taskset -c 0-7`, eight threads, one per core; the
threads are not pinned to cores one by one). Times are the least of 7
batches of about 10 ms per case, and for `callers` of 9 rounds, which ran
after `635a57d`, with the same `gemm!`. `first`, `first-int` and `order` ran in 5,
5 and 10 processes; the other parts in one. The output of every process is
in `2026-11-21_plain_calls_runs.tar.gz`.

These are measurements of one machine and one package image. A time ratio
within about 5% between two cases is not resolved: two images of one source
differ by that much in single cases
([placement](2026-11-20_placement.md)).

## First call

The first call for an element type times both tiles on a product of order
96. With scalars of the element type it takes the time of that measurement.
With integer scalars the process also compiles the entry point for them,
which the package image does not hold.

| Element type | First call, scalars of the element type (ms) | First call, integer scalars (ms) | Second call (µs) |
| --- | --- | --- | --- |
| Float32 | 0.34 | 10.7 to 11.0 | 10 |
| Float64 | 0.48 to 0.49 | 10.8 to 10.9 | 18 to 19 |
| ComplexF32 | 0.94 to 0.95 | 7.2 to 9.9 | 43 to 44 |
| ComplexF64 | 1.98 to 2.22 | 8.3 to 8.5 | 85 to 90 |

## The choice and the order of its measurement

The ratio of the time of the wide tile to that of the default tile on the
timed product, which the choice compares with `gain = 0.9`, with each tile
measured first, in 10 processes:

| Element type | Wide tile first | Default tile first | Choice |
| --- | --- | --- | --- |
| Float32 | 0.577 to 0.589 | 0.578 to 0.588 | wide in 10 of 10 |
| Float64 | 0.604 to 0.641 | 0.591 to 0.608 | wide in 10 of 10 |
| ComplexF32 | 0.482 to 0.487 | 0.481 to 0.486 | wide in 10 of 10 |
| ComplexF64 | 0.480 to 0.493 | 0.478 to 0.490 | wide in 10 of 10 |

The order moves the ratio by at most 0.04 (Float64), and every ratio is
0.25 or more below the limit, so the choice does not depend on the order on
this CPU.

## Warm calls

The time of a call without an algorithm and without a workspace over that
of `Fast()` with a workspace, square products, `'N'`, `'N'`. The entry
without an algorithm reads the choice and the workspace of the task. Where
the columns of the output have at most 64 bytes (to order 16 for Float32, 8
for Float64 and ComplexF32, 4 for ComplexF64) both run the default tile,
and the call takes 0.80 to 1.01 of the time of the explicit one; above, it
runs the wide tile and takes 0.37 to 0.77.

| Order | Float32 | Float64 | ComplexF32 | ComplexF64 |
| --- | --- | --- | --- | --- |
| 2 | 0.80 | 0.94 | 0.95 | 0.93 |
| 4 | 0.91 | 0.91 | 0.92 | 1.01 |
| 8 | 0.81 | 0.95 | 0.99 | 0.61 |
| 16 | 0.94 | 0.71 | 0.45 | 0.46 |
| 24 | 0.70 | 0.62 | 0.54 | 0.49 |
| 32 | 0.70 | 0.61 | 0.37 | 0.46 |
| 48 | 0.64 | 0.63 | 0.48 | 0.44 |
| 64 | 0.64 | 0.61 | 0.45 | 0.44 |
| 96 | 0.62 | 0.61 | 0.48 | 0.48 |
| 128 | 0.58 | 0.64 | 0.48 | 0.49 |
| 192 | 0.75 | 0.75 | 0.48 | 0.48 |
| 256 | 0.77 | 0.74 | 0.48 | 0.47 |
| 384 | 0.75 | 0.76 | 0.47 | 0.46 |
| 512 | 0.76 | 0.75 | 0.47 | 0.46 |

The default algorithm with a workspace takes 0.75 to 1.02 of the time of
`Fast()` with a workspace at orders 2 to 24 (0.75 for Float32 at order 2,
0.80 at order 8) and is within 0.01 of it above.

## The workspace of the task

The bytes that each call of a sequence of square products allocates in a
new task, after the tile is chosen. A call allocates when its product needs
more than the workspace of the task holds, and no call allocates
afterwards, also for a smaller product.

| Order | Float32 | Float64 | ComplexF32 | ComplexF64 |
| --- | --- | --- | --- | --- |
| 8 | 0 | 0 | 0 | 0 |
| 8 | 0 | 0 | 0 | 0 |
| 64 | 33,800 | 67,080 | 67,080 | 133,640 |
| 64 | 0 | 0 | 0 | 0 |
| 200 | 368,168 | 684,968 | 684,968 | 1,011,368 |
| 200 | 0 | 0 | 0 | 0 |
| 64 | 0 | 0 | 0 | 0 |
| 600 | 1,007,784 | 1,622,184 | 1,622,184 | 2,854,880 |
| 600 | 0 | 0 | 0 | 0 |
| 200 | 0 | 0 | 0 | 0 |
| 8 | 0 | 0 | 0 | 0 |

## Concurrent callers

The largest time per call among `c` tasks that call at once, each on
operands of its own, over the time of one caller. The tasks of a round
start their timed calls together, the same number for every task, and keep
calling until all have finished, so that `c` tasks call during every timed
call; the time is the least of 9 such rounds of about 10 ms:

| Element type | Order | 2 callers | 4 callers | 8 callers |
| --- | --- | --- | --- | --- |
| Float32 | 32 | 1.01 | 1.04 | 1.11 |
| Float32 | 128 | 1.00 | 1.04 | 1.10 |
| Float32 | 512 | 1.06 | 1.11 | 1.33 |
| Float64 | 32 | 1.01 | 1.03 | 1.04 |
| Float64 | 128 | 0.95 | 0.97 | 1.04 |
| Float64 | 512 | 1.02 | 1.22 | 1.39 |
| ComplexF32 | 32 | 1.00 | 1.03 | 1.07 |
| ComplexF32 | 128 | 1.01 | 1.03 | 1.04 |
| ComplexF32 | 512 | 1.06 | 1.14 | 1.22 |
| ComplexF64 | 32 | 1.00 | 1.03 | 1.05 |
| ComplexF64 | 128 | 1.02 | 1.05 | 1.08 |
| ComplexF64 | 512 | 1.03 | 1.09 | 1.42 |

The callers share nothing but the choice, which they read. Eight callers
take 1.04 to 1.11 of the time of one at orders 32 and 128. Order 512, whose
operands of eight callers exceed the shared cache of 11 MB, loses 1.22 to
1.42 with eight callers.

## Shapes, flags and layouts other than the timed product

The time of the wide tile over that of the default tile, both with an
explicit algorithm and a workspace, for 20 shapes `m × n` with inner
dimension `k` from 4 to 1000, the four combinations of `'N'` and `'T'`, and
dense operands or operands whose columns are 3, 5 and 7 elements further
apart: 532 cases. Of these, 475 have output columns of more than 64 bytes,
for which the process runs the wide tile:

| Element type | Cases | Smallest | Median | Largest | Above 1.03 |
| --- | --- | --- | --- | --- | --- |
| Float32 | 107 | 0.54 | 0.76 | 1.50 | 3 |
| Float64 | 120 | 0.43 | 0.74 | 1.52 | 3 |
| ComplexF32 | 120 | 0.34 | 0.51 | 1.13 | 2 |
| ComplexF64 | 128 | 0.32 | 0.49 | 1.10 | 1 |

| Flags | Layout | Cases | Smallest | Median | Largest |
| --- | --- | --- | --- | --- | --- |
| NN | dense | 71 | 0.38 | 0.57 | 0.82 |
| NN | padded | 71 | 0.32 | 0.57 | 0.81 |
| NT | dense | 71 | 0.37 | 0.58 | 0.89 |
| NT | padded | 40 | 0.43 | 0.58 | 0.84 |
| TN | dense | 71 | 0.34 | 0.73 | 1.50 |
| TN | padded | 40 | 0.46 | 0.79 | 1.18 |
| TT | dense | 71 | 0.33 | 0.66 | 1.52 |
| TT | padded | 40 | 0.44 | 0.66 | 1.30 |

The wide tile is as fast or faster in every case with `op(A) = A`. With a
transposed A, 9 of 222 cases are slower by more than 3%:

| Element type | m | n | k | Flags | Layout | Wide over default |
| --- | --- | --- | --- | --- | --- | --- |
| Float64 | 200 | 200 | 4 | TT | dense | 1.52 |
| Float32 | 200 | 4 | 200 | TN | dense | 1.50 |
| Float64 | 200 | 200 | 4 | TT | padded | 1.30 |
| Float32 | 48 | 48 | 48 | TN | dense | 1.19 |
| Float32 | 48 | 48 | 48 | TN | padded | 1.18 |
| ComplexF32 | 200 | 4 | 200 | TT | dense | 1.13 |
| ComplexF64 | 200 | 4 | 200 | TT | dense | 1.10 |
| ComplexF32 | 200 | 4 | 200 | TN | dense | 1.05 |
| Float64 | 200 | 200 | 12 | TT | padded | 1.05 |

Seven of them have an inner dimension or an output of 4 or 12 columns. Of
the 57 cases with output columns of at most 64 bytes, which keep the
default tile, the wide tile takes 0.40 to 0.70 of the time in five, all
`4 × 200` or `12 × 200` outputs with both operands transposed, and 1.03 to
1.56 times in 23.

## Limits

- One CPU. The rule of the choice (`gain`, `row_bytes`) and the cases with
  a transposed A are not measured on Zen 4, Zen 5, an AVX-512 CPU with one
  FMA unit or an AVX2 CPU.
- One process per case and one package image for `warm`, `callers` and
  `shapes`.
- The timed product is square with `'N'`, `'N'`; the choice does not see
  the flags or the shape of a call.
