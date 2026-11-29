# Frozen ComplexF32 thresholds on independent M1 GEMM shapes

The fitted ComplexF32 packing rules slowed several public calls close to
their new cutoffs. With dense operands and one caller, the fitted/shipped
geometric mean time ratio was 1.000 across seven NN shapes, 1.065 across
seven TN shapes and 1.057 across eight TT shapes. At 33×25×79 the transposed
left product took 1.38 times as long with the candidate. At 25×49×5 the
both-transposed product took 1.41 times as long. The original NEON packing
rules remain in use.

The study fixed the three candidate shape rules before timing. The 22
dimensions are outside the fitting grid and include near-cutoff rows,
columns and inner dimensions. The variants shared their tiles, stride
rules and workspace policy. All 528 rows passed the numerical and allocation
checks. The dense one-caller session had 2.05% calibration drift. Padded
one-caller, dense two-caller and padded two-caller sessions had 20.21%,
7.81% and 9.08% drift, respectively, and contribute no timing ratios.

Use source `2c1867d`, native Julia 1.13.0, one image partition and one
BLAS thread. From the repository root run `complex-neon-heldout.jl` in the
benchmark environment with `1 dense ComplexF32`. Other sessions use the
caller count and layout in `sessions.json`, with matching Julia thread
count. Run `python3 verify.py` in the report directory to recompute
calibration eligibility and all 22 timing ratios.
