# Fast kernels on an Apple M1

Julia 1.13.0, two Julia threads, one caller and one BLAS thread. Run each
script in this directory with `julia --project=. -O2 --check-bounds=auto`
from the repository root, passing the path of the script. Use the same
script on the preceding commit and the commit under test. Unless stated
otherwise, the columns give the case, median control and candidate times
in ns, median paired ratio, number of candidate wins and warmed allocation
in bytes. Each case alternates the order over 21 pairs, restores the output
outside the timer and checks the result against the control. The medians
below summarize cases and do not weight by runtime. Single-process timings
on this laptop do not establish a portable speedup.

## Narrow complex GEMM

`thin.jl` measures 24 products against the default BySize algorithm with
its queried scratch. Starting at 1a43a13a the median Fast/control ratio
was 1.0002 before and 1.0007 after. Forcing the packed driver took 1.309
and 1.303 times the control. All candidates allocated zero bytes. The
additional policy column exercises the x86 branch on the M1 with packed
scratch. It checks dispatch and arithmetic only.

The [Xeon study](../2026-12-20_x86_fast_gemm/README.md#choices-not-taken)
reported 0.54 packed/unpacked over 48 cases. The new x86 rule uses those
bounds and the same default tile for a stored left operand and transposed
or adjointed right operand. Timings of the new dispatch on x86 remain open.

## Small solve workspace queries

`queries.jl` reports median ns per call over 21 batches of 20,000 queries
with adjacent row counts and a consumed result. Across four BLAS types and
the three small cases (4/5 by 1, 16/17 by 8 and 31/32 by 32), the median
times fell from 25.13 to 18.57 ns for TRSM, 13.73 to 5.10 ns for POTRS
and 13.58 to 5.09 ns for GETRS. The 64/65 and 512/513 row controls took
about 6–7% longer by median ratio. This is a tradeoff for the small
calls. All 60 pairs of workspace counts matched and allocated zero bytes.

## Short left solves

`solves.jl` compares the public default and Fast calls and checks both
against Reference and one-thread BLAS. The first candidate transposed a
strip into stack storage. At 16 × 1,024 its time rose from 14.6 to 29.4 µs
for Float64 and from 52.6 to 63.0 µs for ComplexF32. The selected kernel
solves four columns in registers. The ComplexF32 call took 41.1 µs and
the 8 × 256 Float64 call fell from 1.46 to 1.17 µs.

`direct_solve.jl` compares the ordinary left tile with the register driver
in the same process. Median ratios across 32 to 2,048 right-hand sides
were 0.653 and 0.764 for ComplexF32 at orders 8 and 16, 0.864 for Float64
at order 8, and 0.837 for transposed Float64 at order 16. Stored Float64
at order 16 took up to 1.17 times the ordinary tile and keeps that tile.
The new choice applies on AArch64 only to the unpacked driver. Explicit
packing decisions remain in effect. Warmed solves allocated zero bytes.

## Complex structured products

`structured.jl` compares each profile against unprofiled Fast on SYMM,
HEMM, SYRK and HERK for both complex BLAS types at 64 × 64, 127 × 65 and
256 × 256. The wide profile took 1.372 times the control before and
about 1.37 times after. The selector chose the default in all 24 cases.
Its median ratio was 1.000. Each measured call with a resolved profile
allocated zero bytes. Setup and compilation are outside the paired timing.

The [Xeon caller study](../2026-12-22_xeon_callers/README.md) found gains
with tuned profiles. The setup query measures one full operation on the
caller's machine. It leaves unprofiled Fast and other operations unchanged.

## Compilation

Run `cold.jl gemmt ComplexF64 rows 37 9` in a fresh process for each
revision. For `cold.jl sycong Float64 forward 2 2 9` use the test
environment with Enzyme 0.13.227 and `-O1`. Both measurements used
`--compiled-modules=existing` with the source tree loaded directly and
no InnerBLAS package image. Each first call includes compilation of the
caller and excludes loading packages. Warm figures are medians of nine
restored calls. These are single runs, so the cold ratios are indicative.

| Case | First call before / after (s) | Warm before / after (µs) |
|:--|--:|--:|
| GEMMT with stepped rows | 5.960 / 6.931 | 28.79 / 29.63 |
| GEMMT with both dimensions stepped, immediately after | 5.924 / 0.736 | 28.96 / 28.08 |
| SYCONG forward, Split Fast | 233.30 / 50.75 | 4.58 / 2.42 |

The two stepped calls together fell from 11.88 to 7.67 s. The first
layout alone compiled more slowly. All stepped calls allocated zero
bytes when warm. The SYCONG caller used a preallocated workspace. Warm
allocation fell from 3,008 to 2,368 bytes. It still constructs numerical
intermediates. The rule boundary applies to the forward update only.

## Short SYR2K and HER2K

`pairs.jl` compares 143 seeded Fast calls with the two-product default,
using exact workspace queries. The triangle, padding, scalars and inner
dimension vary. Cases outside the selected interval include the existing
one-column HER2K path. The full outputs matched, including the untouched
triangle, with zero warmed allocation in both drivers.

| Enabled cases | Count | Median before | Median after | After range |
|:--|--:|--:|--:|--:|
| Float64 | 21 | 1.000 | 0.643 | 0.281–0.964 |
| ComplexF64 | 64 | 1.000 | 0.539 | 0.286–0.862 |
| Both | 85 | 1.000 | 0.560 | 0.281–0.964 |

On the M1 the fused driver won all 85 enabled cases. In the exploratory
grid, four inner steps with a real output at order 256 took 1.16 times
the ordinary time. For Float64 the maximum orders are 512, 256 and 128
at two, three and four steps. For ComplexF64 all three use order 1,024
as the maximum. The rule starts at order 32 and applies on AArch64.
