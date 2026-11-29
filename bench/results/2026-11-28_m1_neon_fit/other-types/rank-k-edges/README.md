# Transposed triangle products with short and long inner dimensions on the M1

Starting NEON packing at order 96 reduced the time of every changed HERK comparison that met the calibration limit. For dense lower inputs with one caller, the geometric mean candidate/shipped ratio across the eight affected shapes was 0.715 (range 0.475–0.918). For padded upper inputs with two callers the corresponding ratio was 0.717 (0.508–0.870). The inner dimensions ranged from 1 to 513.

The benchmark also exposed a workspace cost outside the candidate's intended range. For ComplexF32 at order 128 and inner dimension 63, the candidate query requested 131,166 bytes and the shipped query requested zero. At this order the driver uses the general transposed threshold. The size query considers the small-order threshold even when that driver cannot run. At order 96 and inner dimensions 1 and 8, where the selected driver does change, the requested sizes were 1,662 and 12,414 bytes.

All 720 rows passed numerical and warm allocation checks. The other two HERK sessions exceeded 5% calibration drift. All four SYRK sessions exceeded it, with drift from 5.68% to 18.23%. Both products used the same data and ordering seeds within each layout and caller count. SYRK has no accepted throughput estimate from this run.

Use native Julia 1.13.0 on the Apple M1. Extract experiments.tar.gz at the repository root at the revision in sessions.json. Run the recorded commands from that root with the bench environment, substituting the repository path for REPO. Run `python3 verify.py` in this directory to recheck the raw records and reproduce the paired timings.
