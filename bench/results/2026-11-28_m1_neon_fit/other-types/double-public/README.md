# Public GEMM calls near the M1 double-precision packing cutoffs

For eight dense Float64 normal/normal products with one caller, the fitted
rule took a geometric mean of 0.932 times the shipped rule's time. Seven
shapes ran faster. The ratios ranged from 0.879 at 95×161×139 to 1.017 at
95×159×139. These neighboring shapes fall either side of the shipped
160-column cutoff. The calibration drift was 4.64%. Replication on fresh
inputs, padded operands and concurrent callers remains open.

The dense ComplexF64 both-transposed session exercised ten shapes.
Calibration drift reached 18.91%. All 108 rows across both sessions passed
the numerical and allocation checks. The eight reported ratios use only
the qualified Float64 session.

On source d18d3ad, extract experiments.tar.gz at the repository root.
Use native Julia 1.13.0 on an Apple M1 with JULIA_IMAGE_THREADS=1 and
one BLAS thread. Run the script and arguments in sessions.json from the
repository root with the benchmark environment. The raw records retain
each pass, shape, layout, algorithm, timing and validation outcome. Run
python3 verify.py in this directory to reproduce the qualification and
ratios from the records.
