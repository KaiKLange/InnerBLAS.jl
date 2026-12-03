# Xeon rules for small symmetric products, strided triangular vectors and complex TRMM tiles, December 3

Three choices of `Fast` that change the time of a call and not its contract,
measured on one machine to set their sizes on x86-64.

## Environment

- Intel Xeon W-2145 (Skylake-SP, AVX-512, 8 cores, 16 threads), Linux 6.8,
  Julia 1.13.4, native package image with automatic bounds checks.
- Source: the tree of `a25cbd52` with the fixes that precede this record in
  the history. None of them changes the kernels timed here; the rules that
  this record sets were not yet in the tree.
- One Julia process per script, one thread, pinned with `taskset` to one
  logical CPU. Other cores were busy with a package image build during the
  runs, so the turbo frequency was not that of an idle machine. Each number
  is the least of seven repeats of a loop of calls, in nanoseconds per call.
  The symmetric and triangular grids were run with two seeds for the
  operands (`SEED=1` and `SEED=2`); the TRMM grid with one.

```
taskset -c 13 julia --startup-file=no --project=. bench/results/2026-12-03_xeon_small_rules/symm_task_workspace.jl
taskset -c 11 julia --startup-file=no --project=. bench/results/2026-12-03_xeon_small_rules/strided_triangular_copy.jl
taskset -c 9 julia --startup-file=no --project=. bench/results/2026-12-03_xeon_small_rules/trmm_profile_tile.jl
```

## SYMM and HEMM with the workspace of the task

`symm_task_workspace.jl` times `symm!` with `Fast()` on `Matrix` operands
below the general work threshold of the task workspace, without a workspace
(`direct_ns`) and with the warm workspace of the task (`borrow_ns`), for
orders `k` of the symmetric matrix from 4 to 96 and an other dimension of
1/8 to 4 times the order. `ratio` is direct over borrowed.

The least ratio over both seeds, by the order of the symmetric matrix:

| Type, side | Other dimension at least the order: 6, 8, 10, 12, 16, 24, 48 | At least half the order: 8, 10, 12, 16, 24, 48, 64 |
|:--|:--|:--|
| Float64 left | 0.94, 1.73, 1.87, 1.93, 2.51, 2.81, 2.47 | 1.02, 1.21, 1.28, 2.06, 2.10, 2.13, 1.98 |
| Float64 right | 0.90, 1.08, 1.54, 1.72, 1.74, 2.04, 1.60 | 1.15, 0.98, 1.13, 1.19, 1.77, 1.23, 1.24 |
| Float32 left | 0.97, 1.72, 2.19, 2.91, 4.25, 4.06, 4.83 | 1.03, 1.30, 1.72, 3.29, 2.88, 3.92, 4.19 |
| Float32 right | 0.74, 0.92, 1.00, 1.16, 1.27, 1.83, 1.72 | 0.92, 1.00, 1.17, 1.30, 1.23, 1.56, 1.39 |
| ComplexF64 left | 1.06, 1.40, 1.53, 1.54, 1.59, 1.47, 1.42 | 0.94, 1.11, 1.16, 1.46, 1.35, 1.37, 1.29 |
| ComplexF64 right | 1.25, 1.37, 1.65, 1.58, 1.58, 1.48, 1.41 | 0.95, 1.38, 1.43, 1.32, 1.34, 1.31, 1.26 |
| ComplexF32 left | 1.12, 1.85, 1.74, 1.76, 2.03, 1.72, 1.72 | 1.15, 1.21, 1.32, 1.96, 1.54, 1.56, 1.42 |
| ComplexF32 right | 0.94, 1.06, 1.48, 1.51, 1.38, 1.36, 1.46 | 1.10, 1.04, 1.15, 1.13, 1.41, 1.28, 1.25 |

An other dimension below half the order gains less and loses in places: at
one eighth of the order the ratio is 0.56 to 3.0 from order 12, and 0.56 to
0.96 for seven of the products at orders 64 and 96, six of them on the
right.

Rule on x86-64 (`symm_task_shape`): borrow from order 8 (12 for Float32 on
the right) when the other dimension is at least the order, and from order 12
when it is at least half the order. Other architectures keep the squares
measured on the M1.

## Transposed TRMV and TRSV with a strided vector

`strided_triangular_copy.jl` times Fast `trmv!` and `trsv!` with `'T'` on an
upper and `'C'` on a lower matrix, on a vector with step 2 and step -3,
directly (`direct_ns`) and through a contiguous copy of the vector as the
entry with a workspace makes it (`copied_ns`). `ratio` is direct over copied.

The least and greatest ratio over both triangles, both steps and both seeds:

| Kernel, type | 32 | 48 | 64 | 95 | 128 | 160 | 256 | 511 | 640 | 1024 |
|:--|:--|:--|:--|:--|:--|:--|:--|:--|:--|:--|
| trmv! Float64 | 0.90–0.92 | 1.03–1.07 | 1.08–1.19 | 1.10–1.17 | 1.08–1.63 | 1.19–1.75 | 1.36–2.04 | 1.29–1.47 | 1.03–1.36 | 1.04–1.28 |
| trmv! Float32 | 1.00–1.04 | 1.16–1.19 | 1.32–1.36 | 1.47–1.52 | 1.62–1.80 | 1.75–2.00 | 1.64–3.01 | 2.41–2.61 | 1.95–3.76 | 1.24–2.02 |
| trmv! ComplexF64 | 1.01–1.09 | 1.11–1.21 | 0.91–1.01 | 1.02–1.12 | 1.03–1.20 | 1.09–1.26 | 1.13–1.34 | 1.14–1.24 | 0.99–1.11 | 1.07–1.13 |
| trmv! ComplexF32 | 0.97–1.03 | 1.06–1.12 | 1.11–1.15 | 1.22–1.27 | 1.31–1.42 | 1.38–1.51 | 1.31–1.88 | 1.74–1.89 | 1.13–1.39 | 1.09–1.36 |
| trsv! Float64 | 0.79–0.81 | 0.83–0.90 | 0.86–0.93 | 0.94–1.06 | 1.00–1.07 | 1.08–1.14 | 1.22–1.29 | 1.09–1.17 | 0.93–0.98 | 0.97–0.99 |
| trsv! Float32 | 0.85–0.93 | 0.90–0.97 | 0.96–1.03 | 1.18–1.32 | 1.15–1.25 | 1.21–1.32 | 1.37–1.51 | 1.48–1.76 | 1.30–1.61 | 1.03–1.12 |
| trsv! ComplexF64 | 0.92–0.94 | 0.93–1.00 | 0.86–0.93 | 0.98–1.03 | 1.06–1.13 | 1.15–1.21 | 1.27–1.36 | 1.09–1.20 | 1.02–1.07 | 0.95–1.09 |
| trsv! ComplexF32 | 0.84–0.86 | 0.87–0.89 | 0.91–0.94 | 1.00–1.04 | 0.98–1.03 | 1.04–1.09 | 1.22–1.27 | 1.34–1.42 | 1.07–1.16 | 1.09–1.19 |

Rule on x86-64 (`fast_copy_order`): copy for `trmv!` from order 64 for
Float64, 48 for Float32 and ComplexF32 and 112 for ComplexF64; for `trsv!`
at orders 160 to 512 for Float64, from 95 for Float32, 128 for ComplexF64
and 160 for ComplexF32. Orders above 1024 were not measured. Other
architectures keep the orders measured on the M1.

## Complex left TRMM under an AVX-512 profile

`trmm_profile_tile.jl` times left `trmm!` with `Fast()` (`plain_ns`) and
with `Fast(gemm_profile(T, :avx512))` (`profile_ns`), without and with a
workspace, at orders 8 to 512. `ratio` is profile over plain. The two give
the same bits for `op(A) = A`.

| Type, op(A) | Order 8 | 16 | 32–64 | 96–512 |
|:--|:--|:--|:--|:--|
| ComplexF64, `A` | 0.85–0.90 | 0.96–0.99 | 1.03–1.07 | 1.09–1.36 |
| ComplexF32, `A` | 1.24–1.29 | 0.89–0.97 | 0.96–1.01 | 1.01–1.17 |
| Float64, `A` | 1.32–1.44 | 0.97–1.03 | 0.53–0.68 | 0.59–0.79 |
| ComplexF64, transposed | 1.03–1.04 | 1.01 | 0.99–1.01 | 0.99–1.01 |

Rule (`TRMM_WIDE_PROFILE_ORDERS`): a complex left product with `op(A) = A`
keeps the default tile under a profile of the `:avx512` register file from
order 32 for ComplexF64 and 96 for ComplexF32, below the order from which a
call with a workspace packs. Float64 keeps the profile's tile.

Not acted on: at order 8 the profile's tile takes 1.2 to 1.4 times the time
of the default tile for Float64 and ComplexF32. One order was measured, with
one seed, and the rule above does not cover it.

## Limits

One machine and one image. The ratios near 1 are within the placement
variation of a package image (see the compilation budget records), so the
rules take only sizes where every triangle, step and seed agrees. The
timings are not comparisons with other libraries.
