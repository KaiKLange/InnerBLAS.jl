# Placement of the kernels in the package image and the time of a call

How far the time of a public Level 3 call moves between package images of
one source, and the limits of the acceptance rule for changes that keep the
bits (`bench/placement.jl`, [harness](../README.md), "Same-bits changes").

## Scope and method

The host is a Xeon W-2145 (Skylake-SP, AVX-512, 8 cores) running Linux 6.8
and Julia 1.13.4, governor `performance`, turbo off, one caller pinned with
`taskset -c 7` on an otherwise idle machine, address-space randomization off
(`setarch x86_64 -R`).

- Source: `e775e40`, built eight times in private clones and depots: the
  tree, and seven clones with 5, 11, 17, 29, 35, 41 and 47 steps of padding
  (`placement.jl pad`). The images have different sizes and place the
  kernels at different addresses.
- Each build was timed in two processes with `placement.jl time
  --seconds=0.003 --seed=1`: 1,974 cases, `gemm!`, `gemmt!`, `symm!`,
  `hemm!`, `syrk!`, `herk!`, `syr2k!`, `her2k!`, `trmm!` and `trsm!` with
  every flag for the four BLAS types at orders 2 to 128, the default
  algorithm and a workspace.
- The changed tree is `4d2f3b0`, which changes `potri!` only, built twice
  (the tree, and 11 steps of padding) and timed in the same way.
- The 20 runs are in `2026-11-20_placement_runs.tar.gz`: `base`, `p1` to
  `p7`, `potri` and `potrip`, each with the processes `_1` and `_2`. The
  paths in their headers are relative to the scratch directory of the
  session.

## Processes of one image

Before the operands had fixed addresses, two processes of one image differed
by more than 3% and 2 ns in 508 of 1,974 cases; with operands at fixed
offsets from a page boundary, in 282; with address-space randomization off
as well, in 191, of which 137 above 1 µs per call; with the allocation on
huge pages at a fixed offset, in 45: 30 of 427 cases below 100 ns, 7 of 701
between 100 ns and 1 µs and 8 of 846 above 1 µs. The second processes of the
series were slower in the upper tenth of the cases by 2 to 4%, which the
smallest time over the processes of a build removes.

## Builds of one source

Ratios of the times of two sets of builds, each of `K` builds, over every
split of the eight builds into two such sets, with the times of the rule:
the smallest over the two processes of a build and the geometric mean over
the builds of a set. A family is the geometric mean over the cases of one
kernel and element type, a group the median over the orders of one kernel,
element type and flags, and a case counts if it also differs by more than
2 ns. Each entry is the largest ratio of its kind in a split.

| `K` | Splits | Family: median, 95%, largest | Group: median, 95%, largest | Case: median, 95%, largest |
| --- | --- | --- | --- | --- |
| 1 | 56 | 1.023, 1.041, 1.045 | 1.058, 1.088, 1.108 | 1.212, 1.250, 1.263 |
| 2 | 420 | 1.016, 1.033, 1.042 | 1.038, 1.064, 1.083 | 1.114, 1.166, 1.231 |
| 3 | 560 | 1.013, 1.025, 1.037 | 1.032, 1.055, 1.064 | 1.090, 1.145, 1.153 |
| 4 | 70 | 1.011, 1.026, 1.028 | 1.030, 1.045, 1.063 | 1.075, 1.112, 1.113 |

With one process per build, the largest case ratios are 1.534, 1.265, 1.180
and 1.137, and the largest family and group ratios differ from those of the
table by at most 0.02.

Between two single builds, 100 to 209 of the 1,974 cases are slower by more
than 3% and 2 ns in one direction (four of the builds, 12 ordered pairs).

The limits of the rule are the largest ratios, rounded up: 1.05, 1.09 and
1.24 for two builds per tree, 1.04, 1.07 and 1.16 for three, and 1.03, 1.07
and 1.12 for four.

## The change of `potri!`

`4d2f3b0` against each of four pairs of builds of `e775e40`, two builds per
tree:

| Builds of `e775e40` | Family | Group | Case | Outcome |
| --- | --- | --- | --- | --- |
| `base`, `p1` | 1.022 | 1.030 | 1.185 | accepted |
| `p2`, `p3` | 1.020 | 1.036 | 1.141 | accepted |
| `p4`, `p5` | 1.016 | 1.041 | 1.175 | accepted |
| `p6`, `p7` | 1.007 | 1.021 | 1.208 | accepted |

The largest case in three of the four is `gemm!` of Float64 with both
operands transposed at order 2: 35 ns in one build of the changed tree and
47 ns in the other, against 32 to 37 ns in the eight builds of `e775e40`.
The change does not touch `gemm!`; one of its two builds places that call
badly. A comparison of single builds case by case would have reported 129
cases slower by more than 3% and 2 ns.

The grid does not contain `potri!`. Its times before and after, one build
each, in microseconds for the lower triangle with a workspace and the
default algorithm, with MKL 2025.2 at one thread:

| Type | Order | `e775e40` | `4d2f3b0` | Ratio | MKL |
| --- | --- | --- | --- | --- | --- |
| Float64 | 96 | 22.3 | 20.1 | 0.90 | 31.7 |
| Float64 | 128 | 48.8 | 44.5 | 0.91 | 59.3 |
| Float64 | 256 | 326 | 297 | 0.91 | 260 |
| Float64 | 512 | 2365 | 2175 | 0.92 | 1647 |
| Float64 | 1024 | 16657 | 15988 | 0.96 | 12446 |
| Float32 | 96 | 18.2 | 14.3 | 0.78 | 36.8 |
| Float32 | 128 | 36.4 | 28.4 | 0.78 | 59.5 |
| Float32 | 256 | 216 | 166 | 0.77 | 207 |
| Float32 | 512 | 1315 | 1080 | 0.82 | 1014 |
| Float32 | 1024 | 9128 | 7938 | 0.87 | 6698 |

These ratios, 0.76 to 0.96 at orders 80 to 1024, exceed what placement moves
in a family. The two images differ in the lower product of `potri!` alone.
