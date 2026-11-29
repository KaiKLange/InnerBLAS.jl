# Two-caller Float64 reductions on the M1

With dense Float64 vectors and two concurrent callers, OpenBLAS took 3.83–3.89 times the Fast time for the norm, 1.08–1.18 times for the dot product and 1.13 times for the absolute sum. OpenBLAS used 2–4% less time for the maximum-index search. Calibration drift was 3.78%. There was one accepted process, with three paired passes.

| Reduction | OpenBLAS/Fast at 65,537 | OpenBLAS/Fast at 262,144 |
|---|---:|---:|
| dot | 1.182 | 1.080 |
| asum | 1.126 | 1.130 |
| iamax | 0.979 | 0.960 |
| nrm2 | 3.833 | 3.890 |

Both the dense and stride-two batches passed all 96 numerical and allocation checks across the two layouts. The inputs were reproducible random values of ordinary magnitude. The stride-two session had 7.32% calibration drift. These data cover four read-only reductions and two lengths.

Each process kept Julia's OpenBLAS forwarding and one library thread. Both backends ran in the same process. Each caller received its own operands. Cases and backend order were shuffled within each pass. Each ratio uses the slowest caller's median across twelve synchronized rounds per backend, compared within the same pass. Each row also checked the one-caller result and the private results of both concurrent callers.

Use native Julia 1.13.0 on the M1 and a single image partition. Extract experiments.tar.gz at the recorded source revision and run both commands in sessions.json. The raw files are the paths printed after `Saved` by each completed session. Run `python3 verify.py` in this directory to verify the raw records, calibration and clock floor and reproduce the table.
