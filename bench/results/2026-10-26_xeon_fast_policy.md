# Xeon QR and TRMM policy measurements, 2026-10-26

These records measure the QR and TRMM choices of `Fast` on an Intel Xeon
W-2145 (AVX-512 code, Julia 1.13.2, one Julia caller pinned to one core, one
BLAS thread, governor `performance`, automatic bounds checks). Both runs
measured commit `09c106e` with the two benchmark scripts of this page as the
only uncommitted change. Their calibration drift was 1.8% and 2.3%, within the
5% limit, so neither record is disturbed. Every row passed its numerical check
and allocated nothing.

Reproduce them from the repository root with the benchmark environment
instantiated, one after the other:

```sh
taskset -c 2 julia --startup-file=no --check-bounds=auto --project=bench bench/fast_policy.jl
taskset -c 2 julia --startup-file=no --check-bounds=auto --project=bench bench/trmm_pack.jl
```

The medians of the three passes are in
[`2026-10-26_xeon_fast_policy.csv`](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-26_xeon_fast_policy.csv) and
[`2026-10-26_xeon_trmm_pack.csv`](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-26_xeon_trmm_pack.csv). The
ratios below divide by the default algorithm with the same workspace, or by
the default QR, which uses none.

## QR

`Fast()` with a workspace, the blocked QR with `qr_crossover = 64`, took 0.30
to 0.84 times the default for the real types and 0.53 to 1.00 times for the
complex types over the shapes of `bench/fast_policy.jl`, from 128 × 128 to
1024 × 240 and 512 × 512. The largest gains are at 512 × 512: Float64 17.3 ms
against 5.2 ms, ComplexF64 38.6 ms against 20.5 ms.

## Complex TRMM

Skipping the packing of left products with `op(A)` transposed,
`Fast(trmm_unpacked_max=512)`, took 1.36 to 1.63 times the default with the
same workspace for ComplexF32 and 1.00 to 1.29 times for ComplexF64 (512 ×
512: 10.9 ms against 6.7 ms and 18.1 ms against 14.1 ms). The M1 records of
2026-10-24 showed a gain for the same choice. From the measured commit
`09c106e`, which made this change, `Fast()` keeps the default decision
(`trmm_unpacked_max = 0`); it took 0.98 to 1.03 times the default.

## Real TRMM

`bench/trmm_pack.jl` compares the packed product, the default with the same
workspace and `Fast()` at that commit for left products with `op(A)`
transposed, both triangles, orders 16 to 1024 and 4 to 512 columns. The
packed product took the following times relative to the default, upper
triangle:

| Order | 4 | 16 | 32 | 64 | 128 | 512 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Float32 16 | 0.55 | 0.21 | 0.15 | 0.12 | 0.11 | 0.09 |
| Float32 128 | 1.51 | 0.58 | 0.42 | 0.33 | 0.30 | 0.26 |
| Float32 1024 | 4.17 | 1.94 | 1.44 | 1.04 | 0.89 | 0.74 |
| Float64 16 | 0.70 | 0.31 | 0.25 | 0.16 | 0.15 | 0.13 |
| Float64 128 | 1.73 | 0.78 | 0.62 | 0.53 | 0.49 | 0.47 |
| Float64 512 | 2.78 | 1.48 | 1.25 | 1.03 | 0.95 | 0.88 |
| Float64 1024 | 2.48 | 1.46 | 1.25 | 1.00 | 0.91 | 0.85 |

The lower triangle gains more: at most 1.76 times the default with 4
columns, and 0.08 to 0.85 times from 16 columns. The packed product loses
only with few columns of a large order, where the default's inner products
in lanes are long. The rule of `Fast` packs from order 16 with at least
`min(128, order ÷ 4)` columns; inside it the packed product took 0.08 to
0.95 times the default on this machine, the worst case Float64 upper 512 ×
128. The earlier rule, at least 128 rows and 128 columns, left the gains of
the smaller orders and narrower products unused. The M1 record of 2026-10-24
has the packed product at 0.66 times the default at 128 × 128 and 0.53 at
512 × 512, the only shapes it measured.

The samples do not establish performance for concurrent callers, other CPUs
or shapes outside these grids. The raw records are under the ignored
`doc/measurements/` directory:
`fast-policy_skylake-avx512_20261026_innerblas_c1_c89514b1.toml` and
`trmm-pack_skylake-avx512_20261026_innerblas_c1_bf18773d.toml`.
