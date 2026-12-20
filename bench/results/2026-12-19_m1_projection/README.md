# Tall GEMM in a blocked Cholesky projection on Apple M1

For a 16-column output, keep the packed layout and try a four-column
final tile. This removes work without giving up reuse of the packed
panels. For a single inner step, a streaming outer product can avoid
the general tile machinery. Both are benchmark prototypes. Neither
changes package behavior.

## Complete projection

The table shows median times in microseconds from session A with one
caller. Each projection includes the reset, one panel copy, coefficient
gathering, two K=32 updates and one K=1 update. **Direct** uses the
existing unpacked algorithm for all three products. **Combined** keeps
packing, uses the four-column edge for the two full panels and streams
the rank-one tail. Savings are medians of within-round differences
relative to Fast.

| Type | M | OpenBLAS via mul! | Fast | Direct | Combined | Combined saving |
|:--|--:|--:|--:|--:|--:|--:|
| Float64 | 4,096 | 271 | 346 | 269 | 296 | 14% |
| Float64 | 16,384 | 1,163 | 1,602 | 1,302 | 1,398 | 13% |
| ComplexF64 | 4,096 | 1,097 | 1,294 | 1,141 | 1,095 | 16% |
| ComplexF64 | 16,384 | 5,194 | 6,232 | 6,560 | 5,708 | 13% |

The largest complex case was noisy. Its one-caller combined/Fast ratio
ranged from 0.51 to 1.00 between the 10th and 90th percentiles.
Caching the panel that crosses the two stores, with the arithmetic
unchanged, saved 3–9% in the one-caller medians. That copy is common to
both backends. Avoiding it requires the same panel to be reused.

A second process with new inputs gave one-caller combined savings of
14%, 12%, 16% and 13% in the same order. The largest complex case
had a 0.83–0.87 percentile range on this repeat. Across both processes,
the slower of two concurrent callers saved 10–15% in the paired medians
with the combined approach. Direct execution remains attractive for
Float64 at 4,096 rows. The larger complex case shows why a blanket
packing exception is risky.

## Why 16 columns are expensive

The default packing decision for a stored left operand uses lower bounds on
M, N, K and M×N×K. A larger M can cross the work threshold without increasing
the number of times each copied element of A is reused. At N=16 and K=32,
all four types pack at M=4096 and 16384 with workspace. The portable table
was [measured on a Xeon](../2026-11-22_gemm_thresholds.md) with dimensions up
to 512. It has no term for the fraction of the last tile that is useful.

The [packed driver](../../../src/level3/gemm/packed.jl) copies B once and A
in blocks of rows. The default register tile covers six output columns. The
last tile computes six inner products per row for four outputs. That is
18/16 or **12.5% extra inner products** across the call. The padded tile
also uses [per-column lane limits](../../../src/level3/gemm/tile.jl) to
protect the output. The [unpacked driver](../../../src/level3/gemm/unpacked.jl)
handles the last four columns at their actual width.

[The edge experiment](edge.jl) keeps the same six-column storage, block
sizes, packing operations and loop order in both arms. Only the last tile
changes. The padded arm takes the normal six-column partial-store path and
the exact arm uses a complete four-column tile. This isolates the combined
cost of extra arithmetic and partial stores. It cannot separate the two.
The separate A-copy timing uses the same scratch area repeatedly without
the intervening multiplications. Subtracting that time from GEMM would
miss changes in cache locality.

For K=32, the paired median time of the exact edge divided by its padded
control was below one in all 16 cases in session C. The columns below
show the range over the two heights and both caller counts.

| Type | Exact / padded | Unpacked / Fast |
|:--|--:|--:|
| Float32 | 0.761–0.772 | 0.674–0.721 |
| Float64 | 0.838–0.863 | 0.737–0.892 |
| ComplexF32 | 0.832–0.848 | 0.827–0.903 |
| ComplexF64 | 0.869–0.899 | 0.874–1.088 |

At 16,384 rows with two ComplexF64 callers, the exact edge took 0.899
times the padded time and direct execution took 1.088 times Fast time.
A separate Float64 two-caller case at this height had an exact/padded
90th percentile of 1.039. Individual calls can still be slower.

The direct/Fast ratio changes sharply when an extra column forces another
tile. At M=4096, K=32 with dense ComplexF64 inputs in session B, the
ratio was 0.962 at N=12, 0.736 at 13, 0.875 at 16, 1.011 at 18, 0.842
at 19 and 1.077 at 48. A value below one favors direct execution.

At N=16 the penalty also appears with stored B, and when all leading
dimensions have three extra elements. At M=4096 and K=32 the direct/Fast
ratios for those four layout and flag combinations were 0.74–0.77 for
Float64, 0.87–0.91 for ComplexF64, 0.68–0.85 for Float32 and 0.83–0.89
for ComplexF32 (session A, depth grid).

The held-out grid varies M over 2039, 8193 and 16384, N over 12, 16 and
18 and K over 16, 32 and 48 with one and two callers. At 16384×16×48
two ComplexF64 callers took **1.315 times** Fast time unpacked, with
10th and 90th percentiles of 1.264 and 1.418. The policy needs to
allow for the working set of concurrent calls.

## The rank-one remainder

With a caller workspace, ComplexF64 at N=16 and K=1 crosses the packed
work threshold of 64,000 at M=4000. Without one, automatic scratch starts
at 262,144 products, exactly M=16384. This explains why an isolated call
without scratch at M=4096 understates the application's cost. Float64
requires K of at least 12 for the ordinary stored-A shape rule.

Each output still needs the scalar update. Complex α and β use the full
complex arithmetic and a call per column in the tile store. Real scalars
take the inlined path. Replacing a complex scalar with its real part can
change exceptional values even if its imaginary part is zero.

[The rank-one probe](projection.jl) streams one column at a time using
GEMM's multiply-add order and store helpers. A direct substitution of
`gerc!` can change the result. Take `f = floatmax(Float64)`, A = f − fi,
stored B = 1 − 2i, real α = β = 1 and C = 0. In A × conj(B), GEMM first
rounds f × 2 in the imaginary component and gets infinity. GER first
rounds −f × 1 and then fuses f × 2 with −f, giving f. Reusing GER's
traversal requires preserving GEMM's factor order and β handling.

At M=4096 with ComplexF64 in session C, the K=1 GEMM took 129 µs with
scratch, 91 µs without and 47 µs in OpenBLAS. Copying A alone took
1.7 µs. Switching to real scalars in a separate fixture reduced Fast
time to 85 µs. These controls implicate the general tile and store path
as well as packing. The streaming prototype took 46–47% of Fast time
for ComplexF64 and 39% for ComplexF32 at both heights with one caller.
On real types it was within 2% of Fast.

## Related operations

[Complete calls](related.jl) with one caller, M=4096, N=16, session A.
The table gives median time with the final product unpacked divided by
Fast time. The experimental `BySize` requires 17 columns to pack a stored
left operand and disables stride overrides. The same 32-column first
product still packs in both arms of the triple product. SYMM and HEMM
keep the dense copy of the structured operand.

| Operation | Float64 | ComplexF64 |
|:--|--:|--:|
| Weighted product, K=32 | 0.756 | 0.908 |
| Left-first triple product, P=K=32 | 0.904 | 0.943 |
| GEMM pullback for A, forward flags N,N | 0.739 | 0.876 |
| Right SYMM (real) or HEMM (complex), order 16 | 0.735 | 0.877 |

The pullback computes the same stored-by-adjoint product. The weighted
call trades fused packing for a materialized weighted right operand.
At M=16384 with two callers the unpacked ComplexF64 weighted call took
1.16 times Fast time. These results rule out a common cutoff based on
output width alone.

Other callers share code but need separate measurements.

- [PackedB](../../../src/level3/gemm/packed_b.jl) avoids repacking B and
  still uses the same packed macro-kernel for A and the final columns.
  [Widened products](../../../src/level3/gemm/widened.jl) also enter that
  driver, with additional conversion costs.
- The [blocked QR update](../../../src/level3/geqrf_blocked.jl) subtracts
  V₂Wᴴ with real scalars. [Blocked LU](../../../src/level3/getrf_blocked.jl)
  subtracts a stored-by-stored product. The block widths, remaining
  columns and leading dimensions depend on the factorization.
- [Packed triangle products](../../../src/level3/syrk/packed.jl) use the
  same padded traversal on tiles wholly inside the stored triangle.
  Diagonal tiles have separate masks. The application here projects
  residual columns and does not time a POTRF factorization.
- An [earlier M1 triangular-solve study](../2026-12-02_m1_rectangular_kernels/README.md)
  also found that packing costs more for few right-hand sides. Its
  triangular dependencies and choice of drivers differ from GEMM.

At 4,096 rows the one-caller ratios repeated within 0.014 on the second
seed for all eight related cases. A change confined to the public
`Fast` GEMM method would miss callers that already resolved the policy
to `BySize`. Test the shared packed macro-kernel first. A general change
should account for extra compiled tile specializations, support partial
row vectors and leave full-width tiles fast.

## Scope of the measurements

The fixture uses 33 singly stored vectors and 16 pairs of a square matrix
and its adjoint, all flattened by columns. The 16 coefficient rows come
from the first four rows of each of the first four matrix columns. The
first 32 vectors come directly from the first store. The next panel copies
one column from that store and 31 from the second. The final column is a
view of the second store. Each projection resets the output, gathers all
three coefficient panels and applies the updates in order with scalars
`-one(T)` and `one(T)`. The cached control reuses the crossing panel while
the stores are unchanged. It would require invalidation on any change to
those vectors.

This is a self-contained reconstruction. It uses a matrix output and
precomputed row indices, without the original tensor reshape or backend
wrapper. The native arm calls `mul!` on the same views. Absolute times
and allocations need not match the application. The isolated tests use
`BLAS.gemm!` with scalars of the matrix type, including for comparisons
where InnerBLAS receives real scalars.

## Reproduction

Source `c059245d838384389d7f928b4a811ed122ef02ed`, Git tree of `src`
`76fec3f2cf6a95a7efb98dea11ac9533fa67ccf1`. Julia 1.13.0 on Apple M1,
two Julia worker threads, one OpenBLAS 0.3.30 thread, AC power, Low
Power Mode off. The runs compile methods on demand with
`--compiled-modules=existing`. No fresh four-type package image was built.
The measurements concern warmed code only.

Each fixture uses disjoint data and scratch per caller. A spin barrier
releases both callers and the slower elapsed time counts. Each round
randomizes method order. Four warmup rounds precede 11 recorded rounds.
The CSV gives median microseconds, the 10th percentile, median and 90th
percentile of paired time ratios to Fast, the count below one and each
round's time in microseconds. The control repeats Fast in the same round.
The log brackets each grid with three Float64 FMA rates and three 4 MiB
copy rates. These are local stability checks, a subset of the full harness
calibration. Small differences near the control variation are unresolved.

Every timed implementation checks warm allocations before timing. Product
results use a norm tolerance of 8K times machine epsilon against OpenBLAS,
16K times epsilon for related calls and 8×65 times epsilon against a single
dense product for the projection. The A-only packing probe has no numerical output. The edge
and projection variants also check `isequal` against Fast. The rank-one
probe checks against Reference with real and storage-type scalars, including
overflow and an infinite output component for ComplexF64.

The three sessions contain 616, 240 and 96 cases, including repeats.
All numerical and zero-allocation checks passed. For timing, compare the
median of each set of three calibration rates before and after a grid,
using the absolute difference divided by the larger median. The reported
grids had no more than 5% drift in either rate. Session A exceeded 5% on
focus, width and edge. Session B exceeded 5% on focus and edge. Use B
for width and C for focus and edge. The largest drift on the two
projection grids was about 1%. The archived files include the disturbed
grids. These results do not establish a portable default or quantify
the compilation and image costs of additional specializations.

To repeat, keep the scripts beside the other benchmark files and run
from the repository root with the measured package source and an
instantiated root environment. Use a fresh output directory.

```sh
r=bench/results/2026-12-19_m1_projection
out=$(mktemp -d)
julia +1.13 --startup-file=no --compiled-modules=existing --project=. -t2,0 \
    "$r/study.jl" focus,width,depth,held,edge,related,projection 1951 \
    > "$out/a.csv" 2> "$out/a.log"
julia +1.13 --startup-file=no --compiled-modules=existing --project=. -t2,0 \
    "$r/study.jl" width,focus,edge,projection,related 1961 \
    > "$out/b.csv" 2> "$out/b.log"
julia +1.13 --startup-file=no --compiled-modules=existing --project=. -t2,0 \
    "$r/study.jl" edge,focus 1971 > "$out/c.csv" 2> "$out/c.log"
```

The [study](study.jl) defines the grids and timing order. Use
`dev/records.sh fetch bench/results/2026-12-19_m1_projection` to put
the archived CSV files and logs beside it. In the projection rows,
`panels` unpacks only the two K=32 calls, `direct` unpacks all three,
`outer` streams only the tail and `both` combines unpacked panels with
the streaming tail. The packed controls `padded` and `exact` change only
the two full panels. `mixed` combines the exact final tile with the
streaming tail. In the edge grid, `small` and `medium` force 16 and
64 KiB row blocks in the unpacked driver.
