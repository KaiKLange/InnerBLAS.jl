# Two-caller long vectors and symmetric products on Apple M1

The two-caller Float64 SYMV repeat on seed 1123 produced 12 clock-resolved
Fast/OpenBLAS ratios. At order 31 with beta zero, the lower and upper
triangles took 0.54 and 0.37 times the OpenBLAS time. At order 513 the
corresponding ratios were 1.10 and 1.15. With beta −0.3 at 513, they were
1.16 and 1.11. These ratios compare the median duration of the slower caller
on each backend. The separate one-caller measurements used another input
seed and timing protocol. A direct caller-scaling estimate requires the
same inputs and protocol.

The Float32 SYMV repeat with two callers and the Float64 long-vector grid with
two callers each lacked a pass in which both backend calibrations qualified.
The long-vector grid passed all 352 numerical and allocation observations.
The two SYMV grids each passed all 64. The 5% drift cutoff and the timer
resolution check apply to each retained pair. A fresh back-to-back calibration
without any intervening workload showed 9.64% drift, dominated by the
single-caller memory fill measurement (27.17 and 30.07 GB/s). Input checks
and code-generation results are recorded independently of calibration.

Reproduce with Julia 1.13.0 at revision 32161da and the benchmark environment.
The arguments in sessions.json specify the suites, seeds, callers and backend
order. Replace REPO with the checkout path. From this directory run
`python3 ../verify.py .` to verify the raw records and recompute the ratios.
