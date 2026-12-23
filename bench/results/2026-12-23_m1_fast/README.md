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
