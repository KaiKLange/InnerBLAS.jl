# Historical matrix-kernel and derivative measurements

This note preserves implementation observations removed from comments and
API documentation during the prose review on 2026-11-07. The source is the
text at commit `d47da93`, principally `src/level3/` and `ext/enzyme/`.
These observations have no retained raw records unless a linked report says
otherwise. They describe earlier implementations and compiler output, not
current performance guarantees or new measurements.

The broader comparisons already recorded in
[Design measurements](design_measurements.md) remain there: GEMM row-load
blocks and combined reductions; SYMM dense copies and the 43 MB inlining
cost; TRSM column groups; QR against LAPACK; TRTRI and POTRI; and the Fast
route comparisons. The details below supplement that record. Ratios are
selected-form time divided by comparison-form time unless stated otherwise.

## Scalar stores, packing and GEMM

- `src/level3/scalars.jl`: branching on scalar kind per stored vector,
  rather than once per tile, doubled the time of a `kc = 16` tile on a
  Xeon W-2145.
- `src/level3/packing.jl` and `geqrf_unblocked.jl`: hardware gathers took
  about 30 cycles on a Xeon W-2145 with its Gather Data Sampling microcode
  mitigation. Some package-image partitions produced those gathers in
  scalar remainder packing. Preventing gather formation in QR reduced
  times by up to 9% at orders 16–64.
- `src/level3/gemm/tile.jl`: precomputing complex broadcast-column
  addresses made one ComplexF64 edge case at order 16 about 900 times
  slower, with no established cause. The implementation kept strides for
  complex panels. The real-column timing is in Design measurements.
- `src/level3/gemm/bysize.jl`: at order 16, a Float64 product with strided
  A took 1.1 µs packed versus 2.4 µs in the unpacked fallback. Two ceiling
  divisions in the work-threshold check cost about 120 ns per left TRSM
  call with workspace; the Int128 product test avoided them.
- `src/level3/gemm/unpacked.jl`: exact-width remainder tiles took 0.50–0.95
  of full-width tiles, including 0.60 for Float64 4096 × 8 × 8. Giving
  one- or two-column outputs extra row vectors took 0.50–0.80 with AVX-512;
  with AVX2, one column took 0.67–0.84 and two took 0.94–1.05, with a
  Float32 one-column exception of 1.00. Two vectors by three columns took
  1.03–1.23 with AVX2. The larger original AVX-512 profile tiles could lose
  up to 1.8 times with the narrow-output reshaping.
- `src/level3/gemm/packed.jl`: reusing spare packing capacity for more rows
  took 0.58–1.00 at 2048–4096 output rows, 192–4096 columns and 8–32 inner
  steps when C exceeded cache capacity. Outputs of 24–48 columns could take
  up to 1.17 times as long.
- `src/level3/gemm.jl`: a Float64 transposed-A product with `k = 4096`
  and either one output or a 4 × 4 output took about one seventh of the
  default time with the vectorized inner-product algorithm on the Xeon.

## Triangular solves and products

- `src/level3/trsm/tile.jl`: a 32-byte vector division had about half the
  latency of a 64-byte division on the Xeon. Complex divisions with three
  or six lanes took about five times as long as four-lane divisions.
  Register-transposed loads brought real transposed left solves at orders
  128–512 from 1.3–1.6 times stored-A solves to roughly parity, with
  6.9 MB of additional package image.
- `src/level3/trsm/unpacked.jl`: combining the default complex right tile's
  two row vectors into one took 0.46–0.81 for unit-diagonal solves at
  orders 16–128. With division, it took 0.61–1.01 from order 48 and up to
  1.28 below it. Small real or unit-diagonal remainder groups could benefit
  from keeping the tile: up to 20% for two Float64 columns, 12.5% for two
  ComplexF64 unit-diagonal columns, and 10% for one real unit-diagonal
  column. From order 64, the column form took 0.88–1.02 for these cases.
- `src/level3/trsm/packed.jl`: using the unpacked complex tile for packed
  left diagonal solves took 0.78–0.92 for ComplexF32 from order 256 and
  0.90–1.00 for ComplexF64. The Float64 AVX-512 tile with 16 columns could
  instead take 1.28 times as long. Small right solves did not amortize
  packing; the row and element-count gates encode that restriction.
- `src/level3/trmm.jl`: for complex transposed left products, the AVX-512
  profile tile took 0.81–0.91 from order 512 but up to 1.39 at order 128.
  Reference-order tiles took about 0.50 of complex TRMV inner products at
  orders 32–1024; real products took 0.40–0.60 up to order 128 but up to
  1.70 from order 512. Sharing real transposed row loads across columns
  gave a Float64 order-1024 time of 30 ms versus 168 ms; the corresponding
  complex grouping lost to separate columns.
- `src/level3/trmm.jl`: combining all remainder reductions into one `hsums`
  could take 1.07 times as long. Advancing the inner index by its range
  step, instead of indexing a checked range each iteration, took 0.60–0.90
  for the tested real products.
- `ext/enzyme/trsm.jl`: a compute-type copy of the triangular operand
  enabled tiled widened tangent solves and was reported about ten times
  faster at order 384. The original comment did not identify the element
  type or retain a benchmark record.

## Rank-k and structured products

- `src/level3/syrk/unpacked.jl`: applying the small transposed-A threshold
  to both-transposed GEMMT could take 1.11 times as long, notably for
  Float32 at 32 rows and ComplexF32 at 44–47 rows. Those forms kept the
  ordinary transposed threshold.
- For stored-A rank-k products at power-of-two leading dimensions 256,
  512 and 1024, packing took 0.46–0.94 from the conflict thresholds.
  Marginal cases took 0.97–1.03; packing fewer rows could take 1.84 times
  as long. Unpacked products at those strides could take 1.5–1.9 times as
  long as with a leading dimension eight elements larger.
- One-vector row-panel tiles took 0.40–0.95 below their type-specific
  thresholds; beyond them, up to 1.09. For real triangles of 3–8 rows,
  multi-column tiles took 0.27–0.76 from 64 inner steps but 1.15–1.24 at
  16 steps. Two-row triangles needed longer reductions to amortize the
  extra work. Complex two-row triangles could take 1.70 times as long.
- `src/level3/syrk/packed.jl`: an M1 sweep found full complex tiles with
  more than two row vectors costly because of padding and register
  pressure. The source comment did not retain case-level timing records.
  The Xeon whole-real-tile comparison is in Design measurements.
- `src/level3/congruence.jl`: pointer stores exposing nonaliasing copied
  an order-256 triangle in about 0.30 of the indexed-loop time on the
  Xeon. For equal input/output orders 64–1024, Tuned took 0.76–0.78 of
  default for Float64, 0.75–0.89 for Float32 and 0.47–0.54 for ComplexF64
  HECONG. Small direct routes over 312 shapes took 0.20–1.00 of default
  and 0.40–1.11 of dense GEMM3. A Split update at square orders 128–1024
  took 1.08–1.35 for Float64 and 1.05–1.33 for ComplexF64; its advantage
  depended on a tall basis.
- `src/level3/sygst.jl`: at order 1024, `Blocked(64, d, d)` with default
  `d` took 0.20–0.50 of the dense composition. Float64 type-1 reductions
  took 26–27 ms, roughly OpenBLAS time; type-2 took 32–38 ms, about
  1.8 times OpenBLAS. ComplexF64 took 1.7–1.8 times OpenBLAS. Block widths
  32 and 128 could take up to 15% longer.

## Factorization panels and derivative directions

- `src/level3/getrf_blocked.jl`: swapping all panel columns immediately,
  rather than deferring swaps of later columns, took 1.02–1.07 for Float64
  and ComplexF64 factorizations of orders 128 and 256; Float32 changed by
  about 3%. Register-blocked upper-panel substitution took 0.74–0.93 of
  column updates at orders 16–256.
- `src/level3/potrf_blocked.jl`: lower column blocks could take up to 1.70
  of scalar-column processing at real orders 16–28. Halved-width upper
  remainder blocks took 0.55–0.85 at orders 12–63 not divisible by eight.
  Omitting two-row blocks gave real ratios 0.79–0.99 and complex ratios
  1.02–1.06 at orders 2–63. Eight-lane blocks were best at tested orders
  32–64 with AVX-512; four or sixteen lanes could take 1.60 times as long,
  and sixteen reached 2.00 at order 16. With AVX2, eight lanes took at
  most 1.15 of four lanes at orders 32–64, except a lower Float64
  order-32 ratio of 1.22.
- `src/level3/geqrf_unblocked.jl`: eight-reflector sweeps with column
  groups bounded by 16 KiB took 0.64–0.92 for Float64 from order 80 and
  at 1024 × 32; Float32 took 0.64–0.68 at orders 64–256; complex types
  took 0.89–0.99 at orders 64–181. Larger sweeps gained at most another
  5% in one Float64 case and lost elsewhere. Eight-column Float32 groups
  could take 1.30 of four-column groups. Combining variable group widths
  in one function could take 1.20 at orders up to 40.
- `src/level3/geqrf.jl`: a QR block width of 32 versus 16 took 0.85 for
  Float64 and 0.87 for ComplexF64 at order 1024, but up to 1.06 for
  Float64 at orders 192–256. A crossover of 64 reflectors took 0.72–0.97
  of no crossover at orders 32–128 and roughly the same time from 192.
- `src/level3/trtri.jl`: groups of eight inverse columns took up to 1.30
  of groups of four at real order 64; groups of two took 1.20–1.40.
  Additional workspace for Tuned complex TRMM blocks moved order-1024
  inverse times from 0.92–1.20 of LAPACK to 0.72–0.90.
- `src/level3/potri.jl`: lower-product groups of four rows took 1.40 at
  order 64, and Float32 vectors of sixteen lanes took 1.10. Copying
  real diagonal-block adjoints took 0.17–0.40 of a transposed product for
  64-column blocks; ComplexF64 took 1.13–1.28.
- `ext/enzyme/batch_directions.jl`: order-256 GEMM with four derivative
  directions took 7.2 ms forward and 5.8 ms reverse, versus 7.7 ms and
  7.5 ms for four width-one calls. Later forward directions copied the
  written arrays twice per direction.
