# Design measurements

These measurements support the choices that `doc/design.md` describes; the
sections below follow its sections. Unless an entry says otherwise, they were
taken on a Xeon W-2145 with AVX-512 code and one caller, at the commits that
added the choice, without a stored record. They show the size of a
difference, not a current baseline, and they are not performance guarantees.
A time ratio "0.6 to 0.9" is the time of the selected form divided by the
time of the form it replaces, over the stated sizes. Reproducible dated
measurements are indexed in the [measurement harness](../README.md).

## 2. Common kernel contracts

### Widening

Float16 storage computed in Float32 unless stated:

| Kernel and size | Selected driver | Widened reference |
|:--|:--|:--|
| `gemm!`, 256-cube, packed | 0.43 ms | 18 ms |
| `gemm!`, 128-cube, unpacked | 0.11 ms | 2.3 ms |
| `trsm!`, order 1024, packed | 14 ms | 1.2 s |
| `trsm!`, order 300, unpacked | 0.61 ms | 15 ms |
| `trmm!`, order 300, 300 columns, vectorized | 1.1 to 1.8 ms | 43 ms |
| `trmm!`, Float32 in Float64, same size | 1.5 to 2.5 ms | 15 to 16 ms |
| `trmv!`, order 2000, vectorized | 0.17 to 0.19 ms | 6.5 ms |
| `trsv!` column form, order 2000 | 0.18 ms | 6.5 ms |

The drivers were added at `d6c1594`, `a163270` and `14d8c33`. A copy of `A`
in the compute type, in place of converting loads, took 3.7 ms for `trmv!`
and `trsv!` at order 2000.

### Integer arithmetic

The column order of `gemm!` with `op(A) = A` and of `gemv!` with `'N'` is
about ten times as fast as the reference order, as fast as the generic
`mul!` of LinearAlgebra. At order 512, a checked `gemm!` takes 1.7 to 3.4
times as long as the wrapping one on `Int8` to `Int32` and 2.9 times on
`Int64`, and a saturating one 1.0 to 2.0 times on `Int8` to `Int32` and 3.8
times on `Int64`. The column orders were added at `f7f31de` and `dbe8af3`.
