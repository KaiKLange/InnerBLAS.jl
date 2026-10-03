# Performance review at cbcb1c3, Xeon W-2145

Date: 2026-10-02. Source: `cbcb1c3` (`main`), clean tree. Julia 1.13.0, package
image target `skylake-avx512`, OpenBLAS through `LinearAlgebra.BLAS`, MKL
through MKL.jl in its own process, one BLAS thread. Each process was pinned to
an idle core with `taskset`; the CI runner was idle. Times are the minimum
over Chairmarks samples. The scripts in this directory reproduce every table
from the repository root with `julia --project=bench <script>`; the
prototypes are outside the package and are not production code.

The level 1 kernels are at or below the time of OpenBLAS in every class, and
at or below MKL except for the complex `dot` and for misaligned operands in
L2. `gemv!`, which has only its reference kernel, is 2 to 24 times slower than
OpenBLAS and MKL. The findings, in order of the gain:

1. A `Vectorized` `gemv!`. The prototype in `gemv_proto.jl` matches OpenBLAS
   and MKL from L2 up and is 2 to 4 times faster than both on small matrices,
   with the bits of the reference kernel for `'N'` and of the `Vectorized`
   `dot` per column for `'T'`.
2. Realigned loads for misaligned unit-stride reductions in L2: the same
   lanes from two aligned loads and one shuffle. `dot` goes from 88 to 162
   GB/s, the speed of aligned operands; `asum` from 84 to 115 GB/s.
3. The integer-key mode of the `iamax` search loop for 64-bit parts as well:
   the same index, 1.3 times faster for `Float64` in L1 and L2.
4. Smaller items: the quick path of `gemv!` scales `y` with a scalar loop;
   the reference `gemv!` with `'N'` reads `A` along rows.

Not a finding of this review but the largest remaining level 1 gap: MKL's
complex `dot` is 1.8 times faster for `ComplexF64` in L1 and 1.4 times for
`ComplexF32` in L2, which the open decisions on `Vectorized{8,2}` and the
interleaved complex `dot` address.

## Level 1 against OpenBLAS and MKL

`bench_backends.jl <backend> level1`, one process per backend, core 2. Time
of InnerBLAS divided by the time of the library; below 1, InnerBLAS is faster.
L1 is 1000 `Float64` or 500 `ComplexF64` elements, L2 50000 or 25000, L3
500000 or 250000, memory 8 million or 4 million.

| kernel | type | L1 vs OpenBLAS | L1 vs MKL | L2 vs OpenBLAS | L2 vs MKL | L3 vs MKL | memory vs MKL |
|---|---|---|---|---|---|---|---|
| dot | Float64 | 0.82 | 0.81 | 0.95 | 1.38 | 1.00 | 1.01 |
| axpy! | Float64 | 1.02 | 1.01 | 0.97 | 1.23 | 1.01 | 1.01 |
| nrm2 | Float64 | 0.31 | 0.29 | 0.26 | 0.29 | 1.00 | 0.98 |
| asum | Float64 | 0.75 | 0.98 | 1.04 | 0.99 | 1.00 | 1.04 |
| iamax | Float64 | 0.47 | 1.00 | 0.34 | 1.27 | 1.00 | 1.04 |
| scal! | Float64 | 0.70 | 1.01 | 1.00 | 1.00 | 1.00 | 1.01 |
| copy! | Float64 | 0.33 | 0.97 | 0.84 | 1.22 | 1.01 | 0.70 |
| dotc | ComplexF64 | 1.15 | 1.80 | 0.74 | 1.16 | 1.00 | 1.02 |
| axpy! | ComplexF64 | 0.52 | 0.91 | 0.72 | 0.92 | 1.00 | 1.04 |
| nrm2 | ComplexF64 | 0.43 | 0.41 | 0.36 | 0.40 | 0.99 | 0.99 |
| asum | ComplexF64 | 1.00 | 1.03 | 0.96 | 0.97 | 0.99 | 1.12 |
| iamax | ComplexF64 | 0.36 | 0.68 | 0.23 | 1.35 | 0.99 | 1.17 |
| dot | Float32 | 0.80 | 0.80 | 0.95 | 0.96 | 1.00 | 1.00 |
| dotc | ComplexF32 | 0.93 | 1.37 | 0.83 | 1.39 | 1.01 | 1.05 |

The L2 ratios of `dot`, `axpy!` and `copy!` at 50000 `Float64` elements, 800
KB of operands in a 1 MiB L2, vary with the placement of the arrays: in
`l2_sweep.jl` and `prefetch_dot2.jl` the same `dot` ran at 110, 128 and 167
GB/s in three processes, and MKL at 139 (`l2_mkl.jl`). At 16384 elements
InnerBLAS and MKL both run at 160 to 170 GB/s. The accumulator count makes no
difference in L2 (`l2_sweep.jl`: `Vectorized{8,2}`, `{8,4}`, `{8,8}` and
`{16,4}` within 1%), and software prefetch of 256 to 2048 bytes ahead loses
up to 20% in L2 and gains nothing in memory (`prefetch_dot2.jl`). The
remaining L2 difference to MKL for aligned real data is not a kernel property
that these experiments can isolate.

The assembly of every default main loop (`asm_summary.txt`, from
`dev/asm.jl`) has no stack access and no scalar arithmetic: `dot` runs 4 FMAs
and 8 loads in 11 instructions, `asum` 3 vectors in 9, the complex `dot` 4
FMAs, 4 loads and 4 shuffles in 18, and the optimistic group loop of `nrm2` 2
vectors in 15.

## 1. `gemv!`

`gemv_proto_bench.jl` and `gemv_small.jl`, core 6, `Float64`, `α = 0.7`,
`β = -1.3`, contiguous `A`. The reference kernel is the current default. The
prototype's `'N'` form is the axpy form with register blocking: a block of
`R` vectors of `W` rows of `y` keeps its accumulators in registers while all
`n` columns stream past, one broadcast of `x[j]` and `R` FMAs per column,
accumulators from zero and the store `y = fma(α, acc, β*y)`, which is the
order of the reference kernel for every element, so the results are the
reference's bit for bit (checked at 14 shapes, both `β`). The rows after the
last block take blocks of `R/2, R/4, ..., 1` vectors and then vectors of
halving width, each a pass over all columns. The `'T'` form is the dot form:
`C` columns per group, `U` accumulators per column, the remainder vectors and
the scalar tail as in `vdot`, so each `y[j]` is `fma(α, dot(A[:, j], x,
Vectorized{W,U}()), β*y[j])` bit for bit (checked). `R = 8`, `C = 4`, `U = 2`
below.

Time per call in µs; the last two columns are the time of the reference
kernel divided by the prototype's.

| m × n | ref N | OpenBLAS N | MKL N | proto N | ref T | OpenBLAS T | MKL T | proto T | ref/proto N | ref/proto T |
|---|---|---|---|---|---|---|---|---|---|---|
| 16 × 16 | 0.145 | 0.082 | 0.075 | 0.019 | 0.153 | 0.094 | 0.073 | 0.041 | 7.6 | 3.7 |
| 64 × 16 | 0.563 | 0.115 | | 0.029 | 0.715 | 0.144 | | 0.066 | 19 | 11 |
| 64 × 64 | 2.89 | 0.367 | 0.280 | 0.330 | 2.82 | 0.460 | 0.258 | 0.423 | 8.8 | 6.7 |
| 256 × 256 | 65.8 | 4.73 | 3.73 | 3.51 | 64.0 | 6.45 | 3.82 | 3.80 | 19 | 17 |
| 1024 × 1024 | 2879 | 308 | 312 | 305 | 1116 | 306 | 311 | 305 | 9.4 | 3.7 |
| 4096 × 4096 | 214037 | 9026 | 8866 | 18283 | 20481 | 9274 | 9444 | 8509 | 12 | 2.4 |
| 16384 × 8 | 76.1 | 23.4 | 24.7 | 20.9 | 142 | 25.5 | 23.1 | 23.0 | 3.6 | 6.2 |
| 262144 × 8 | 1491 | 1090 | 986 | 983 | 2502 | 996 | 876 | 989 | 1.5 | 2.5 |
| 8 × 16384 | 191 | 28.8 | 29.1 | 24.5 | 62.4 | 39.2 | 26.3 | 40.0 | 7.8 | 1.6 |
| 8 × 262144 | 7211 | 968 | 940 | 893 | 1627 | 1165 | 1022 | 1107 | 8.1 | 1.5 |

`Float32` (`prefetch_dot2.jl`, `W = 16`): 64 × 64 `'N'` 0.075 µs against
0.233 for OpenBLAS and 2.85 for the reference; 256 × 256 1.57 against 2.99
and 65.1; 1024 × 1024 151 against 154 and 2873.

The memory-resident square case is the one shape where the `'N'` prototype
falls short: the panel of `R W` rows jumps by the leading dimension at every
column, which the L2 streamer does not prefetch across pages, and the kernel
runs at 7.4 GB/s (`R = 16`: 8.5) against 15 for OpenBLAS; software prefetch
of the next columns did not help. `gemv_small.jl` measures the column-group
form instead: `C` columns at a time over all rows, with `y` holding the
accumulators. It reaches 13.6 GB/s at 4096 × 4096 and 12.4 at 8192 × 8192
(OpenBLAS 15.0 and 12.8), and 15 GB/s at 1024 × 1024 where the panel form
reaches 27. With `β == 0` it keeps the reference order, because `y` starts
at zero, takes the columns in order and is scaled by `α` once at the end;
with `β != 0` the accumulators must be separate from `y`, which needs either
a workspace of `m` elements, which the package's workspace convention
provides, or the panel form. The switch between the forms is a size
threshold, a parameter that changes only the speed.

For the complex types the same two forms apply with the split complex
multiply-add of `vdot` (`sget`, `split_fma`): the `'N'` form keeps real and
imaginary accumulators per row vector and loads `x[j]` as two broadcasts, and
the `'T'` form is `vdot` per column. The current complex `gemv!` is 7 times
slower than OpenBLAS at 64 × 64 and 256 × 256 (8.0 and 168 µs against 1.1
and 22). The complex forms were not prototyped.

Small matrices with `m` below the vector width and large `n` (1 × 64 above:
53 ns against 68 for OpenBLAS) keep one FMA chain per row in the `'N'` form;
more chains need a split of the column sum, which changes the order and is a
parameter if it is wanted.

## 2. Realigned loads for misaligned reductions

`realign_proto.jl`, core 6, `Float64`, operands offset by 1 and by 3
elements from a 64-byte boundary (views of aligned arrays). The lanes of a
misaligned vector are taken from the two aligned vectors that hold them by
one shuffle (`shufflevector` with a constant mask, `valignq` on AVX-512), so
every accumulator receives the same lanes and the result is the same bit for
bit (checked). The first and last vectors use the unaligned loads of the
package, so no memory outside the operands is read. The offset is a
compile-time parameter of the loop, `W - 1` variants per width.

| n | asum aligned | asum misaligned | asum realigned | dot aligned | dot misaligned | dot realigned |
|---|---|---|---|---|---|---|
| 1000 | 142 | 133 | 108 | 318 | 202 | 202 |
| 8192 | 161 | 84 | 114 | 170 | 93 | 163 |
| 32768 | 166 | 84 | 117 | 159 | 88 | 162 |
| 65536 | 163 | 83 | 116 | 74 | 61 | 73 |
| 100000 | 100 | 69 | 84 | 32 | 32 | 32 |

GB/s; offset 3 is within 1% of offset 1. The harness records of 350ccb8 show
the same loss for every reduction on offset operands in L2: `asum` 84 against
170 GB/s, `nrm2` 67 against 89, `iamax` 64 against 83, `dotc` 78 against 117,
while OpenBLAS peels to an aligned address and keeps 161 GB/s for `asum`.
The realigned loop is slower in L1, so it should start at an L2 size, about
32 KB per operand. The realigned `asum` reaches 115 of the aligned 163 GB/s
in this prototype; its loop may have room.

## 3. `iamax` with integer keys for 64-bit parts

`iamax_int.jl`, core 6. The search loop (`viamax_search`) uses unsigned
integer keys for 32-bit parts and floating-point keys with a vector of sums
for NaN detection for 64-bit parts, because NEON has no 64-bit integer
maximum. The maximum is written as `a > b ? a : b` in both modes, which LLVM
compiles to `vmaxpd` or `vpmaxuq` on AVX-512 and to a compare and a select
elsewhere, so the integer mode costs the same compare and select on NEON and
AVX2 and saves the `U` additions of the sums per iteration everywhere. The
indices agree with the reference kernel on random data with ties, NaN, Inf
and subnormal keys. The script redefines `viamax_search` in the session with
`mode = Val(:int)`.

| type | n | floating-point keys | integer keys | gain |
|---|---|---|---|---|
| Float64 | 1000 | 90.8 ns | 78.6 ns | 1.16 |
| Float64 | 16384 | 1219 ns | 931 ns | 1.31 |
| Float64 | 65536 | 4840 ns | 3699 ns | 1.31 |
| Float64 | 1000000 | 293 µs | 295 µs | 1.0 |
| ComplexF64 | 16384 | 2836 ns | 2544 ns | 1.11 |
| ComplexF64 | 65536 | 17180 ns | 16061 ns | 1.07 |

With integer keys the `Float64` loop runs at 141 GB/s in L2, the speed of
MKL (145). The AVX2 code (`-C haswell`) was not measured: LLVM emulates a
64-bit unsigned maximum there with more instructions than a floating-point
maximum, so the choice should be checked on that code shape before it
changes.

## 4. Smaller items

- `scale_output!` (`src/checks.jl`), the quick path of `gemv!` for `α == 0`
  or `n == 0`, scales or zeroes `y` with a scalar loop, while `axpby!` calls
  `scal_kernel!` and `fill_kernel!` for the same cases.
- The reference `gemv!` with `'N'` reads `A[i, j]` with `j` innermost, at
  the stride of the leading dimension: 0.63 GB/s at 4096 × 4096 against 6.6
  for `'T'`. This is the current default kernel.
- `Streaming` adds about 1 ns to a short `copy!` or `fill!` over the
  `Vectorized` loop (7.3 against 6.0 ns at 8 elements); the threshold
  division is by a constant after inlining, so the cost is the extra layer.
- The strided paths, the elementwise complex kernels, the streamed `copy!`
  and `fill!`, `nrm2` and the entry points for short vectors are at or ahead
  of both libraries in these measurements; nothing in them needs work.

## Implemented on 2026-10-02

Commits after `cbcb1c3`, each tested on Julia 1.13 (bounds checks on) and 1.12:

1. `Add the Vectorized gemv!` and `Take a workspace in gemv! for the column
   form with β != 0`. The `'N'` form in blocks of `U` vectors of rows with
   the reference kernel's bits; the column form, streaming groups of `U`
   columns over `y`, for matrices of 16 MiB and more with `β == 0`, or with
   a workspace of `gemv_workspace_size` bytes for the accumulators; the
   `'T'` and `'C'` forms as the `Vectorized{W,1}` dot per column. Defaults
   `Vectorized{W,4}` for real and `{W,1}` for complex types with 64-byte
   vectors, by the register budget; `Vectorized{8,2}` is 0.6 to 0.8 of the
   complex default's time on this machine. Time per call in µs, final tree,
   `gemv_pkg_bench.jl`:

   | m × n, Float64 | InnerBLAS N | OpenBLAS N | InnerBLAS N β=0 | OpenBLAS N β=0 | InnerBLAS T | OpenBLAS T |
   |---|---|---|---|---|---|---|
   | 16 × 16 | 0.034 | 0.078 | 0.033 | 0.078 | 0.053 | 0.090 |
   | 64 × 64 | 0.179 | 0.365 | 0.170 | 0.366 | 0.315 | 0.456 |
   | 256 × 256 | 3.80 | 4.77 | 3.80 | 4.78 | 3.77 | 6.44 |
   | 1024 × 1024 | 307 | 307 | 305 | 307 | 307 | 308 |
   | 4096 × 4096 | 20723 (8300 with workspace) | 9026 | 8757 | 9135 | 8573 | 9146 |
   | 16384 × 8 | 23.5 | 25.4 | 22.8 | 25.6 | 21.5 | 23.9 |
   | 8 × 16384 | 23.1 | 27.7 | 22.9 | 27.6 | 36.5 | 38.6 |

   ComplexF64 with the default `{8,1}`: 16 × 16 N 0.076 against 0.121 for
   OpenBLAS, T 0.149 against 0.136; 64 × 64 N 1.09 against 1.13, T 1.41
   against 1.12; 256 × 256 N 26.4 against 19.5, T 22.2 against 19.5; 4096 ×
   4096 N β=0 18.9 against 21.2, T 18.2 against 21.3.

   The panel form's half bandwidth in memory was tracked to the pieces of
   `U W` rows per column lying in different pages, which neither the
   hardware prefetcher nor software prefetch into L1 or L2 (`gemv_pf2.jl`,
   8 to 64 columns ahead, all slower) covers; the column form streams
   contiguous columns. Row chunks and padded leading dimensions change
   nothing (`gemv_cols.jl`).

2. `Load misaligned operands of dot and asum realigned`: dedicated main
   loops that form each vector from the aligned vector that holds its first
   element and the next one, with one aligned load and one shuffle per
   vector, for unit-stride operands of `REALIGN_BYTES` (32 KiB) and more,
   both operands of `dot` at the same lane offset. Bits unchanged (tested
   at every offset and lengths around the threshold). A first version
   tested for realignment in the kernel entries, which took them past the
   inliner's size limit and cost 1.7 ns per short call; the test now sits
   in the loop functions and short calls take 6.6 ns, as before. GB/s, operands of 256
   KB (`realign_check.jl`):

   | | aligned | misaligned before | misaligned after |
   |---|---|---|---|
   | dot Float64 | 169 | 94 | 158 |
   | asum Float64 | 170 | 83 | 139 |
   | dotc ComplexF64 | 117 | 82 | 117 |
   | asum ComplexF64 | 173 | 87 | 138 |

   A later commit (`Realign real operands only, one vector at a time`)
   restricts realignment to real types: with AVX2 code (`-C haswell`) the
   complex loops, whose raw vectors of 128 bytes take four registers each,
   spilled, and the complex `dot` had gained nothing; the fold now consumes
   one vector at a time, which keeps the real loops free of spills on AVX2.
   `nrm2` and `iamax` keep unaligned loads: their loops cannot host the
   per-load bounds checks of a generic realigned load without losing the
   gain (measured: `nrm2` 37 GB/s with checks against 72 unaligned and 72
   unchecked), and their block, group and chunk structure was not
   restructured.

Not implemented: the integer-key mode of `iamax` for 64-bit parts. On
AVX2 code (`-C haswell`, private depot) it took 1.47 times the time of the
floating-point keys for Float64 in L2 (3436 against 2339 ns at 16384
elements) and 1.28 for ComplexF64, so it is a gain on AVX-512 only, which
the defaults cannot select.

## Concurrent callers (2026-10-02, after the commits above)

`gemv_callers.jl <backend>`, one process per backend with 16 Julia threads
and one BLAS thread, every caller with its own matrix, vectors and
workspace, a spin barrier before each timed batch, the slowest caller of
the best of 5 rounds. Microseconds per call per caller, and the total
useful bandwidth of all callers; InnerBLAS with a workspace, which the
column form needs with `β != 0`.

| Float64, β = -1.3 | 1 caller | 8 callers | 16 callers |
|---|---|---|---|
| InnerBLAS 1024², columns from 16 MiB (blocks here) | 318 | 2248 (29.9 GB/s) | 2726 (49.4 GB/s) |
| InnerBLAS 1024², columns from 1 MiB | 329 | 1341 (50.2 GB/s) | 2001 (67.3 GB/s) |
| OpenBLAS 1024² | 327 | 1310 (51.4 GB/s) | 2166 (62.2 GB/s) |
| MKL 1024² | 333 | 1317 (51.1 GB/s) | 1969 (68.4 GB/s) |
| InnerBLAS 4096² | 9547 | 17155 (62.6 GB/s) | 35251 (61.0 GB/s) |
| OpenBLAS 4096² | 10308 | 17646 (60.9 GB/s) | 36046 (59.6 GB/s) |
| MKL 4096² | 8966 | 17006 (63.2 GB/s) | 35705 (60.2 GB/s) |

Eight 8 MB matrices no longer share the 11 MiB L3, so the blocks of the
`'N'` form, one page per column, ran at half the bandwidth of the streamed
columns, which the 16 MiB threshold had reserved for a single caller's
memory-resident matrix. `gemv_small_cols.jl` compares the two forms for one
caller at 8 to 512 rows: the column form costs 1.1 to 1.8 times the time
of the blocks for Float64 up to 512 KB and is equal from 2 MB, and takes
0.9 of their time for ComplexF64 from 64 KB, so the threshold is 1 MiB
(`Stream the columns of gemv! from 1 MiB`). The memory bandwidth of the
machine saturates at about 62 GB/s with 8 callers for every backend.

## CI on AVX2 (2026-10-02, evening)

The test items run with `-C haswell` in a private clone and depot
(`JULIA_DEPOT_PATH=<dir>/depot-haswell:~/.julia`). Two loop tests failed:
the realigned loops, fixed as above, and the `viamax_search` loop of
Float64 with the default `Vectorized{8,4}`, which spills 4 values with 16
registers. The iamax spill is present at `cbcb1c3` too: the search loop of
64-bit parts holds `U` vectors of keys, the maxima, the offsets and the
vector of sums for NaN detection, 7 vectors with `U = 4`, one over the
register budget, which the comment in `asum_vectorized.jl` counts without
the sums. With `U = 3` the loop has no stack access on AVX2 code
(`hw_iamax.jl`).

## Review from the M1 (2026-10-02, evening)

A review of the commits on an Apple M1 reported, with paired six-round
timings: the realigned `asum` at 1.47 to 1.49 times the time of the
unaligned loads for 32 to 64 KiB of Float64 or Float32 and 1.25 at 256 KiB
of Float32, the realigned `dot` at 1.07 at 32 KiB per operand and unchanged
above; a `gemv!` `'N'` remainder left unwritten for unroll counts that are
not powers of two (`Vectorized{8,3}` on 23 rows, `{1,3}` on 2); the sweep
of defaults omitting the defaults with `U = 3` and seeding the inputs of
each candidate differently; and `gemv_workspace_size` accepting negative or
overflowing dimensions. It also reports `nrm2` at 1.05 (Float64) and 1.08
(ComplexF64) times its time at f4b7052 on the M1 at 4096 and 16384
elements, which concerns the nrm2 commits before this review and is left
open.

Changes: the `'N'` remainder repeats each block size while it fits;
`gemv_workspace_size` validates its dimensions; `asum` keeps unaligned loads
everywhere, and the real `dot` realigns from 64 KiB per operand, where the
M1 loses nothing; the sweep always includes the default of each kernel and
type and seeds the inputs of a workload independently of the grid.

## Level 2 record (2026-10-03)

`bench/compare.jl level2 --backends=innerblas,openblas,mkl --callers=1,8`
at `e50ca0c`, from a clean clone, no run disturbed:
`level2_skylake-avx512_20261002_*.toml`. Geometric means of the time of
InnerBLAS over the library's, by class (below 1, InnerBLAS is faster):

| callers | library | L1 | L2 | L3 | latency | memory |
|---|---|---|---|---|---|---|
| 1 | OpenBLAS | 0.645 | 0.595 | 1.09 | 0.503 | 0.998 |
| 1 | MKL | 1.04 | 0.945 | 1.11 | 0.663 | 0.997 |
| 8 | OpenBLAS | 0.526 | 0.531 | 0.656 | 0.447 | 1.07 |
| 8 | MKL | 0.977 | 0.969 | 0.96 | 0.563 | 1.09 |

The L3 loss with one caller is the tall matrices of 8 columns, 16384 × 8
and 262144 × 8, which the column form took from 1 MiB: with 8 columns the
blocks read 8 sequential streams, which the prefetcher follows, and the
column form streams `y` once per 4 columns, half the traffic of `A`
(`tall_forms.jl`: 262144 × 8 at 22.9 GB/s in blocks and 16.5 in columns,
262144 × 32 at 11.5 and 13.7). `GEMV_COLUMNS_MIN = 32` columns now gates the
column form. The record precedes that change and the `ger!` kernel.

## Mixed-size loops across threads (2026-10-03)

The user asked for a loop over many sizes per thread with the workspace
allocated outside the loop, on many threads, against OpenBLAS and MKL. Each
thread runs its own loop of `gemv!` with `op(A) = A` on its own matrices,
both `β`, one workspace per thread of the largest size; the slowest thread,
best of 5 rounds, every thread released by a barrier. Every result on every
thread equals the reference bits, and each thread's loop allocates nothing
(measured one thread at a time, because the allocation counter is
process-wide).

`mixed_threads.jl`, 200 matrices of 1 to 2500 rows and 1 to 2500 columns per
thread, about 1 GB per thread:

| threads | InnerBLAS | OpenBLAS | MKL |
|---|---|---|---|
| 1 | 68.1 ms | 70.4 | 66.0 |
| 2 | 71.8 | 73.5 | 69.3 |
| 4 | 79.5 | 81.3 | 78.2 |
| 8 | 119.2 | 120.6 | 115.2 |
| 16 | 251.0 | 256.2 | 251.1 |

`mixed_small.jl`, 4000 matrices of 1 to 256 rows and 1 to 256 columns per
thread, about 260 MB per thread, from memory; and the same with
`Streaming{8,4}(0)`, every matrix in the column form
(`mixed_small_stream.jl`):

| threads | InnerBLAS | Streaming(0) | OpenBLAS | MKL |
|---|---|---|---|---|
| 1 | 23.8 ms | 21.3 | 21.0 | 20.5 |
| 2 | 25.7 | 23.0 | 23.2 | 21.9 |
| 4 | 28.6 | 26.2 | 25.7 | 24.2 |
| 8 | 38.3 | 35.7 | 35.9 | 35.6 |
| 16 | 77.6 | 73.7 | 73.1 | 72.0 |

`mixed_cache.jl`, 40 of those matrices per thread, about 2.6 MB, the loop
repeated 100 times, in cache:

| threads | InnerBLAS | Streaming(0) | OpenBLAS | MKL |
|---|---|---|---|---|
| 1 | 11.9 ms | 11.5 | 11.8 | 11.6 |
| 2 | 12.2 | 11.8 | 12.1 | 11.9 |
| 4 | 13.7 | 14.9 | 13.2 | 12.7 |
| 8 | 20.6 | 20.1 | 20.2 | 19.2 |
| 16 | 61.6 | 54.7 | 59.1 | 58.6 |

`shapes_cache.jl`, single shapes of that mix in cache, one call at a time,
ns per call:

| | 200×1 | 200×3 | 200×8 | 37×37 | 128×64 | 256×256 | 9×256 | 256×16 |
|---|---|---|---|---|---|---|---|---|
| InnerBLAS | 43 | 51 | 68 | 116 | 421 | 3796 | 571 | 149 |
| OpenBLAS | 107 | 144 | 152 | 214 | 668 | 4773 | 696 | 358 |
| MKL | 68 | 80 | 123 | 155 | 535 | 3255 | 463 | 258 |

From memory the blocks lose 12 to 14% on these sizes and the column form
recovers it: the blocks read each matrix in pieces at the column stride,
and whole columns suit the prefetcher when the data comes from memory. In
cache the two forms are equal within the noise, and per call InnerBLAS is
ahead of OpenBLAS at every shape and of MKL except at 256 columns, where
MKL's `'N'` kernel is 15 to 25% faster. A kernel cannot tell a matrix in
cache from one in memory; the caller can, so `Streaming{W,U}(min_bytes)`
for `gemv!` takes the column form from `min_bytes` of matrix with any
number of columns, and `Streaming{W,U}(0)` is the choice for a loop whose
matrices come from memory.

`narrow.jl`, cycles per column of the `'N'` form on matrices of few rows in
L1 and L2, at 3.7 GHz:

| rows × columns | InnerBLAS | OpenBLAS | MKL |
|---|---|---|---|
| 1 × 256 | 4.00 | 2.19 | 6.15 |
| 4 × 256 | 4.01 | 5.39 | 6.42 |
| 8 × 256 | 4.09 | 5.93 | 6.61 |
| 9 × 256 | 8.09 | 9.77 | 6.36 |
| 16 × 256 | 4.24 | 7.77 | 6.95 |
| 8 × 4096 | 4.02 | 4.70 | 5.77 |
| 9 × 4096 | 8.53 | 8.97 | 6.16 |
| 32 × 4096 | 16.87 | 21.33 | 18.30 |

With `m` rows up to `W` the blocks run one `fma` chain over the columns, 4
cycles per column, the latency of the `fma`; MKL's time per column is flat
at about 6 cycles from 1 to 16 rows, so its loop is not bound by that
chain, and OpenBLAS runs 1 row as a dot with several accumulators. With `m`
between `W` and `2 W` the blocks run the vector of `W` rows and then the
remainder rows as a second pass over the columns, 8 cycles per column, which
is where MKL is ahead (9 × 256 above: 571 against 463 ns). A pass that
carries the remainder vector beside the main vector would give the same bits
at 4 cycles per column; it is not implemented.
