# Historical profile observations

These observations are preserved from the profile notes. The notes do not
identify a source revision, run identifier or calibration record for every
number. Several entries identify Xeon or AVX-512 code, but that provenance
cannot be assumed for the others. They are not current-source performance
guarantees. Reproducible dated measurements are indexed in the
[measurement harness](../README.md); open experiments are in the
[implementation plan](../../doc/implementation_plan.md).


- **Factorization updates.** A complex `potrf!` takes 0.92 to 1.54 times as
  long as OpenBLAS at orders 128 to 256 in either triangle (0.52 to 0.87 at
  orders 16 to 64), and a complex `getrf!` 1.0 to 1.6 times, mostly in the
  updates by the default complex tile, whose packed `gemm!` takes 1.8 to 2.2
  times OpenBLAS from order 128 where the tile of the AVX-512 profile takes
  0.85 to 1.0. `Blocked` can select `Tuned()` for its updates.
- **TRMM.** The vectorized left product with `op(A)` transposed keeps the
  inner products in lanes of TRMV for a real type, one reduction per
  element: with 240 columns of `B`, 1.8 to 4.2 times OpenBLAS at orders 512
  to 1024 (Float64 and Float32) and 3.2 to 11 times at orders 64 to 128,
  where the lane sums and the vectors left of each element take most of
  the time; `Packed`, with the bits of the reference, takes 1.8 to 2.1
  times with the default tile; the in-place tiles of the complex types,
  which read `op(A)` by W×W transposes, took up to 1.7 times the inner
  products from order 512 for the real types. Without a workspace the lane
  sums cannot be blocked along the inner dimension, so the columns of `A`
  and `B` stream from L2; blocks of 2 to 4 columns of `A` and 4 to 8 of `B`
  took within a tenth of the time of 2 × 4 with AVX-512 code, larger blocks
  holding too many accumulators for AVX2
  and NEON. The lower `potri!` takes this product with each diagonal block
  of 64 columns: at order 512, Float32 spent 1.0 ms of 1.7 ms there, against
  0.1 ms for the right product of the upper triangle. TRTRI with the default algorithm and its workspace, which holds
  the packed blocks of `trmm!`, takes 1.2 to 1.6 times OpenBLAS's LAPACK for
  ComplexF64 at orders 512 to 1024, the rate of the default complex tile,
  and 0.7 to 0.9 times with `Tuned()` for its panel, update and solve, where
  MKL takes 0.85 times that at order 1024.
- **Unpacked products.** Without a workspace `gemm!` takes 2.7 to 5.6
  times OpenBLAS at orders 512 to 1024 with `op(A) = A` or `op(B)`
  transposed (Float64, Float32, ComplexF64), against 1.3 to 2.2 times
  packed; blocks of rows, which gain a third with `op(A)` transposed and
  take the products whose columns of `A` span 1 MiB or more with
  `op(A) = A`, gain nothing at these square orders, nor does a leading
  dimension off a power of two, and tiles
  of 2 to 4 vectors gain at most a fifth: each tile reads 64 bytes of each
  of the 256 columns of a block of `A`, which only packing removes. `symm!`
  and `hemm!` without a workspace take 1.5 to 2.5 times their packed time
  on either side, as `gemm!` does.
- **SYMV and HEMV.** The column form takes 1.2 to 1.85 times OpenBLAS for
  Float64 and up to 2.1 times for Float32 at orders 16 to 512, 2 to 3.8
  times MKL at orders 32 to 512, and the blocks of rows without a workspace
  up to 3 times OpenBLAS, which read each stored element twice. With
  AVX-512 code the passes of two groups of 8 columns spend 48 shuffles of
  the transposes in registers per 128 elements on one port; the sums of
  each element in the order of the reference rule out the lane sums of the
  libraries. Groups of 16 columns, whose elements inside a group ran one at
  a time, and vectors of 16 lanes for Float32 took 1.1 to 1.6 times as
  long. The complex types do not take the pairs of groups.
- **Small outputs with long inner dimensions.** `Vectorized{W,U}` runs each
  element of `C` in lanes; the default keeps the blocks of the reference,
  which `getrf!` and the other compositions state for their updates. With `op(A) = A`, Float64 takes up to 2.0 times
  OpenBLAS and Float32 up to 2.6 times at `k` up to 4096, and 4.4 and 8.6
  times at 64 × 64 × 8192, where `A` streams from L3 for each block of
  columns: blocks of the inner dimension would keep the `W` lane sums of
  each element in a workspace. The lane sums of each element dominate at
  `k = 128` (Float32 4.1 times). The complex
  types gather the rows, 0.5 to 4.0 times, since their transposed blocks
  exceed the registers of AVX2.
- **Packing selection.** The `both` entries of `GEMM_THRESHOLDS` take one
  lower bound of rows and of columns of `C`. Float64 products of 16 to 24
  rows packed from about 1024 columns, where the bound of 32 rows at the time
  of the observation left them unpacked at up to 1.61 times the packed time, and ComplexF32 products of
  the AVX-512 profile pack for rows in multiples of 32. With the blocks of rows of `op(A) = A`,
  the unpacked driver is faster than the packed one for some thin products
  that the `a_columns` entries pack: Float64 4096 × 16 × 16 with the AVX-512
  profile took 43 to 48 us unpacked against 51 to 71 us packed. These notes contain
  no matching NEON sweep.
- **Short norms.** At 8 to 32 elements, `nrm2` took up to 6 ns more than
  OpenBLAS: 16 Float64 elements took 16.0 ns against 9.8 ns. From 64
  elements it took 0.2 to 0.7 times the OpenBLAS time.
- **Compile cost and image size.** The inferred code of inline helpers,
  with `trsm_solve_left!` the largest group, dominates the measured image.
  The image takes 278 MB with one partition (`bench/budget.jl`, 426 s of
  precompilation on the Xeon); the tiled `trmm!` and the factorization
  panels account for 9.7 MB of it, the column groups of `symv!` 3 MB, the
  strided `x` of `trsv!` 2.4 MB, the transposed blocks of the
  multi-column `trsm!` tiles 6.9 MB, the complex transposed `trmm!`
  tiles 2.0 MB, the strided `B` of `trsm!` 1.9 MB, the blocks of the
  `potrf!` panels 3.7 MB and the blocks of rows of `symv!` without a
  workspace 5.7 MB, and the stores and blocks of rows of `Vectorized`
  `gemm!` 2.9 MB, the tails of the `trmm!` inner products in lanes
  0.7 MB, the dense matrices of small `symm!` orders 4.0 MB and the copies
  of a small transposed `op(A)` of `BySize` 2.5 MB.

